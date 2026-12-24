"""Builds the annotated guide as HTML. Usage: python3 guide.py <out.html>  (needs preview.py next to it)"""
import sys, io, base64, pathlib
src = (pathlib.Path(__file__).parent / "preview.py").read_text().split("\na, b = active()")[0]
ns = {"__file__": str(pathlib.Path(__file__).resolve())}
exec(compile(src, "preview.py", "exec"), ns)
Image = ns["Image"]
def uri(im, px):
    b = io.BytesIO(); im.resize((px, px), Image.LANCZOS).save(b, "PNG")
    return "data:image/png;base64," + base64.b64encode(b.getvalue()).decode()

W, H, X, Y, D = 1600, 1420, 430, 250, 740
K = D / 454
R, G, B, Yl, M, Wt, Br = "#ff6b6b", "#3ddc5a", "#22d8f5", "#ffe000", "#ff5cff", "#ffffff", "#7db4ff"
# target in watch pixels, colour, title, text, screen opened by touch and hold
left = [
 (180, 80, B, "Ветер", "Откуда дует, в градусах, / и скорость в м/с", "погода"),
 (77, 155, R, "Пульс", "Удары в минуту. Полоса на шкале: / зелёная, жёлтая, красная зоны", "пульс"),
 (62, 200, Br, "Авиагоризонт: Body Battery", "Запас сил от 0 до 100. Значение – / у вершины жёлтого треугольника", "Body Battery"),
 (37, 334, B, "Голубая стрелка", "Сторона, откуда дует ветер", None),
 (79, 341, Wt, "OAT", "Температура воздуха", "погода"),
 (101, 369, G, "STP", "Шаги за сегодня", "шаги"),
 (174, 404, Yl, "MSG", "Есть непрочитанные уведомления. / Нет уведомлений – нет надписи", "уведомления"),
]
right = [
 (286, 58, Wt, "Дата", "День недели, число, месяц", "календарь"),
 (377, 155, Wt, "Высота", "Над уровнем моря, / в единицах из настроек часов", "высота"),
 (376, 207, B, "Давление", "На уровне моря, гПа", "давление"),
 (436, 227, Wt, "Стороны света", "N север, E восток, S юг, W запад. / Круг не вращается, север сверху", None),
 (344, 280, Wt, "Местное время", "", None),
 (374, 337, Wt, "UTC", "Всемирное время, как в авиации", None),
 (355, 368, G, "BAT", "Заряд часов. До 25% жёлтый, / до 10% красный", "заряд"),
 (302, 400, M, "SS / SR", "SS – ближайший закат, / SR – ближайший восход", "солнце"),
]
# extra bend in watch pixels, so that the line clears the figures on the rim
via = {"Ветер": (70, 80), "Пульс": (22, 155), "Высота": (432, 155), "OAT": (45, 356)}
svg, div = [], []
def column(items, side):
    top, step = 205, 905 / (len(items) - 1)
    for i, (tx, ty, col, t, d, s) in enumerate(items):
        y = top + i * step
        x0 = 402 if side == "l" else W - 402
        x1 = x0 + (22 if side == "l" else -22)
        px, py = X + tx * K, Y + ty * K
        ly = y + 16
        v = via.get(t)
        bend = f"L{X + v[0] * K:.0f},{Y + v[1] * K:.0f} " if v else ""
        path = f"M{x0},{ly} L{x1},{ly} {bend}L{px:.0f},{py:.0f}"
        cid = "a" + col[1:]
        svg.append(f'<path d="{path}" stroke="#0b0e13" stroke-width="8" opacity=".75"/>'
                   f'<path d="{path}" stroke="{col}" stroke-width="2.5" marker-end="url(#{cid})"/>')
        hold = f'<p class="h">Удержать: {s}</p>' if s else ""
        pos = "left:40px;text-align:right" if side == "l" else "right:40px"
        div.append(f'<section style="top:{y:.0f}px;{pos}"><h2 style="color:{col}">{t}</h2>'
                   + (f'<p>{d.replace(" / ", "<br>")}</p>' if d else "") + hold + "</section>")
column(left, "l"); column(right, "r")
mk = "".join(f'<marker id="a{c[1:]}" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{c}"/></marker>' for c in (R, G, B, Yl, M, Wt, Br))
html = f'''<!DOCTYPE html><html lang="ru"><meta charset="utf-8"><title>PFD: что есть что</title><style>
*{{margin:0;box-sizing:border-box}}body{{width:{W}px;height:{H}px;background:#12161d;color:#e8ecf2;font-family:Inter,sans-serif;position:relative;overflow:hidden}}
h1{{position:absolute;top:44px;width:100%;text-align:center;font-size:46px;font-weight:700}}
.sub{{position:absolute;top:108px;width:100%;text-align:center;font-size:23px;color:#a9b3c1}}
section{{position:absolute;width:350px}}h2{{font-size:25px;line-height:32px;font-weight:700}}section p{{font-size:18.5px;line-height:25px;color:#c6cedA}}
section .h{{color:#8d99a9}}.w{{position:absolute;left:{X}px;top:{Y}px;width:{D}px;border-radius:50%;box-shadow:0 0 0 10px #2b323d,0 0 0 13px #48525f}}
svg{{position:absolute;inset:0;fill:none}}footer{{position:absolute;left:40px;right:40px;top:1232px;display:flex;gap:56px;border-top:1px solid #333c49;padding-top:28px}}
footer div{{flex:1;font-size:19px;line-height:27px;color:#c6ceda}}footer b{{display:block;font-size:22px;color:#fff;margin-bottom:6px}}
</style><h1>PFD: что есть что</h1><p class="sub">Циферблат для fēnix 8 в стиле Garmin G1000. Данные на картинке примерные</p>
<img class="w" src="{uri(ns["active"](), 1480)}" alt=""><svg width="{W}" height="{H}"><defs>{mk}</defs>{"".join(svg)}</svg>{"".join(div)}
<footer><div><b>Как открыть экран параметра</b>Удерживай палец на значении. Короткое касание не срабатывает</div>
<div><b>Цифры по кругу</b>Градусы без последнего нуля: <br>3 – это 30°, 12 – 120°, 24 – 240°</div>
<div><b>Прочерки вместо значения</b>Часы ещё не получили эти данные</div></footer></html>'''
pathlib.Path(sys.argv[1]).write_text(html)
