"""The classroom launcher's start page and student link."""

from urllib.parse import parse_qs, urlparse

from fastapi.testclient import TestClient

import classroom_server as cs


def test_student_link_carries_the_server_address():
    link = cs.student_link("wss://abc-def.trycloudflare.com/ws/frames")
    query = parse_qs(urlparse(link).query)
    assert link.startswith(cs.APP_URL)
    assert query["server"] == ["wss://abc-def.trycloudflare.com/ws/frames"]


def test_start_page_shows_link_and_qr_once_ready(monkeypatch):
    status = cs.Status()
    monkeypatch.setattr(cs, "status", status)
    client = TestClient(cs.app)
    assert "classroom server" in client.get("/classroom").text
    assert client.get("/classroom/status").json()["state"] == "starting"
    status.state = "ready"
    status.server_url = "wss://abc-def.trycloudflare.com/ws/frames"
    status.student_link = cs.student_link(status.server_url)
    reply = client.get("/classroom/status").json()
    assert reply["student_link"] == status.student_link
    assert reply["qr"].lstrip().startswith("<?xml") or "<svg" in reply["qr"]


def test_missing_cloudflared_is_explained(monkeypatch):
    status = cs.Status()
    monkeypatch.setattr(cs, "status", status)
    monkeypatch.setattr(cs, "find_cloudflared", lambda: None)
    assert cs.start_tunnel(8000) is None
    assert status.state == "failed"
    assert "cloudflared" in status.message
