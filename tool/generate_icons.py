"""Draws the MemoryGrid logo and writes every app icon made from it.

The logo is defined only here, so change it here and run this again:

    pip install pillow
    python tool/generate_icons.py

Coordinates are on a 100 x 100 canvas.
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CANVAS = 4096  # Everything is drawn large and scaled down, for smooth edges.
UNIT = CANVAS / 100

BACKGROUND = "#221E2E"
PINK = "#FF9EAA"
BLUE = "#8F9DD7"
MINT = "#B5EAD7"
YELLOW = "#FFE57F"

# Below this size the dashes of the empty slot blur together.
SMALLEST_DASHED = 40


def _stroke(draw, points, width, color):
    r = width / 2
    for x, y in points:
        draw.ellipse([v * UNIT for v in (x - r, y - r, x + r, y + r)], fill=color)


def _slot_point(distance, center=66.0, half=11.5, radius=5.0):
    """The point `distance` along the slot's outline, from its top right corner."""
    arc = math.pi / 2 * radius
    side = 2 * (half - radius)
    quarter, rest = divmod(distance, arc + side)
    if rest < arc:
        angle = rest / radius
        x = half - radius + radius * math.sin(angle)
        y = -(half - radius) - radius * math.cos(angle)
    else:
        x, y = half, -(half - radius) + rest - arc
    for _ in range(int(quarter) % 4):
        x, y = -y, x
    return center + x, center + y


def draw_mark(scale=1.0, dashed=True, color=None):
    """The three shapes and the empty slot, on a transparent canvas."""
    image = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle(
        [v * UNIT for v in (21, 21, 47, 47)], 6 * UNIT, fill=color or PINK
    )
    draw.ellipse(
        [v * UNIT for v in (52.5, 20.5, 79.5, 47.5)], fill=color or BLUE
    )

    corners = [(34, 55), (46, 77), (22, 77)]
    draw.polygon([(x * UNIT, y * UNIT) for x, y in corners], fill=color or MINT)
    for (x1, y1), (x2, y2) in zip(corners, corners[1:] + corners[:1]):
        edge = [(x1 + (x2 - x1) * i / 400, y1 + (y2 - y1) * i / 400) for i in range(401)]
        _stroke(draw, edge, 4, color or MINT)

    quarter = math.pi / 2 * 5 + 13
    if dashed:
        # One dash around each corner and one in the middle of each side.
        dash = 3.8
        first = math.pi / 4 * 5
        starts = [first + quarter / 2 * i - dash / 2 for i in range(8)]
    else:
        dash, starts = 4 * quarter, [0]
    for start in starts:
        steps = int(dash * 40)
        points = [_slot_point(start + dash * i / steps) for i in range(steps + 1)]
        _stroke(draw, points, 3.5, color or YELLOW)

    if scale != 1.0:
        size = round(CANVAS * scale)
        small = image.resize((size, size), Image.LANCZOS)
        image = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        offset = (CANVAS - size) // 2
        image.paste(small, (offset, offset))
    return image


def draw_icon(rounded, dashed=True, scale=1.0):
    """The mark on the dark background. `scale` below 1 leaves a margin."""
    image = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    ImageDraw.Draw(image).rounded_rectangle(
        (0, 0, CANVAS - 1, CANVAS - 1), 23 * UNIT if rounded else 0, fill=BACKGROUND
    )
    image.alpha_composite(draw_mark(dashed=dashed))
    if scale != 1.0:
        size = round(CANVAS * scale)
        small = image.resize((size, size), Image.LANCZOS)
        image = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
        offset = (CANVAS - size) // 2
        image.paste(small, (offset, offset))
    return image


def save(image, path, size, opaque=False):
    path = ROOT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    image = image.resize((size, size), Image.LANCZOS)
    if opaque:
        image = image.convert("RGB")
    image.save(path, optimize=True)


def main():
    rounded = {d: draw_icon(True, dashed=d) for d in (True, False)}
    square = {d: draw_icon(False, dashed=d) for d in (True, False)}
    mac = {d: draw_icon(True, dashed=d, scale=0.82) for d in (True, False)}

    # Inside the app: the mark alone, cropped to its edges.
    mark = draw_mark()
    box = [round(v * UNIT) for v in (20, 20, 80, 80)]
    save(mark.crop(box), "assets/logo_mark.png", 192)

    # Android 8 and later cut the icon into the phone's own shape. The canvas is
    # 108 dp and only a centered 66 dp circle is never cut off, hence the scale.
    res = "android/app/src/main/res"
    foreground = draw_mark(scale=0.8 * 100 / 108)
    monochrome = draw_mark(scale=0.8 * 100 / 108, color="#FFFFFF")
    for name, density in {
        "mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4,
    }.items():
        folder = f"{res}/mipmap-{name}"
        save(rounded[True], f"{folder}/ic_launcher.png", int(48 * density))
        save(foreground, f"{folder}/ic_launcher_foreground.png", int(108 * density))
        save(monochrome, f"{folder}/ic_launcher_monochrome.png", int(108 * density))

    # iOS rounds the corners itself and does not accept transparency.
    for path in (ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
        size = Image.open(path).width
        save(square[size >= SMALLEST_DASHED], path, size, opaque=True)

    for path in (ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset").glob("*.png"):
        size = Image.open(path).width
        save(mac[size >= SMALLEST_DASHED], path, size)

    for size in (192, 512):
        save(rounded[True], f"web/icons/Icon-{size}.png", size)
        save(square[True], f"web/icons/Icon-maskable-{size}.png", size)
    save(rounded[False], "web/favicon.png", 32)

    sizes = [256, 128, 64, 48, 32, 24, 16]
    frames = [rounded[s >= SMALLEST_DASHED].resize((s, s), Image.LANCZOS) for s in sizes]
    frames[0].save(
        ROOT / "windows/runner/resources/app_icon.ico",
        sizes=[(s, s) for s in sizes],
        append_images=frames[1:],
    )


if __name__ == "__main__":
    main()
