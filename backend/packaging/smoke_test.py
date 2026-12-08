"""Starts a packaged classroom server and checks it works end to end: the server
answers, and the start page reaches Ready, which means the Cloudflare tunnel
answered /health from the internet.

    python smoke_test.py path/to/HandsOnPhysicsServer[.exe]
"""

import json
import os
import subprocess
import sys
import time
import urllib.request

PORT = 8765


def get(path):
    with urllib.request.urlopen(f"http://127.0.0.1:{PORT}{path}", timeout=5) as reply:
        return json.loads(reply.read())


def main(executable):
    env = {**os.environ, "HANDSON_NO_BROWSER": "1", "HANDSON_PORT": str(PORT)}
    process = subprocess.Popen([executable], env=env)
    try:
        deadline = time.monotonic() + 180
        last = None
        while time.monotonic() < deadline:
            if process.poll() is not None:
                print(f"The server exited with code {process.returncode}")
                return 1
            try:
                health = get("/health")
                status = get("/classroom/status")
            except OSError:
                time.sleep(2)
                continue
            if status["message"] != last:
                last = status["message"]
                print(f"health {health['status']}, classroom: {status['state']}: {last}")
            if status["state"] == "ready":
                print("Student link:", status["student_link"])
                assert status["qr"], "no QR code"
                return 0
            if status["state"] == "failed":
                return 1
            time.sleep(2)
        print("Timed out waiting for Ready")
        return 1
    finally:
        process.terminate()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
