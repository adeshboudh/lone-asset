"""Puts scanned fir twigs together to one full fir branch with a see-through background.

The twigs are the pictures twig_diff.png and twig_alpha.png (2k) of "Fir Tree 01" by Poly Haven (CC0),
https://polyhaven.com/a/fir_tree_01. Needs Pillow. Run from the project folder, with the folder of the pictures:

    python tools/world/make_fir_branch.py <folder>

Writes arena/forest/source/fir_branch.png; then run arena/forest/build_forest.tscn.
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE = (1024, 1536)
WORK = 2  # drawn this many times larger
# Left, top, right, bottom of each twig in the 2k picture; every twig points up.
TWIGS = {
    "wide": (600, 795, 1330, 1600),
    "open": (1300, 910, 1960, 1700),
    "cross": (1330, 70, 1930, 765),
    "small": (385, 85, 865, 645),
}
BROWN = (74, 58, 44)


def twigs(folder: Path) -> dict:
    color = Image.open(folder / "twig_diff.png").convert("RGB")
    mask = Image.open(folder / "twig_alpha.png").convert("L")
    out = {}
    for name, box in TWIGS.items():
        cut = color.crop(box)
        cut.putalpha(alone(mask.crop(box)))
        out[name] = cut.crop(cut.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox())
    return out


def alone(mask: Image.Image) -> Image.Image:
    """Only the largest twig in the cut; pieces of its neighbours go."""
    solid = mask.point(lambda v: 255 if v > 40 else 0)
    best, most = None, 0
    for y in range(mask.height // 4, mask.height, mask.height // 8):
        for x in range(mask.width // 4, mask.width * 3 // 4, 6):
            if solid.getpixel((x, y)) == 255:
                ImageDraw.floodfill(solid, (x, y), 128)
                found = solid.point(lambda v: 255 if v == 128 else 0)
                solid = solid.point(lambda v: 0 if v == 128 else v)
                count = found.histogram()[255]
                if count > most:
                    best, most = found, count
    return ImageChops.multiply(mask, best.filter(ImageFilter.MaxFilter(3)))


def paste(canvas: Image.Image, twig: Image.Image, foot: tuple, angle: float, length: float, shade: float) -> None:
    """Puts the twig's foot at `foot`, leaning `angle` degrees to the right, `length` pixels long."""
    scale = length / twig.height
    size = (max(1, int(twig.width * scale)), max(1, int(length)))
    small = twig.resize(size, Image.LANCZOS)
    r, g, b, a = small.split()
    small = Image.merge("RGBA", [c.point(lambda v: min(255, int(v * shade))) for c in (r, g, b)] + [a])
    # Turn around the foot: it sits in the middle of a square twice the length.
    square = Image.new("RGBA", (2 * size[1] + size[0], 2 * size[1] + size[0]))
    mid = square.width // 2
    square.paste(small, (mid - size[0] // 2, mid - size[1]))
    square = square.rotate(-angle, Image.BICUBIC)
    left, top = int(foot[0]) - mid, int(foot[1]) - mid
    inside = square.crop((max(0, -left), max(0, -top), min(square.width, canvas.width - left), min(square.height, canvas.height - top)))
    canvas.alpha_composite(inside, (max(0, left), max(0, top)))


def branch(cuts: dict) -> Image.Image:
    rng = random.Random(5)
    w, h = SIZE[0] * WORK, SIZE[1] * WORK
    canvas = Image.new("RGBA", (w, h))
    foot, tip = (w * 0.5, h - 4), (w * 0.5, h * 0.16)
    # Few enough shoots to leave gaps between them: from afar those gaps are what makes it look like a branch.
    shoots = 10
    # From the foot to the tip, so that younger shoots lie on top.
    for i in range(shoots):
        t = 0.05 + 0.9 * i / (shoots - 1)
        at = (foot[0], foot[1] + (tip[1] - foot[1]) * t)
        reach = w * 0.52 * (1 - t) ** 0.6 * (0.72 + 0.28 * min(1, t / 0.2)) + w * 0.13
        for side in (-1, 1):
            lean = side * rng.uniform(50, 62) * (1 - 0.25 * t)
            out = reach * rng.uniform(0.88, 1.0)
            way = (math.sin(math.radians(lean)), -math.cos(math.radians(lean)))
            start = (at[0], at[1] + rng.uniform(-18, 18) * WORK)
            end = (start[0] + way[0] * out * 0.72, start[1] + way[1] * out * 0.72)
            ImageDraw.Draw(canvas).line([start, end], fill=BROWN + (255,), width=4 * WORK)
            parts = 3
            for k in range(parts):
                s = (k + 0.25) / parts
                spot = (start[0] + (end[0] - start[0]) * s, start[1] + (end[1] - start[1]) * s)
                size = out * 0.3 * (1.1 - 0.45 * s) + 22 * WORK
                turn = (1 if k % 2 else -1) * rng.uniform(20, 34)
                paste(canvas, cuts[rng.choice(["wide", "open", "small"])], spot, lean + turn, size, rng.uniform(0.72, 0.95))
            paste(canvas, cuts["wide"], (start[0] + way[0] * out * 0.52, start[1] + way[1] * out * 0.52), lean, out * 0.42, rng.uniform(0.95, 1.12))
    ImageDraw.Draw(canvas).line([foot, tip], fill=BROWN + (255,), width=8 * WORK)
    for i in range(7):
        t = 0.3 + 0.7 * i / 6
        paste(canvas, cuts["cross" if i % 2 else "wide"], (foot[0], foot[1] + (tip[1] - foot[1]) * t), rng.uniform(-9, 9),
              w * 0.2, rng.uniform(0.9, 1.1))
    return canvas.resize(SIZE, Image.LANCZOS)


def fill_background(image: Image.Image) -> Image.Image:
    """Gives the see-through pixels the colour of the needles beside them, so distance does not add dark edges."""
    alpha = image.getchannel("A")
    solid = Image.new("RGB", image.size, tuple(int(v) for v in average(image)))
    for radius in (24, 8, 3):
        near = image.filter(ImageFilter.GaussianBlur(radius))
        cover = near.getchannel("A").point(lambda v: 255 if v > 20 else 0)
        flat = Image.new("RGB", image.size)
        flat.putdata([(min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a)) if a > 20 else (0, 0, 0)
                      for r, g, b, a in premultiplied(image, radius)])
        solid.paste(flat, (0, 0), cover)
    solid.paste(image.convert("RGB"), (0, 0), alpha.point(lambda v: 255 if v > 200 else 0))
    solid.putalpha(alpha)
    return solid


def premultiplied(image: Image.Image, radius: int):
    black = Image.new("RGBA", image.size, (0, 0, 0, 255))
    black.alpha_composite(image)
    soft = black.convert("RGB").filter(ImageFilter.GaussianBlur(radius))
    soft.putalpha(image.getchannel("A").filter(ImageFilter.GaussianBlur(radius)))
    return soft.get_flattened_data()


def average(image: Image.Image) -> tuple:
    pixels = [p for p in image.resize((64, 96)).get_flattened_data() if p[3] > 200]
    return tuple(sum(p[c] for p in pixels) / len(pixels) for c in range(3))


if __name__ == "__main__":
    target = Path("arena/forest/source")
    target.mkdir(parents=True, exist_ok=True)
    (target / ".gdignore").touch()
    picture = fill_background(branch(twigs(Path(sys.argv[1]))))
    picture.save(target / "fir_branch.png", optimize=True)
    print("covered", round(sum(v > 128 for v in picture.getchannel("A").get_flattened_data()) / (SIZE[0] * SIZE[1]), 2))
