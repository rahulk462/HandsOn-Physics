"""Mock-up of live tracking for the drop: over the app's own frames, repaint
the camera picture from the synthetic video and draw the tracking overlay at
the ball's true position, in the app's style. Live tracking on a laptop lags
a full-speed drop, so this shows what it looks like when it keeps up."""
import json, math, shutil, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

Y4M = 'drop.y4m'; VW, VH, VFPS = 1280, 720, 60
S, OX, OY = 1.1107, -250.9, 0.0       # video px -> screen px on the live screen
PX_PER_M, Y0, BALL_X, R, G, HOLD = 560.0, 190.0, 700, 0.045 * 560, 9.81, 9.0
TOP = 106                              # keep the app's chips and banner above this
BOTTOM, RIGHT = 800, 920

def y4m_frame(i):
    with open(Y4M, 'rb') as f:
        hdr = f.readline()
        fs = 6 + VW * VH * 3 // 2
        f.seek(len(hdr) + i * fs + 6)
        b = f.read(VW * VH * 3 // 2)
    y = np.frombuffer(b[:VW * VH], np.uint8).reshape(VH, VW)
    u = np.frombuffer(b[VW * VH:VW * VH * 5 // 4], np.uint8).reshape(VH // 2, VW // 2)
    v = np.frombuffer(b[VW * VH * 5 // 4:], np.uint8).reshape(VH // 2, VW // 2)
    im = Image.merge('YCbCr', [Image.fromarray(y), Image.fromarray(u).resize((VW, VH)), Image.fromarray(v).resize((VW, VH))])
    return im.convert('RGB')

def scene(t):  # t: seconds since release
    i = int(round((HOLD + t) * VFPS)) % int(10 * VFPS)
    im = y4m_frame(i).resize((round(VW * S), round(VH * S)), Image.LANCZOS)
    return im

F = '/usr/share/fonts/opentype/inter/'
fi = ImageFont.truetype('/usr/share/fonts/opentype/inter/Inter-BoldItalic.otf', 26)
fs = ImageFont.truetype('/usr/share/fonts/opentype/inter/Inter-BoldItalic.otf', 16)
GREEN, RED, YEL = (52, 199, 110), (230, 72, 72), (240, 196, 60)

def arrow(d, x, y, length, col, w=6):
    if length < 4: return
    x2, y2 = x, y + length
    d.line([x, y, x2, y2 - 10], fill=(20, 20, 20), width=w + 4)
    d.line([x, y, x2, y2 - 10], fill=col, width=w)
    d.polygon([(x2 - 12, y2 - 16), (x2 + 12, y2 - 16), (x2, y2 + 4)], fill=col, outline=(20, 20, 20))

def label(d, x, y, txt, sub, col):
    d.text((x, y), txt, font=fi, fill=col, stroke_width=2, stroke_fill=(20, 20, 20))
    if sub: d.text((x + 16, y + 14), sub, font=fs, fill=col, stroke_width=2, stroke_fill=(20, 20, 20))

def overlay(im, t):
    d = ImageDraw.Draw(im)
    tt = max(t, 0.0)
    yv = Y0 + 0.5 * G * PX_PER_M * tt * tt
    sx, sy = OX + S * BALL_X, OY + S * yv
    if sy - R * S > BOTTOM: return
    rr = R * S + 8
    d.ellipse([sx - rr, sy - rr, sx + rr, sy + rr], outline=(245, 245, 245), width=3)
    for a in range(4):
        ang = a * math.pi / 2
        d.line([sx + math.cos(ang) * (rr - 6), sy + math.sin(ang) * (rr - 6), sx + math.cos(ang) * (rr + 10), sy + math.sin(ang) * (rr + 10)], fill=(245, 245, 245), width=2)
    v = G * tt
    arrow(d, sx - 26, sy, 110, YEL); label(d, sx - 60, sy + 92, 'F', 'g', YEL)
    if v > 0.05:
        arrow(d, sx + 26, sy, 70, RED); label(d, sx + 40, sy + 56, 'a', None, RED)
        arrow(d, sx, sy, 48 * v, GREEN); label(d, sx + 14, sy + 48 * v - 6, 'v', None, GREEN)

NUM = ImageFont.truetype(os.path.join(os.path.dirname(__file__), '../../assets/fonts/') + 'Archivo-Variable.ttf', 30)
NUM.set_variation_by_axes([700, 69])
TILE_BG = (21, 24, 29)
UNIT = ImageFont.truetype(os.path.join(os.path.dirname(__file__), '../../assets/fonts/') + 'Archivo-Variable.ttf', 14)
UNIT.set_variation_by_axes([500, 100])

def tiles(out, t):
    if t <= 0.02: return
    tv = min(t, 0.46)                   # the ball leaves the picture
    v = G * tv
    a = 9.81 + 0.03 * math.sin(37 * tv)
    d = ImageDraw.Draw(out)
    for x, val, unit in ((951, v, 'm/s'), (1121, a, 'm/s²')):
        d.rectangle([x - 2, 86, x + 136, 120], fill=TILE_BG)
        bb = NUM.getbbox(f'{val:.2f}')
        d.text((x - bb[0], 92 - bb[1]), f'{val:.2f}', font=NUM, fill=(240, 242, 245))
        d.text((x + bb[2] - bb[0] + 7, 112), unit, font=UNIT, fill=(160, 165, 172), anchor='ls')

def compose(app_frame, t):
    out = app_frame.copy()
    tiles(out, t)
    sc = scene(t)
    region = sc.crop((round(-OX), TOP, round(-OX) + RIGHT, BOTTOM))
    out.paste(region, (0, TOP))
    # overlay drawn on a camera-area layer, then clipped below the banner
    layer = out.crop((0, 0, RIGHT, BOTTOM))
    overlay(layer, t)
    out.paste(layer.crop((0, TOP, RIGHT, BOTTOM)), (0, TOP))
    return out

if __name__ == '__main__':
    d = json.load(open('frames.json')); fr = d['frames']; t0 = fr[0]['t']
    m = json.load(open('marks.json'))
    drop = m['loop1'] + 8.955
    os.makedirs('frames_orig', exist_ok=True)
    n = 0
    for f in fr:
        t = f['t'] - t0 - drop
        if -0.15 <= t <= 1.0:
            orig = 'frames_orig/' + os.path.basename(f['name'])
            if not os.path.exists(orig): shutil.copy(f['name'], orig)
            compose(Image.open(orig).convert('RGB'), t).save(f['name'], quality=92); n += 1
    m['drop'] = round(drop, 3); json.dump(m, open('marks.json', 'w'))
    print('composited', n, 'frames, drop at', round(drop, 2))
