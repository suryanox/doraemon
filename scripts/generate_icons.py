#!/usr/bin/env python3
"""Generates Doraemon's app icon (light, dark, tinted) and the "Polish" action-extension glyph.

Usage (from the repo root):
    make icons                       # sets up a tiny virtualenv with Pillow, then runs this script
    python3 scripts/generate_icons.py --preview /tmp/icons   # also writes a preview sheet

Everything is drawn in code, so tweaking a colour or a position and re-running is all it takes.
Needs: Pillow and numpy.
"""

import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024          # final icon size in pixels
SS = 2               # supersampling factor for smooth edges
S = SIZE * SS        # working canvas size
OY = -14             # shifts the whole drawing up a little so it looks optically centred

NAVY = (18, 38, 63)


# --------------------------------------------------------------------------- helpers

def k(v):
    """Converts a 1024-grid coordinate to working-canvas pixels."""
    return v * SS


def hexrgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def gradient(box, c1, c2, angle=90.0):
    """Full-canvas RGBA gradient from c1 to c2 across `box` (x0, y0, x1, y1 in grid units)."""
    x0, y0, x1, y1 = (k(v) for v in box)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    a = math.radians(angle)
    dx, dy = math.cos(a), math.sin(a)
    corners = [x0 * dx + y0 * dy, x1 * dx + y0 * dy, x0 * dx + y1 * dy, x1 * dx + y1 * dy]
    lo, hi = min(corners), max(corners)
    t = np.clip((xx * dx + yy * dy - lo) / (hi - lo), 0, 1)[..., None]
    a1 = np.array(c1, dtype=np.float32)
    a2 = np.array(c2, dtype=np.float32)
    rgb = a1 + (a2 - a1) * t
    out = np.concatenate([rgb, np.full((S, S, 1), 255, dtype=np.float32)], axis=2)
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def new_mask():
    return Image.new("L", (S, S), 0)


def ellipse_mask(cx, cy, rx, ry):
    mask = new_mask()
    ImageDraw.Draw(mask).ellipse(
        [k(cx - rx), k(cy - ry + OY), k(cx + rx), k(cy + ry + OY)], fill=255
    )
    return mask


def pill_mask(x0, y0, x1, y1, radius):
    mask = new_mask()
    ImageDraw.Draw(mask).rounded_rectangle(
        [k(x0), k(y0 + OY), k(x1), k(y1 + OY)], radius=k(radius), fill=255
    )
    return mask


def paint(canvas, mask, fill):
    """Composites `fill` (an RGB(A) tuple or a full-canvas image) onto canvas through mask."""
    if isinstance(fill, tuple):
        layer = Image.new("RGBA", (S, S), fill if len(fill) == 4 else fill + (255,))
    else:
        layer = fill.copy()
    alpha = np.minimum(np.array(layer.getchannel("A")), np.array(mask))
    layer.putalpha(Image.fromarray(alpha))
    return Image.alpha_composite(canvas, layer)


def shadow(canvas, mask, dy=24, blur=34, opacity=0.28, color=(0, 28, 84)):
    shifted = Image.new("L", (S, S), 0)
    shifted.paste(mask, (0, k(dy)))
    shifted = shifted.filter(ImageFilter.GaussianBlur(k(blur) / 2))
    shifted = shifted.point(lambda v: int(v * opacity))
    return paint(canvas, shifted, color)


def glow(canvas, mask, region, color=(255, 255, 255), opacity=0.35, blur=40):
    """Soft highlight confined to `region` (a mask) - used for gloss."""
    soft = mask.filter(ImageFilter.GaussianBlur(k(blur) / 2))
    clipped = Image.fromarray(np.minimum(np.array(soft), np.array(region)))
    clipped = clipped.point(lambda v: int(v * opacity))
    return paint(canvas, clipped, color)


def stroke_path(points, width, color, canvas):
    """Draws a smooth round-capped polyline."""
    mask = new_mask()
    draw = ImageDraw.Draw(mask)
    pts = [(k(x), k(y + OY)) for x, y in points]
    draw.line(pts, fill=255, width=int(k(width)), joint="curve")
    r = k(width) / 2
    for x, y in (pts[0], pts[-1]):
        draw.ellipse([x - r, y - r, x + r, y + r], fill=255)
    return paint(canvas, mask, color)


def quad_bezier(p0, p1, p2, steps=80):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t ** 2 * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t ** 2 * p2[1]
        pts.append((x, y))
    return pts


def downsample(image, size=SIZE):
    return image.resize((size, size), Image.LANCZOS)


# --------------------------------------------------------------------------- the face

def draw_doraemon(canvas, palette):
    # Head
    head = ellipse_mask(512, 437, 385, 322)
    canvas = shadow(canvas, head, dy=26, blur=40, opacity=palette["head_shadow"])
    canvas = paint(canvas, head, gradient((0, 115, 0, 759), palette["head_top"], palette["head_bottom"], 90))
    gloss_area = ellipse_mask(360, 235, 290, 150)
    canvas = glow(canvas, gloss_area, head, opacity=0.24, blur=70)

    # Face
    face = ellipse_mask(512, 508, 296, 236)
    canvas = paint(canvas, face, gradient((0, 272, 0, 744), palette["face_top"], palette["face_bottom"], 90))

    # Eyes
    for cx in (440, 584):
        eye = ellipse_mask(cx, 308, 77, 95)
        ring = ellipse_mask(cx, 308, 77 + 5, 95 + 5)
        canvas = paint(canvas, ring, NAVY)
        canvas = paint(canvas, eye, (255, 255, 255))
    for cx, side in ((474, 1), (550, -1)):
        pupil = ellipse_mask(cx, 332, 19, 27)
        canvas = paint(canvas, pupil, NAVY)
        spark = ellipse_mask(cx - 6 * side, 320, 7, 8)
        canvas = paint(canvas, spark, (255, 255, 255))

    # Nose
    nose = ellipse_mask(512, 448, 47, 47)
    canvas = shadow(canvas, nose, dy=8, blur=10, opacity=0.25, color=(120, 10, 0))
    canvas = paint(canvas, nose, gradient((0, 401, 0, 495), hexrgb("#FF6F5E"), hexrgb("#D5271B"), 90))
    canvas = paint(canvas, ellipse_mask(496, 430, 15, 10), (255, 255, 255, 190))

    # Mouth: a line down from the nose into a wide smile
    smile = quad_bezier((330, 598), (512, 746), (694, 598))
    canvas = stroke_path([(512, 494), (512, 672)], 9, NAVY, canvas)
    canvas = stroke_path(smile, 9, NAVY, canvas)

    # Whiskers
    for sign in (-1, 1):
        for (x0, y0, x1, y1) in ((372, 452, 172, 412), (368, 506, 160, 506), (372, 560, 172, 600)):
            canvas = stroke_path([(512 + sign * (512 - x0), y0), (512 + sign * (512 - x1), y1)], 8, NAVY, canvas)

    # Collar
    collar = pill_mask(256, 748, 768, 812, 32)
    canvas = shadow(canvas, collar, dy=14, blur=16, opacity=0.30, color=(90, 8, 0))
    canvas = paint(canvas, collar, gradient((0, 748, 0, 812), hexrgb("#FF675A"), hexrgb("#D42A1E"), 90))
    shine = pill_mask(290, 756, 734, 770, 7)
    canvas = paint(canvas, shine, (255, 255, 255, 90))

    # Bell
    ring_outer = ellipse_mask(512, 808, 17, 17)
    ring_inner = ellipse_mask(512, 808, 8, 8)
    canvas = paint(canvas, ring_outer, hexrgb("#C98A00"))
    canvas = paint(canvas, ring_inner, hexrgb("#F6B800"))  # keeps the ring visible against the collar
    bell = ellipse_mask(512, 866, 64, 64)
    canvas = shadow(canvas, bell, dy=10, blur=12, opacity=0.30, color=(70, 40, 0))
    canvas = paint(canvas, bell, gradient((448, 802, 576, 930), hexrgb("#FFE36B"), hexrgb("#F0A100"), 70))
    canvas = glow(canvas, ellipse_mask(486, 838, 30, 22), bell, opacity=0.75, blur=14)
    band = pill_mask(452, 868, 572, 878, 5)
    canvas = paint(canvas, band, hexrgb("#D98E00"))
    canvas = paint(canvas, ellipse_mask(512, 895, 11, 11), hexrgb("#6B3F00"))
    canvas = paint(canvas, pill_mask(506, 895, 518, 926, 6), hexrgb("#6B3F00"))
    return canvas


PALETTES = {
    "light": dict(
        bg_top=hexrgb("#F6FBFF"), bg_bottom=hexrgb("#CFE8FF"),
        head_top=hexrgb("#3CC4FB"), head_bottom=hexrgb("#0A8EDB"),
        face_top=hexrgb("#FFFFFF"), face_bottom=hexrgb("#E8F3FB"),
        head_shadow=0.30,
    ),
    "dark": dict(
        bg_top=hexrgb("#16386F"), bg_bottom=hexrgb("#050D22"),
        head_top=hexrgb("#33B6F0"), head_bottom=hexrgb("#0877C4"),
        face_top=hexrgb("#F7FBFE"), face_bottom=hexrgb("#DCEAF5"),
        head_shadow=0.45,
    ),
}


def render_app_icon(mode):
    palette = PALETTES[mode]
    canvas = gradient((0, 0, 1024, 1024), palette["bg_top"], palette["bg_bottom"], 60)
    canvas = draw_doraemon(canvas, palette)
    return downsample(canvas).convert("RGB")   # App Store icons must not have transparency


def render_tinted():
    gray = render_app_icon("dark").convert("L")
    # Stretch contrast so the system tint has a clear light/dark range to work with.
    gray = gray.point(lambda v: min(255, int(v * 1.12)))
    return gray.convert("RGB")


# --------------------------------------------------------------------------- the action glyph

def star_points(cx, cy, outer, inner):
    pts = []
    for i in range(8):
        angle = math.radians(-90 + i * 45)
        r = outer if i % 2 == 0 else inner
        pts.append((cx + r * math.cos(angle), cy + r * math.sin(angle)))
    return pts


def render_action_glyph(size):
    """A magic wand with sparkles: black on transparent, used by iOS as a template image."""
    scale = 8
    big = size * scale
    unit = big / 1024
    mask = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(mask)

    def pt(x, y):
        return (x * unit, y * unit)

    # Wand body
    width = 78 * unit
    start, end = pt(196, 842), pt(556, 482)
    draw.line([start, end], fill=255, width=int(width))
    for cx, cy in (start, end):
        draw.ellipse([cx - width / 2, cy - width / 2, cx + width / 2, cy + width / 2], fill=255)

    # Sparkles
    draw.polygon([pt(*p) for p in star_points(690, 342, 250, 62)], fill=255)
    draw.polygon([pt(*p) for p in star_points(318, 232, 112, 28)], fill=255)
    draw.polygon([pt(*p) for p in star_points(826, 742, 92, 23)], fill=255)

    mask = mask.resize((size, size), Image.LANCZOS)
    glyph = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    glyph.putalpha(mask)
    return glyph


# --------------------------------------------------------------------------- writing assets

def write_json(path, payload):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--preview", metavar="DIR", help="also write preview images to DIR")
    args = parser.parse_args()

    repo = Path(__file__).resolve().parent.parent
    app_icons = repo / "DoraemonApp/Resources/Assets.xcassets/AppIcon.appiconset"
    polish_assets = repo / "DoraemonPolish/Assets.xcassets"
    action_set = polish_assets / "ActionIcon.imageset"

    light, dark, tinted = render_app_icon("light"), render_app_icon("dark"), render_tinted()
    app_icons.mkdir(parents=True, exist_ok=True)
    light.save(app_icons / "AppIcon.png")
    dark.save(app_icons / "AppIcon-Dark.png")
    tinted.save(app_icons / "AppIcon-Tinted.png")
    write_json(app_icons / "Contents.json", {
        "images": [
            {"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            {"appearances": [{"appearance": "luminosity", "value": "dark"}],
             "filename": "AppIcon-Dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
            {"appearances": [{"appearance": "luminosity", "value": "tinted"}],
             "filename": "AppIcon-Tinted.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        ],
        "info": {"author": "xcode", "version": 1},
    })

    action_set.mkdir(parents=True, exist_ok=True)
    for scale, name in ((1, "ActionIcon.png"), (2, "ActionIcon@2x.png"), (3, "ActionIcon@3x.png")):
        render_action_glyph(60 * scale).save(action_set / name)
    write_json(action_set / "Contents.json", {
        "images": [
            {"filename": "ActionIcon.png", "idiom": "universal", "scale": "1x"},
            {"filename": "ActionIcon@2x.png", "idiom": "universal", "scale": "2x"},
            {"filename": "ActionIcon@3x.png", "idiom": "universal", "scale": "3x"},
        ],
        "info": {"author": "xcode", "version": 1},
        "properties": {"template-rendering-intent": "template"},
    })
    write_json(polish_assets / "Contents.json", {"info": {"author": "xcode", "version": 1}})

    print("Wrote app icon (light, dark, tinted) and the Polish action glyph.")

    if args.preview:
        out = Path(args.preview)
        out.mkdir(parents=True, exist_ok=True)
        light.save(out / "preview-light.png")
        dark.save(out / "preview-dark.png")
        tinted.save(out / "preview-tinted.png")
        render_action_glyph(180).save(out / "preview-action-glyph.png")
        print(f"Previews in {out}")


if __name__ == "__main__":
    main()
