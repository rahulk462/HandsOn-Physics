"""The in-browser tracker's session (browser_session.py) answers like the server."""

import json
import math
from pathlib import Path

from browser_session import BrowserSession

FIXTURE = Path(__file__).parent / "fixtures" / "fast_bounce_browser"


def _config(x, y):
    return json.dumps({"type": "config", "mode": "free_fall", "px_per_m": 400,
                       "target_px": {"x": x, "y": y},
                       "target_bbox": {"x": x - 14, "y": y - 14, "w": 28, "h": 28},
                       "frame_size": {"w": 320, "h": 180}, "initialization_required": True})


def _jpeg(i):
    return (FIXTURE / f"{i}.jpg").read_bytes()


def test_tracks_the_bounce_like_the_server():
    truth = json.loads((FIXTURE / "truth.json").read_text())["truth"]
    session = BrowserSession()
    assert session.receive_text(_config(*truth[0])) == []
    session.receive_text(json.dumps({"type": "initialize", "frame_id": 0, "timestamp": 1000.0}))
    replies, frame = session.receive_bytes(_jpeg(0))
    assert frame is None and replies[0]["type"] == "initialization"
    assert replies[0]["status"] == "initialized"
    for i in range(1, len(truth)):
        session.receive_text(json.dumps({"frame_id": i, "timestamp": 1000 + i / 30}))
        replies, frame = session.receive_bytes(_jpeg(i))
        assert replies == []
        result = session.process(frame)
        assert result["type"] == "state" and result["frame_id"] == i
        target = [o for o in result["objects"] if o.get("target")][0]
        assert math.hypot(target["pixel"]["x"] - truth[i][0], target["pixel"]["y"] - truth[i][1]) < 8
    assert result["stats"]["processed"] == len(truth) - 1
    assert result["server"] == "browser"


def test_live_frames_wait_for_initialization():
    session = BrowserSession()
    session.receive_text(_config(100, 90))
    session.receive_text(json.dumps({"frame_id": 0, "timestamp": 1.0}))
    replies, frame = session.receive_bytes(_jpeg(0))
    assert frame is None
    assert "Initialize" in replies[0]["message"]


def test_frame_ids_and_timestamps_are_checked():
    session = BrowserSession()
    session.receive_text(json.dumps({"frame_id": 5}))
    session.receive_bytes(_jpeg(0))  # no live frame yet: frame ids move on regardless
    session.receive_text(json.dumps({"frame_id": 2}))
    replies, frame = session.receive_bytes(_jpeg(0))
    assert frame is None and "increasing" in replies[0]["message"]
    assert "bad metadata" in session.receive_text("not json")[0]["message"]


def test_a_newer_frame_replaces_a_waiting_one():
    truth = json.loads((FIXTURE / "truth.json").read_text())["truth"]
    session = BrowserSession()
    session.receive_text(_config(*truth[0]))
    session.receive_text(json.dumps({"type": "initialize", "frame_id": 0, "timestamp": 1000.0}))
    session.receive_bytes(_jpeg(0))
    session.receive_text(json.dumps({"frame_id": 1, "timestamp": 1000.03}))
    _, older = session.receive_bytes(_jpeg(1))
    session.receive_text(json.dumps({"frame_id": 2, "timestamp": 1000.06}))
    _, newer = session.receive_bytes(_jpeg(2))
    session.drop(older)
    result = session.process(newer)
    assert result["stats"]["dropped"] == 1 and result["stats"]["received"] == 2
