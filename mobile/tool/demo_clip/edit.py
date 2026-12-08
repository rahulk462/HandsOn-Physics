import json, subprocess, os
from PIL import Image, ImageDraw, ImageFont
m = json.load(open('marks.json'))
F = '/usr/share/fonts/opentype/inter/'
BG = (20, 23, 27); ACC = (232, 150, 100)
W, H, BAND = 1280, 800, 120
def cap(text, sub, path, step=None):
    im = Image.new('RGB', (W, BAND), BG); d = ImageDraw.Draw(im)
    d.line([0, 0, W, 0], fill=(48, 54, 62), width=2)
    x = 40
    if step:
        d.ellipse([x, 30, x + 44, 74], fill=ACC)
        f = ImageFont.truetype(F + 'Inter-Bold.otf', 24)
        d.text((x + 22, 52), str(step), font=f, fill=BG, anchor='mm'); x += 66
    d.text((x, 26 if sub else 42), text, font=ImageFont.truetype(F + 'Inter-SemiBold.otf', 30), fill=(240, 240, 240))
    if sub: d.text((x, 70), sub, font=ImageFont.truetype(F + 'Inter-Regular.otf', 22), fill=(170, 176, 186))
    im.save(path)
def card(lines, path):
    im = Image.new('RGB', (W, H + BAND), BG); d = ImageDraw.Draw(im)
    y = (H + BAND) // 2 - 40 * len(lines) // 2 - 20
    for txt, size, col, wt in lines:
        d.text((W // 2, y), txt, font=ImageFont.truetype(F + wt, size), fill=col, anchor='mm'); y += size + 34
    im.save(path)
segs = [  # (start, end, speed, caption, sub, step)
 (m['home'] + 0.3, m['card'], 1.0, 'Pick an experiment: free fall', 'The card shows a model of what should happen.', None),
 (m['card'], m['open'] + 0.3, 1.4, 'Pick an experiment: free fall', 'The card shows a model of what should happen.', None),
 (m['open'] + 0.3, m['setup'], 2.0, 'Open a video of the drop', 'Recorded on a phone, or this one: made by computer, so we know the true answer.', 1),
 (m['setup'], m['scale'], 1.0, 'Open a video of the drop', 'A red ball is released next to a metre stick.', 1),
 (m['scale'], m['mark'], 1.8, 'Set the scale', 'Stretch the line along the metre stick and type its length: 100 cm.', 2),
 (m['mark'], m['analyze'], 1.5, 'Tap the ball', 'Now the app knows what to follow.', 3),
 (m['analyze'], m['done'] + 0.8, 6.0, 'The app finds the ball in every frame', 'It runs right in the browser. Shown 6 times faster.', 4),
 (m['done'] + 0.8, m['step'] + 5.0, 1.0, 'Step through the fall, frame by frame', 'Green arrow: velocity. It grows longer every frame.', 5),
 (m['step'] + 5.0, m['charts'], 1.0, 'Step through the fall, frame by frame', 'Velocity grows steadily, because gravity pulls the same amount the whole time.', 5),
 (m['charts'], m['pos'] - 0.2, 1.0, 'The graphs tell the same story', 'Velocity falls in a straight line: it changes by the same amount every second.', 6),
 (m['pos'] - 0.2, m['acc'] - 0.2, 1.0, 'The graphs tell the same story', 'Position curves downward: the ball covers more ground each moment.', 6),
 (m['acc'] - 0.2, m['vel'] - 0.2, 1.0, 'The graphs tell the same story', 'Acceleration sits at about -9.8 m/s² while the ball falls. That is g.', 6),
 (m['vel'] - 0.2, m['theory'], 1.0, 'The graphs tell the same story', 'Velocity falls in a straight line: it changes by the same amount every second.', 6),
 (m['theory'], m['theory'] + 1.4, 1.0, 'Measured 9.83 m/s², predicted 9.81 m/s²', 'The app recovered gravity from the video alone.', None),
]
os.makedirs('segs', exist_ok=True)
parts = []
card([('HandsOn Physics', 60, (240, 240, 240), 'Inter-Bold.otf'), ('How the app measures a falling ball', 34, ACC, 'Inter-SemiBold.otf'), ('Everything runs in a web browser. No app to install.', 24, (170, 176, 186), 'Inter-Regular.otf')], 'segs/title.png')
card([('Measured g = 9.83 m/s²', 54, (240, 240, 240), 'Inter-Bold.otf'), ('Expected 9.81 m/s². Within 0.2 %.', 32, ACC, 'Inter-SemiBold.otf'), ('Try it with your own phone video: rahulk462.github.io/HandsOn-Physics', 24, (170, 176, 186), 'Inter-Regular.otf')], 'segs/end.png')
def still(png, dur, out):
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-loop', '1', '-t', str(dur), '-i', png, '-vf', 'fps=30,format=yuv420p,fade=in:0:10,fade=out:st=%.2f:d=0.33' % (dur - 0.33), '-c:v', 'libx264', '-crf', '18', out], check=True)
still('segs/title.png', 3.5, 'segs/s00.mp4'); parts.append('segs/s00.mp4')
total = 3.5
for i, (a, b, sp, t, s, st) in enumerate(segs, 1):
    cp = f'segs/c{i:02d}.png'; cap(t, s, cp, st)
    out = f'segs/s{i:02d}.mp4'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-ss', f'{a:.2f}', '-to', f'{b:.2f}', '-i', 'raw.mp4', '-i', cp, '-filter_complex',
        f'[0:v]setpts=(PTS-STARTPTS)/{sp},fps=30,pad={W}:{H + BAND}:0:0:color=0x14171b[v];[v][1:v]overlay=0:{H},format=yuv420p', '-c:v', 'libx264', '-crf', '18', out], check=True)
    parts.append(out); total += (b - a) / sp
still('segs/end.png', 4.5, 'segs/s99.mp4'); parts.append('segs/s99.mp4'); total += 4.5
open('segs/list.txt', 'w').write(''.join(f"file '{os.path.basename(p)}'\n" for p in parts))
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', 'segs/list.txt', '-c:v', 'libx264', '-crf', '20', '-preset', 'slow', '-movflags', '+faststart', '-pix_fmt', 'yuv420p', 'free-fall-demo.mp4'], check=True)
print('total ~', round(total, 1), 's')
