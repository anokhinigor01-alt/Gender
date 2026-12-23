"""Runs a small Python mirror of PfdView.mc with sample data. Approximation, not the simulator.
Usage: python3 preview.py <out-dir>"""
import sys, re, math, pathlib
from PIL import Image, ImageDraw
RES = pathlib.Path(__file__).resolve().parent.parent / "resources" / "fonts"
OUT = pathlib.Path(sys.argv[1])
C, RIN, TOP, BOT, REF, PX, TH, TW, HX, AX = 227, 186, 92, 218, 155, 1.1, 104, 58, 82, 314
SKY, GND, CYAN, MAG, GRN, YEL, RED, GRAY = "#1F6FD6", "#7A4A1E", "#00E5FF", "#FF30FF", "#00E000", "#FFE000", "#FF2020", "#A0A0A0"

class Font:
    def __init__(s, n):
        s.im = Image.open(RES / f"{n}.png"); s.g = {}
        for line in (RES / f"{n}.fnt").read_text().splitlines():
            k = {a: int(b) for a, b in re.findall(r"(\w+)=(-?\d+)\b", line)}
            if line.startswith("common"): s.lh = k["lineHeight"]
            if line.startswith("char "): s.g[chr(k["id"])] = k
    def width(s, t): return sum(s.g[c]["xadvance"] for c in t)
F = {n: Font(n) for n in ("time", "time_aod", "value", "label")}

def text(im, x, y, f, col, t, j="c"):
    f = F[f]; w = f.width(t)
    x = int(x - {"l": 0, "c": w / 2, "r": w}[j]); y = int(y - f.lh / 2)
    for c in t:
        g = f.g[c]
        m = f.im.crop((g["x"], g["y"], g["x"] + g["width"], g["y"] + g["height"]))
        im.paste(col, (x + g["xoffset"], y + g["yoffset"]), m); x += g["xadvance"]

def poly(im, pts, col, outline=None):
    S = 4; m = Image.new("L", (454 * S, 454 * S)); d = ImageDraw.Draw(m)
    p = [(a * S, b * S) for a, b in pts]
    if outline: d.line(p + [p[0], p[1]], fill=255, width=2 * S)
    else: d.polygon(p, fill=255)
    im.paste(col, (0, 0), m.resize(im.size, Image.LANCZOS))

def clipped(im, box, fn):
    t = im.copy(); fn(t); im.paste(t.crop(box), box[:2])

def active(h="10:28", hr=72, alt=184, bb=64, sec=20, wind=240, hdg=274, bat=78, msg=True):
    im = Image.new("RGB", (454, 454)); W = "white"
    hor = int(REF + (bb - 50) * PX)
    disc = lambda col: (lambda t: ImageDraw.Draw(t).ellipse((C-RIN, C-RIN, C+RIN, C+RIN), fill=col))
    clipped(im, (0, TOP, 454, BOT), disc(GND))
    if hor > TOP: clipped(im, (0, TOP, 454, hor), disc(SKY))
    def att(t):
        d = ImageDraw.Draw(t); d.line((C-RIN+6, hor, C+RIN-6, hor), fill=W, width=2)
        for v in range(0, 101, 10):
            y = int(REF - (v - bb) * PX)
            if v == 50 or y < TOP + 8 or y > BOT - 8: continue
            hf = 26 if v % 20 == 0 else 12
            d.line((C-hf, y, C+hf, y), fill=W, width=2)
            if v % 20 == 0:
                text(t, C-hf-5, y, "label", W, str(v), "r"); text(t, C+hf+5, y, "label", W, str(v), "l")
        for s in (-1, 1): poly(t, [(C, REF), (C+s*30, REF+24), (C+s*14, REF+24)], YEL)
        d.rectangle((C-76, REF-2, C-59, REF+2), fill=YEL); d.rectangle((C+58, REF-2, C+75, REF+2), fill=YEL)
    clipped(im, (0, TOP, 454, BOT), att)
    for x in (HX, AX):
        clipped(im, (x, TOP, x+TW, TOP+TH), disc("#3C240F"))
        if hor > TOP: clipped(im, (x, TOP, x+TW, min(hor, TOP+TH)), disc("#0F3669"))
        im.paste("black", (x, TOP+TH, x+TW, BOT))
    e = HX + TW
    def ht(t):
        d = ImageDraw.Draw(t)
        for a, b, c in ((95, 152, GRN), (152, 171, YEL), (171, 260, RED)):
            y0, y1 = max(TOP, int(REF-(b-hr)*2.6)), min(TOP+TH, int(REF-(a-hr)*2.6))
            if y1 > y0: d.rectangle((e-6, y0, e-1, y1-1), fill=c)
        for v in range((hr//10-3)*10, hr+31, 10):
            y = int(REF-(v-hr)*2.6); d.rectangle((e-14, y-1, e-1, y), fill=W); text(t, e-18, y, "label", W, str(v), "r")
    def at(t):
        d = ImageDraw.Draw(t)
        for v in range((alt//50-3)*50, alt+151, 50):
            y = int(REF-(v-alt)*.52); d.rectangle((AX, y-1, AX+9, y), fill=W); text(t, AX+14, y, "label", W, str(v), "l")
    clipped(im, (HX, TOP, HX+TW, TOP+TH), ht); clipped(im, (AX, TOP, AX+TW, TOP+TH), at)
    r = AX + TW + 8
    for p in ([(HX-4, REF-15), (e-10, REF-15), (e, REF), (e-10, REF+15), (HX-4, REF+15)],
              [(AX, REF), (AX+10, REF-15), (r, REF-15), (r, REF+15), (AX+10, REF+15)]):
        poly(im, p, "black"); poly(im, p, W, True)
    text(im, e-12, REF, "value", W, str(hr), "r"); text(im, r-4, REF, "value", W, str(alt), "r")
    text(im, HX+TW//2, 207, "label", CYAN, "BPM"); text(im, AX+TW//2, 207, "label", CYAN, "1013")
    pt = lambda q, a: (C + q*math.sin(math.radians(a)), C - q*math.cos(math.radians(a)))
    for a in range(0, 360, 5):
        t = a; a -= hdg; x0, y0 = pt(225, a); x1, y1 = pt(225 - (9 if t % 30 == 0 else 12 if t % 10 == 0 else 7), a)
        nx, ny = math.cos(math.radians(a)), math.sin(math.radians(a))
        poly(im, [(x0-nx, y0-ny), (x0+nx, y0+ny), (x1+nx, y1+ny), (x1-nx, y1-ny)], W)
    for i, s in enumerate("N 3 6 E 12 15 S 21 24 W 30 33".split()): text(im, *pt(201, i*30-hdg), "value", W, s)
    for a, col, hf in ((wind-hdg, CYAN, 9), (sec*6, MAG, 7)):
        x, y = pt(226, a); cx, sy = hf*math.cos(math.radians(a)), hf*math.sin(math.radians(a))
        poly(im, [pt(209, a), (x-cx, y-sy), (x+cx, y+sy)], col)
    p = [(C, 13), (C+7, 19), (C+31, 19), (C+31, 47), (C-31, 47), (C-31, 19), (C-7, 19)]
    poly(im, p, "black"); poly(im, p, W, True); text(im, C, 33, "value", W, f"{hdg:03d}°")
    text(im, C, 72, "value", W, "WED 23 DEC"); text(im, C, 270, "time", W, h)
    d = ImageDraw.Draw(im)
    for l in ((C-150, 322, C+150, 322), (C-135, 351, C+135, 351), (C, 322, C, 380), (C-105, 380, C+105, 380)): d.line(l, fill="#606060")
    fl = [(82, 217, 337, "OAT", "-4°", W), (237, 372, 337, "UTC", "07:28", W), (104, 217, 366, "STP", "12432", GRN),
          (237, 350, 366, "BAT", f"{bat}%", GRN), (208, 300, 394, "SS", "15:58", MAG) if msg else (178, 276, 394, "SS", "15:58", MAG)]
    if msg: text(im, 162, 394, "label", YEL, "MSG", "l")
    for l, rr, y, a, b, c in fl: text(im, l, y, "label", GRAY, a, "l"); text(im, rr, y, "value", c, b, "r")
    return im

def aod(m=28):
    im = Image.new("RGB", (454, 454)); dx, dy = (m % 5 - 2) * 14, (m * 2 % 5 - 2) * 14
    text(im, C+dx, C+dy, "time_aod", GRAY, f"10:{m:02d}"); text(im, C+dx, C+dy+76, "value", "#707070", "WED 23 DEC")
    return im

a, b = active(), aod()
px = [sum(p) for p in b.get_flattened_data()]
print("AOD lit pixels %.1f%%, mean level %.1f%%" % (100*sum(p > 0 for p in px)/454**2, 100*sum(px)/765/454**2))
sheet = Image.new("RGB", (1000, 520), "#303030")
for i, im in enumerate((a, b)):
    m = Image.new("L", (1816, 1816)); ImageDraw.Draw(m).ellipse((0, 0, 1815, 1815), fill=255)
    sheet.paste(im, (30 + i*486, 33), m.resize((454, 454), Image.LANCZOS))
sheet.resize((2000, 1040), Image.LANCZOS).save(OUT / "preview.png")
