"""One-shot bake of M16.3A manifest UI textures at fixed production resolutions."""
from __future__ import annotations

import math
import os
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
TABLETOP = ROOT / "assets" / "ui" / "tabletop"
SURFACES = ROOT / "assets" / "ui" / "surfaces"
SHOTS = ROOT / "tests" / "fixtures" / "screenshots"

PAL = {
    "felt_dark": (20, 31, 24),
    "felt_mid": (30, 48, 36),
    "felt_light": (38, 58, 44),
    "wood": (58, 42, 30),
    "wood_hi": (92, 72, 52),
    "brass": (110, 92, 62),
    "cream": (196, 184, 154),
    "paper": (168, 152, 126),
    "ink": (48, 40, 34),
    "tobacco": (92, 61, 46),
}


def _noise_layer(size: tuple[int, int], scale: float, alpha: int = 255) -> Image.Image:
    w, h = size
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(42)
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            n = rng.random()
            v = int(40 + n * 50)
            c = (v, v, v, int(alpha * (0.35 + n * 0.65)))
            px[x, y] = c
            if x + 1 < w:
                px[x + 1, y] = c
            if y + 1 < h:
                px[x, y + 1] = c
                if x + 1 < w:
                    px[x + 1, y + 1] = c
    return img.filter(ImageFilter.GaussianBlur(scale))


def bake_felt() -> None:
    size = 2048
    img = Image.new("RGBA", (size, size), (*PAL["felt_dark"], 255))
    px = img.load()
    cx, cy = size // 2, size // 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - cx, y - cy) / (size * 0.72)
            t = max(0.0, 1.0 - d)
            base = tuple(int(PAL["felt_dark"][i] * (1 - t) + PAL["felt_light"][i] * t) for i in range(3))
            px[x, y] = (*base, 255)
    noise = _noise_layer((size, size), 1.2, 90)
    img = ImageChops.multiply(img.convert("RGB"), noise.convert("RGB")).convert("RGBA")
    img = Image.alpha_composite(img, _noise_layer((size, size), 2.5, 35))
    img.save(TABLETOP / "table_felt_green_worn.png", "PNG")


def bake_center_glow() -> None:
    w, h = 1920, 1080
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = w // 2, h // 2 + 40
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - cx, y - cy) / 620.0
            a = int(max(0, (1.0 - d) ** 2) * 55)
            px[x, y] = (48, 72, 56, a)
    img.save(TABLETOP / "table_felt_center_glow.png", "PNG")


def bake_wear() -> None:
    size = 2048
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(7)
    for _ in range(140):
        x, y = rng.randint(0, size), rng.randint(0, size)
        r = rng.randint(8, 42)
        a = rng.randint(12, 38)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(20, 16, 12, a))
    for _ in range(80):
        x1, y1 = rng.randint(0, size), rng.randint(0, size)
        x2, y2 = x1 + rng.randint(-80, 80), y1 + rng.randint(-12, 12)
        d.line((x1, y1, x2, y2), fill=(30, 24, 18, rng.randint(10, 28)), width=rng.randint(1, 3))
    img = img.filter(ImageFilter.GaussianBlur(1.2))
    img.save(TABLETOP / "table_wear_scratches.png", "PNG")


def bake_wood() -> None:
    size = 2048
    rim = 28
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=18, fill=(*PAL["wood"], 255))
    inner = rim + 6
    d.rounded_rectangle(
        (inner, inner, size - 1 - inner, size - 1 - inner),
        radius=12,
        fill=(0, 0, 0, 0),
    )
    for i in range(rim):
        shade = int(70 + i * 2.2)
        d.rounded_rectangle(
            (i, i, size - 1 - i, size - 1 - i),
            radius=18 - i // 2,
            outline=(shade, shade - 12, shade - 22, 180),
            width=1,
        )
    wood_rgb = ImageChops.multiply(img.convert("RGB"), _noise_layer((size, size), 0.8, 70).convert("RGB"))
    img = wood_rgb.convert("RGBA")
    alpha = Image.new("L", (size, size), 0)
    ad = ImageDraw.Draw(alpha)
    ad.rounded_rectangle((0, 0, size - 1, size - 1), radius=18, fill=255)
    ad.rounded_rectangle((inner, inner, size - 1 - inner, size - 1 - inner), radius=12, fill=0)
    img.putalpha(alpha)
    img.save(TABLETOP / "table_wood_border.png", "PNG")


def bake_vignette() -> None:
    w, h = 1920, 1080
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            nx = min(x, w - x) / (w * 0.5)
            ny = min(y, h - y) / (h * 0.5)
            edge = min(nx, ny)
            a = int(max(0, (1.0 - edge) ** 1.8) * 150)
            px[x, y] = (0, 0, 0, a)
    img.save(TABLETOP / "table_vignette.png", "PNG")


def bake_recess_inset() -> None:
    w, h = 1024, 768
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = 48
    d.rounded_rectangle((m, m, w - m, h - m), radius=10, fill=(0, 0, 0, 0))
    for i in range(18):
        a = int(90 - i * 4.5)
        d.rounded_rectangle(
            (m - i, m - i, w - m + i, h - m + i),
            radius=10 + i,
            outline=(8, 12, 10, max(0, a)),
            width=1,
        )
    img.save(SURFACES / "surface_recess_inset.png", "PNG")


def bake_nameplate() -> None:
    w, h = 512, 128
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((4, 10, w - 5, h - 11), radius=8, fill=(36, 32, 26, 210))
    d.rounded_rectangle((4, 10, w - 5, h - 11), radius=8, outline=(*PAL["brass"], 120), width=2)
    d.line((20, 18, w - 20, 18), fill=(*PAL["brass"], 60), width=1)
    img.save(SURFACES / "surface_player_nameplate.png", "PNG")


def bake_header_brass() -> None:
    w, h = 1920, 64
    img = Image.new("RGBA", (w, h), (*PAL["wood"], 255))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(int(PAL["wood"][i] * (1 - t) + PAL["brass"][i] * t * 0.35) for i in range(3))
        d.line((0, y, w, y), fill=(*c, 255))
    d.line((0, h - 1, w, h - 1), fill=(*PAL["brass"], 90), width=1)
    img = ImageChops.multiply(img.convert("RGB"), _noise_layer((w, h), 0.6, 50).convert("RGB")).convert("RGBA")
    img.save(SURFACES / "surface_header_brass_dark.png", "PNG")


def bake_shadow_blob() -> None:
    img = Image.new("RGBA", (256, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((20, 30, 236, 110), fill=(0, 0, 0, 110))
    img = img.filter(ImageFilter.GaussianBlur(10))
    img.save(TABLETOP / "prop_shadow_blob.png", "PNG")


def _paste_shadowed(base: Image.Image, obj: Image.Image, xy: tuple[int, int]) -> None:
    shadow = Image.new("RGBA", obj.size, (0, 0, 0, 0))
    mask = obj.split()[3]
    sh = Image.new("RGBA", obj.size, (0, 0, 0, 90))
    shadow.paste(sh, (5, 7), mask)
    shadow = shadow.filter(ImageFilter.GaussianBlur(8))
    base.alpha_composite(shadow, (xy[0] - 2, xy[1] - 1))
    base.alpha_composite(obj, xy)


def bake_props() -> None:
    # cigarettes 384x256
    c = Image.new("RGBA", (384, 256), (0, 0, 0, 0))
    o = Image.new("RGBA", (220, 150), (0, 0, 0, 0))
    d = ImageDraw.Draw(o)
    d.rounded_rectangle((20, 30, 200, 120), radius=12, fill=PAL["tobacco"], outline=PAL["ink"])
    for i, x in enumerate((34, 70, 106, 142)):
        d.rounded_rectangle((x, 72, x + 24, 108), radius=4, fill=PAL["cream"])
        d.rectangle((x + 4, 72, x + 20, 82), fill=(200, 70, 55))
    _paste_shadowed(c, o, (82, 53))
    c.save(TABLETOP / "prop_cigarettes.png", "PNG")

    a = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
    o = Image.new("RGBA", (200, 200), (0, 0, 0, 0))
    d = ImageDraw.Draw(o)
    d.ellipse((30, 50, 170, 170), fill=(42, 46, 50), outline=PAL["brass"], width=3)
    d.ellipse((52, 72, 148, 148), fill=(28, 30, 34))
    for cx, cy in ((72, 98), (102, 112), (128, 96)):
        d.ellipse((cx, cy, cx + 14, cy + 20), fill=PAL["tobacco"])
    _paste_shadowed(a, o, (60, 60))
    a.save(TABLETOP / "prop_ashtray.png", "PNG")

    m = Image.new("RGBA", (448, 288), (0, 0, 0, 0))
    o = Image.new("RGBA", (300, 180), (0, 0, 0, 0))
    d = ImageDraw.Draw(o)
    for i in range(7):
        ox, oy = i * 5, i * 3
        d.rounded_rectangle((18 + ox, 24 + oy, 260 + ox, 130 + oy), radius=6, fill=(98, 112, 82), outline=PAL["ink"])
        d.line((28 + ox, 40 + oy, 250 + ox, 40 + oy), fill=PAL["brass"], width=1)
    _paste_shadowed(m, o, (74, 54))
    m.save(TABLETOP / "prop_money_stack.png", "PNG")

    r = Image.new("RGBA", (384, 512), (0, 0, 0, 0))
    o = Image.new("RGBA", (240, 320), (0, 0, 0, 0))
    d = ImageDraw.Draw(o)
    d.polygon([(28, 18), (210, 28), (220, 280), (18, 290)], fill=PAL["paper"], outline=PAL["ink"])
    for y in range(50, 220, 18):
        d.line((36, y, 200, y), fill=PAL["ink"], width=1)
    d.ellipse((140, 170, 200, 230), outline=(120, 70, 55, 100), width=4)
    o = o.rotate(-10, resample=Image.Resampling.BICUBIC, expand=True)
    _paste_shadowed(r, o, (72, 96))
    r.save(TABLETOP / "prop_receipt.png", "PNG")


def bake_safe_zone_mocks() -> None:
    for w, h in ((1280, 720), (1920, 1080)):
        img = Image.new("RGBA", (w, h), (*PAL["felt_mid"], 255))
        d = ImageDraw.Draw(img)
        margin = 6
        header_h = 40
        left_w = 256
        right_w = 256
        side_w = 255
        d.rectangle((margin, margin, w - margin, margin + header_h), outline=(255, 80, 80, 200), width=2)
        d.rectangle((margin, margin + header_h, margin + left_w, h - margin), outline=(255, 80, 80, 160), width=2)
        d.rectangle((w - margin - right_w, margin + header_h, w - margin, h - margin), outline=(255, 80, 80, 160), width=2)
        cx0 = margin + left_w + 6
        cx1 = w - margin - right_w - side_w - 12
        top_h = 308 if h >= 1080 else 176
        bot_y = h - margin - top_h
        d.rectangle((cx0, margin + header_h + 6, cx1, bot_y), outline=(255, 120, 80, 200), width=2)
        d.rectangle((cx0, bot_y, cx1, h - margin), outline=(255, 80, 80, 140), width=2)
        # safe prop corners
        d.ellipse((12, h - 130, 150, h - 20), outline=(80, 255, 120, 220), width=3)
        d.ellipse((w - 170, margin + header_h + 8, w - 12, margin + header_h + 200), outline=(80, 255, 120, 220), width=3)
        d.text((16, 12), f"SAFE-ZONE MOCK {w}x{h} red=forbidden green=props", fill=(255, 255, 255, 230))
        SHOTS.mkdir(parents=True, exist_ok=True)
        img.save(SHOTS / f"prop_safe_zone_mock_{w}x{h}.png", "PNG")


def main() -> None:
    TABLETOP.mkdir(parents=True, exist_ok=True)
    SURFACES.mkdir(parents=True, exist_ok=True)
    random.seed(0)
    bake_felt()
    bake_center_glow()
    bake_wear()
    bake_wood()
    bake_vignette()
    bake_recess_inset()
    bake_nameplate()
    bake_header_brass()
    bake_shadow_blob()
    bake_props()
    bake_safe_zone_mocks()
    print("M16.3A manifest assets baked.")


if __name__ == "__main__":
    main()
