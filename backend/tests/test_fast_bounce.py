"""A fast ball that bounces near a square of its own colour stays tracked.

At 1500 px/s (50 px a frame at 30 fps) the bounce takes the ball outside the search
around its prediction, where only the red square is left to match. The square then
matched a shrunken picture of the ball well enough to make the whole-frame check
"ambiguous", and tracking stayed on the square for the rest of the run.
"""

import colorsys
import math

import cv2
import numpy as np

from cv_engine.pipeline import TrackingPipeline
from cv_engine.preprocess import preprocess_frame

W, H = 320, 180


def _bgr(hue, saturation, lightness):
    r, g, b = colorsys.hls_to_rgb(hue / 360 % 1, lightness, saturation)
    return int(b * 255), int(g * 255), int(r * 255)


def _frame(x, y):
    img = np.full((H, W, 3), 0xDD, np.uint8)
    # Coloured clutter, the first square the same red as the ball.
    for k in range(20):
        x0, y0 = (k * 53) % W, (k * 29) % H
        cv2.rectangle(img, (x0, y0), (x0 + 29, y0 + 19), _bgr(k * 37, 0.4, (40 + k % 3 * 15) / 100), -1)
    cv2.circle(img, (round(x), round(y)), 12, (34, 34, 221), -1, cv2.LINE_AA)
    cv2.rectangle(img, (int(x) - 4, int(y) - 4), (int(x), int(y)), (255, 255, 255), -1)
    _, jpeg = cv2.imencode(".jpg", img, [cv2.IMWRITE_JPEG_QUALITY, 70])
    return cv2.imdecode(jpeg, cv2.IMREAD_COLOR)


def _position(t, speed=1500.0):
    s = (t * speed) % (2 * (W - 80))
    return 40 + (s if s < W - 80 else 2 * (W - 80) - s), 90 + 40 * math.sin(t * 3)


def test_fast_bounce_does_not_stick_to_same_coloured_square():
    pipe = TrackingPipeline()
    x0, y0 = _position(0)
    pipe.apply_config({"mode": "free_fall", "px_per_m": 400, "target_px": {"x": x0, "y": y0},
                       "target_bbox": {"x": x0 - 14, "y": y0 - 14, "w": 28, "h": 28},
                       "frame_size": {"w": W, "h": H}, "initialization_required": True})
    assert pipe.initialize(preprocess_frame(_frame(x0, y0), 0, 1000.0))["status"] == "initialized"
    on_target = wrong = 0
    for i in range(1, 100):
        t = i / 30
        x, y = _position(t)
        out = pipe(preprocess_frame(_frame(x, y), i, 1000 + t))
        target = [o for o in out.get("objects", []) if o.get("target")]
        if not out.get("tracked") or not target:
            continue
        error = math.hypot(target[0]["pixel"]["x"] - x, target[0]["pixel"]["y"] - y)
        if error < 8:
            on_target += 1
        else:
            wrong += 1
    # Before the fix: 47 on target, then stuck on the square for the rest.
    assert on_target >= 95
    assert wrong <= 2


def test_browser_frames_bounce_past_same_coloured_square():
    """Chrome's JPEGs of the same scene: here the red square kept the colour score up
    while the shape matched poorly, which the confidence drop alone did not catch."""
    import json
    from pathlib import Path

    folder = Path(__file__).parent / "fixtures" / "fast_bounce_browser"
    truth = json.loads((folder / "truth.json").read_text())["truth"]
    pipe = TrackingPipeline()
    x0, y0 = truth[0]
    pipe.apply_config({"mode": "free_fall", "px_per_m": 400, "target_px": {"x": x0, "y": y0},
                       "target_bbox": {"x": x0 - 14, "y": y0 - 14, "w": 28, "h": 28},
                       "frame_size": {"w": W, "h": H}, "initialization_required": True})
    image = cv2.imread(str(folder / "0.jpg"))
    assert pipe.initialize(preprocess_frame(image, 0, 1000.0))["status"] == "initialized"
    for i in range(1, len(truth)):
        out = pipe(preprocess_frame(cv2.imread(str(folder / f"{i}.jpg")), i, 1000 + i / 30))
        target = [o for o in out.get("objects", []) if o.get("target")]
        assert out.get("tracked") and target, f"lost at frame {i}"
        x, y = truth[i]
        assert math.hypot(target[0]["pixel"]["x"] - x, target[0]["pixel"]["y"] - y) < 8, f"wrong at frame {i}"
