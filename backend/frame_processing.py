"""Turning one received frame into the JSON reply: decode, preprocess, track, physics.

Shared by the FastAPI server (app.py) and the in-browser tracker (browser_session.py),
so both answer a frame the same way.
"""

from __future__ import annotations

import os
import time
import traceback
from collections.abc import Callable
from dataclasses import dataclass, field

import numpy as np

from cv_engine.pipeline import TrackingPipeline
from cv_engine.preprocess import PreprocessedFrame, decode_jpeg, preprocess_frame
from physics_stage import PhysicsSession

WORKING_WIDTH = int(os.environ.get("CV_WORKING_WIDTH", "640"))

# Render sets RENDER_GIT_COMMIT to the deployed commit, so /health and error
# reports show whether a fix is live yet.
SERVER_VERSION = os.environ.get("RENDER_GIT_COMMIT", "")[:7] or "local"
_REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_OWN_CODE = tuple(os.path.join(_REPO_ROOT, d) + os.sep for d in ("backend", "physics_engine"))


class FrameDecodeError(ValueError):
    """The incoming image bytes could not be decoded."""


def describe_failure(exc: BaseException) -> dict:
    """What a crash was and where, for the client: the exception and the innermost
    line of our own code it went through (numpy, OpenCV and stdlib frames skipped)."""
    where = None
    for entry in reversed(traceback.extract_tb(exc.__traceback__)):
        path = os.path.abspath(entry.filename)
        if path.startswith(_OWN_CODE):
            where = f"{os.path.relpath(path, _REPO_ROOT).replace(os.sep, '/')}:{entry.lineno} in {entry.name}"
            break
    return {"kind": type(exc).__name__, "detail": str(exc)[:300], "where": where, "server": SERVER_VERSION}


# Takes a preprocessed frame and returns result fields ("objects", "calibration").
FrameAnalyzer = Callable[[PreprocessedFrame], dict]


@dataclass
class IncomingFrame:
    data: bytes
    meta: dict
    received_at: float
    received_monotonic: float = field(default_factory=time.perf_counter)


def _process(frame: IncomingFrame, analyzer: FrameAnalyzer) -> tuple[dict, np.ndarray]:
    started = time.perf_counter()
    try:
        img = decode_jpeg(frame.data)
    except ValueError as exc:
        raise FrameDecodeError(str(exc)) from exc
    decoded = time.perf_counter()
    pf = preprocess_frame(
        img,
        frame_id=int(frame.meta["frame_id"]),
        timestamp=frame.meta.get("timestamp", frame.received_at),
        working_width=WORKING_WIDTH,
        meta=frame.meta,
    )
    preprocessed = time.perf_counter()
    analyzed = analyzer(pf)
    finished = time.perf_counter()
    return {
        "type": "frame",
        "frame_id": pf.frame_id,
        "timestamp": pf.timestamp,
        "timestamp_source": "capture" if frame.meta.get("timestamp") is not None else "server_receive",
        "size": list(pf.size),
        "source_size": list(pf.source_size),
        "scale": round(pf.scale, 5),
        **analyzed,
        "timing_ms": {
            "decode": round((decoded - started) * 1000, 3),
            "preprocess": round((preprocessed - decoded) * 1000, 3),
            "tracking": round((finished - preprocessed) * 1000, 3),
        },
    }, img


def _process_with_physics(
    frame: IncomingFrame, pipeline: TrackingPipeline, physics: PhysicsSession
) -> tuple[dict, np.ndarray]:
    result, image = _process(frame, pipeline)
    session_settings = pipeline.session
    started = time.perf_counter()
    if session_settings.get("mode") is not None:
        result = physics.process_frame(result, session_settings)
    result["timing_ms"]["physics"] = round((time.perf_counter() - started) * 1000, 3)
    return result, image
