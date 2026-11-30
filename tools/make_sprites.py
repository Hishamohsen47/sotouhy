"""Generates Sotouhy's default pixel-art sprite sheets into game/sprites/.
WARNING: running this OVERWRITES the PNGs. After you start editing the PNGs by hand, don't run it again
(or copy your edited files somewhere safe first).
Usage:  python tools/make_sprites.py      (needs: pip install pillow numpy)
Each sheet is one row of equal-size frames, left to right. Sizes are listed in docs/SPRITES.md."""
import math, os, json
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '..', 'game', 'sprites')
os.makedirs(OUT, exist_ok=True)

def hx(h, a=255):
    h = h.lstrip('#'); return (int(h[0:2],16), int(h[2:4],16), int(h[4:6],16), a)
def dark(c, k):  return tuple(int(v*k) for v in c[:3]) + (255,)
def light(c, k): return tuple(int(v+(255-v)*k) for v in c[:3]) + (255,)

class Cel:
    def __init__(s, w, h): s.w, s.h = w, h; s.a = np.zeros((h, w, 4), np.uint8)
    def px(s, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < s.w and 0 <= y < s.h: s.a[y, x] = c
    def rect(s, x0, y0, x1, y1, c):
        for y in range(int(y0), int(y1)+1):
            for x in range(int(x0), int(x1)+1): s.px(x, y, c)
    def disc(s, cx, cy, r, c, hi=None, sh=None):
        for y in range(int(cy-r-1), int(cy+r+2)):
            for x in range(int(cx-r-1), int(cx+r+2)):
                d = math.hypot(x-cx, y-cy)
                if d <= r:
                    col = c
                    if hi and (x-cx)+(y-cy) < -r*0.55: col = hi
                    elif sh and (x-cx)+(y-cy) > r*0.6: col = sh
                    s.px(x, y, col)
    def line(s, x0, y0, x1, y1, c, w=1):
        n = int(max(abs(x1-x0), abs(y1-y0))*2)+1
        for i in range(n+1):
            t = i/max(n,1); x = x0+(x1-x0)*t; y = y0+(y1-y0)*t
            if w == 1: s.px(x, y, c)
            else: s.rect(round(x)-(w//2), round(y)-(w//2), round(x)-(w//2)+w-1, round(y)-(w//2)+w-1, c)
    def outline(s, k=0.38):
        """selective outline: each empty pixel touching the sprite takes a darkened copy of its neighbour"""
        a = s.a.copy(); o = a[:, :, 3] > 0
        for y in range(s.h):
            for x in range(s.w):
                if o[y, x]: continue
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    X, Y = x+dx, y+dy
                    if 0 <= X < s.w and 0 <= Y < s.h and o[Y, X]:
                        c = a[Y, X]; s.a[y, x] = (int(c[0]*k)+8, int(c[1]*k)+4, int(c[2]*k)+14, 255); break
        return s
    def shade_rows(s, col, hi, sh, l=2, r=2):
        """rounded volume: on each row, the left edge of the body colour gets the highlight, the right edge the shadow"""
        m = np.all(s.a == np.array(col, np.uint8), axis=2)
        for y in range(s.h):
            xs = np.where(m[y])[0]
            if len(xs) < 3: continue
            for x in xs[:l]: s.a[y, x] = hi
            for x in xs[-r:]: s.a[y, x] = sh
        return s
    def flipx(s): s.a = s.a[:, ::-1].copy(); return s

def sheet(name, cels, meta):
    w, h = cels[0].w, cels[0].h
    img = np.zeros((h, w*len(cels), 4), np.uint8)
    for i, c in enumerate(cels): img[:, i*w:(i+1)*w] = c.a
    Image.fromarray(img, 'RGBA').save(os.path.join(OUT, name+'.png'))
    meta[name] = {'w': w, 'h': h, 'frames': len(cels)}

# ---------------- palette
OUTL = hx('#1a0f1e')
SKIN, SKIN_S, SKIN_H = hx('#b97c52'), hx('#8f5a3a'), hx('#d69a6c')
JAK, JAK_S, JAK_H = hx('#e8643a'), hx('#b0442a'), hx('#ff9a5e')
REFL = hx('#f2ead8')
JEAN, JEAN_S, JEAN_H = hx('#34447a'), hx('#212c52'), hx('#4a5e9a')
SHOE, SHOE_S = hx('#ece4d4'), hx('#a89c8c')
BAG, BAG_S, BAG_H = hx('#2fb7a6'), hx('#1d7f73'), hx('#7fe8d8')
CAP, CAP_H = hx('#1e2440'), hx('#3a4470')
EYE = hx('#1a1010')

# ---------------- courier (18x24, faces right, feet on row 23)
CW, CH = 18, 24
def courier(kind, i=0):
    c = Cel(CW, CH); bob = 0; hand = (12, 14); feet = ((7, 22), (11, 22)); knees = None
    if kind == 'idle': bob = 1 if i else 0
    if kind == 'run':
        a = math.sin(i/6*2*math.pi); b = math.cos(i/6*2*math.pi)
        feet = ((9-5*a, 22-(2 if a < -0.3 else 0)), (9+5*a, 22-(2 if a > 0.3 else 0)))
        hand = (10+4*b, 14-abs(b)); bob = 1 if abs(a) < 0.5 else 0
    if kind == 'jump': feet = ((6, 19), (13, 18)); hand = (13, 7)
    if kind == 'fall': feet = ((5, 22), (13, 21)); hand = (14, 9)
    if kind == 'atk0': hand = (6, 9)
    if kind == 'atk1': hand = (16, 11)
    hip = (9, 15+bob)
    # back leg then front leg
    for n, (fx, fy) in enumerate(feet):
        col, sh = (JEAN_S, JEAN_S) if n == 0 else (JEAN, JEAN_S)
        kx, ky = (hip[0]+fx)/2+(1 if n else -1)*0.5, (hip[1]+fy)/2
        c.line(hip[0], hip[1], kx, ky, col, 2); c.line(kx, ky, fx, fy-1, col, 2)
        c.rect(fx-1, fy, fx+2, fy, SHOE if n else SHOE_S); c.px(fx-1, fy, SHOE_S)
    if n == 1: c.px(hip[0]+1, hip[1], JEAN_H)
    # backpack (insulated delivery box)
    y0 = 6+bob
    c.rect(1, y0, 6, y0+7, BAG); c.rect(1, y0, 6, y0, BAG_H); c.rect(1, y0+7, 6, y0+7, BAG_S); c.rect(1, y0+3, 6, y0+3, BAG_S); c.px(2, y0+1, BAG_H)
    # torso / jacket
    c.rect(6, 7+bob, 11, 15+bob, JAK); c.rect(6, 7+bob, 6, 15+bob, JAK_S); c.rect(11, 8+bob, 11, 14+bob, JAK_H)
    c.rect(6, 11+bob, 11, 11+bob, REFL); c.rect(7, 7+bob, 10, 7+bob, JAK_H); c.rect(6, 15+bob, 11, 15+bob, JAK_S)
    # head
    c.rect(8, 2+bob, 12, 6+bob, SKIN); c.rect(8, 6+bob, 12, 6+bob, SKIN_S); c.px(12, 3+bob, SKIN_H); c.px(13, 5+bob, SKIN)
    c.px(12, 4+bob, EYE); c.px(9, 4+bob, SKIN_S)
    # cap with brim
    c.rect(7, 1+bob, 12, 2+bob, CAP); c.rect(8, 0+bob, 11, 0+bob, CAP); c.rect(12, 2+bob, 15, 2+bob, CAP); c.px(9, 0+bob, CAP_H); c.px(10, 1+bob, CAP_H)
    # arm
    sx, sy = 10, 8+bob
    c.line(sx, sy, hand[0], hand[1], JAK, 2); c.rect(hand[0], hand[1], hand[0]+1, hand[1]+1, SKIN)
    return c.outline()

def courier_roll(r):
    c = Cel(CW, CH); cx, cy = 9, 15
    c.disc(cx, cy, 7, JAK, JAK_H, JAK_S)
    ang = r*math.pi/2
    def P(dx, dy): return (cx+dx*math.cos(ang)-dy*math.sin(ang), cy+dx*math.sin(ang)+dy*math.cos(ang))
    for dx, dy, col in ((-3,-3,BAG),(-4,-2,BAG),(-3,-2,BAG_S),(3,-3,SKIN),(4,-3,SKIN),(3,-4,CAP),(4,-4,CAP),(5,-3,CAP),(2,3,JEAN),(3,3,JEAN),(1,4,JEAN_S),(4,4,SHOE)):
        x, y = P(dx, dy); c.px(x, y, col)
    for k in range(-4, 5):
        x, y = P(k, 0); c.px(x, y, REFL)
    return c.outline()

meta = {}
sheet('courier', [courier('idle',0), courier('idle',1)] + [courier('run',i) for i in range(6)] +
      [courier('jump'), courier('fall')] + [courier_roll(r) for r in range(4)] + [courier('atk0'), courier('atk1')], meta)

# ---------------- smoke afreet (18x26)
SM, SM_S, SM_H = hx('#2e1a40'), hx('#1c0f2a'), hx('#53366e')
RD, RD_S, RD_H = hx('#8a1e34'), hx('#5a0f20'), hx('#d0405a')
def smoke(i, wind=False, lunge=False):
    c = Cel(18, 26); col, sh, hi = (RD, RD_S, RD_H) if wind else (SM, SM_S, SM_H)
    for k in range(6):
        a = i*1.3+k
        x = 9+math.sin(a)*1.6+(k*1.2 if lunge else 0); y = 23-k*3.2
        c.disc(x, y, 5.2-k*0.55, col)
    c.shade_rows(col, hi, sh, 2, 3)
    for k in range(3):  # wisps trailing behind
        c.disc(3-k+math.sin(i+k)*0.8, 22-k*2+math.sin(i*2+k), 1.6-k*0.4, sh)
    ex = 10+(4 if lunge else 0)+math.sin(i*1.3+5)*1.6
    eye = hx('#ff4a4a') if wind else hx('#ffd36b')
    c.px(ex, 7, eye); c.px(ex+3, 7, eye); c.px(ex, 8, light(eye, 0.4) if not wind else eye); c.px(ex+3, 8, eye)
    if wind: c.px(ex+1, 10, hx('#ffb0b0')); c.px(ex+2, 10, hx('#ffb0b0'))
    return c.outline()
sheet('smoke', [smoke(i) for i in range(4)] + [smoke(0, True), smoke(1, True), smoke(0, False, True)], meta)

# ---------------- shisha afreet (18x28): 0-3 float, 4 wind (coal flares red), 5 blow
def shisha(i, wind=False, blow=False):
    c = Cel(18, 28); bob = round(math.sin(i*1.57))
    glass, gl_s, gl_h = hx('#3a9a8a'), hx('#1e5a52'), hx('#8ae0d0')
    for y in range(18, 27):  # round glass vase
        for x in range(2, 16):
            if ((x-8.5)/6.2)**2+((y-22.5+bob)/4.4)**2 <= 1: c.px(x, y, glass)
    c.shade_rows(glass, gl_h, gl_s, 2, 2)
    c.rect(7, 10+bob, 10, 18+bob, hx('#c8a050')); c.rect(7, 10+bob, 7, 18+bob, hx('#8a6a30'))  # brass stem
    c.rect(5, 8+bob, 12, 9+bob, hx('#e8c070'))                                                # tray
    coal = hx('#ff3a2a') if wind or blow else hx('#ff9a3a')
    c.rect(7, 5+bob, 10, 7+bob, hx('#6a4a3a')); c.rect(7, 4+bob, 10, 4+bob, coal); c.px(8, 3+bob, hx('#ffe08a') if not wind else hx('#ffffff'))
    eye = hx('#ff4a4a') if wind or blow else hx('#ffd36b')
    c.px(6, 21+bob, eye); c.px(11, 21+bob, eye)
    if blow: c.disc(8.5, 24+bob, 1.3, hx('#0a1a18'))
    else: c.px(8, 24+bob, hx('#0a1a18')); c.px(9, 24+bob, hx('#0a1a18'))
    for k in range(3):  # hose curling out like a tail
        c.px(14+k, 14+bob+k, hx('#d04060')); c.px(16, 17+bob+k, hx('#d04060'))
    for k in range(3):  # smoke wisps rising
        c.disc(9+math.sin(i+k*1.7)*2, 1.5-k*0.2+((i+k) % 2), 1.2, hx('#c8c4d8', 180))
    return c.outline()
sheet('shisha', [shisha(i) for i in range(4)] + [shisha(0, True), shisha(1, False, True)], meta)

# ---------------- possessed fanous (14x20)
BR, BR_S, BR_H = hx('#b88a3a'), hx('#7a5420'), hx('#e8c070')
def lantern(i, wind=False):
    c = Cel(14, 20)
    c.rect(6, 0, 7, 2, BR_S); c.rect(5, 2, 8, 3, BR); c.rect(4, 4, 9, 4, BR_H)            # ring + cap
    glass = hx('#fff2c0') if wind else (hx('#ff9a3a') if i == 0 else hx('#ffad4a'))
    core = hx('#ffffff') if wind else hx('#ffd27a')
    for y in range(5, 17):  # hexagonal body
        hw = 4 if y < 11 else 4-(y-11)*0.6
        hw = min(hw, 2+(y-5)*0.8)
        c.rect(7-hw-1, y, 6+hw+1, y, BR)
        c.rect(7-hw, y, 6+hw, y, glass)
    c.rect(6, 7, 7, 13, core) if not wind else c.rect(5, 6, 8, 14, core)
    c.rect(6, 5, 7, 16, BR_S); c.rect(3, 10, 10, 10, BR_S)                               # frame bars
    c.px(5, 11, EYE); c.px(8, 11, EYE); c.px(5, 12, EYE); c.px(8, 12, EYE)
    c.rect(5, 17, 8, 17, BR); c.rect(6, 18, 7, 18, BR_S)
    return c.outline()
sheet('lantern', [lantern(0), lantern(1), lantern(0, True)], meta)

# ---------------- tank ghoul (26x30): a rusty rooftop water tank that grew arms
ST, ST_S, ST_H, RUST = hx('#6a7078'), hx('#454a52'), hx('#9aa2aa'), hx('#8a4a2a')
def ghoul(i, kind='walk'):
    c = Cel(26, 30); body, bs = (hx('#7a4a3a'), hx('#4a2a20')) if kind == 'wind' else (ST, ST_S)
    step = math.sin(i/4*2*math.pi)
    c.rect(7+step, 26, 10+step, 29, ST_S); c.rect(15-step, 26, 18-step, 29, ST_S)        # stubby legs
    for y in range(4, 26):
        inset = 2 if y < 6 else 0
        c.rect(5+inset, y, 20-inset, y, body)
    c.rect(5, 6, 6, 25, bs); c.rect(19, 6, 20, 25, ST_H if kind != 'wind' else body); c.rect(7, 3, 18, 3, ST_H)
    for y in (11, 18): c.rect(5, y, 20, y, bs)
    c.rect(8, 13, 10, 16, RUST); c.px(9, 17, RUST); c.rect(16, 20, 17, 22, RUST)
    eye = hx('#ff4a4a') if kind == 'wind' else hx('#7dffd0')
    c.rect(12, 7, 13, 8, eye); c.rect(16, 7, 17, 8, eye)
    c.rect(11, 9, 18, 9, bs)
    arm = {'walk': (23, 17+step*2, 2, 18-step*2), 'wind': (22, 0, 3, 2), 'slam': (25, 22, 0, 23)}[kind]
    c.line(19, 8, arm[0], arm[1], ST_S, 3); c.rect(arm[0]-1, arm[1]-1, arm[0]+1, arm[1]+1, ST_H)
    c.line(6, 8, arm[2], arm[3], ST_S, 3); c.rect(arm[2]-1, arm[3]-1, arm[2]+1, arm[3]+1, ST)
    return c.outline()
sheet('ghoul', [ghoul(i) for i in range(4)] + [ghoul(0, 'wind'), ghoul(0, 'slam')], meta)

# ---------------- the Great Afreet (44x56), phase 1 frames 0-6 then phase 2 (red) frames 7-13
def boss(i, kind, p2=False):
    c = Cel(44, 56)
    if p2: col, sh, hi = hx('#5a1428'), hx('#300814'), hx('#a02a48')
    else:  col, sh, hi = hx('#2c1a48'), hx('#170c2c'), hx('#4e3478')
    if kind == 'wind': col, hi = (hx('#8a1e34'), hx('#d0405a'))
    tilt = 4 if kind == 'dive' else 0
    for k in range(9):
        a = i*1.1+k*0.7
        r = (9 if kind == 'stunned' else 8)+(k*1.2 if k < 4 else (8-k)*0.8)
        c.disc(22+math.sin(a)*2+tilt*(k/8), 52-k*5.2, r*0.95, col)
    up = kind == 'wind'
    for sd in (-1, 1):  # arms
        ex, ey = 22+sd*19, (14 if up else 34+math.sin(i*1.1)*2)
        c.line(22+sd*9, 20, 22+sd*16, 24, col, 4); c.line(22+sd*16, 24, ex, ey, col, 4); c.disc(ex, ey, 2.5, hi)
    c.shade_rows(col, hi, sh, 3, 4)
    for sd in (-1, 1):  # horns
        c.line(22+sd*5, 9, 22+sd*10, 4, hx('#d9c7a0'), 2); c.line(22+sd*10, 4, 22+sd*9, 0, hx('#f0e2c0'), 2)
    eye = hx('#ff3a4a') if (p2 or up) else hx('#ffd36b')
    c.rect(16, 13, 19, 14, eye); c.rect(25, 13, 28, 14, eye); c.px(17, 12, eye); c.px(27, 12, eye)
    c.rect(18, 19, 26, 19, sh); c.px(19, 20, hx('#f0e2c0')); c.px(25, 20, hx('#f0e2c0'))
    if kind == 'stunned':
        for k in range(4): c.px(22+math.cos(k*1.6+i)*12, 3+math.sin(k*1.6)*2, hx('#ffe08a'))
    return c.outline()
kinds = ['idle']*4 + ['wind', 'dive', 'stunned']
sheet('boss', [boss(i, k) for i, k in enumerate(kinds)] + [boss(i, k, True) for i, k in enumerate(kinds)], meta)

# ---------------- icons (14x14): stick tray keys slipper cracker nova bolts ward coin orb shai
def icon(name):
    c = Cel(14, 14)
    if name == 'stick':
        c.line(2, 12, 11, 2, hx('#c9925a'), 2); c.line(3, 12, 12, 2, hx('#8a5a2a'), 1); c.px(3, 10, hx('#e8c08a'))
    if name == 'tray':
        c.disc(7, 7, 5.5, hx('#e09a52'), hx('#ffd08a'), hx('#9a5a2a')); c.disc(7, 7, 3, hx('#c87a3a')); c.px(5, 5, hx('#fff0c0'))
    if name == 'keys':
        g, gd = hx('#e8d070'), hx('#9a8030')
        for a in range(12): c.px(6+math.cos(a/12*6.28)*3, 5+math.sin(a/12*6.28)*3, g)
        for k, x in enumerate((4, 7, 10)): c.line(x, 8, x+(k-1), 12, gd if k == 1 else g, 1); c.px(x+1+(k-1), 11, g)
    if name == 'slipper':
        for y in range(4, 11):
            for x in range(1, 13):
                if ((x-6.5)/6)**2+((y-7)/3.3)**2 <= 1: c.px(x, y-(x-6)*0.25, hx('#4aa0e0'))
        c.rect(5, 3, 8, 5, hx('#f2c14e')); c.px(3, 8, hx('#2a6aa0'))
    if name == 'cracker':
        c.rect(5, 4, 8, 12, hx('#e0566b')); c.rect(5, 4, 5, 12, hx('#a03040')); c.rect(5, 7, 8, 7, hx('#ffe08a'))
        c.px(7, 3, hx('#ffe08a')); c.px(8, 2, hx('#ffe08a')); c.px(9, 1, hx('#ffffff'))
    if name == 'nova':
        b = hx('#bfe9ff')
        for a in range(16): c.px(7+math.cos(a/16*6.28)*4.5, 7+math.sin(a/16*6.28)*4.5, b)
        for a in range(8): c.line(7+math.cos(a*0.785)*1.5, 7+math.sin(a*0.785)*1.5, 7+math.cos(a*0.785)*6, 7+math.sin(a*0.785)*6, hx('#ffffff') if a % 2 else b)
    if name == 'bolts':
        for k, x in enumerate((3, 7, 11)):
            c.line(x+1, 2+k, x-1, 7+k, hx('#bfe9ff'), 1); c.line(x-1, 7+k, x+1, 7+k, hx('#ffffff')); c.line(x+1, 7+k, x-1, 12, hx('#bfe9ff'))
    if name == 'ward':
        for y in range(3, 12):
            for x in range(0, 14):
                d = ((x-6.5)/6.5)**2+((y-7)/4.2)**2
                if d <= 1: c.px(x, y, hx('#2a6fd6') if d > 0.55 else hx('#ffffff'))
        c.disc(6.5, 7, 2.2, hx('#5ab0ff')); c.px(6, 7, hx('#0a1a30')); c.px(7, 7, hx('#0a1a30')); c.px(5, 6, hx('#ffffff'))
    if name == 'coin':
        c.disc(7, 7, 4.5, hx('#ffd36b'), hx('#fff0b0'), hx('#b08a2a')); c.rect(6, 5, 7, 9, hx('#b08a2a'))
    if name == 'orb':
        c.disc(7, 7, 4, hx('#6ad0ff'), hx('#e8fbff'), hx('#2a80c0')); c.px(5, 5, hx('#ffffff'))
    if name == 'shai':
        c.rect(4, 4, 9, 12, hx('#f6f0e0', 200)); c.rect(5, 6, 8, 11, hx('#b0402a')); c.rect(5, 6, 8, 6, hx('#e07a4a')); c.rect(4, 12, 9, 12, hx('#c8c0b0'))
        c.px(6, 2, hx('#ffffff', 140)); c.px(7, 1, hx('#ffffff', 110))
    if name == 'broom':  # مقشة: long handle, straw bristles tied with red string
        c.line(11, 1, 5, 9, hx('#b07a44'), 1); c.line(12, 1, 6, 9, hx('#7a5020'), 1)
        for k in range(6): c.line(5+k*0.4-1, 9, 1+k*1.2, 13, hx('#e8c870') if k % 2 else hx('#c8a040'), 1)
        c.rect(4, 9, 6, 10, hx('#e0566b'))
    if name == 'pan':  # طاسة: black iron frying pan
        c.disc(5.5, 8, 4.5, hx('#3a3a44'), hx('#7a7a88'), hx('#1a1a22')); c.disc(5.5, 8, 2.6, hx('#26262e'))
        c.line(9, 6, 13, 2, hx('#6a4a2a'), 2); c.px(4, 6, hx('#c8c8d8'))
    return c.outline(0.32)
ICONS = ['stick', 'tray', 'keys', 'slipper', 'cracker', 'nova', 'bolts', 'ward', 'coin', 'orb', 'shai', 'broom', 'pan']
sheet('icons', [icon(n) for n in ICONS], meta)

# ---------------- props: crate (16x14), tank (24x30), windows (8x11 x4)
def crate():
    c = Cel(16, 14); w, ws, wh = hx('#a8743e'), hx('#6e4a24'), hx('#d09a5a')
    c.rect(1, 1, 14, 12, w); c.rect(1, 1, 14, 1, wh); c.rect(1, 12, 14, 12, ws); c.rect(1, 1, 1, 12, ws); c.rect(14, 1, 14, 12, ws)
    c.line(2, 2, 13, 11, ws); c.line(2, 3, 12, 11, wh); c.rect(6, 5, 9, 8, hx('#3a2410'))  # stencil block
    c.px(7, 6, hx('#ffd36b')); c.px(8, 7, hx('#ffd36b'))
    return c.outline()
def tank():
    c = Cel(24, 30); t, ts, th = hx('#d6d0c4'), hx('#9a948a'), hx('#f4f0e8')
    for x in (4, 18): c.rect(x, 21, x+1, 29, hx('#2a2430'))
    c.rect(1, 3, 22, 21, t); c.rect(2, 1, 21, 2, t); c.rect(1, 3, 3, 21, th); c.rect(19, 3, 22, 21, ts)
    for y in (8, 14): c.rect(1, y, 22, y, ts)
    c.rect(4, 0, 19, 0, th); c.rect(15, 16, 17, 19, hx('#8a4a2a'))
    return c.outline()
def window(kind):
    c = Cel(8, 11); frame = hx('#2a2030')
    glass = {'dark': hx('#1a1424'), 'warm': hx('#ffc46b'), 'tv': hx('#8fb4ff'), 'shut': hx('#3d5a48')}[kind]
    c.rect(0, 0, 7, 10, frame); c.rect(1, 1, 6, 9, glass)
    if kind == 'warm': c.rect(1, 1, 6, 2, light(glass, 0.35)); c.rect(1, 6, 6, 6, dark(glass, 0.7)); c.rect(4, 1, 4, 9, dark(glass, 0.75))
    if kind == 'tv': c.rect(2, 6, 5, 9, dark(glass, 0.6))
    if kind == 'shut':
        for y in range(2, 9, 2): c.rect(1, y, 6, y, dark(glass, 0.7))
    if kind == 'dark': c.px(2, 2, hx('#3a3050'))
    return c
sheet('crate', [crate()], meta)
sheet('tank', [tank()], meta)
sheet('windows', [window(k) for k in ('dark', 'warm', 'tv', 'shut')], meta)

json.dump({'note': 'Frame size (w x h) and frame count of each sheet. The game reads sizes from SPR_DEF in index.html; keep them the same when you edit.', 'sheets': meta}, open(os.path.join(OUT, 'sheets.json'), 'w'), indent=1)
print(json.dumps(meta))
