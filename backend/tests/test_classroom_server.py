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


def _fake_cloudflared(tmp_path, succeed_on):
    """A stand-in for cloudflared that fails until attempt `succeed_on`, then prints an
    address and keeps running."""
    import sys
    counter = tmp_path / "attempts"
    script = tmp_path / "fake_cloudflared.py"
    script.write_text(
        "import pathlib, sys, time\n"
        f"c = pathlib.Path({str(counter)!r})\n"
        "n = int(c.read_text()) + 1 if c.exists() else 1\n"
        "c.write_text(str(n))\n"
        f"if n < {succeed_on}:\n"
        "    print('ERR failed to request quick Tunnel: 429 Too Many Requests', file=sys.stderr)\n"
        "    sys.exit(1)\n"
        "print('INF |  https://brave-otter.trycloudflare.com  |', file=sys.stderr, flush=True)\n"
        "time.sleep(30)\n")
    launcher = tmp_path / "cloudflared"
    launcher.write_text(f"#!/bin/sh\nexec {sys.executable} {script} \"$@\"\n")
    launcher.chmod(0o755)
    return str(launcher), counter


def test_busy_cloudflare_is_retried_until_it_gives_an_address(monkeypatch, tmp_path):
    import os
    import time
    import pytest
    if os.name == "nt":
        pytest.skip("uses a shell script as the fake cloudflared")
    status = cs.Status()
    monkeypatch.setattr(cs, "status", status)
    monkeypatch.setattr(cs, "TUNNEL_RETRY_S", (0.1,))
    monkeypatch.setattr(cs, "wait_until_reachable", lambda url: True)
    fake, counter = _fake_cloudflared(tmp_path, succeed_on=3)
    tunnel = cs.Tunnel(fake, 8000)
    try:
        deadline = time.monotonic() + 15
        while status.state != "ready" and time.monotonic() < deadline:
            time.sleep(0.1)
        assert status.state == "ready"
        assert counter.read_text() == "3"
        assert status.server_url == "wss://brave-otter.trycloudflare.com/ws/frames"
    finally:
        tunnel.stop()


def test_gives_up_after_the_last_attempt(monkeypatch, tmp_path):
    import os
    import time
    import pytest
    if os.name == "nt":
        pytest.skip("uses a shell script as the fake cloudflared")
    status = cs.Status()
    monkeypatch.setattr(cs, "status", status)
    monkeypatch.setattr(cs, "TUNNEL_RETRY_S", (0.05,))
    monkeypatch.setattr(cs, "TUNNEL_ATTEMPTS", 3)
    fake, counter = _fake_cloudflared(tmp_path, succeed_on=99)
    cs.Tunnel(fake, 8000)
    deadline = time.monotonic() + 15
    while status.state != "failed" and time.monotonic() < deadline:
        time.sleep(0.1)
    assert status.state == "failed"
    assert counter.read_text() == "3"
