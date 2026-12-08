"""Render a synthetic free-fall clip: a red ball released from a holder
falls past a 1 m stick. 60 fps, real time, 720x1280 portrait."""
import subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H, FPS = 720, 1280, 60
SS = 2  # supersampling
PX_PER_M = 900.0
G = 9.81
STICK_TOP = 190          # y of 0 cm mark
BALL_R = 0.035 * PX_PER_M
BALL_X = 430
Y0 = 250.0               # ball centre at rest (px)
FLOOR = 2000.0  # below the frame: the ball falls out of view
HOLD = 0.6               # s at rest before release
TOTAL = 1.6
out = sys.argv[1]
LIVE = out.endswith('.y4m')
STICK_X = 230
if LIVE:  # a landscape webcam view, looped by the fake camera
    W, H, PX_PER_M, STICK_TOP, BALL_X, Y0, STICK_X = 1280, 720, 560.0, 140, 700, 190.0, 560
    BALL_R = 0.045 * PX_PER_M
    HOLD, TOTAL, FPS = 9.0, 10.0, 60

font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 22 * SS)

def background():
    im = Image.new('RGB', (W * SS, H * SS), (206, 212, 218))
    d = ImageDraw.Draw(im)
    # soft vertical gradient wall
    for y in range(0, H * SS, 4):
        c = int(222 - 30 * y / (H * SS))
        d.rectangle([0, y, W * SS, y + 4], fill=(c, c + 4, c + 10))
    # floor
    # metre stick
    x0, x1 = STICK_X * SS, (STICK_X + 60) * SS
    top, bot = int(STICK_TOP * SS) - 8 * SS, int((STICK_TOP + PX_PER_M) * SS) + 8 * SS
    d.rectangle([x0, top, x1, bot], fill=(236, 214, 140), outline=(150, 125, 60), width=2 * SS)
    for cm in range(0, 101):
        y = int((STICK_TOP + cm / 100 * PX_PER_M) * SS)
        ln = 34 if cm % 10 == 0 else (22 if cm % 5 == 0 else 12)
        d.line([x1 - ln * SS, y, x1, y], fill=(30, 30, 30), width=2 * SS if cm % 10 == 0 else SS)
        if cm % 10 == 0:
            d.text((x0 + 4 * SS, y - 11 * SS), str(cm), font=font, fill=(30, 30, 30))
    # holder (electromagnet) above the ball
    hy = int((Y0 - BALL_R) * SS)
    d.rectangle([(BALL_X - 28) * SS, hy - 40 * SS, (BALL_X + 28) * SS, hy], fill=(70, 74, 82))
    d.rectangle([(BALL_X - 6) * SS, 0, (BALL_X + 6) * SS, hy - 40 * SS], fill=(90, 94, 102))
    return im

bg = background()
rng = np.random.default_rng(1)

def ball_y(t):
    if t < HOLD:
        return Y0
    y = Y0 + 0.5 * G * PX_PER_M * (t - HOLD) ** 2
    return min(y, FLOOR - BALL_R)

enc = ['-pix_fmt', 'yuv420p', '-f', 'yuv4mpegpipe'] if LIVE else ['-c:v', 'libvpx-vp9', '-b:v', '4M', '-pix_fmt', 'yuv420p']
proc = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24',
                         '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-'] + enc + ['-r', str(FPS), out], stdin=subprocess.PIPE)
n = int(TOTAL * FPS)
for i in range(n):
    t = i / FPS
    im = bg.copy()
    d = ImageDraw.Draw(im)
    y = ball_y(t)
    # shadow on floor grows as ball nears
    near = (y - Y0) / (FLOOR - BALL_R - Y0) if FLOOR - BALL_R > Y0 else 0
    sw = BALL_R * (0.6 + 0.6 * near)
    fy = FLOOR + 4
    r = BALL_R
    d.ellipse([(BALL_X - r) * SS, (y - r) * SS, (BALL_X + r) * SS, (y + r) * SS], fill=(205, 30, 35))
    d.ellipse([(BALL_X - r * 0.55) * SS, (y - r * 0.65) * SS, (BALL_X - r * 0.05) * SS, (y - r * 0.2) * SS], fill=(240, 110, 110))
    frame = np.asarray(im.resize((W, H), Image.LANCZOS), dtype=np.int16)
    frame = frame + rng.normal(0, 2.5, frame.shape).astype(np.int16)
    proc.stdin.write(np.clip(frame, 0, 255).astype(np.uint8).tobytes())
proc.stdin.close(); proc.wait()
print('fall time', (2 * (FLOOR - BALL_R - Y0) / PX_PER_M / G) ** 0.5, 's, drop', (FLOOR - BALL_R - Y0) / PX_PER_M, 'm')
