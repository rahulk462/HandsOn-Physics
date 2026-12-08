import json, subprocess, os
from PIL import Image, ImageDraw, ImageFont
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
def still(png, dur, out):
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-loop', '1', '-t', str(dur), '-i', png, '-vf', 'fps=30,format=yuv420p,fade=in:0:10,fade=out:st=%.2f:d=0.33' % (dur - 0.33), '-c:v', 'libx264', '-crf', '18', out], check=True)
