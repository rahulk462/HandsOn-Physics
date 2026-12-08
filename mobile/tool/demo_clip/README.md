# Free-fall demo clip

Makes `web/demo/free-fall-demo.mp4`, the short captioned clip of the app
tracking a computer-drawn ball in free fall from a live camera. Served by
Pages at `/HandsOn-Physics/demo/free-fall-demo.mp4`.

The ball is drawn with exact physics (g = 9.81 m/s², 560 px per metre) and
fed to Chromium as a fake webcam, so the real app does the setup (scale,
box around the ball) and live tracking. It is a mock-up in one place: live
tracking on a laptop lags a full-speed drop, so for the drop itself
`compose.py` repaints the camera picture, the overlay arrows and the speed
and acceleration tiles at the ball's true position, shown 4x slower.

Steps, in a scratch folder (needs Python with numpy and Pillow, ffmpeg,
Node with Playwright, and a web build with the in-browser tracker served on
port 8080: `flutter build web --release --no-web-resources-cdn`, then
`tool/local_tracker.sh`, then `python3 -m http.server 8080` in `build/web`):

    python3 make_drop.py drop.y4m    # 10 s loop: 9 s held, then the drop (~830 MB)
    node record_live.js              # drives the app, saves screencast frames
    python3 assemble.py              # frames -> raw.mp4, marks.json
    python3 edit_live.py             # drop mock-up, trims, captions -> free-fall-demo.mp4

`make_drop.py drop.webm` still makes a 60 fps portrait clip for the video
upload path. `record_live.js` clicks at screen positions for a 1280 x 800
window, so a layout change in setup can need its numbers adjusted.
