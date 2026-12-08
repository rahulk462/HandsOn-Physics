# Free-fall demo clip

Makes `web/demo/free-fall-demo.mp4`, the short captioned clip of the app
tracking a computer-drawn ball in free fall. Served by Pages at
`/HandsOn-Physics/demo/free-fall-demo.mp4`.

The ball is drawn with exact physics (g = 9.81 m/s², 900 px per metre), so
the clip shows the app recovering a known answer. The run used for the
committed clip measured 9.83 m/s².

Steps, in a scratch folder (needs Python with numpy and Pillow, ffmpeg,
Node with Playwright, and a web build with the in-browser tracker served on
port 8080: `flutter build web --release --no-web-resources-cdn`, then
`tool/local_tracker.sh`, then `python3 -m http.server 8080` in `build/web`):

    python3 make_drop.py drop.webm   # the synthetic video
    node record.js                   # drives the app, saves screencast frames
    python3 assemble.py              # frames -> raw.mp4, marks.json
    python3 edit.py                  # trims, speeds up, captions -> free-fall-demo.mp4

`record.js` clicks at screen positions for a 1280 x 800 window, so a layout
change in setup can need its numbers adjusted. If the measured value changes,
update the closing captions in `edit.py`.
