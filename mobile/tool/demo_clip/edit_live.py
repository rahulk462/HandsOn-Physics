import json, subprocess, os, glob
from PIL import Image
import compose
from edit_common import cap, card, still, W, H, BAND, ACC
m = json.load(open('marks.json')); d = json.load(open('frames.json'))
fr = d['frames']; t0 = fr[0]['t']
drop = m['loop1'] + 8.955
# 1. composite the real-speed frames around the drop, then rebuild raw.mp4
os.makedirs('frames_orig', exist_ok=True)
import shutil
for f in fr:
    t = f['t'] - t0 - drop
    if -0.15 <= t <= 1.0:
        orig = 'frames_orig/' + os.path.basename(f['name'])
        if not os.path.exists(orig): shutil.copy(f['name'], orig)
        compose.compose(Image.open(orig).convert('RGB'), t).save(f['name'], quality=92)
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', 'concat.txt', '-vf', 'fps=30,format=yuv420p', '-c:v', 'libx264', '-crf', '18', 'raw.mp4'], check=True)
# 2. a smooth 4x slow-motion drop, drawn at 120 steps per real second
SLOW_A, SLOW_B = -0.35, 0.8
os.makedirs('slow', exist_ok=True)
for p in glob.glob('slow/*.jpg'): os.remove(p)
def base(t):
    f = min(fr, key=lambda f: abs(f['t'] - t0 - drop - t))
    orig = 'frames_orig/' + os.path.basename(f['name'])
    return Image.open(orig if os.path.exists(orig) else f['name']).convert('RGB')
n = int((SLOW_B - SLOW_A) * 120)
for k in range(n):
    t = SLOW_A + k / 120
    img = compose.compose(base(t), t) if t >= -0.15 else base(t)
    img.save(f'slow/s{k:04d}.jpg', quality=92)
segs = [  # (start, end, speed, caption, sub, step)
 (m['home'] + 0.3, m['setup'], 1.4, 'Pick an experiment: free fall', 'The card shows a model of what should happen.', None),
 (m['setup'], m['scale'], 1.0, 'Point a camera at the drop', 'A computer-drawn scene stands in for the camera here, with gravity set to 9.81 m/s².', 1),
 (m['scale'], m['waitbox'], 1.8, 'Set the scale', 'Stretch the line along the metre stick and type its length: 100 cm.', 2),
 (m['box'], m['boxdone'] + 1.2, 1.0, 'Drag a box around the ball', 'This tells the app what to follow. (Zoomed in)', 3, 'crop=640:400:190:140,scale=1280:800,'),
 (m['boxdone'] + 1.2, m['start'], 1.0, 'Drag a box around the ball', 'Then confirm it. The app learns what the ball looks like.', 3),
 (m['start'], m['wait1'], 1.3, 'Start, and the app tracks the ball live', 'It runs right in the browser. The yellow arrow is the pull of gravity.', 4),
 (drop - 3.0, drop + SLOW_A, 1.0, 'Start, and the app tracks the ball live', 'It runs right in the browser. The yellow arrow is the pull of gravity.', 4),
 ('slow', None, None, 'Let go', 'Green: velocity grows every moment. Red: acceleration stays at 9.8 m/s². Shown 4x slower.', 5),
 (drop + SLOW_B, drop + 3.5, 1.0, 'Let go', 'Gravity speeds the ball up by 9.8 m/s every second.', 5),
]
os.makedirs('segs', exist_ok=True)
for p in glob.glob('segs/*'): os.remove(p)
parts = []
card([('HandsOn Physics', 60, (240, 240, 240), 'Inter-Bold.otf'), ('Tracking a falling ball, live', 34, ACC, 'Inter-SemiBold.otf'), ('Everything runs in a web browser. No app to install.', 24, (170, 176, 186), 'Inter-Regular.otf')], 'segs/title.png')
card([('Gravity: 9.8 m/s every second', 54, (240, 240, 240), 'Inter-Bold.otf'), ('Measured from a camera, right in the browser.', 32, ACC, 'Inter-SemiBold.otf'), ('Try it: rahulk462.github.io/HandsOn-Physics', 24, (170, 176, 186), 'Inter-Regular.otf')], 'segs/end.png')
still('segs/title.png', 3.5, 'segs/s00.mp4'); parts.append('segs/s00.mp4')
for i, seg in enumerate(segs, 1):
    a, b, sp, t, s, st = seg[:6]; zoom = seg[6] if len(seg) > 6 else ''
    cp = f'segs/c{i:02d}.png'; cap(t, s, cp, st)
    out = f'segs/s{i:02d}.mp4'
    pad = f'pad={W}:{H + BAND}:0:0:color=0x14171b[v];[v][1:v]overlay=0:{H},format=yuv420p'
    if a == 'slow':
        cmd = ['ffmpeg', '-y', '-loglevel', 'error', '-framerate', '30', '-i', 'slow/s%04d.jpg', '-i', cp, '-filter_complex', f'[0:v]{pad}', '-c:v', 'libx264', '-crf', '18', out]
    else:
        cmd = ['ffmpeg', '-y', '-loglevel', 'error', '-ss', f'{a:.2f}', '-to', f'{b:.2f}', '-i', 'raw.mp4', '-i', cp, '-filter_complex',
               f'[0:v]{zoom}setpts=(PTS-STARTPTS)/{sp},fps=30,{pad}', '-c:v', 'libx264', '-crf', '18', out]
    subprocess.run(cmd, check=True); parts.append(out)
still('segs/end.png', 4.5, 'segs/s99.mp4'); parts.append('segs/s99.mp4')
open('segs/list.txt', 'w').write(''.join(f"file '{os.path.basename(p)}'\n" for p in parts))
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', 'segs/list.txt', '-c:v', 'libx264', '-crf', '20', '-preset', 'slow', '-movflags', '+faststart', '-pix_fmt', 'yuv420p', 'free-fall-demo.mp4'], check=True)
print(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', 'free-fall-demo.mp4'], capture_output=True, text=True).stdout)
