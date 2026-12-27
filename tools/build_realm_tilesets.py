"""
Aether Arcade — Dedicated 256x64 (8x2 of 32x32) Pixel-Art Tile Atlas Builder
Generates crisp, multi-shaded modular tilesets matching tiles-runeslinger.png & tiles-siege.png for:
  - assets/art/tiles-abyssal.png    (Sunken Cathedral Trench)
  - assets/art/tiles-cinder.png     (Ironworks Rail-Yard)
  - assets/art/tiles-riftblade.png  (Moonlit Shrine Bridge & Torii District)
  - assets/art/tiles-astral.png     (Starlight Observatory Sanctum)

Row 0 (0..7): Floor A, Floor B/Accent, Wall Body, Wall Top Cap, Bridge/Rail Deck, Hazard/Curb, Bastion Cap, Floor Detail
Row 1 (0..3): Transparent 32x32 pixel-art props (mines/barrels/lanterns/braziers/vents/pedestals/posts)
"""

import os
import math
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "art")
T = 32


def rgba(hex_str: str, a: int = 255) -> tuple:
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def new_atlas() -> Image.Image:
    return Image.new("RGBA", (T * 8, T * 2), (0, 0, 0, 0))


def tile_origin(col: int, row: int) -> tuple:
    return (col * T, row * T)


def fill_noisy_stone(img: Image.Image, col: int, row: int, base: tuple, dark: tuple, light: tuple, seed: int, bricks: bool = False, mortar: tuple = None, accent: tuple = None) -> None:
    ox, oy = tile_origin(col, row)
    rng = np.random.default_rng(seed)
    px = img.load()
    for y in range(T):
        for x in range(T):
            v = rng.random()
            c = base
            if v < 0.14:
                c = dark
            elif v > 0.88:
                c = light
            px[ox + x, oy + y] = c
    if bricks:
        m = mortar if mortar else dark
        for y in (0, 16):
            for x in range(T):
                px[ox + x, oy + y] = m
                if y + 1 < T:
                    px[ox + x, oy + y + 1] = light
        for x in (0, 16):
            for y in range(1, 16):
                px[ox + x, oy + y] = m
                if x + 1 < T:
                    px[ox + x + 1, oy + y] = light
        for x in (8, 24):
            for y in range(17, T):
                px[ox + x, oy + y] = m
                if x + 1 < T:
                    px[ox + x + 1, oy + y] = light
    if accent is not None:
        # Subtle glowing cracks / moss flecks
        for _ in range(7):
            ax = int(rng.integers(2, T - 3))
            ay = int(rng.integers(2, T - 3))
            px[ox + ax, oy + ay] = accent
            px[ox + ax + 1, oy + ay] = accent


def draw_wall_body(img: Image.Image, col: int, row: int, base: tuple, dark: tuple, light: tuple, mortar: tuple, rivet: tuple = None, seed: int = 10) -> None:
    ox, oy = tile_origin(col, row)
    fill_noisy_stone(img, col, row, base, dark, light, seed, bricks=True, mortar=mortar)
    px = img.load()
    # Lower shadow gradient for grounded depth
    for y in range(T - 5, T):
        for x in range(T):
            r, g, b, a = px[ox + x, oy + y]
            f = 0.72 if y >= T - 2 else 0.86
            px[ox + x, oy + y] = (int(r * f), int(g * f), int(b * f), a)
    if rivet is not None:
        for rx, ry in [(3, 3), (13, 3), (19, 3), (29, 3), (11, 19), (27, 19)]:
            px[ox + rx, oy + ry] = rivet


def draw_wall_cap(img: Image.Image, col: int, row: int, top: tuple, hi: tuple, edge: tuple, dark: tuple, trim: tuple = None, seed: int = 20) -> None:
    ox, oy = tile_origin(col, row)
    fill_noisy_stone(img, col, row, top, dark, hi, seed, bricks=False)
    d = ImageDraw.Draw(img)
    d.rectangle([ox, oy, ox + T - 1, oy + 2], fill=hi)
    d.rectangle([ox, oy + T - 5, ox + T - 1, oy + T - 1], fill=edge)
    d.line([ox, oy + T - 6, ox + T - 1, oy + T - 6], fill=hi)
    if trim is not None:
        d.line([ox, oy + 5, ox + T - 1, oy + 5], fill=trim)
    for x in (0, 16):
        d.line([ox + x, oy + 3, ox + x, oy + T - 7], fill=dark)


def draw_bastion_cap(img: Image.Image, col: int, row: int, body: tuple, hi: tuple, dark: tuple, rim: tuple, core: tuple) -> None:
    ox, oy = tile_origin(col, row)
    d = ImageDraw.Draw(img)
    d.rectangle([ox, oy, ox + T - 1, oy + T - 1], fill=dark)
    d.rectangle([ox + 2, oy + 2, ox + T - 3, oy + T - 3], fill=body)
    d.rectangle([ox + 3, oy + 3, ox + T - 4, oy + 5], fill=hi)
    d.rectangle([ox + 3, oy + 3, ox + 5, oy + T - 4], fill=hi)
    d.rectangle([ox + 6, oy + 6, ox + T - 7, oy + T - 7], outline=rim, width=2)
    d.rectangle([ox + 12, oy + 12, ox + 19, oy + 19], fill=core)
    for rx, ry in [(4, 4), (27, 4), (4, 27), (27, 27)]:
        d.rectangle([ox + rx - 1, oy + ry - 1, ox + rx + 1, oy + ry + 1], fill=rim)


def build_abyssal() -> None:
    img = new_atlas()
    d = ImageDraw.Draw(img)
    # (0,0) Sunken cathedral flagstones
    fill_noisy_stone(img, 0, 0, rgba("#132332"), rgba("#0c1824"), rgba("#1e364a"), 101, bricks=True, mortar=rgba("#08111a"), accent=rgba("#14b8a6"))
    # (1,0) Bioluminescent mossy flagstones
    fill_noisy_stone(img, 1, 0, rgba("#122a33"), rgba("#0a1a22"), rgba("#1d3e49"), 102, bricks=True, mortar=rgba("#08141b"), accent=rgba("#2dd4bf"))
    # (2,0) Basalt cathedral wall body
    draw_wall_body(img, 2, 0, rgba("#1b2e3f"), rgba("#101e2b"), rgba("#2a455c"), rgba("#08121c"), rivet=rgba("#14b8a6"), seed=103)
    # (3,0) Basalt wall top cap with verdigris brass trim
    draw_wall_cap(img, 3, 0, rgba("#253e52"), rgba("#446c85"), rgba("#0c1824"), rgba("#162838"), trim=rgba("#14b8a6"), seed=104)
    # (4,0) Submerged brass-grate walkway
    ox, oy = tile_origin(4, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=rgba("#0d1d29"))
    for x in range(2, 32, 6):
        d.rectangle([ox + x, oy + 2, ox + x + 3, oy + 29], fill=rgba("#244354"))
    for y in (0, 14, 28):
        d.rectangle([ox, oy + y, ox + 31, oy + y + 3], fill=rgba("#3b6476"))
        d.line([ox, oy + y, ox + 31, oy + y], fill=rgba("#5eead4"))
    # (5,0) Trench drop-off rim
    fill_noisy_stone(img, 5, 0, rgba("#08121d"), rgba("#050b12"), rgba("#102436"), 105, bricks=False, accent=rgba("#0ea5e9"))
    d.rectangle([tile_origin(5, 0)[0], 0, tile_origin(5, 0)[0] + 31, 3], fill=rgba("#2dd4bf"))
    # (6,0) Carved basalt bastion pillar cap
    draw_bastion_cap(img, 6, 0, rgba("#20384b"), rgba("#395c75"), rgba("#0b1620"), rgba("#14b8a6"), rgba("#5eead4"))
    # (7,0) Floor bronze rune medallion
    fill_noisy_stone(img, 7, 0, rgba("#132332"), rgba("#0c1824"), rgba("#1e364a"), 107, bricks=False)
    ox, oy = tile_origin(7, 0)
    d.ellipse([ox + 4, oy + 4, ox + 27, oy + 27], outline=rgba("#14b8a6"), width=2)
    d.ellipse([ox + 10, oy + 10, ox + 21, oy + 21], outline=rgba("#5eead4"), width=1)
    d.rectangle([ox + 14, oy + 14, ox + 17, oy + 17], fill=rgba("#99f6e4"))

    # Row 1 props (transparent)
    # (0,1) Spiked naval sea-mine
    ox, oy = tile_origin(0, 1)
    for ang in range(0, 360, 45):
        r = math.radians(ang)
        d.line([ox + 16, oy + 16, ox + 16 + int(math.cos(r) * 14), oy + 16 + int(math.sin(r) * 14)], fill=rgba("#0f172a"), width=3)
        d.line([ox + 16, oy + 16, ox + 16 + int(math.cos(r) * 13), oy + 16 + int(math.sin(r) * 13)], fill=rgba("#64748b"), width=1)
    d.ellipse([ox + 6, oy + 6, ox + 25, oy + 25], fill=rgba("#1e293b"), outline=rgba("#090d14"), width=2)
    d.ellipse([ox + 9, oy + 9, ox + 21, oy + 21], fill=rgba("#334155"))
    d.ellipse([ox + 13, oy + 13, ox + 18, oy + 18], fill=rgba("#ef4444"))
    d.point([ox + 14, oy + 14], fill=rgba("#fde047"))
    # (1,1) Hydrothermal chimney vent
    ox, oy = tile_origin(1, 1)
    d.ellipse([ox + 3, oy + 6, ox + 28, oy + 29], fill=rgba("#0e1c26"), outline=rgba("#1e3a4c"), width=2)
    d.ellipse([ox + 8, oy + 11, ox + 23, oy + 24], fill=rgba("#061018"), outline=rgba("#14b8a6"), width=2)
    d.ellipse([ox + 12, oy + 14, ox + 19, oy + 20], fill=rgba("#2dd4bf"))
    # (2,1) Glowing coral cluster
    ox, oy = tile_origin(2, 1)
    for bx, by, bw, bh, c in [(7, 16, 6, 12, "#0d9488"), (14, 10, 6, 18, "#14b8a6"), (20, 15, 6, 13, "#a855f7")]:
        d.rounded_rectangle([ox + bx, oy + by, ox + bx + bw, oy + by + bh], radius=2, fill=rgba(c), outline=rgba("#08141c"))
    # (3,1) Brass lantern buoy
    ox, oy = tile_origin(3, 1)
    d.rectangle([ox + 12, oy + 6, ox + 19, oy + 26], fill=rgba("#78350f"), outline=rgba("#0f172a"))
    d.rectangle([ox + 10, oy + 10, ox + 21, oy + 20], fill=rgba("#14b8a6"), outline=rgba("#fde68a"))
    d.rectangle([ox + 13, oy + 13, ox + 18, oy + 17], fill=rgba("#e0f2fe"))

    img.save(os.path.join(OUT_DIR, "tiles-abyssal.png"))


def build_cinder() -> None:
    img = new_atlas()
    d = ImageDraw.Draw(img)
    # (0,0) Dark ironworks slag flagstones
    fill_noisy_stone(img, 0, 0, rgba("#1f191d"), rgba("#141013"), rgba("#2e262b"), 201, bricks=True, mortar=rgba("#0d0a0c"))
    # (1,0) Riveted iron grate catwalk
    ox, oy = tile_origin(1, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=rgba("#251e22"))
    for y in range(3, 30, 6):
        for x in range(3, 30, 6):
            d.rectangle([ox + x, oy + y, ox + x + 3, oy + y + 3], fill=rgba("#120d10"))
    d.rectangle([ox, oy, ox + 31, oy + 31], outline=rgba("#4b3e42"), width=2)
    for rx, ry in [(2, 2), (29, 2), (2, 29), (29, 29)]:
        d.point([ox + rx, oy + ry], fill=rgba("#fbbf24"))
    # (2,0) Heavy foundry blast-brick wall
    draw_wall_body(img, 2, 0, rgba("#332629"), rgba("#1e1518"), rgba("#4a383c"), rgba("#120b0d"), rivet=rgba("#f59e0b"), seed=203)
    # (3,0) Iron-plated wall cap with hazard amber line
    draw_wall_cap(img, 3, 0, rgba("#44363a"), rgba("#69555a"), rgba("#1a1214"), rgba("#2a2023"), trim=rgba("#f97316"), seed=204)
    # (4,0) Bolted steel rail-track deck (horizontal rails + wooden/iron sleepers)
    ox, oy = tile_origin(4, 0)
    fill_noisy_stone(img, 4, 0, rgba("#1c1518"), rgba("#120d0f"), rgba("#282024"), 205, bricks=False)
    for sx in (3, 19):
        d.rectangle([ox + sx, oy + 2, ox + sx + 8, oy + 29], fill=rgba("#3b2923"), outline=rgba("#180f0d"))
    for ry in (6, 23):
        d.rectangle([ox, oy + ry, ox + 31, oy + ry + 3], fill=rgba("#64748b"))
        d.line([ox, oy + ry, ox + 31, oy + ry], fill=rgba("#cbd5e1"))
        d.line([ox, oy + ry + 3, ox + 31, oy + ry + 3], fill=rgba("#1e293b"))
    # (5,0) Molten magma sluice tile
    fill_noisy_stone(img, 5, 0, rgba("#c2410c"), rgba("#7c2d12"), rgba("#f97316"), 206, bricks=False, accent=rgba("#fde047"))
    ox, oy = tile_origin(5, 0)
    d.line([ox + 2, oy + 9, ox + 14, oy + 12, ox + 29, oy + 8], fill=rgba("#fef08a"), width=2)
    d.line([ox + 1, oy + 23, ox + 18, oy + 21, ox + 30, oy + 25], fill=rgba("#fbbf24"), width=2)
    # (6,0) Iron anvil bastion pillar cap
    draw_bastion_cap(img, 6, 0, rgba("#3b3034"), rgba("#5e4d52"), rgba("#171113"), rgba("#f59e0b"), rgba("#f97316"))
    # (7,0) Iron bridge crossing grates with brass bolts
    ox, oy = tile_origin(7, 0)
    d.rectangle([ox, oy, ox + 31, oy + 31], fill=rgba("#33292d"))
    for y in range(2, 30, 5):
        d.line([ox + 2, oy + y, ox + 29, oy + y], fill=rgba("#1a1417"), width=2)
    d.rectangle([ox, oy, ox + 31, oy + 2], fill=rgba("#d97706"))
    d.rectangle([ox, oy + 29, ox + 31, oy + 31], fill=rgba("#d97706"))

    # Row 1 props (transparent)
    # (0,1) Pixel-art explosive slag barrel
    ox, oy = tile_origin(0, 1)
    d.ellipse([ox + 5, oy + 23, ox + 26, oy + 30], fill=(8, 4, 6, 130))
    d.rounded_rectangle([ox + 6, oy + 5, ox + 25, oy + 27], radius=4, fill=rgba("#991b1b"), outline=rgba("#180909"), width=2)
    d.rectangle([ox + 7, oy + 10, ox + 24, oy + 12], fill=rgba("#f59e0b"))
    d.rectangle([ox + 7, oy + 20, ox + 24, oy + 22], fill=rgba("#f59e0b"))
    d.ellipse([ox + 8, oy + 4, ox + 23, oy + 9], fill=rgba("#451a03"), outline=rgba("#fbbf24"))
    d.rectangle([ox + 13, oy + 14, ox + 18, oy + 18], fill=rgba("#fde047"))
    # (1,1) Foundry fire brazier
    ox, oy = tile_origin(1, 1)
    d.polygon([(ox + 7, oy + 26), (ox + 24, oy + 26), (ox + 27, oy + 14), (ox + 4, oy + 14)], fill=rgba("#374151"), outline=rgba("#0f172a"))
    d.ellipse([ox + 7, oy + 8, ox + 24, oy + 18], fill=rgba("#f97316"))
    d.ellipse([ox + 11, oy + 6, ox + 20, oy + 14], fill=rgba("#fde047"))
    # (2,1) Iron gear decal
    ox, oy = tile_origin(2, 1)
    d.ellipse([ox + 6, oy + 6, ox + 25, oy + 25], fill=rgba("#475569"), outline=rgba("#1e293b"), width=2)
    d.ellipse([ox + 12, oy + 12, ox + 19, oy + 19], fill=rgba("#0f172a"))
    # (3,1) Anvil block prop
    ox, oy = tile_origin(3, 1)
    d.rectangle([ox + 6, oy + 12, ox + 26, oy + 26], fill=rgba("#334155"), outline=rgba("#0f172a"), width=2)
    d.rectangle([ox + 4, oy + 8, ox + 28, oy + 14], fill=rgba("#64748b"), outline=rgba("#0f172a"))

    img.save(os.path.join(OUT_DIR, "tiles-cinder.png"))


def build_riftblade() -> None:
    img = new_atlas()
    d = ImageDraw.Draw(img)
    # (0,0) Wet moonlit cobblestone slabs
    fill_noisy_stone(img, 0, 0, rgba("#1a1426"), rgba("#110d1b"), rgba("#271f38"), 301, bricks=True, mortar=rgba("#0a0712"))
    # (1,0) Rain-glinted shrine tile accent
    fill_noisy_stone(img, 1, 0, rgba("#1e172e"), rgba("#120d1f"), rgba("#2f2445"), 302, bricks=True, mortar=rgba("#0b0714"), accent=rgba("#38bdf8"))
    # (2,0) Temple retaining wall masonry
    draw_wall_body(img, 2, 0, rgba("#251a33"), rgba("#150e20"), rgba("#37284a"), rgba("#0c0714"), seed=303)
    # (3,0) Carved vermilion-lacquer shrine curb cap
    draw_wall_cap(img, 3, 0, rgba("#3b1c36"), rgba("#702448"), rgba("#180a1c"), rgba("#241026"), trim=rgba("#ec4899"), seed=304)
    # (4,0) Dark cedar bridge deck planks
    ox, oy = tile_origin(4, 0)
    fill_noisy_stone(img, 4, 0, rgba("#221626"), rgba("#160e1a"), rgba("#312036"), 305, bricks=False)
    for x in (0, 8, 16, 24):
        d.line([ox + x, oy, ox + x, oy + 31], fill=rgba("#0d0812"))
        d.line([ox + x + 1, oy, ox + x + 1, oy + 31], fill=rgba("#3a2540"))
    # (5,0) Neon-lit stone curb edge
    ox, oy = tile_origin(5, 0)
    fill_noisy_stone(img, 5, 0, rgba("#241730"), rgba("#150d1e"), rgba("#342245"), 306, bricks=False)
    d.rectangle([ox, oy, ox + 31, oy + 3], fill=rgba("#ec4899"))
    d.line([ox, oy + 4, ox + 31, oy + 4], fill=rgba("#f9a8d4"))
    # (6,0) Stone guardian pedestal top
    draw_bastion_cap(img, 6, 0, rgba("#2c2238"), rgba("#463857"), rgba("#140e1c"), rgba("#a855f7"), rgba("#ec4899"))
    # (7,0) Recessed brass street drain grate
    ox, oy = tile_origin(7, 0)
    fill_noisy_stone(img, 7, 0, rgba("#1a1426"), rgba("#110d1b"), rgba("#271f38"), 307, bricks=False)
    d.rectangle([ox + 5, oy + 5, ox + 26, oy + 26], fill=rgba("#0a0812"), outline=rgba("#475569"), width=2)
    for y in range(8, 25, 4):
        d.line([ox + 7, oy + y, ox + 24, oy + y], fill=rgba("#334155"), width=2)

    # Row 1 props (transparent)
    # (0,1) Carved stone shrine lantern (toro)
    ox, oy = tile_origin(0, 1)
    d.rectangle([ox + 10, oy + 24, ox + 21, oy + 30], fill=rgba("#334155"), outline=rgba("#0f172a"))
    d.rectangle([ox + 13, oy + 16, ox + 18, oy + 24], fill=rgba("#475569"), outline=rgba("#0f172a"))
    d.rectangle([ox + 10, oy + 9, ox + 21, oy + 17], fill=rgba("#fde68a"), outline=rgba("#1e293b"))
    d.polygon([(ox + 6, oy + 10), (ox + 25, oy + 10), (ox + 16, oy + 3)], fill=rgba("#334155"), outline=rgba("#0f172a"))
    # (1,1) Hanging warm paper lantern
    ox, oy = tile_origin(1, 1)
    d.line([ox + 16, oy + 2, ox + 16, oy + 7], fill=rgba("#0f172a"), width=2)
    d.rounded_rectangle([ox + 9, oy + 7, ox + 22, oy + 25], radius=5, fill=rgba("#dc2626"), outline=rgba("#450a0a"), width=2)
    d.rectangle([ox + 11, oy + 11, ox + 20, oy + 20], fill=rgba("#fb923c"))
    d.rectangle([ox + 11, oy + 7, ox + 20, oy + 9], fill=rgba("#1e1b4b"))
    d.rectangle([ox + 11, oy + 23, ox + 20, oy + 25], fill=rgba("#1e1b4b"))
    # (2,1) Vermilion Torii pillar base
    ox, oy = tile_origin(2, 1)
    d.rectangle([ox + 8, oy + 4, ox + 23, oy + 28], fill=rgba("#be123c"), outline=rgba("#2a0715"), width=2)
    d.rectangle([ox + 6, oy + 24, ox + 25, oy + 30], fill=rgba("#1e1b2e"), outline=rgba("#090710"))
    # (3,1) Foreground bridge railing post
    ox, oy = tile_origin(3, 1)
    d.rectangle([ox + 11, oy + 8, ox + 20, oy + 31], fill=rgba("#2a1630"), outline=rgba("#0f0814"), width=2)
    d.rectangle([ox + 9, oy + 6, ox + 22, oy + 11], fill=rgba("#ec4899"), outline=rgba("#3b0724"))

    img.save(os.path.join(OUT_DIR, "tiles-riftblade.png"))


def build_astral() -> None:
    img = new_atlas()
    d = ImageDraw.Draw(img)
    # (0,0) Midnight celestial marble plaza
    fill_noisy_stone(img, 0, 0, rgba("#141830"), rgba("#0c0f22"), rgba("#202648"), 401, bricks=True, mortar=rgba("#080a18"))
    # (1,0) Gold-veined zodiac marble
    fill_noisy_stone(img, 1, 0, rgba("#181d38"), rgba("#0e1226"), rgba("#262d54"), 402, bricks=True, mortar=rgba("#0a0d1c"), accent=rgba("#eab308"))
    # (2,0) Ruined celestial marble wall body
    draw_wall_body(img, 2, 0, rgba("#252a4a"), rgba("#151930"), rgba("#38406b"), rgba("#0b0d1c"), rivet=rgba("#eab308"), seed=403)
    # (3,0) Gilded observatory cornice cap
    draw_wall_cap(img, 3, 0, rgba("#363d66"), rgba("#576196"), rgba("#12152a"), rgba("#1f2442"), trim=rgba("#eab308"), seed=404)
    # (4,0) Starlight bridge paving
    ox, oy = tile_origin(4, 0)
    fill_noisy_stone(img, 4, 0, rgba("#1a2040"), rgba("#10142b"), rgba("#28305c"), 405, bricks=False)
    d.rectangle([ox, oy, ox + 31, oy + 2], fill=rgba("#eab308"))
    d.rectangle([ox, oy + 29, ox + 31, oy + 31], fill=rgba("#eab308"))
    d.line([ox, oy + 15, ox + 31, oy + 15], fill=rgba("#38bdf8"))
    # (5,0) Astral border inlay
    ox, oy = tile_origin(5, 0)
    fill_noisy_stone(img, 5, 0, rgba("#111428"), rgba("#090b18"), rgba("#1b2040"), 406, bricks=False)
    d.rectangle([ox + 2, oy + 2, ox + 29, oy + 29], outline=rgba("#ca8a04"), width=2)
    # (6,0) Starlight obelisk pillar cap
    draw_bastion_cap(img, 6, 0, rgba("#282f52"), rgba("#465082"), rgba("#0f1224"), rgba("#eab308"), rgba("#38bdf8"))
    # (7,0) Zodiac floor mosaic tile
    fill_noisy_stone(img, 7, 0, rgba("#141830"), rgba("#0c0f22"), rgba("#202648"), 407, bricks=False)
    ox, oy = tile_origin(7, 0)
    d.polygon([(ox + 16, oy + 4), (ox + 28, oy + 16), (ox + 16, oy + 28), (ox + 4, oy + 16)], outline=rgba("#eab308"))
    d.ellipse([ox + 12, oy + 12, ox + 19, oy + 19], fill=rgba("#06b6d4"))

    # Row 1 props (transparent)
    # (0,1) Golden star brazier
    ox, oy = tile_origin(0, 1)
    d.polygon([(ox + 8, oy + 27), (ox + 23, oy + 27), (ox + 26, oy + 14), (ox + 5, oy + 14)], fill=rgba("#78350f"), outline=rgba("#1e1b4b"))
    d.ellipse([ox + 8, oy + 6, ox + 23, oy + 16], fill=rgba("#eab308"))
    d.ellipse([ox + 11, oy + 5, ox + 20, oy + 13], fill=rgba("#fef08a"))
    # (1,1) Ruined star obelisk
    ox, oy = tile_origin(1, 1)
    d.polygon([(ox + 10, oy + 29), (ox + 21, oy + 29), (ox + 19, oy + 7), (ox + 16, oy + 3), (ox + 12, oy + 7)], fill=rgba("#334155"), outline=rgba("#0f172a"))
    d.line([ox + 16, oy + 8, ox + 16, oy + 24], fill=rgba("#38bdf8"), width=2)
    # (2,1) Astrolabe sundial ring
    ox, oy = tile_origin(2, 1)
    d.ellipse([ox + 5, oy + 5, ox + 26, oy + 26], outline=rgba("#eab308"), width=2)
    d.line([ox + 16, oy + 4, ox + 16, oy + 27], fill=rgba("#fde047"))
    d.line([ox + 4, oy + 16, ox + 27, oy + 16], fill=rgba("#fde047"))
    # (3,1) Glowing sanctuary rune
    ox, oy = tile_origin(3, 1)
    d.ellipse([ox + 6, oy + 6, ox + 25, oy + 25], outline=rgba("#06b6d4"), width=2)
    d.ellipse([ox + 12, oy + 12, ox + 19, oy + 19], fill=rgba("#fde047"))

    img.save(os.path.join(OUT_DIR, "tiles-astral.png"))


def build_skyforge() -> None:
    img = new_atlas()
    d = ImageDraw.Draw(img)
    # (0,0) Brass-riveted sky-dock deck plating
    fill_noisy_stone(img, 0, 0, rgba("#24293d"), rgba("#171b2b"), rgba("#323a54"), 501, bricks=True, mortar=rgba("#0e111d"))
    ox, oy = tile_origin(0, 0)
    for rx, ry in [(4, 4), (27, 4), (4, 27), (27, 27)]:
        d.rectangle([ox + rx, oy + ry, ox + rx + 1, oy + ry + 1], fill=rgba("#d97706"))
    # (1,0) Copper gantry grate (aether vents)
    fill_noisy_stone(img, 1, 0, rgba("#2e241c"), rgba("#1c1510"), rgba("#4a3828"), 502, bricks=False)
    ox, oy = tile_origin(1, 0)
    for gx in range(4, 30, 6):
        d.rectangle([ox + gx, oy + 4, ox + gx + 2, oy + 27], fill=rgba("#0d1324"))
    d.rectangle([ox, oy, ox + 31, oy + 2], fill=rgba("#b45309"))
    d.rectangle([ox, oy + 29, ox + 31, oy + 31], fill=rgba("#b45309"))
    # (2,0) Armored brass bastion wall body
    draw_wall_body(img, 2, 0, rgba("#3b3026"), rgba("#211a14"), rgba("#5c4a38"), rgba("#120e0b"), rivet=rgba("#fbbf24"), seed=503)
    # (3,0) Gilded steel sky-dock parapet cap
    draw_wall_cap(img, 3, 0, rgba("#574636"), rgba("#876e54"), rgba("#1a140f"), rgba("#2b2119"), trim=rgba("#38bdf8"), seed=504)
    # (4,0) Slipstream conduit catwalk
    ox, oy = tile_origin(4, 0)
    fill_noisy_stone(img, 4, 0, rgba("#16233b"), rgba("#0e1729"), rgba("#223659"), 505, bricks=False)
    d.rectangle([ox, oy, ox + 31, oy + 2], fill=rgba("#f59e0b"))
    d.rectangle([ox, oy + 29, ox + 31, oy + 31], fill=rgba("#f59e0b"))
    d.rectangle([ox, oy + 13, ox + 31, oy + 18], fill=rgba("#0ea5e9"))
    d.line([ox, oy + 15, ox + 31, oy + 15], fill=rgba("#bae6fd"))
    # (5,0) Hazard landing deck stripe (clipped cleanly to 32x32)
    ox, oy = tile_origin(5, 0)
    haz = Image.new("RGBA", (T, T), rgba("#1e2438"))
    hd = ImageDraw.Draw(haz)
    for k in range(-32, 64, 12):
        hd.polygon([(k, 0), (k + 5, 0), (k - 10, 31), (k - 15, 31)], fill=rgba("#f59e0b"))
    hd.rectangle([0, 0, 31, 1], fill=rgba("#0e111d"))
    hd.rectangle([0, 30, 31, 31], fill=rgba("#0e111d"))
    img.paste(haz, (ox, oy))
    # (6,0) Brass bastion corner turret cap
    draw_bastion_cap(img, 6, 0, rgba("#47392c"), rgba("#786048"), rgba("#17120e"), rgba("#fbbf24"), rgba("#38bdf8"))
    # (7,0) Sky-Dock compass pad center
    fill_noisy_stone(img, 7, 0, rgba("#24293d"), rgba("#171b2b"), rgba("#323a54"), 507, bricks=False)
    ox, oy = tile_origin(7, 0)
    d.ellipse([ox + 4, oy + 4, ox + 27, oy + 27], outline=rgba("#fbbf24"), width=2)
    d.ellipse([ox + 11, oy + 11, ox + 20, oy + 20], fill=rgba("#38bdf8"))

    # Row 1 transparent props
    # (0,1) Explosive Aether Fuel Canister
    ox, oy = tile_origin(0, 1)
    d.rounded_rectangle([ox + 7, oy + 5, ox + 24, oy + 27], radius=4, fill=rgba("#0284c7"), outline=rgba("#082f49"), width=2)
    d.rectangle([ox + 9, oy + 12, ox + 22, oy + 19], fill=rgba("#fbbf24"))
    d.rectangle([ox + 12, oy + 14, ox + 19, oy + 17], fill=rgba("#e0f2fe"))
    d.rectangle([ox + 11, oy + 3, ox + 20, oy + 6], fill=rgba("#94a3b8"))
    # (1,1) Brass Wind-Vane Beacon
    ox, oy = tile_origin(1, 1)
    d.rectangle([ox + 13, oy + 10, ox + 18, oy + 28], fill=rgba("#78350f"), outline=rgba("#1c1917"))
    d.ellipse([ox + 9, oy + 4, ox + 22, oy + 16], fill=rgba("#38bdf8"), outline=rgba("#fbbf24"), width=2)
    d.ellipse([ox + 13, oy + 8, ox + 18, oy + 12], fill=rgba("#e0f2fe"))
    # (2,1) Riveted Mooring Bollard
    ox, oy = tile_origin(2, 1)
    d.ellipse([ox + 6, oy + 8, ox + 25, oy + 27], fill=rgba("#475569"), outline=rgba("#0f172a"), width=2)
    d.ellipse([ox + 10, oy + 11, ox + 21, oy + 22], fill=rgba("#d97706"), outline=rgba("#fef08a"))
    # (3,1) Aether Slipstream Booster Ring
    ox, oy = tile_origin(3, 1)
    d.ellipse([ox + 4, oy + 4, ox + 27, oy + 27], outline=rgba("#38bdf8"), width=3)
    d.polygon([(ox + 12, oy + 10), (ox + 22, oy + 16), (ox + 12, oy + 22)], fill=rgba("#fde047"))

    img.save(os.path.join(OUT_DIR, "tiles-skyforge.png"))


if __name__ == "__main__":
    build_abyssal()
    build_cinder()
    build_riftblade()
    build_astral()
    build_skyforge()
    for name in ("tiles-abyssal.png", "tiles-cinder.png", "tiles-riftblade.png", "tiles-astral.png", "tiles-skyforge.png"):
        p = os.path.join(OUT_DIR, name)
        im = Image.open(p)
        print(f"BUILT {name}: {im.size} ({os.path.getsize(p)} bytes)")
