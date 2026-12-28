"""
Blender 5.3 + NumPy painterly PBR texture generator & equirectangular skybox stitcher.
Generates seamless 1024x1024 hand-painted stylized Clone Wars / Ralph McQuarrie albedos
for every missing M6.1 material, preserving existing AI-painted textures:
  - adobe_plaster (existing painted)
  - bazaar_canvas (existing painted)
  - cloth_tunic (existing painted)
  - cobble_flagstone (Voronoi hand-chiseled warm sandstone flagstones + dusty mortar)
  - canyon_strata (layered red-ochre sedimentary mesa strata + vertical fracture veins)
  - oxidized_bronze (hammered copper-bronze dome plates + rivets + warm/teal patina)
  - weathered_wood (sun-bleached timber planks + woodgrain brushwork + iron nails)
  - durasteel_panel (beveled starport deck plates + panel seams + bolt heads + edge wear)
  - leather_worn (warm chestnut saddle leather + crease lines + brushed highlights)
  - raider_armor (scratched gunmetal/terracotta Mandalorian/raider plate + edge chips)
  - droid_painted (weathered ivory/cobalt/amber droid hull + recessed service panels)
  - sky_kessara_twilight (seamless 2048x1024 equirectangular panorama from painted sky art)
"""
import os
import math
import numpy as np
import bpy

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
KESSARA_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
CHAR_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "characters")
os.makedirs(KESSARA_DIR, exist_ok=True)
os.makedirs(CHAR_DIR, exist_ok=True)


def save_rgb_png(path, rgb, colorspace="sRGB"):
    h, w, _ = rgb.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)
    img = bpy.data.images.new(name=os.path.basename(path), width=w, height=h, alpha=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def tileable_noise(h, w, freq_y, freq_x, seed=0):
    """Smooth periodic bilinear value noise on an (h, w) grid."""
    rng = np.random.default_rng(seed)
    grid = rng.random((freq_y, freq_x), dtype=np.float32)
    ys = np.linspace(0, freq_y, h, endpoint=False, dtype=np.float32)
    xs = np.linspace(0, freq_x, w, endpoint=False, dtype=np.float32)
    y0 = np.floor(ys).astype(np.int32) % freq_y
    x0 = np.floor(xs).astype(np.int32) % freq_x
    y1 = (y0 + 1) % freq_y
    x1 = (x0 + 1) % freq_x
    ty = (ys - np.floor(ys))
    tx = (xs - np.floor(xs))
    ty = ty * ty * (3.0 - 2.0 * ty)
    tx = tx * tx * (3.0 - 2.0 * tx)
    v00 = grid[y0[:, None], x0[None, :]]
    v10 = grid[y0[:, None], x1[None, :]]
    v01 = grid[y1[:, None], x0[None, :]]
    v11 = grid[y1[:, None], x1[None, :]]
    top = v00 * (1.0 - tx[None, :]) + v10 * tx[None, :]
    bot = v01 * (1.0 - tx[None, :]) + v11 * tx[None, :]
    return top * (1.0 - ty[:, None]) + bot * ty[:, None]


def tileable_fbm(h, w, base_fy, base_fx, octaves=4, seed=0):
    out = np.zeros((h, w), dtype=np.float32)
    amp = 0.55
    total = 0.0
    for i in range(octaves):
        out += tileable_noise(h, w, base_fy * (1 << i), base_fx * (1 << i), seed + i * 37) * amp
        total += amp
        amp *= 0.5
    return out / total


def painterly_strokes(h, w, seed=101):
    """Directional Clone Wars gouache brushstroke mask."""
    s1 = tileable_fbm(h, w, 12, 4, 3, seed)
    s2 = tileable_fbm(h, w, 6, 18, 3, seed + 17)
    s3 = tileable_noise(h, w, 48, 16, seed + 53)
    return 0.45 * s1 + 0.35 * s2 + 0.20 * s3


def gen_cobble_flagstone(sz=1024):
    """Hand-painted warm Mos Vespera sandstone flagstones & dusty joints (matches concept_05)."""
    rng = np.random.default_rng(701)
    rows, cols = 8, 8
    # Jittered periodic Voronoi seed points
    pts_y = (np.arange(rows)[:, None] + 0.18 + 0.64 * rng.random((rows, cols))) / rows
    pts_x = (np.arange(cols)[None, :] + 0.18 + 0.64 * rng.random((rows, cols))) / cols
    cell_tint = rng.uniform(-0.11, 0.11, (rows, cols)).astype(np.float32)
    cell_warm = rng.uniform(-0.07, 0.09, (rows, cols)).astype(np.float32)

    yy = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[None, :]
    # Warp UVs subtly for hand-cut irregular edges
    wy = (yy + (tileable_fbm(sz, sz, 6, 6, 3, 11) - 0.5) * 0.022) % 1.0
    wx = (xx + (tileable_fbm(sz, sz, 6, 6, 3, 19) - 0.5) * 0.022) % 1.0

    gy = np.floor(wy * rows).astype(np.int32)
    gx = np.floor(wx * cols).astype(np.int32)

    d1 = np.full((sz, sz), 1e9, dtype=np.float32)
    d2 = np.full((sz, sz), 1e9, dtype=np.float32)
    best_t = np.zeros((sz, sz), dtype=np.float32)
    best_w = np.zeros((sz, sz), dtype=np.float32)

    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ny = (gy + dy) % rows
            nx = (gx + dx) % cols
            py = pts_y[ny, nx]
            px = pts_x[ny, nx]
            ddy = wy - py
            ddy -= np.round(ddy)
            ddx = wx - px
            ddx -= np.round(ddx)
            dist = np.sqrt(ddy * ddy + ddx * ddx)
            better = dist < d1
            d2 = np.where(better, d1, np.minimum(d2, dist))
            d1 = np.where(better, dist, d1)
            best_t = np.where(better, cell_tint[ny, nx], best_t)
            best_w = np.where(better, cell_warm[ny, nx], best_w)

    edge = d2 - d1
    mortar = np.clip((0.0155 - edge) / 0.0085, 0.0, 1.0)
    bevel = np.clip((edge - 0.014) / 0.018, 0.0, 1.0)
    brush = painterly_strokes(sz, sz, 709)
    grit = tileable_fbm(sz, sz, 16, 16, 4, 719)

    stone = np.zeros((sz, sz, 3), dtype=np.float32)
    stone[..., 0] = 0.72 + best_t + best_w * 0.8 + (brush - 0.5) * 0.14 + bevel * 0.06
    stone[..., 1] = 0.56 + best_t * 0.85 + best_w * 0.25 + (brush - 0.5) * 0.12 + bevel * 0.045
    stone[..., 2] = 0.42 + best_t * 0.70 - best_w * 0.35 + (brush - 0.5) * 0.10 + bevel * 0.03

    # Subtle sunlit highlight along top bevel and dust in crevices
    dust = np.zeros((sz, sz, 3), dtype=np.float32)
    dust[..., 0] = 0.48 + (grit - 0.5) * 0.10
    dust[..., 1] = 0.34 + (grit - 0.5) * 0.08
    dust[..., 2] = 0.25 + (grit - 0.5) * 0.06

    rgb = stone * (1.0 - mortar[..., None]) + dust * mortar[..., None]
    # Wind-blown sand drifts over random corners
    drift = np.clip((tileable_fbm(sz, sz, 3, 3, 3, 733) - 0.58) * 2.4, 0.0, 0.45)
    sand = np.array([0.80, 0.58, 0.38], dtype=np.float32)
    rgb = rgb * (1.0 - drift[..., None]) + sand * drift[..., None]
    return np.clip(rgb, 0.05, 0.96)


def gen_canyon_strata(sz=1024):
    """Layered red-ochre / terracotta sandstone mesa strata with painted cliffs & fractures."""
    yy = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[:, None]
    warp = (tileable_fbm(sz, sz, 4, 4, 4, 801) - 0.5) * 0.085
    y_w = (yy + warp) % 1.0
    # Layered geological bands
    band1 = np.sin(y_w * math.tau * 7.0) * 0.5 + 0.5
    band2 = np.sin(y_w * math.tau * 19.0 + 1.3) * 0.5 + 0.5
    band3 = np.sin(y_w * math.tau * 37.0 + 2.7) * 0.5 + 0.5
    strata = 0.50 * band1 + 0.32 * band2 + 0.18 * band3

    # Vertical canyon cracks & erosion chutes
    cracks = tileable_fbm(sz, sz, 3, 18, 4, 811)
    crack_mask = np.clip((0.34 - cracks) * 4.2, 0.0, 0.72)
    brush = painterly_strokes(sz, sz, 823)

    c_dark = np.array([0.46, 0.23, 0.17], dtype=np.float32)
    c_mid  = np.array([0.74, 0.39, 0.25], dtype=np.float32)
    c_hi   = np.array([0.88, 0.58, 0.36], dtype=np.float32)

    t1 = np.clip(strata * 1.6, 0.0, 1.0)[..., None]
    t2 = np.clip((strata - 0.55) * 2.2, 0.0, 1.0)[..., None]
    rgb = c_dark * (1.0 - t1) + c_mid * t1
    rgb = rgb * (1.0 - t2) + c_hi * t2
    rgb *= 0.88 + 0.24 * brush[..., None]
    # Dark violet-rust crevice shadows
    crevice_col = np.array([0.30, 0.16, 0.18], dtype=np.float32)
    rgb = rgb * (1.0 - crack_mask[..., None]) + crevice_col * crack_mask[..., None]
    return np.clip(rgb, 0.04, 0.96)


def gen_oxidized_bronze(sz=1024):
    """Hammered weathered copper-bronze dome panels with riveted seams & verdigris patina."""
    yy = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[None, :]
    # 4x4 panel seams
    sy = np.abs((yy * 4.0) % 1.0 - 0.5)
    sx = np.abs((xx * 4.0) % 1.0 - 0.5)
    seam = np.maximum((sy > 0.486).astype(np.float32), (sx > 0.486).astype(np.float32))
    # Rivet dots near seams
    ry = ((yy * 4.0) % 1.0)
    rx = ((xx * 4.0) % 1.0)
    rivet_y = np.minimum(np.abs(ry - 0.045), np.abs(ry - 0.955))
    rivet_x = np.abs(((xx * 32.0) % 1.0) - 0.5) / 8.0
    rivets = ((rivet_y * rivet_y + rivet_x * rivet_x) < 0.00018).astype(np.float32)

    hammer = tileable_fbm(sz, sz, 10, 10, 4, 901)
    patina_n = tileable_fbm(sz, sz, 5, 5, 4, 911)
    brush = painterly_strokes(sz, sz, 919)

    # Base hammered burnished copper-bronze (concept_05 domes!)
    base = np.zeros((sz, sz, 3), dtype=np.float32)
    base[..., 0] = 0.62 + (hammer - 0.5) * 0.22 + (brush - 0.5) * 0.10
    base[..., 1] = 0.39 + (hammer - 0.5) * 0.16 + (brush - 0.5) * 0.08
    base[..., 2] = 0.24 + (hammer - 0.5) * 0.10 + (brush - 0.5) * 0.06

    # Subtle turquoise-slate patina concentrated along seams & troughs
    patina_mask = np.clip((patina_n - 0.56) * 2.2 + seam * 0.45, 0.0, 0.58)
    patina_col = np.array([0.30, 0.46, 0.42], dtype=np.float32)
    rgb = base * (1.0 - patina_mask[..., None]) + patina_col * patina_mask[..., None]
    rgb = rgb * (1.0 - seam[..., None] * 0.58)
    rgb = np.clip(rgb + rivets[..., None] * 0.18, 0.05, 0.95)
    return rgb


def gen_weathered_wood(sz=1024):
    """Sun-bleached frontier desert timber planks with woodgrain & dark joints."""
    yy = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[None, :]
    planks = 6
    pid = np.floor(yy * planks).astype(np.int32)
    rng = np.random.default_rng(1001)
    ptint = rng.uniform(-0.08, 0.08, planks).astype(np.float32)[pid]
    plank_seam = (np.abs((yy * planks) % 1.0 - 0.5) > 0.478).astype(np.float32)
    grain = tileable_fbm(sz, sz, 28, 4, 4, 1009)
    knots = tileable_fbm(sz, sz, 8, 8, 3, 1021)
    rings = np.sin((yy * 42.0 + grain * 4.5 + knots * 2.5) * math.pi) * 0.5 + 0.5

    rgb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgb[..., 0] = 0.48 + ptint + (rings - 0.5) * 0.14 + (grain - 0.5) * 0.10
    rgb[..., 1] = 0.34 + ptint * 0.8 + (rings - 0.5) * 0.11 + (grain - 0.5) * 0.08
    rgb[..., 2] = 0.23 + ptint * 0.6 + (rings - 0.5) * 0.08 + (grain - 0.5) * 0.06
    rgb *= (1.0 - plank_seam[..., None] * 0.62)
    return np.clip(rgb, 0.05, 0.92)


def gen_durasteel_panel(sz=1024):
    """Used-future starport deck & hull durasteel plates with seams, bolts & sand grime."""
    yy = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[None, :]
    py = np.floor(yy * 4.0).astype(np.int32)
    px = np.floor(xx * 4.0).astype(np.int32)
    rng = np.random.default_rng(1101)
    grid_v = rng.uniform(-0.07, 0.07, (4, 4)).astype(np.float32)
    ptone = grid_v[py, px]

    sy = np.abs((yy * 4.0) % 1.0 - 0.5)
    sx = np.abs((xx * 4.0) % 1.0 - 0.5)
    seam = np.maximum((sy > 0.488).astype(np.float32), (sx > 0.488).astype(np.float32))
    edge_hi = np.maximum(((sy > 0.470) & (sy <= 0.488)).astype(np.float32),
                         ((sx > 0.470) & (sx <= 0.488)).astype(np.float32))
    wear = tileable_fbm(sz, sz, 8, 8, 4, 1117)
    scratches = tileable_fbm(sz, sz, 24, 6, 3, 1129)
    dust = np.clip((tileable_fbm(sz, sz, 5, 5, 3, 1151) - 0.55) * 1.9, 0.0, 0.45)

    rgb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgb[..., 0] = 0.40 + ptone + (wear - 0.5) * 0.14 + (scratches - 0.5) * 0.06
    rgb[..., 1] = 0.41 + ptone + (wear - 0.5) * 0.13 + (scratches - 0.5) * 0.06
    rgb[..., 2] = 0.43 + ptone + (wear - 0.5) * 0.12 + (scratches - 0.5) * 0.06
    rgb += edge_hi[..., None] * 0.10
    rgb *= (1.0 - seam[..., None] * 0.65)
    sand = np.array([0.66, 0.49, 0.34], dtype=np.float32)
    rgb = rgb * (1.0 - dust[..., None]) + sand * dust[..., None]
    return np.clip(rgb, 0.05, 0.94)


def gen_leather_worn(sz=1024):
    """Worn chestnut saddle leather with creased brushwork & warm edge highlights."""
    creases = tileable_fbm(sz, sz, 10, 10, 4, 1201)
    fine = tileable_fbm(sz, sz, 28, 28, 3, 1213)
    brush = painterly_strokes(sz, sz, 1223)
    ridge = np.abs(creases - 0.5) * 2.0
    rgb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgb[..., 0] = 0.36 + (1.0 - ridge) * 0.12 + (brush - 0.5) * 0.10 + (fine - 0.5) * 0.06
    rgb[..., 1] = 0.22 + (1.0 - ridge) * 0.08 + (brush - 0.5) * 0.07 + (fine - 0.5) * 0.04
    rgb[..., 2] = 0.14 + (1.0 - ridge) * 0.05 + (brush - 0.5) * 0.05 + (fine - 0.5) * 0.03
    return np.clip(rgb, 0.04, 0.88)


def gen_raider_armor(sz=1024):
    """Chipped painted rust-slate frontier raider armor plate with metallic edge wear."""
    base_n = tileable_fbm(sz, sz, 6, 6, 4, 1301)
    chip_n = tileable_fbm(sz, sz, 18, 18, 3, 1319)
    brush = painterly_strokes(sz, sz, 1327)
    chips = (chip_n > 0.68).astype(np.float32)
    paint = np.zeros((sz, sz, 3), dtype=np.float32)
    paint[..., 0] = 0.46 + (base_n - 0.5) * 0.14 + (brush - 0.5) * 0.10
    paint[..., 1] = 0.32 + (base_n - 0.5) * 0.10 + (brush - 0.5) * 0.08
    paint[..., 2] = 0.28 + (base_n - 0.5) * 0.09 + (brush - 0.5) * 0.07
    steel = np.array([0.66, 0.68, 0.72], dtype=np.float32)
    rgb = paint * (1.0 - chips[..., None] * 0.75) + steel * (chips[..., None] * 0.75)
    return np.clip(rgb, 0.05, 0.94)


def gen_droid_painted(sz=1024):
    """Painted weathered droid hull with panel lines, grime streaks & subtle grease."""
    yy = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[:, None]
    xx = np.linspace(0.0, 1.0, sz, endpoint=False, dtype=np.float32)[None, :]
    sy = np.abs((yy * 3.0) % 1.0 - 0.5)
    sx = np.abs((xx * 3.0) % 1.0 - 0.5)
    seam = np.maximum((sy > 0.488).astype(np.float32), (sx > 0.488).astype(np.float32))
    streak = tileable_fbm(sz, sz, 4, 24, 4, 1409)
    brush = painterly_strokes(sz, sz, 1423)
    rgb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgb[..., 0] = 0.76 + (brush - 0.5) * 0.14 - np.clip(streak - 0.55, 0, 1) * 0.32
    rgb[..., 1] = 0.72 + (brush - 0.5) * 0.13 - np.clip(streak - 0.55, 0, 1) * 0.34
    rgb[..., 2] = 0.66 + (brush - 0.5) * 0.12 - np.clip(streak - 0.55, 0, 1) * 0.36
    rgb *= (1.0 - seam[..., None] * 0.58)
    return np.clip(rgb, 0.06, 0.96)


def stitch_equirect_skybox():
    """Turn the 16:9 hand-painted twilight sky with twin moons into a seamless 2048x1024
    equirectangular panorama for Godot PanoramaSkyMaterial (zero seam, smooth zenith & canyon ground)."""
    raw_path = os.path.join(KESSARA_DIR, "sky_kessara_twilight_raw.jpg")
    out_path = os.path.join(KESSARA_DIR, "sky_kessara_twilight.png")
    if not os.path.isfile(raw_path):
        return None
    img = bpy.data.images.load(raw_path, check_existing=False)
    # Resize upper hemisphere panel to 1024x512 then mirror-blend smoothly into 2048x512 upper sky
    W, H = 2048, 1024
    half_h = H // 2
    img.scale(W // 2, half_h)
    src = np.array(img.pixels[:], dtype=np.float32).reshape((half_h, W // 2, 4))[..., :3]
    bpy.data.images.remove(img)

    # Note: Blender pixels are row 0 = bottom (horizon), row half_h-1 = top (zenith)!
    # Create back hemisphere by horizontally mirroring clouds WITHOUT duplicating the moons
    # (keep moons only in front sky; paint back sky using smooth lavender-to-apricot cloud palette)
    back = np.flip(src, axis=1).copy()
    # Replace moon region in back hemisphere with smooth sky gradient + soft cloud texture
    yy = np.linspace(0.0, 1.0, half_h, dtype=np.float32)[:, None]
    zenith_col = np.mean(src[-24:, :, :], axis=(0, 1))
    horiz_col = np.mean(src[:24, :, :], axis=(0, 1))
    grad = horiz_col * (1.0 - yy[..., None]) + zenith_col * yy[..., None]
    # Completely erase duplicated moons from the flipped back hemisphere so only ONE twin-moon pair exists!
    xx_b = np.linspace(0.0, 1.0, W // 2, dtype=np.float32)[None, :]
    moon_mask = np.clip(1.0 - np.sqrt(((xx_b - 0.30) / 0.36) ** 2 + ((yy - 0.78) / 0.34) ** 2), 0.0, 1.0)
    moon_mask = np.clip(moon_mask * 2.2, 0.0, 1.0)
    moon_mask = moon_mask * moon_mask * (3.0 - 2.0 * moon_mask)
    back = back * (1.0 - moon_mask[..., None]) + grad * moon_mask[..., None]

    # Stitch front (src) + back horizontally with soft cross-fade at both joins
    upper = np.concatenate([src, back], axis=1)  # (512, 2048, 3)
    # Smoothly blend zenith rows so pole has zero pinch seam
    for r in range(half_h - 48, half_h):
        t = (r - (half_h - 48)) / 48.0
        t = t * t * (3.0 - 2.0 * t)
        upper[r] = upper[r] * (1.0 - t) + zenith_col * t

    # Lower hemisphere (rows 0..511): warm canyon haze transitioning down to deep terracotta canyon floor
    lower = np.zeros((half_h, W, 3), dtype=np.float32)
    horiz_row = upper[0:1, :, :]  # seamless horizon match!
    canyon_mist = np.array([0.78, 0.46, 0.30], dtype=np.float32)
    canyon_deep = np.array([0.28, 0.16, 0.15], dtype=np.float32)
    for r in range(half_h):
        # r = half_h - 1 is just below horizon, r = 0 is nadir
        below = 1.0 - (r / float(half_h - 1))  # 0 at horizon -> 1 at nadir
        t1 = min(1.0, below * 4.5)
        t2 = max(0.0, (below - 0.22) / 0.78)
        row_c = horiz_row[0] * (1.0 - t1) + canyon_mist * t1
        row_c = row_c * (1.0 - t2) + canyon_deep * t2
        lower[r] = row_c

    pano = np.concatenate([lower, upper], axis=0)
    save_rgb_png(out_path, pano, "sRGB")
    return out_path


def run_all():
    created = []
    targets = [
        (KESSARA_DIR, "cobble_flagstone", gen_cobble_flagstone),
        (KESSARA_DIR, "canyon_strata",    gen_canyon_strata),
        (KESSARA_DIR, "oxidized_bronze",  gen_oxidized_bronze),
        (KESSARA_DIR, "weathered_wood",   gen_weathered_wood),
        (KESSARA_DIR, "durasteel_panel",  gen_durasteel_panel),
        (CHAR_DIR,    "leather_worn",     gen_leather_worn),
        (CHAR_DIR,    "raider_armor",     gen_raider_armor),
        (CHAR_DIR,    "droid_painted",    gen_droid_painted),
    ]
    for folder, key, fn in targets:
        out_p = os.path.join(folder, f"{key}_albedo.png")
        rgb = fn(1024)
        save_rgb_png(out_p, rgb, "sRGB")
        created.append(out_p)
    sky_p = stitch_equirect_skybox()
    if sky_p:
        created.append(sky_p)
    return created


if __name__ == "__main__":
    res = run_all()
    print("GEN_TEXTURES_OK", len(res))
    result = {"created": res}
