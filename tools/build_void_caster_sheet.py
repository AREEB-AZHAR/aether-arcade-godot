"""
Generates assets/sprites/enemy_void_caster_sheet.png (864x144, 6x1 frames of 144x144)
Hand-inked, 4x supersampled Astral Void Acolyte matching enemy_void_wraith & enemy_void_charger.
Facing LEFT natively (flip_x when ep.x < ppos.x).
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PROJ = r"C:\Users\areeb\Documents\My Games\2.5D game\new-game-project"
OUT_PATH = os.path.join(PROJ, "assets", "sprites", "enemy_void_caster_sheet.png")

SS = 4  # 4x supersampling for crisp inked painted look
CELL = 144
SC = CELL * SS  # 576


def poly_pts(pts, cx, cy, rot=0.0, sx=1.0, sy=1.0):
    ca, sa = math.cos(rot), math.sin(rot)
    out = []
    for x, y in pts:
        x *= sx
        y *= sy
        rx = x * ca - y * sa
        ry = x * sa + y * ca
        out.append((cx + rx, cy + ry))
    return out


def draw_outlined_poly(draw, pts, fill, outline=(14, 10, 26, 255), width=7):
    draw.polygon(pts, fill=fill)
    if width > 0 and len(pts) >= 3:
        draw.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


def draw_glow_circle(glow_layer, center, radius, core_rgba, mid_rgba):
    gd = ImageDraw.Draw(glow_layer)
    x, y = center
    r_outer = radius * 2.1
    gd.ellipse((x - r_outer, y - r_outer, x + r_outer, y + r_outer), fill=(mid_rgba[0], mid_rgba[1], mid_rgba[2], 70))
    r_mid = radius * 1.4
    gd.ellipse((x - r_mid, y - r_mid, x + r_mid, y + r_mid), fill=(mid_rgba[0], mid_rgba[1], mid_rgba[2], 140))
    gd.ellipse((x - radius, y - radius, x + radius, y + radius), fill=core_rgba)


def render_frame(frame_idx: int) -> Image.Image:
    # Pose parameters per frame:
    # 0: idle neutral, 1: idle hover high, 2: glide A, 3: glide B, 4: arcane cast, 5: hurt recoil
    poses = [
        {"dy": 0,   "tilt": -0.04, "staff_ang": -0.14, "staff_dx": -10, "staff_dy": -4,  "orb_r": 26, "tail_ph": 0.0,  "cast": 0.0, "hurt": False},
        {"dy": -22, "tilt": -0.02, "staff_ang": -0.08, "staff_dx": -6,  "staff_dy": -14, "orb_r": 30, "tail_ph": 1.1,  "cast": 0.15,"hurt": False},
        {"dy": -10, "tilt": -0.14, "staff_ang": -0.26, "staff_dx": -20, "staff_dy": -4,  "orb_r": 27, "tail_ph": 2.3,  "cast": 0.0, "hurt": False},
        {"dy": -18, "tilt": -0.11, "staff_ang": -0.20, "staff_dx": -14, "staff_dy": -10, "orb_r": 28, "tail_ph": 3.8,  "cast": 0.0, "hurt": False},
        {"dy": -14, "tilt": -0.20, "staff_ang": -0.62, "staff_dx": -56, "staff_dy": -24, "orb_r": 38, "tail_ph": 5.0,  "cast": 1.0, "hurt": False},
        {"dy": 8,   "tilt":  0.22, "staff_ang":  0.34, "staff_dx":  24, "staff_dy": 18,  "orb_r": 22, "tail_ph": 0.6,  "cast": 0.0, "hurt": True},
    ]
    p = poses[frame_idx]

    base = Image.new("RGBA", (SC, SC), (0, 0, 0, 0))
    glow = Image.new("RGBA", (SC, SC), (0, 0, 0, 0))
    d = ImageDraw.Draw(base)

    cx = SC * 0.54
    cy = SC * 0.50 + p["dy"]
    rot = p["tilt"]
    ink = (15, 10, 28, 255)
    tph = p["tail_ph"]

    # Soft cyan arcane aura under floating robes
    draw_glow_circle(glow, (cx, cy + 120), 46, (34, 211, 238, 120), (14, 116, 144, 70))

    # 1. Rear fluttering void energy ribbons (animated sinusoidal tails)
    for idx, (ox, length, col_a) in enumerate([(22, 130, (44, 30, 86, 255)), (-28, 115, (56, 36, 106, 255)), (54, 105, (38, 26, 74, 255))]):
        sway1 = math.sin(tph + idx * 1.4) * 28.0 + (26.0 if rot < -0.08 else (-24.0 if p["hurt"] else 0.0))
        sway2 = math.sin(tph + idx * 1.4 + 1.2) * 44.0 + (48.0 if rot < -0.08 else (-36.0 if p["hurt"] else 0.0))
        rib = [
            (ox - 14, 48),
            (ox + 16, 48),
            (ox + 12 + sway1, 48 + length * 0.52),
            (ox + 2 + sway2, 48 + length),
            (ox - 10 + sway1 * 0.8, 48 + length * 0.58),
        ]
        draw_outlined_poly(d, poly_pts(rib, cx, cy, rot), col_a, ink, width=7)
        # Glowing cyan rune tip
        tip_pts = poly_pts([
            (ox - 4 + sway1 * 0.7, 48 + length * 0.62),
            (ox + 6 + sway1 * 0.7, 48 + length * 0.62),
            (ox + 2 + sway2 * 0.92, 48 + length * 0.92),
        ], cx, cy, rot)
        d.polygon(tip_pts, fill=(34, 211, 238, 225))

    # 2. Main layered dark-indigo flowing robe body
    sway_hem = math.sin(tph) * 22.0 + (34.0 if rot < -0.08 else (-28.0 if p["hurt"] else 0.0))
    robe_outer = [
        (-54, -46), (52, -48),
        (82, 22), (96 + sway_hem * 0.6, 118),
        (54 + sway_hem * 0.8, 168), (18 + sway_hem * 0.5, 134),
        (-12 + sway_hem * 0.4, 174), (-48 + sway_hem * 0.3, 132),
        (-78 + sway_hem * 0.2, 152), (-76, 44),
    ]
    draw_outlined_poly(d, poly_pts(robe_outer, cx, cy, rot), (34, 24, 68, 255), ink, width=9)

    # Shaded bright indigo left-lit highlight drape (gives 3D volume)
    robe_hi = [
        (-48, -38), (-4, -36),
        (-8, 124), (-44 + sway_hem * 0.3, 122),
        (-68 + sway_hem * 0.2, 138), (-66, 42),
    ]
    d.polygon(poly_pts(robe_hi, cx, cy, rot), fill=(58, 42, 108, 255))

    # Deep shadow fold on right side
    robe_sh = [
        (16, -34), (48, -36),
        (74, 26), (84 + sway_hem * 0.6, 112),
        (52 + sway_hem * 0.75, 154), (24 + sway_hem * 0.45, 116),
    ]
    d.polygon(poly_pts(robe_sh, cx, cy, rot), fill=(22, 15, 46, 255))

    # Gilded center stole & arcane waist sigil
    stole = [(-18, -34), (16, -34), (24 + sway_hem * 0.25, 112), (0 + sway_hem * 0.3, 146), (-22 + sway_hem * 0.2, 110)]
    draw_outlined_poly(d, poly_pts(stole, cx, cy, rot), (46, 28, 92, 255), (217, 159, 54, 255), width=7)
    # Glowing cyan diamond runes down the stole
    for ry in (6, 46, 86):
        rx = sway_hem * (ry / 380.0)
        dm = poly_pts([(rx, ry - 11), (rx + 9, ry), (rx, ry + 11), (rx - 9, ry)], cx, cy, rot)
        d.polygon(dm, fill=(56, 232, 255, 255))

    # 3. Ornate Gilded Shoulder Mantle & Spiked Pauldrons
    mantle = [(-74, -44), (-22, -62), (26, -62), (76, -42), (62, -4), (0, 8), (-62, -4)]
    draw_outlined_poly(d, poly_pts(mantle, cx, cy, rot), (66, 46, 124, 255), ink, width=8)
    # Gold collar trim
    trim = [(-66, -34), (-18, -50), (22, -50), (68, -32), (56, -10), (0, 0), (-56, -10)]
    d.line(poly_pts(trim, cx, cy, rot), fill=(242, 198, 86, 255), width=8, joint="curve")

    # Left & right gilded pauldrons
    for side in (-1, 1):
        px = side * 66
        paul = [
            (px - side * 14, -56), (px + side * 26, -68),
            (px + side * 34, -36), (px + side * 12, -10),
            (px - side * 18, -22),
        ]
        draw_outlined_poly(d, poly_pts(paul, cx, cy, rot), (196, 144, 48, 255), ink, width=8)
        paul_hi = [(px - side * 6, -50), (px + side * 18, -58), (px + side * 22, -38), (px + side * 4, -24)]
        d.polygon(poly_pts(paul_hi, cx, cy, rot), fill=(249, 217, 118, 255))

    # 4. Pointed Twilight Hood & Deep Shadowed Visage with Glowing Cyan Astral Eyes
    hood_back = [
        (-56, -64), (-48, -138), (-10, -176), (44, -158), (68, -112),
        (56, -56), (0, -40),
    ]
    draw_outlined_poly(d, poly_pts(hood_back, cx, cy, rot), (46, 32, 92, 255), ink, width=9)
    # Hood highlight crest
    hood_hi = [(-44, -74), (-38, -132), (-8, -162), (24, -148), (-6, -124), (-22, -74)]
    d.polygon(poly_pts(hood_hi, cx, cy, rot), fill=(86, 62, 156, 255))
    # Gold hood border rim
    rim = [(-50, -64), (-44, -126), (-14, -152), (16, -126), (12, -62)]
    d.line(poly_pts(rim, cx, cy, rot), fill=(244, 200, 92, 255), width=7, joint="curve")

    # Void face cavity (facing left-3/4!)
    face = [(-44, -72), (-40, -122), (-14, -142), (10, -118), (6, -68), (-20, -56)]
    draw_outlined_poly(d, poly_pts(face, cx, cy, rot), (8, 5, 18, 255), ink, width=6)

    # Glowing twin cyan runes / slit eyes inside hood
    eye_l = poly_pts([(-35, -100), (-22, -104), (-24, -93), (-34, -94)], cx, cy, rot)
    eye_r = poly_pts([(-14, -101), (0, -98), (-2, -91), (-13, -93)], cx, cy, rot)
    brow_rune = poly_pts([(-20, -126), (-14, -116), (-20, -108), (-26, -116)], cx, cy, rot)
    d.polygon(eye_l, fill=(103, 232, 249, 255))
    d.polygon(eye_r, fill=(103, 232, 249, 255))
    d.polygon(brow_rune, fill=(192, 132, 252, 255))
    # Bright eye centers + glow
    el_c = poly_pts([(-28, -98)], cx, cy, rot)[0]
    er_c = poly_pts([(-7, -96)], cx, cy, rot)[0]
    draw_glow_circle(glow, el_c, 10, (224, 252, 255, 255), (34, 211, 238, 220))
    draw_glow_circle(glow, er_c, 9, (224, 252, 255, 255), (34, 211, 238, 220))

    # Floating gilded halo crown behind hood
    halo_pts = []
    for k in range(13):
        a = -math.pi * 0.92 + (k / 12.0) * math.pi * 1.12
        halo_pts.append((8 + math.cos(a) * 62, -120 + math.sin(a) * 58))
    d.line(poly_pts(halo_pts, cx, cy, rot), fill=(246, 206, 98, 235), width=6)

    # 5. Crescent Astral Staff & Orbiting Teal Energy Orb (in front left hand!)
    sx = cx - 96 + p["staff_dx"]
    sy = cy - 16 + p["staff_dy"]
    sa = p["staff_ang"]

    # Staff shaft (dark bronze + gold ferrules)
    shaft = [(-7, -118), (7, -118), (9, 132), (-9, 132)]
    draw_outlined_poly(d, poly_pts(shaft, sx, sy, sa), (138, 98, 42, 255), ink, width=7)
    shaft_hi = [(-3, -112), (2, -112), (3, 126), (-3, 126)]
    d.polygon(poly_pts(shaft_hi, sx, sy, sa), fill=(238, 198, 96, 255))

    # Staff gold crescent finial at top
    crescent = [
        (-12, -110), (-44, -124), (-58, -162), (-38, -202), (-14, -214),
        (-28, -184), (-26, -150), (-6, -134),
        (16, -142), (30, -176), (22, -206), (44, -188), (48, -146), (22, -116),
    ]
    draw_outlined_poly(d, poly_pts(crescent, sx, sy, sa), (224, 174, 62, 255), ink, width=7)
    # Inner bright highlight on crescent
    cres_hi = [(-36, -142), (-46, -168), (-34, -190), (-30, -164)]
    d.polygon(poly_pts(cres_hi, sx, sy, sa), fill=(255, 238, 162, 255))

    # Floating cyan astral orb cradled inside the crescent!
    orb_pos = poly_pts([(-6, -168)], sx, sy, sa)[0]
    orb_r = p["orb_r"]
    draw_glow_circle(
        glow,
        orb_pos,
        orb_r * (1.25 if p["cast"] > 0.5 else 1.0),
        (224, 253, 255, 255),
        (6, 182, 212, 235),
    )
    # Crisp orb body on base layer
    ox, oy = orb_pos
    d.ellipse((ox - orb_r, oy - orb_r, ox + orb_r, oy + orb_r), fill=(34, 211, 238, 255), outline=(165, 243, 252, 255), width=5)
    d.ellipse((ox - orb_r * 0.58, oy - orb_r * 0.58, ox + orb_r * 0.58, oy + orb_r * 0.58), fill=(236, 254, 255, 255))

    # On Cast Frame (4): radiant 4-point astral star flare + casting ring!
    if p["cast"] > 0.5:
        gd = ImageDraw.Draw(glow)
        rr = orb_r * 2.15
        gd.ellipse((ox - rr, oy - rr, ox + rr, oy + rr), outline=(103, 232, 249, 220), width=7)
        star = [
            (ox, oy - rr * 1.35), (ox + 16, oy - 16),
            (ox + rr * 1.35, oy), (ox + 16, oy + 16),
            (ox, oy + rr * 1.35), (ox - 16, oy + 16),
            (ox - rr * 1.35, oy), (ox - 16, oy - 16),
        ]
        d.polygon(star, fill=(224, 254, 255, 245))
        gd.polygon(star, fill=(56, 232, 255, 220))

    # 6. Draped Forearm & Armored Gauntlet gripping the staff
    hand_pos = poly_pts([(0, -18)], sx, sy, sa)[0]
    sh_pos = poly_pts([(-56, -24)], cx, cy, rot)[0]
    sleeve = [
        sh_pos,
        (sh_pos[0] - 8, sh_pos[1] + 46),
        (hand_pos[0] + 18, hand_pos[1] + 22),
        (hand_pos[0] + 6, hand_pos[1] - 18),
    ]
    draw_outlined_poly(d, sleeve, (48, 34, 96, 255), ink, width=8)
    hx, hy = hand_pos
    d.ellipse((hx - 20, hy - 18, hx + 20, hy + 18), fill=(214, 162, 54, 255), outline=ink, width=7)

    # Blur glow layer & composite underneath/over for rich luminous finish
    glow_soft = glow.filter(ImageFilter.GaussianBlur(radius=14))
    out = Image.alpha_composite(glow_soft, base)
    out = Image.alpha_composite(out, glow.filter(ImageFilter.GaussianBlur(radius=4)))

    # Crop to safe margin & Lanczos downsample to 144x144
    final = out.resize((CELL, CELL), Image.Resampling.LANCZOS)
    arr = np.array(final)
    arr[arr[:, :, 3] < 8, 3] = 0
    arr[arr[:, :, 3] == 0, :3] = 0
    return Image.fromarray(arr)


def main():
    sheet = Image.new("RGBA", (CELL * 6, CELL), (0, 0, 0, 0))
    for i in range(6):
        fr = render_frame(i)
        sheet.paste(fr, (i * CELL, 0), fr)
    arr = np.array(sheet)
    arr[arr[:, :, 3] == 0, :3] = 0
    dirty = int(((arr[:, :, 3] == 0) & (arr[:, :, :3].sum(axis=2) > 0)).sum())
    sheet = Image.fromarray(arr)
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    sheet.save(OUT_PATH, "PNG")
    print(f"BUILT {os.path.basename(OUT_PATH)}: size={sheet.size} cell=({CELL}x{CELL}) dirtyRGB={dirty}")


if __name__ == "__main__":
    main()
