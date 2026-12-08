// Runs the backend's tracker (backend/browser_session.py) on this device, in
// Pyodide (Python compiled to WebAssembly), so tracking keeps up with the camera
// without a server. local_tracker.js on the page talks to it; each app
// "connection" gets its own BrowserSession, as each WebSocket would on the server.
//
// Files, all served from this folder so school networks that block CDNs still
// work: pyodide/ (Pyodide and the numpy and OpenCV wheels) and backend.zip (the
// Python code). The deploy workflow copies them in; see mobile/tool/local_tracker.sh.

const base = self.location.href.replace(/[^/]*$/, '');
let python = null;
let glue = null;
const scheduled = new Set();

async function start() {
  const began = performance.now();
  const { loadPyodide } = await import(base + 'pyodide/pyodide.mjs');
  python = await loadPyodide({ indexURL: base + 'pyodide/' });
  await python.loadPackage(['numpy', 'opencv-python'], { messageCallback: () => {} });
  const zip = await (await fetch(base + 'backend.zip')).arrayBuffer();
  python.unpackArchive(zip, 'zip', { extractDir: '/home/pyodide/handson' });
  python.runPython(`
import sys, json
sys.path[:0] = ['/home/pyodide/handson/backend', '/home/pyodide/handson']
from browser_session import BrowserSession

_sessions = {}
_waiting = {}

def open_session(cid):
    _sessions[cid] = BrowserSession()

def close_session(cid):
    _sessions.pop(cid, None)
    _waiting.pop(cid, None)

def text(cid, data):
    session = _sessions.get(cid)
    return json.dumps(session.receive_text(data) if session else [])

def binary(cid, data):
    session = _sessions.get(cid)
    if session is None:
        return '[]'
    replies, frame = session.receive_bytes(data.to_bytes())
    if frame is not None:
        older = _waiting.get(cid)
        if older is not None:
            session.drop(older)  # a newer frame came first: like the server's slot
        _waiting[cid] = frame
    return json.dumps(replies)

def track(cid):
    frame = _waiting.pop(cid, None)
    session = _sessions.get(cid)
    if frame is None or session is None:
        return None
    return json.dumps(session.process(frame), allow_nan=False)
`);
  glue = {
    open: python.globals.get('open_session'),
    close: python.globals.get('close_session'),
    text: python.globals.get('text'),
    binary: python.globals.get('binary'),
    track: python.globals.get('track'),
  };
  // Warm up: the first frame through OpenCV is slow while code is compiled.
  python.runPython(`
import numpy as np, cv2
from cv_engine.preprocess import preprocess_frame
_img = np.zeros((180, 320, 3), np.uint8)
cv2.circle(_img, (100, 90), 12, (0, 0, 255), -1)
preprocess_frame(_img, 0, 0.0, 640)
cv2.matchTemplate(_img[:, :, 0].astype(np.float32), _img[80:100, 90:110, 0].astype(np.float32), cv2.TM_CCORR_NORMED)
`);
  return Math.round(performance.now() - began);
}

function send(cid, json) {
  if (json === '[]' || json == null) return;
  for (const message of json.startsWith('[') ? JSON.parse(json) : [JSON.parse(json)]) {
    self.postMessage({ kind: 'message', cid, data: JSON.stringify(message) });
  }
}

// Tracking runs after the messages that arrived meanwhile have been read, so a
// newer frame replaces a waiting one instead of queueing behind it.
function schedule(cid) {
  if (scheduled.has(cid)) return;
  scheduled.add(cid);
  setTimeout(() => {
    scheduled.delete(cid);
    try {
      send(cid, glue.track(cid));
    } catch (error) {
      self.postMessage({ kind: 'message', cid, data: JSON.stringify({ type: 'error', message: 'could not process frame: ' + error }) });
    }
  }, 0);
}

const ready = start().then(
  (ms) => self.postMessage({ kind: 'ready', ms }),
  (error) => {
    self.postMessage({ kind: 'failed', error: String(error && error.message || error) });
    throw error;
  },
);

self.onmessage = async (event) => {
  const { kind, cid, data } = event.data;
  await ready;
  try {
    if (kind === 'open') {
      glue.open(cid);
      self.postMessage({ kind: 'opened', cid });
    } else if (kind === 'close') {
      glue.close(cid);
    } else if (kind === 'text') {
      send(cid, glue.text(cid, data));
    } else if (kind === 'bytes') {
      send(cid, glue.binary(cid, new Uint8Array(data)));
      schedule(cid);
    }
  } catch (error) {
    self.postMessage({ kind: 'message', cid, data: JSON.stringify({ type: 'error', message: String(error && error.message || error) }) });
  }
};
