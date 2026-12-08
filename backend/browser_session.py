"""The backend's WebSocket conversation, without a network: for tracking in the browser.

The web app can run the tracker on the student's own device (Pyodide in a Web Worker,
see mobile/web/local_tracker/). The worker hands each message the app would have sent
over the WebSocket to `BrowserSession.receive`, and sends back what it returns. Replies
match app.py's `/ws/frames` handler, so the app's socket code needs no second protocol.

One difference: there is no second thread, so nothing is processed while a frame is
being tracked. The worker keeps only the newest waiting frame (like app.py's
LatestFrameSlot), counting the rest as dropped.
"""

from __future__ import annotations

import json
import math
import time

import cv2

from cv_engine.acquisition import propose_region
from cv_engine.pipeline import PipelineConfig, TrackingPipeline
from cv_engine.preprocess import decode_jpeg, preprocess_frame
from frame_processing import (
    WORKING_WIDTH, FrameDecodeError, IncomingFrame, _process_with_physics, describe_failure,
)
from physics_stage import PhysicsSession

MAX_FRAME_BYTES = 512 * 1024
MAX_CONTROL_CHARS = 4096


class BrowserSession:
    """One connection's state: what app.py keeps in the locals of `frames_ws`."""

    def __init__(self, pipeline: TrackingPipeline | None = None) -> None:
        self.pipeline = pipeline or TrackingPipeline(PipelineConfig(detector="motion"))
        self.physics = PhysicsSession()
        self.stats = {"processed": 0, "decode_errors": 0, "processing_errors": 0}
        self.received = 0
        self.dropped = 0
        self.next_id = 0
        self.pending_meta: dict = {}
        self.initialization_required = False
        self.initialized: set[str] = set()
        self.last_live_timestamp: float | None = None

    # Messages in

    def receive_text(self, text: str) -> list[dict]:
        if len(text) > MAX_CONTROL_CHARS:
            self.pending_meta = {}
            return [{"type": "error", "message": "control message too large"}]
        try:
            data = json.loads(text)
            if not isinstance(data, dict):
                raise ValueError("metadata must be a JSON object")
        except ValueError as e:
            self.pending_meta = {}
            return [{"type": "error", "message": f"bad metadata: {e}"}]
        if data.get("type") == "config":
            return self._apply_config(data)
        if data.get("type") == "calibrate":
            return self._calibrate(data)
        self.pending_meta = data
        return []

    def receive_bytes(self, data: bytes) -> tuple[list[dict], IncomingFrame | None]:
        """Returns replies to send now, and a live frame to track (or None). The
        caller tracks it with `process`, unless a newer one arrives first: then it
        calls `drop` for this one instead."""
        if len(data) > MAX_FRAME_BYTES:
            rejected_id = self.pending_meta.get("frame_id")
            self.pending_meta = {}
            error = {"type": "error", "message": "frame exceeds 512 KiB"}
            if rejected_id is not None:
                error["frame_id"] = rejected_id
            return [error], None
        meta, self.pending_meta = self.pending_meta, {}
        frame_id = meta.get("frame_id", self.next_id)
        timestamp = meta.get("timestamp")
        if type(frame_id) is not int or frame_id < self.next_id:
            return [{"type": "error", "message": "frame_id must be an increasing nonnegative integer"}], None
        if timestamp is not None and (
            isinstance(timestamp, bool) or not isinstance(timestamp, (int, float))
            or abs(timestamp) > 1e15 or not math.isfinite(timestamp)
        ):
            return [{"type": "error", "message": "timestamp must be a finite number", "frame_id": frame_id}], None
        meta["frame_id"] = frame_id
        self.next_id = frame_id + 1
        incoming = IncomingFrame(bytes(data), meta, time.time())
        if meta.get("type") in ("acquire", "initialize"):
            return [self._selection_image(incoming)], None
        if not self._ready():
            return [{"type": "error", "frame_id": frame_id,
                     "message": "Initialize the selected image before sending live frames"}], None
        if timestamp is not None:
            if self.last_live_timestamp is not None and timestamp <= self.last_live_timestamp:
                return [{"type": "error", "frame_id": frame_id,
                         "message": "capture timestamp must strictly increase"}], None
            self.last_live_timestamp = timestamp
        self.received += 1
        return [], incoming

    def drop(self, frame: IncomingFrame) -> None:
        self.dropped += 1

    def process(self, frame: IncomingFrame) -> dict:
        if not self._ready():
            return {"type": "error", "frame_id": frame.meta["frame_id"],
                    "message": "Initialize the selected image before sending live frames"}
        t0 = time.perf_counter()
        try:
            result, _ = _process_with_physics(frame, self.pipeline, self.physics)
        except FrameDecodeError as e:
            self.stats["decode_errors"] += 1
            return {"type": "error", "message": str(e), "frame_id": frame.meta["frame_id"]}
        except Exception as exc:  # reported to the app like app.py does
            self.stats["processing_errors"] += 1
            failure = describe_failure(exc)
            summary = f"{failure['kind']}: {failure['detail']}" if failure["detail"] else failure["kind"]
            return {"type": "error", "message": f"could not process frame: {summary}",
                    "frame_id": frame.meta["frame_id"], "error": failure}
        self.stats["processed"] += 1
        result["process_ms"] = round((time.perf_counter() - t0) * 1000, 2)
        result["queue_ms"] = round((t0 - frame.received_monotonic) * 1000, 2)
        result["latency_ms"] = round((time.perf_counter() - frame.received_monotonic) * 1000, 2)
        result["stats"] = {"received": self.received, "dropped": self.dropped, **self.stats}
        result["server"] = "browser"
        return result

    # What app.py does for each kind of message

    def _ready(self) -> bool:
        needed = {"first", "second"} if self.pipeline.follows_second else {"first"}
        return not self.initialization_required or self.initialized >= needed

    def _apply_config(self, message: dict) -> list[dict]:
        def selection(prefix: str) -> tuple:
            return self.pipeline.session[f"{prefix}target_px"], self.pipeline.session[f"{prefix}target_bbox"]
        try:
            before = selection(""), selection("second_")
            self.pipeline.apply_config(message)
        except (TypeError, ValueError, OSError, RuntimeError) as e:
            return [{"type": "error", "message": f"bad config: {e}"}]
        self.initialization_required = bool(self.pipeline.session.get("initialization_required"))
        if before[0] != selection(""):
            self.initialized.clear()
        if before[1] != selection("second_"):
            self.initialized.discard("second")
        return []

    def _calibrate(self, request: dict) -> list[dict]:
        try:
            status = self.pipeline.calibrate(request)
        except (TypeError, ValueError) as e:
            return [{"type": "error", "message": f"bad calibration: {e}"}]
        return [{"type": "calibration", "calibration": status}]

    def _selection_image(self, frame: IncomingFrame) -> dict:
        kind = frame.meta["type"]
        which = frame.meta.get("target", "first")
        reply = {"type": "acquisition" if kind == "acquire" else "initialization",
                 "selection_id": frame.meta.get("selection_id"),
                 "frame_id": frame.meta["frame_id"], "timestamp": frame.meta.get("timestamp"),
                 "tracked": False}
        if kind == "initialize":
            reply["target"] = which
        try:
            image = decode_jpeg(frame.data)
            if kind == "acquire":
                point = frame.meta.get("target_px", {})
                if not all(isinstance(point.get(k), (int, float)) and math.isfinite(point[k]) for k in ("x", "y")):
                    raise ValueError("target_px must contain finite x and y")
                result = propose_region(image, (point["x"], point["y"]))
            else:
                if which not in ("first", "second"):
                    raise ValueError('target must be "first" or "second"')
                self.initialization_required = True
                if which == "first":
                    self.initialized.clear()
                    self.physics.reset()
                    self.last_live_timestamp = None
                self.initialized.discard(which)
                pf = preprocess_frame(image, frame.meta["frame_id"], frame.meta.get("timestamp"), WORKING_WIDTH)
                result = self.pipeline.initialize(pf, which)
        except (ValueError, TypeError, cv2.error) as error:
            return {**reply, "status": "failed", "reason": str(error), "bbox": None}
        if kind == "initialize" and result["status"] == "initialized":
            self.initialized.add(which)
            selected_time = frame.meta.get("timestamp")
            if selected_time is not None:
                self.last_live_timestamp = (selected_time if self.last_live_timestamp is None
                                            else max(self.last_live_timestamp, selected_time))
        return {**reply, **result}
