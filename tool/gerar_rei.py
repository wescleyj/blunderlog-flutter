"""Gera o rei do widget: os vetores de cada humor e a prévia usada no convite.

Para trocar o visual, mude os desenhos aqui e rode `python3 tool/gerar_rei.py`
(a prévia precisa do Playwright: `pip install playwright`).
"""

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
DARK, WHITE, GREEN = "#151716", "#f4f5f2", "#8fc54a"
RED, AMBER, GREY = "#ff6b5f", "#ffc247", "#a5ada6"


def fill(d, color):
    return ("fill", d, color, 0)


def line(d, width=1.7, color=DARK):
    return ("line", d, color, width)


def rect(x, y, w, h, r):
    return (f"M{x + r},{y}h{w - 2 * r}a{r},{r} 0 0 1 {r},{r}v{h - 2 * r}a{r},{r} 0 0 1 {-r},{r}"
            f"h{-(w - 2 * r)}a{r},{r} 0 0 1 {-r},{-r}v{-(h - 2 * r)}a{r},{r} 0 0 1 {r},{-r}z")


def eye(x, y=-7, r=1.9):
    return fill(f"M{x - r},{y}a{r},{r} 0 1 0 {2 * r},0a{r},{r} 0 1 0 {-2 * r},0z", DARK)


def body(color):
    return [fill(d, color) for d in (
        "M-2.7,-31h5.4v5h5v5.4h-5v6h-5.4v-6h-5v-5.4h5z",
        "M-13,-13Q0,-19.5 13,-13L7.5,10H-7.5Z",
        rect(-11, 10, 22, 5, 2),
        rect(-15, 17, 30, 8, 2.5),
    )]


FACES = {
    "radiant": [line("M-6.6,-7.4q2.1,-2.6 4.2,0M2.4,-7.4q2.1,-2.6 4.2,0"),
                fill("M-5,-2.6h10q-1,6.4 -5,6.4t-5,-6.4z", DARK)],
    "content": [eye(-4.3), eye(4.3), line("M-4.2,-1.4q4.2,4 8.4,0")],
    "waiting": [eye(-4.3), eye(4.3), line("M-2.6,0h5.2")],
    "impatient": [eye(-2.9, -6.4), eye(5.7, -6.4), line("M-7,-11.4l5,0.6M2,-12.6l5,-1.2"),
                  line("M-3,0.8q3,-1.4 6,0.2")],
    "annoyed": [eye(-4.3, -6), eye(4.3, -6), line("M-7.6,-11.6l5.8,2.8M7.6,-11.6l-5.8,2.8", 2.1),
                line("M-4,1.6q4,-3.4 8,0")],
    "furious": [eye(-4.3, -5.6, 2.1), eye(4.3, -5.6, 2.1),
                line("M-8,-12.4l6.4,3.8M8,-12.4l-6.4,3.8", 2.4),
                fill(rect(-5, -1.6, 10, 5.6, 1.6), DARK), line("M-3.6,1.2h7.2", 1.3, WHITE)],
    "fallen": [line("M-6.4,-7.4q2.1,2.6 4.2,0M2.2,-7.4q2.1,2.6 4.2,0"),
               line("M-3,1.4q3,-2.4 6,0")],
}


def spark(x, y, s):
    return fill(f"M{x - s},{y - 4 * s}h{2 * s}v{3 * s}h{3 * s}v{2 * s}h{-3 * s}v{3 * s}"
                f"h{-2 * s}v{-3 * s}h{-3 * s}v{-2 * s}h{3 * s}z", GREEN)


# cor do rei, inclinação, cor do chão, enfeites
MOODS = {
    "radiant": (WHITE, 0, GREEN, [spark(27, 34, .8), spark(80, 30, 1.3), spark(77, 52, 1)]),
    "content": (WHITE, 0, GREEN, []),
    "waiting": (WHITE, 0, GREY, []),
    "impatient": (WHITE, 9, AMBER, []),
    "annoyed": ("#ffab9f", 15, AMBER, []),
    "furious": (RED, 22, RED, [line("M27,36q-3,-3 0,-6q3,-3 0,-6M33,37q-3,-3 0,-6", 1.6, RED)]),
    "fallen": ("#c3c9c3", 48, "#5a615b", []),
}


def placement(mood):
    """Grupos (como no Android: escala, gira em torno do pivô e depois move)."""
    angle = MOODS[mood][1]
    if mood == "fallen":  # a pose do ícone do app
        return [dict(x=52, y=54.5, scale=.9, angle=48, pivot=(0, 0))]
    return [dict(x=49 if angle else 54, y=51.5, scale=.9, angle=0, pivot=(0, 0)),
            dict(x=0, y=0, scale=1, angle=angle, pivot=(15, 25))]


def shapes(mood):
    color, _, ground, extra = MOODS[mood]
    return [fill(rect(31, 74, 46, 5.5, 2.75), ground)], body(color) + FACES[mood], extra


GOLD, BLUE, PINK, PURPLE, STRAW = "#ffd35c", "#6d8fd6", "#ff8fb1", "#a98bf0", "#e3b866"


def circle(x, y, r, color):
    return fill(f"M{x - r},{y}a{r},{r} 0 1 0 {2 * r},0a{r},{r} 0 1 0 {-2 * r},0z", color)


# Roupas, por cima do rei, nas coordenadas dele. Acima de y=-36 sairia do quadro.
OUTFITS = {
    "morning": [fill(rect(11, -1, 9, 10, 2), AMBER), line("M20,1q5,1 0,6", 1.6, AMBER),
                line("M14,-4q-2,-2 0,-4", 1.2, GREY)],
    "night": [fill("M-9,-22Q-2,-37 12,-31Q18,-27 17,-19L13,-22Q9,-27 8,-22Z", BLUE),
              circle(17, -18, 3, WHITE)],
    "scarf": [fill("M-9,5Q0,9 9,5L8,11Q0,14 -8,11Z", GREEN), fill("M5,9l7,9l-5,2l-5,-9z", GREEN)],
    "santa": [fill("M-9,-23Q1,-41 15,-30L9,-24Z", RED), fill(rect(-10, -25, 21, 5, 2.5), WHITE),
              circle(16, -29, 3.6, WHITE)],
    "newyear": [fill("M-8,-20L3,-35L11,-22Z", PURPLE), line("M-4,-24l11,-3", 2, GOLD),
                circle(3, -34, 2.6, GOLD), circle(-16, -26, 1.5, GOLD), circle(17, -18, 1.5, PINK),
                circle(-19, -8, 1.3, BLUE)],
    "carnival": [fill("M-3,-19Q-18,-27 -15,-36Q-5,-33 -3,-19Z", PINK),
                 fill("M-3,-19Q-6,-33 2,-36Q8,-29 -3,-19Z", GOLD),
                 fill("M0,-19Q7,-34 17,-33Q15,-23 0,-19Z", BLUE), circle(-2, -18, 3, PURPLE)],
    "easter": [fill("M-9,-17Q-17,-35 -10,-36Q-4,-34 -4,-19Z", WHITE),
               fill("M9,-17Q17,-35 10,-36Q4,-34 4,-19Z", WHITE),
               fill("M-8,-21Q-13,-32 -10,-32Q-7,-31 -6,-21Z", PINK),
               fill("M8,-21Q13,-32 10,-32Q7,-31 6,-21Z", PINK)],
    "labor": [fill("M-11,-17Q-11,-33 0,-33Q11,-33 11,-17Z", GOLD), fill(rect(-14, -19, 28, 4, 2), GOLD),
              line("M0,-31v11", 2.4, AMBER)],
    "junina": [fill("M-18,-18Q0,-26 18,-18Q0,-13 -18,-18Z", STRAW),
               fill("M-9,-20Q-8,-33 0,-33Q8,-33 9,-20Z", STRAW), line("M-9,-22Q0,-25 9,-22", 2.6, RED)],
    "chess": [fill("M-11,-16L-13,-31L-6,-23L0,-34L6,-23L13,-31L11,-16Z", GOLD),
              circle(-13, -31, 2, GOLD), circle(0, -34, 2, GOLD), circle(13, -31, 2, GOLD),
              circle(0, -20, 2, RED)],
    "student": [fill("M-9,-24h18v7q-9,4 -18,0z", BLUE), fill("M-17,-26L0,-34L17,-26L0,-19Z", BLUE),
                line("M0,-26L14,-23v9", 1.4, GOLD), circle(14, -13, 2.2, GOLD)],
    "children": [fill("M-11,-18Q-11,-30 0,-30L0,-18Z", RED), fill("M0,-30Q11,-30 11,-18L0,-18Z", BLUE),
                 fill(rect(-13, -19, 26, 3.5, 1.7), GOLD), line("M0,-30v-4", 1.4, WHITE),
                 line("M-8,-34h16", 2.6, GOLD)],
}
# Roupas de hora do dia só aparecem com os humores que existem antes do meio-dia.
EARLY = ("radiant", "content", "waiting", "fallen")
LIMITED = {"night": EARLY, "morning": EARLY,
           "scarf": ("radiant", "content", "waiting", "impatient", "annoyed", "furious")}
ANGLE = {mood: (48 if mood == "fallen" else MOODS[mood][1]) for mood in MOODS}


def wears(outfit, mood):
    return mood in LIMITED.get(outfit, MOODS)


def android_path(shape):
    kind, d, color, width = shape
    if kind == "fill":
        return f'<path android:fillColor="{color}" android:pathData="{d}"/>'
    return (f'<path android:strokeColor="{color}" android:strokeWidth="{width}" '
            f'android:strokeLineCap="round" android:strokeLineJoin="round" '
            f'android:fillColor="#00000000" android:pathData="{d}"/>')


def vector(mood):
    under, king, over = shapes(mood)
    return frame(mood, under, king, over)


def frame(mood, under, king, over):
    """Um vetor com o rei (ou só a roupa dele) na pose do humor."""
    inner = "\n".join(map(android_path, king))
    for g in reversed(placement(mood)):
        inner = (f'<group android:translateX="{g["x"]}" android:translateY="{g["y"]}" '
                 f'android:scaleX="{g["scale"]}" android:scaleY="{g["scale"]}" '
                 f'android:rotation="{g["angle"]}" android:pivotX="{g["pivot"][0]}" '
                 f'android:pivotY="{g["pivot"][1]}">\n{inner}\n</group>')
    content = "\n".join([*map(android_path, under), inner, *map(android_path, over)])
    # Enquadramento 18..90 do logo.
    return ('<?xml version="1.0" encoding="utf-8"?>\n<!-- Gerado por tool/gerar_rei.py -->\n'
            '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    android:width="96dp" android:height="96dp"\n'
            '    android:viewportWidth="72" android:viewportHeight="72">\n'
            f'<group android:translateX="-18" android:translateY="-18">\n{content}\n</group>\n'
            '</vector>\n')


def svg_path(shape):
    kind, d, color, width = shape
    if kind == "fill":
        return f'<path d="{d}" fill="{color}"/>'
    return (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" '
            'stroke-linecap="round" stroke-linejoin="round"/>')


def svg(mood, px, outfit=None):
    under, king, over = shapes(mood)
    inner = "".join(map(svg_path, king + OUTFITS.get(outfit, [])))
    for g in reversed(placement(mood)):
        px_, py_ = g["pivot"]
        inner = (f'<g transform="translate({g["x"]} {g["y"]}) scale({g["scale"]}) '
                 f'rotate({g["angle"]} {px_} {py_})">{inner}</g>')
    return (f'<svg width="{px}" height="{px}" viewBox="18 18 72 72">{"".join(map(svg_path, under))}'
            f'{inner}{"".join(map(svg_path, over))}</svg>')


PREVIEW = f"""<style>body{{margin:0;background:transparent;font-family:Roboto,sans-serif}}
#w{{width:320px;height:130px;background:{DARK};border-radius:26px;display:flex;align-items:center;
gap:10px;padding:0 18px 0 6px;box-sizing:border-box;color:{WHITE}}}b{{display:block;font-size:17px}}
small{{font-size:13px;color:{GREY}}}.bar{{display:flex;gap:5px;margin-top:12px}}
.bar i{{height:7px;flex:1;border-radius:9px;background:{GREEN}}}</style>
<div id="w">{svg("radiant", 108)}<div style="flex:1"><b>Meta do dia concluída!</b>
<small>12 dias seguidos</small><div class="bar"><i></i><i></i><i></i></div></div></div>"""


NAMES = {"": ("Sem roupa", "resto do tempo"), "morning": ("Manhã", "6h às 12h"),
         "night": ("Madrugada", "0h às 6h"), "scarf": ("Cachecol", "30+ dias seguidos"),
         "santa": ("Natal", "dezembro"), "newyear": ("Ano Novo", "31/12 e 1/1"),
         "carnival": ("Carnaval", "sáb. a ter."), "easter": ("Páscoa", "sex. a dom."),
         "labor": ("Trabalhador", "1/5"), "junina": ("São João", "20 a 24/6"),
         "chess": ("Dia do Xadrez", "20/7"), "student": ("Estudante", "11/8"),
         "children": ("Crianças", "12/10")}
HEADS = ["Radiante", "Contente", "Esperando", "Impaciente", "Irritado", "Furioso", "Tombado"]


def grid():
    head = "<tr><th></th>" + "".join(f"<th>{h}</th>" for h in HEADS) + "</tr>"
    rows = "".join(
        f"<tr><th class=n>{name}<small>{when}</small></th>" + "".join(
            f"<td>{svg(mood, 82, key)}</td>" if wears(key, mood) else "<td class=x>–</td>"
            for mood in MOODS) + "</tr>"
        for key, (name, when) in NAMES.items())
    return f"""<meta charset="utf-8"><style>body{{margin:0;padding:12px;background:#0c0d0c;color:{WHITE};
font-family:Roboto,sans-serif}}table{{border-spacing:3px;width:100%}}th{{font-size:11px}}
.n{{text-align:left;font-size:13px}}small{{display:block;color:{GREY};font-weight:400;font-size:10px}}
td{{background:{DARK};border-radius:10px;text-align:center;width:82px;height:82px;padding:0}}
svg{{display:block}}.x{{background:none;color:#3a3f3b}}</style><table>{head}{rows}</table>"""


def main():
    (RES / "drawable").mkdir(exist_ok=True)
    for mood in MOODS:
        (RES / f"drawable/king_{mood}.xml").write_text(vector(mood))
    for outfit, drawing in OUTFITS.items():
        for mood in MOODS:
            if wears(outfit, mood):
                layer = frame(mood, [], drawing, [])
                (RES / f"drawable/hat_{outfit}_{ANGLE[mood]}.xml").write_text(layer)
    from playwright.sync_api import sync_playwright

    (RES / "drawable-nodpi").mkdir(exist_ok=True)
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=os.environ.get("CHROMIUM"))
        page = browser.new_page(device_scale_factor=2)
        page.set_content(PREVIEW)
        for path in (RES / "drawable-nodpi/king_preview.png", ROOT / "assets/widget.png"):
            page.locator("#w").screenshot(path=path, omit_background=True)
        if len(sys.argv) > 1:  # grade roupa x humor, para conferir o desenho
            page = browser.new_page(viewport={"width": 700, "height": 200}, device_scale_factor=2)
            page.set_content(grid())
            page.screenshot(path=sys.argv[1], full_page=True)
        browser.close()


if __name__ == "__main__":
    main()
