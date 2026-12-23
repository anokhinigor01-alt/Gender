"""Builds BMFont files and the launcher icon.
Usage: python3 gen_fonts.py <b612-regular> <b612-bold> <barlow-condensed-semibold> <barlow-condensed-light>"""
import sys, pathlib
from PIL import Image, ImageDraw, ImageFont
RES = pathlib.Path(__file__).resolve().parent.parent / "resources"
TEXT = " %+-./0123456789:°ABCDEFGHIJKLMNOPQRSTUVWXYZ"
TIME = "0123456789:-"

def build(name, src, cap, chars):
    size = next(s for s in range(6, 400)
                if -ImageFont.truetype(src, s).getbbox("H", anchor="ls")[1] >= cap)
    f = ImageFont.truetype(src, size)
    pad = max(3, cap // 5)          # symmetric, so VCENTER centres the capitals
    lh, base = cap + 2 * pad, cap + pad
    W, x, y, rowh, items = 512, 1, 1, 0, []
    for c in chars:
        l, t, r, b = f.getbbox(c, anchor="ls")
        w, h = max(1, r - l), max(1, b - t)
        if x + w + 1 > W:
            x, y, rowh = 1, y + rowh + 1, 0
        items.append((c, x, y, w, h, l, t, round(f.getlength(c))))
        x += w + 1
        rowh = max(rowh, h)
    H = y + rowh + 1
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    out = [f'info face="{name}" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
           f'common lineHeight={lh} base={base} scaleW={W} scaleH={H} pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0',
           f'page id=0 file="{name}.png"', f'chars count={len(items)}']
    for c, gx, gy, w, h, l, t, adv in items:
        d.text((gx - l, gy - t), c, font=f, fill=255, anchor="ls")
        out.append(f'char id={ord(c)} x={gx} y={gy} width={w} height={h} xoffset={l} yoffset={base + t} xadvance={adv} page=0 chnl=15')
    im.save(RES / "fonts" / f"{name}.png")
    (RES / "fonts" / f"{name}.fnt").write_text("\n".join(out) + "\n")

reg, bold, tbold, tlight = sys.argv[1:5]
build("time", tbold, 88, TIME)
build("time_aod", tlight, 88, TIME)
build("value", bold, 15, TEXT)
build("label", reg, 11, TEXT)

S = 260
im = Image.new("RGB", (S, S)); d = ImageDraw.Draw(im)
d.ellipse((6, 6, 254, 254), fill="#7a4a1e")
d.pieslice((6, 6, 254, 254), 180, 360, fill="#1f6fd6")
d.line((6, 130, 254, 130), fill="white", width=8)
d.polygon([(130, 130), (60, 180), (130, 158), (200, 180)], fill="#ffe000")
im.resize((65, 65), Image.LANCZOS).save(RES / "drawables" / "launcher_icon.png")
