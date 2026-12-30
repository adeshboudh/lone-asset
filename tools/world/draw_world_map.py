"""Draws docs/design/world-map.svg, the rough story map. Change the places below and run:
    python tools/world/draw_world_map.py
100 units are 10 km. North is up."""
import math
import random
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "docs/design/world-map.svg"
W, H, MAP_H = 1600, 1450, 1080

BIOMES = {  # name: (ground colour, symbol, spacing, outline)
    "mountains": ("#c9c6c0", "peak", 58, [(60, 430), (120, 270), (330, 130), (560, 90), (740, 170), (730, 300), (560, 370), (330, 440), (150, 500)]),
    "fir": ("#7f9a7c", "fir", 27, [(300, 520), (470, 470), (640, 500), (700, 610), (640, 725), (470, 760), (330, 710), (265, 610)]),
    "burnt": ("#a39a8c", "dead", 34, [(60, 590), (190, 560), (255, 650), (240, 770), (120, 800), (50, 720)]),
    "hills": ("#b9ad83", "hill", 47, [(330, 800), (560, 775), (800, 745), (950, 790), (900, 875), (640, 895), (360, 890)]),
    "valley": ("#c3cfa0", "birch", 40, [(745, 480), (930, 480), (1120, 545), (1300, 590), (1330, 670), (1130, 690), (900, 650), (760, 590)]),
    "fields": ("#d9cd98", "field", 50, [(1010, 720), (1220, 715), (1360, 760), (1330, 850), (1130, 870), (1000, 810)]),
    "coast": ("#dfe7ea", "ice", 44, [(1070, 120), (1190, 60), (1300, 130), (1370, 260), (1390, 400), (1290, 440), (1180, 350), (1090, 250)]),
    "city": ("#cfc3bb", "house", 30, [(890, 150), (980, 112), (1060, 150), (1065, 250), (1000, 285), (900, 262)]),
    "quarry": ("#bdb3a2", "pit", 34, [(655, 345), (700, 290), (850, 290), (890, 370), (810, 445), (700, 430)]),
    "green": ("#a9c492", "leaf", 36, [(120, 965), (420, 950), (760, 965), (1040, 945), (1290, 960), (1280, 1050), (760, 1062), (140, 1052)]),
}
SEA = [(1215, -20), (1290, 60), (1345, 130), (1400, 250), (1425, 390), (1400, 500), (1415, 620), (1455, 760), (1500, 900), (1530, 1100), (1640, 1100), (1640, -20)]
BORDER = [(-10, 880), (180, 880), (400, 912), (650, 920), (900, 905), (1100, 905), (1300, 890), (1500, 905)]
RIVER = [(520, 300), (560, 410), (650, 450), (760, 520), (880, 570), (1050, 610), (1230, 640), (1430, 660)]
RAIL = [(1325, 235), (1180, 235), (1000, 200), (950, 330), (870, 440), (850, 545), (930, 700), (985, 870), (1000, 985)]
ROADS = [[(850, 545), (700, 440), (700, 340)], [(850, 545), (720, 670), (690, 790)], [(850, 545), (1080, 640), (1180, 785)],
         [(560, 615), (720, 670)], [(1000, 985), (700, 1000), (400, 1005)], [(560, 615), (330, 660), (150, 680)]]
CITIES = [  # name, note, x, y, size, side
    ("Dravnik", "capital of the Northern State", 1000, 200, "capital", "l"),
    ("Tolmen", "rail and factory city", 850, 545, "city", "tr"),
    ("Sorvik", "ice port", 1325, 235, "city", "t"),
    ("Brennick", "last town before the border", 1000, 985, "city", "r"),
    ("Rudvek", "mining town", 700, 340, "town", "r"),
    ("Lesna", "logging village", 560, 615, "town", "t"),
    ("Zhelin", "burnt, abandoned", 150, 680, "ruin", "b"),
    ("Polgrad", "farm town", 1180, 785, "town", "r"),
]
MISSIONS = [  # x, y, place (empty when the city's own label is enough), side
    (400, 1005, "Camp Hollis", "l"),
    (640, 835, "Radar Hill 41", "r"),
    (480, 610, "Relay Mast", "b"),
    (150, 680, "", "b"),
    (1180, 785, "", "r"),
    (850, 545, "Tolmen Yards", "l"),
    (1325, 330, "The Lighthouse", "l"),
    (1000, 200, "", "l"),
    (700, 340, "", "r"),
    (612, 432, "Tiven Dam", "r"),
    (450, 205, "The Warden, 2,870 m", "b"),
]
ROUTE = [(x, y) for x, y, _, _ in MISSIONS]
LEGEND = [
    ("Training", "Camp Hollis, Homeland", "Green hills, late summer", "September"),
    ("First Light", "Radar Hill 41", "Border hills, boulders", "early October"),
    ("Dead Air", "Relay Mast, Blackfir Forest", "Deep fir forest, bog, fog", "late October"),
    ("Cold Ashes", "Zhelin", "Burnt forest, ash, ruins", "early November"),
    ("Bitter Harvest", "Polgrad", "Open fields, silos, frost", "mid November"),
    ("Empty Shelves", "Tolmen Yards", "River valley, mud, rain", "late November"),
    ("Inside Voice", "The Lighthouse, Sorvik", "Frozen coast, black rock", "December"),
    ("Night Train", "Dravnik Central Station", "Old city in the snow", "late December"),
    ("Deep Seam", "Rudvek", "Quarry, mine tunnels", "early January"),
    ("Still Water", "Tiven Dam", "Frozen lake, gorge, ice fog", "mid January"),
    ("Quiet War", "The Warden", "High peaks, snowstorm", "late January"),
]
FONT = "font-family='Georgia, serif'"
random.seed(12)
out = []


def add(text):
    out.append(text)


def smooth(points, closed):
    n = len(points)
    path = "M%.0f %.0f" % points[0]
    for i in range(n if closed else n - 1):
        p = [points[(i + k) % n] if closed else points[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2)]
        a = [p[1][k] + (p[2][k] - p[0][k]) / 6 for k in (0, 1)]
        b = [p[2][k] - (p[3][k] - p[1][k]) / 6 for k in (0, 1)]
        path += " C%.0f %.0f %.0f %.0f %.0f %.0f" % (*a, *b, *p[2])
    return path + (" Z" if closed else "")


def inside(x, y, shape):
    hit = False
    for i in range(len(shape)):
        (x1, y1), (x2, y2) = shape[i - 1], shape[i]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            hit = not hit
    return hit


def to_line(x, y, line):
    best = 1e9
    for (x1, y1), (x2, y2) in zip(line, line[1:]):
        t = max(0, min(1, ((x - x1) * (x2 - x1) + (y - y1) * (y2 - y1)) / ((x2 - x1) ** 2 + (y2 - y1) ** 2)))
        best = min(best, math.hypot(x - x1 - t * (x2 - x1), y - y1 - t * (y2 - y1)))
    return best


def symbol(kind, x, y):
    s = random.uniform(0.85, 1.2)
    line = "stroke='#4c4a44' stroke-width='1.6' fill='none' stroke-linecap='round'"
    shapes = {
        "peak": f"<path d='M-26 18 L0 -26 L26 18' fill='#efeeeb' stroke='#5b5852' stroke-width='2'/><path d='M0 -26 L26 18 L8 18 L4 0 Z' fill='#a5a199'/>",
        "fir": "<path d='M0 -13 L7 7 L-7 7 Z' fill='#47654a'/><path d='M0 7 V11' stroke='#4b3d2e' stroke-width='2'/>",
        "dead": f"<path d='M0 10 V-11 M0 -2 L6 -8 M0 2 L-6 -4' {line}/>",
        "hill": f"<path d='M-17 6 Q0 -15 17 6' {line}/>",
        "birch": "<circle cy='-5' r='5.5' fill='#8fa25a'/><path d='M0 0 V9' stroke='#f4f1e6' stroke-width='2.4'/>",
        "field": "<path d='M-14 -5 H14 M-14 0 H14 M-14 5 H14' stroke='#b59f56' stroke-width='1.8'/>",
        "ice": "<path d='M-12 6 L-5 -7 L3 -3 L11 6 Z' fill='#55585c'/><path d='M-5 -7 L3 -3 L-1 0 Z' fill='#ffffff'/>",
        "house": "<path d='M-8 7 V-3 L0 -10 L8 -3 V7 Z' fill='#7d6a60'/>",
        "pit": f"<path d='M-12 -4 H12 M-8 1 H8 M-4 6 H4' {line}/>",
        "leaf": "<circle r='7' fill='#6f9457'/><circle cx='6' cy='3' r='5' fill='#7fa365'/>",
    }
    add(f"<g transform='translate({x:.0f} {y:.0f}) scale({s:.2f})'>{shapes[kind]}</g>")


def label(x, y, text, size, anchor="middle", colour="#2b2924", extra=""):
    add(f"<text x='{x}' y='{y}' font-size='{size}' text-anchor='{anchor}' fill='{colour}' {FONT} "
        f"stroke='#f1ebdb' stroke-width='4' stroke-linejoin='round' paint-order='stroke' {extra}>{text}</text>")


def text_box(x, y, side, width, high):
    """Left, top, right, bottom of a label beside a place."""
    if side == "r": return (x, y - 24, x + width + 24, y + high - 14)
    if side == "l": return (x - width - 24, y - 24, x, y + high - 14)
    top = y + 8 if side == "b" else y - high - 26
    return (x - width / 2, top, x + width / 2 + (width if side == "tr" else 0), top + high + 14)


add(f"<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 {W} {H}' width='{W}' height='{H}'>")
add("<title>Rough story map of the border region</title>")
add(f"<rect width='{W}' height='{H}' fill='#efe8d6'/>")
add(f"<clipPath id='m'><rect width='{W}' height='{MAP_H}'/></clipPath><g clip-path='url(#m)'>")
for colour, _, _, shape in BIOMES.values():
    add(f"<path d='{smooth(shape, True)}' fill='{colour}'/>")
add(f"<path d='{smooth(SEA, True)}' fill='#9fb6c1' stroke='#6d8794' stroke-width='3'/>")

blocked = [text_box(x, y, side, len(note) * 8.6, 44) for _, note, x, y, _, side in CITIES]
blocked += [text_box(x, y, side, len(place) * 10.5, 22) for x, y, place, side in MISSIONS]
blocked += [(180, 275, 430, 325), (390, 405, 510, 435), (330, 520, 560, 560), (440, 845, 610, 885), (1050, 1010, 1330, 1050)]
lines = [RIVER, RAIL, BORDER, *ROADS]
for _, kind, gap, shape in BIOMES.values():
    placed = []
    for _ in range(9000):
        x, y = random.uniform(40, 1480), random.uniform(60, 1060)
        if not inside(x, y, shape) or any(math.hypot(x - a, y - b) < gap for a, b in placed):
            continue
        near = gap * 0.45 + 6
        if any(l - near < x < r + near and t - near < y < b + near for l, t, r, b in blocked):
            continue
        if any(to_line(x, y, line) < near for line in lines) or any(math.hypot(x - c[2], y - c[3]) < 30 for c in CITIES):
            continue
        if any(math.hypot(x - m[0], y - m[1]) < 40 for m in MISSIONS):
            continue
        placed.append((x, y))
    for x, y in sorted(placed, key=lambda p: p[1]):
        symbol(kind, x, y)

add(f"<path d='{smooth(RIVER, False)}' fill='none' stroke='#7d9dac' stroke-width='8' stroke-linecap='round'/>")
add("<ellipse cx='560' cy='412' rx='46' ry='21' fill='#9fb6c1' stroke='#6d8794' stroke-width='2'/>")
for road in ROADS:
    add(f"<path d='{smooth(road, False)}' fill='none' stroke='#8d7a5a' stroke-width='3'/>")
add(f"<path d='{smooth(RAIL, False)}' fill='none' stroke='#3b3833' stroke-width='5'/>")
add(f"<path d='{smooth(RAIL, False)}' fill='none' stroke='#efe8d6' stroke-width='2.4' stroke-dasharray='9 9'/>")
add(f"<path d='{smooth(BORDER, False)}' fill='none' stroke='#a23b2e' stroke-width='5' stroke-dasharray='22 9 4 9'/>")
add(f"<path d='{smooth(ROUTE, False)}' fill='none' stroke='#a23b2e' stroke-width='2.5' stroke-dasharray='3 8' opacity='.85'/>")

label(900, 78, "THE NORTHERN STATE", 34, colour="#5a3a30", extra="letter-spacing='6'")
label(1190, 1040, "HOMELAND", 32, colour="#3d5230", extra="letter-spacing='8'")
label(305, 308, "Karnel Mountains", 26, extra="font-style='italic'")
label(445, 550, "Blackfir Forest", 25, extra="font-style='italic'")
label(525, 875, "Border Hills", 22, extra="font-style='italic'")
label(1500, 480, "Grey Sea", 32, colour="#3f5b69", extra="font-style='italic'")
label(505, 425, "Lake Tiven", 18, "end", "#3f5b69", "font-style='italic'")
label(1190, 610, "River Vesla", 20, colour="#3f5b69", extra="font-style='italic'")
label(160, 868, "closed border", 18, colour="#a23b2e")

for name, note, x, y, size, side in CITIES:
    r = {"capital": 13, "city": 10, "town": 7, "ruin": 7}[size]
    fill = "none" if size == "ruin" else "#2b2924"
    if not any(m[0] == x and m[1] == y for m in MISSIONS):
        add(f"<rect x='{x - r}' y='{y - r}' width='{2 * r}' height='{2 * r}' fill='{fill}' stroke='#2b2924' stroke-width='2.5'/>")
    lx, ly, anchor = {"r": (x + 26, y, "start"), "l": (x - 26, y, "end"), "b": (x, y + 40, "middle"),
                      "t": (x, y - 38, "middle"), "tr": (x + 26, y - 30, "start")}[side]
    label(lx, ly, name, 27 if size == "capital" else 23, anchor, extra="font-weight='bold'")
    label(lx, ly + 20, note, 16, anchor, "#55513f")
for i, (x, y, place, side) in enumerate(MISSIONS):
    add(f"<circle cx='{x}' cy='{y}' r='18' fill='#a23b2e' stroke='#f1ebdb' stroke-width='3'/>")
    add(f"<text x='{x}' y='{y + 7}' font-size='21' font-weight='bold' text-anchor='middle' fill='#fff' {FONT}>{i}</text>")
    lx, ly, anchor = {"r": (x + 26, y + 6, "start"), "l": (x - 26, y + 6, "end"), "b": (x, y + 42, "middle")}[side]
    if place:
        label(lx, ly, place, 20, anchor, "#7c2a20", "font-weight='bold'")
add("<path d='M1540 130 V60 M1540 52 l-9 20 h18 Z' stroke='#2b2924' stroke-width='3' fill='#2b2924'/>")
label(1540, 156, "N", 22)
add("<path d='M60 1050 H260 M60 1042 V1058 M260 1042 V1058' stroke='#2b2924' stroke-width='3'/>")
label(160, 1040, "20 km", 18)
add("</g>")
add(f"<path d='M0 {MAP_H} H{W}' stroke='#2b2924' stroke-width='3'/>")
for i, (name, place, biome, month) in enumerate(LEGEND):
    x, y = 45 + (i % 4) * 390, MAP_H + 48 + (i // 4) * 105
    add(f"<circle cx='{x}' cy='{y}' r='18' fill='#a23b2e'/><text x='{x}' y='{y + 7}' font-size='21' font-weight='bold' text-anchor='middle' fill='#fff' {FONT}>{i}</text>")
    label(x + 32, y - 2, f"{name} ({month})", 19, "start", extra="font-weight='bold'")
    label(x + 32, y + 22, place, 18, "start", "#55513f")
    label(x + 32, y + 45, biome, 18, "start", "#55513f")
label(50, H - 22, "Working draft. All names are made up and can change.", 17, "start", "#55513f", "font-style='italic'")
add("</svg>")
OUT.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
print("wrote", OUT)
