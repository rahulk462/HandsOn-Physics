#!/usr/bin/env bash
# Puts in-browser tracking's files into a built web app (default build/web):
# Pyodide with numpy and OpenCV, and the backend's Python code as backend.zip.
# Run from mobile/ after `flutter build web`; the deploy workflow does.
#   tool/local_tracker.sh [build/web]
set -euo pipefail
OUT="${1:-build/web}/local_tracker"
case "$OUT" in /*) ;; *) OUT="$PWD/$OUT" ;; esac
PYODIDE_VERSION="${PYODIDE_VERSION:-314.0.8}"
CACHE="${PYODIDE_CACHE:-${TMPDIR:-/tmp}/pyodide-$PYODIDE_VERSION}"
NUMPY=numpy-2.4.6-cp314-cp314-pyemscripten_2026_0_wasm32.whl
OPENCV=opencv_python-4.11.0.86-cp314-cp314-pyemscripten_2026_0_wasm32.whl
FILES="pyodide.mjs pyodide.asm.mjs pyodide.asm.wasm python_stdlib.zip pyodide-lock.json $NUMPY $OPENCV"

if [ ! -f "$CACHE/$OPENCV" ]; then
  mkdir -p "$CACHE"
  echo "Downloading Pyodide $PYODIDE_VERSION (about 340 MB, kept in $CACHE)"
  curl -fsSL "https://github.com/pyodide/pyodide/releases/download/$PYODIDE_VERSION/pyodide-$PYODIDE_VERSION.tar.bz2" \
    | tar xjf - -C "$CACHE" --strip-components=1 $(for f in $FILES; do echo "pyodide/$f"; done)
fi
mkdir -p "$OUT/pyodide"
for f in $FILES; do cp "$CACHE/$f" "$OUT/pyodide/"; done

# The backend code the tracker needs, nothing that imports FastAPI.
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
rm -f "$OUT/backend.zip"
(cd "$ROOT" && zip -qr "$OUT/backend.zip" \
  backend/browser_session.py backend/frame_processing.py backend/physics_stage.py \
  backend/cv_engine physics_engine -x '*__pycache__*' -x '*.pyc')
echo "In-browser tracker files in $OUT: $(du -sh "$OUT" | cut -f1)"
