"""
Star Wars: Wild Space — M6.2 AAA Ship, Cabin, Cockpit & Capital-Ship PBR Texture Generator.
Pure NumPy + Blender bpy.data.images (ZERO Pillow/external deps!).
Blends real CC0 Sozai PBR maps (Poly Haven & ambientCG — metal_plate, blue_metal_plate,
rusty_metal_grid, fabric_leather_02, MetalPlates001, Carpet004) with crisp Clone Wars /
Original Trilogy "Used Future" panel seams, rivets, scorch streaks, solar hex grids,
quilted padding, diamond-tufted leather, Corellian rug weave, cockpit instrument panels
(with emission), and 2K micro-greebled capital-ship hull + lit viewport emission maps!
Output: assets/textures/ships/
"""
import math
import os
import random
import bpy
import numpy as np

REPO_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
SOZAI_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\8ee55203-da51-4968-b965-55e71512d1a5\scratch\sozai"
OUT_DIR = os.path.join(REPO_ROOT, "assets", "textures", "ships")
os.makedirs(OUT_DIR, exist_ok=True)


def save_png(arr_rgb_u8, path):
    """Save HxWx3 uint8 array (top-to-bottom) as PNG via bpy.data.images."""
    h, w, _ = arr_rgb_u8.shape
    flipped = np.flipud(arr_rgb_u8)
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = flipped.astype(np.float32) / 255.0
    img = bpy.data.images.new("_tmp_save", width=w, height=h, alpha=False)
    img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def load_sozai_rgb(rel_path, size):
    full = os.path.join(SOZAI_DIR, rel_path)
    if not os.path.isfile(full):
        return None
    img = bpy.data.images.load(full, check_existing=False)
    img.colorspace_settings.name = 'Non-Color'
    w, h = img.size[0], img.size[1]
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    bpy.data.images.remove(img)
    arr = np.flipud(buf.reshape((h, w, 4))[..., :3])
    if w != size or h != size:
        # Nearest/bilinear fast resize via index grid
        yi = (np.linspace(0, h - 1, size)).astype(np.int32)
        xi = (np.linspace(0, w - 1, size)).astype(np.int32)
        arr = arr[yi[:, None], xi[None, :]]
    return np.clip(arr, 0.0, 1.0)


def box_blur(arr, r=2):
    out = arr.astype(np.float32).copy()
    for _ in range(r):
        out = (np.roll(out, 1, 0) + np.roll(out, -1, 0) + np.roll(out, 1, 1) + np.roll(out, -1, 1) + out * 4.0) / 8.0
    return out


def height_to_normal(h_arr, strength=2.6):
    dy = np.roll(h_arr, -1, axis=0) - np.roll(h_arr, 1, axis=0)
    dx = np.roll(h_arr, -1, axis=1) - np.roll(h_arr, 1, axis=1)
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h_arr)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    out = np.stack([(nx / ln) * 0.5 + 0.5, (ny / ln) * 0.5 + 0.5, (nz / ln) * 0.5 + 0.5], axis=-1)
    return (np.clip(out, 0.0, 1.0) * 255.0).astype(np.uint8)


def blend_normals(base_n_f, detail_n_u8, weight=0.68):
    bn = base_n_f * 2.0 - 1.0
    dn = detail_n_u8.astype(np.float32) / 255.0 * 2.0 - 1.0
    mix = bn * (1.0 - weight) + dn * weight
    ln = np.linalg.norm(mix, axis=-1, keepdims=True) + 1e-6
    return ((mix / ln * 0.5 + 0.5) * 255.0).clip(0, 255).astype(np.uint8)


def save_pbr(name, alb_u8, nrm_u8, ao_f, rough_f, metal_f, em_u8=None):
    save_png(alb_u8, os.path.join(OUT_DIR, f"{name}_albedo.png"))
    save_png(nrm_u8, os.path.join(OUT_DIR, f"{name}_normal.png"))
    orm = np.stack([
        np.clip(ao_f, 0.0, 1.0) * 255.0,
        np.clip(rough_f, 0.04, 1.0) * 255.0,
        np.clip(metal_f, 0.0, 1.0) * 255.0,
    ], axis=-1).astype(np.uint8)
    save_png(orm, os.path.join(OUT_DIR, f"{name}_orm.png"))
    if em_u8 is not None:
        save_png(em_u8, os.path.join(OUT_DIR, f"{name}_emission.png"))
    print("TEX_OK:", name, alb_u8.shape[0])


def fill_rect(arr, x0, y0, x1, y1, val):
    h, w = arr.shape[:2]
    x0c, x1c = max(0, int(x0)), min(w, int(x1))
    y0c, y1c = max(0, int(y0)), min(h, int(y1))
    if x1c > x0c and y1c > y0c:
        arr[y0c:y1c, x0c:x1c] = val


def stroke_rect(arr, x0, y0, x1, y1, val, thick=2):
    fill_rect(arr, x0, y0, x1, y0 + thick, val)
    fill_rect(arr, x0, y1 - thick, x1, y1, val)
    fill_rect(arr, x0, y0, x0 + thick, y1, val)
    fill_rect(arr, x1 - thick, y0, x1, y1, val)


def draw_circle(arr, cx, cy, r, val):
    h, w = arr.shape[:2]
    x0, x1 = max(0, int(cx - r)), min(w, int(cx + r + 1))
    y0, y1 = max(0, int(cy - r)), min(h, int(cy + r + 1))
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.ogrid[y0:y1, x0:x1]
    mask = (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r
    arr[y0:y1, x0:x1][mask] = val


def make_panel_grid(size, seed=1, gx=4, gy=4, sub_prob=0.58, rivet_step=36):
    rng = random.Random(seed)
    h_arr = np.full((size, size), 0.72, dtype=np.float32)
    ao_arr = np.full((size, size), 0.98, dtype=np.float32)
    scorch = np.zeros((size, size), dtype=np.float32)
    cw, ch = size // gx, size // gy
    rects = []
    for iy in range(gy):
        for ix in range(gx):
            x0, y0 = ix * cw, iy * ch
            if rng.random() < sub_prob:
                if rng.random() < 0.5:
                    mx = x0 + int(cw * rng.uniform(0.32, 0.68))
                    rects.extend([(x0, y0, mx, y0 + ch), (mx, y0, x0 + cw, y0 + ch)])
                else:
                    my = y0 + int(ch * rng.uniform(0.32, 0.68))
                    rects.extend([(x0, y0, x0 + cw, my), (x0, my, x0 + cw, y0 + ch)])
            else:
                rects.append((x0, y0, x0 + cw, y0 + ch))

    for (x0, y0, x1, y1) in rects:
        tone = rng.uniform(0.58, 0.88)
        fill_rect(h_arr, x0 + 3, y0 + 3, x1 - 3, y1 - 3, tone)
        stroke_rect(h_arr, x0, y0, x1, y1, 0.16, thick=3)
        stroke_rect(ao_arr, x0, y0, x1, y1, 0.44, thick=5)
        fill_rect(h_arr, x0 + 3, y0 + 3, x1 - 3, y0 + 5, min(1.0, tone + 0.12))
        fill_rect(h_arr, x0 + 3, y0 + 3, x0 + 5, y1 - 3, min(1.0, tone + 0.10))
        if rivet_step > 0 and (x1 - x0) > 60 and (y1 - y0) > 60:
            for rx in range(x0 + 16, x1 - 12, rivet_step):
                draw_circle(h_arr, rx, y0 + 10, 2.2, 0.34)
                draw_circle(h_arr, rx, y1 - 10, 2.2, 0.34)
            for ry in range(y0 + 16, y1 - 12, rivet_step):
                draw_circle(h_arr, x0 + 10, ry, 2.2, 0.34)
                draw_circle(h_arr, x1 - 10, ry, 2.2, 0.34)
        if rng.random() < 0.38:
            sx = rng.randint(x0 + 10, max(x0 + 12, x1 - 10))
            sy = rng.randint(y0 + 4, max(y0 + 8, y1 - 24))
            slen = rng.randint(24, min(140, max(28, y1 - sy)))
            fill_rect(scorch, sx - 2, sy, sx + rng.randint(2, 6), sy + slen, rng.uniform(0.30, 0.72))

    return box_blur(h_arr, 1), box_blur(ao_arr, 4), box_blur(scorch, 7)


def gen_hull(name, base_rgb, sozai_diff, sozai_nrm, seed, size=1024, metal_base=0.38, rough_base=0.52, chip_wear=0.0, gx=4, gy=4):
    h_arr, ao_arr, scorch = make_panel_grid(size, seed=seed, gx=gx, gy=gy)
    sd = load_sozai_rgb(sozai_diff, size)
    if sd is not None:
        luma = sd.mean(axis=-1, keepdims=True)
        detail = np.clip(0.76 + luma * 0.48, 0.56, 1.24)
    else:
        detail = np.ones((size, size, 1), dtype=np.float32)

    alb = np.asarray(base_rgb, dtype=np.float32)[None, None, :] * detail * (0.85 + h_arr[..., None] * 0.30)
    alb *= (0.48 + ao_arr[..., None] * 0.52)
    grime = np.array([0.16, 0.13, 0.11], dtype=np.float32)[None, None, :]
    alb = alb * (1.0 - scorch[..., None] * 0.60) + grime * (scorch[..., None] * 0.60)

    if chip_wear > 0.0:
        edge = np.clip((1.0 - ao_arr) * 2.2, 0.0, 1.0)
        chip = np.clip(edge * (detail[..., 0] > 0.94).astype(np.float32) * chip_wear * 2.1, 0.0, 1.0)[..., None]
        bare = np.array([0.64, 0.66, 0.70], dtype=np.float32)[None, None, :]
        alb = alb * (1.0 - chip) + bare * chip
        metal = np.clip(metal_base + chip[..., 0] * 0.48, 0.0, 1.0)
    else:
        metal = np.full((size, size), metal_base, dtype=np.float32)

    rough = np.clip(rough_base + scorch * 0.24 + (1.0 - detail[..., 0]) * 0.14, 0.16, 0.96)
    pnrm = height_to_normal(h_arr, 3.6)
    sn = load_sozai_rgb(sozai_nrm, size)
    nrm = blend_normals(sn, pnrm, 0.68) if sn is not None else pnrm
    save_pbr(name, (np.clip(alb, 0, 1) * 255).astype(np.uint8), nrm, ao_arr, rough, metal)


def gen_solar_hex_grid(size=1024):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    # Crisp tiled hexagonal solar silicon pattern using axial rounding
    s = 26.0
    u = xx / s
    v = yy / s
    q1 = (u % 1.5)
    # Simple honeycomb distance approximation for super-fast razor-crisp TIE panel grid
    ax = (u * 0.866) % 1.0
    ay = (v + ((np.floor(u * 0.866)) % 2.0) * 0.5) % 1.0
    border = (ax < 0.07) | (ax > 0.93) | (ay < 0.07) | (ay > 0.93) | (np.abs(ax - 0.5) + np.abs(ay - 0.5) > 0.88)
    busbar = (np.abs((ay * 4.0) % 1.0 - 0.5) < 0.04) & (~border)
    alb = np.zeros((size, size, 3), dtype=np.float32)
    alb[..., 0] = 0.045; alb[..., 1] = 0.060; alb[..., 2] = 0.088
    alb[busbar] = [0.11, 0.14, 0.19]
    alb[border] = [0.22, 0.26, 0.31]
    h_arr = np.where(border, 0.30, np.where(busbar, 0.62, 0.78)).astype(np.float32)
    ao = np.where(border, 0.55, 0.98).astype(np.float32)
    rough = np.where(border, 0.46, 0.22).astype(np.float32)
    metal = np.where(border, 0.82, 0.62).astype(np.float32)
    save_pbr("solar_hex_grid", (np.clip(alb, 0, 1) * 255).astype(np.uint8), height_to_normal(h_arr, 3.0), ao, rough, metal)


def gen_cabin_grated_floor(size=1024):
    sd = load_sozai_rgb("rusty_metal_grid/rusty_metal_grid_1k/rusty_metal_grid_diff_1k.jpg", size)
    base = sd if sd is not None else np.full((size, size, 3), 0.36, dtype=np.float32)
    h_arr = np.full((size, size), 0.86, dtype=np.float32)
    tile = 256
    for ty in range(0, size, tile):
        for tx in range(0, size, tile):
            stroke_rect(h_arr, tx, ty, tx + tile, ty + tile, 0.98, thick=18)
            for sy in range(ty + 28, ty + tile - 24, 18):
                for sx in range(tx + 24, tx + tile - 24, 42):
                    fill_rect(h_arr, sx, sy, sx + 28, sy + 8, 0.06)
    h_arr = box_blur(h_arr, 1)
    steel = np.array([0.62, 0.60, 0.58], dtype=np.float32)[None, None, :]
    alb = base * steel * 1.45 * (0.12 + 0.88 * h_arr[..., None])
    ao = np.clip(0.24 + h_arr * 0.76, 0.0, 1.0)
    rough = np.clip(0.38 + (1.0 - h_arr) * 0.45, 0.25, 0.94)
    metal = np.clip(0.78 * h_arr + 0.10, 0.0, 1.0)
    save_pbr("cabin_grated_floor", (np.clip(alb, 0, 1) * 255).astype(np.uint8), height_to_normal(h_arr, 4.5), ao, rough, metal)


def gen_cabin_padded_wall(size=1024):
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / float(size)
    px = np.sin(((xx * 6.0) % 1.0) * math.pi)
    py = np.sin(((yy * 8.0) % 1.0) * math.pi)
    pillow = np.power(np.clip(px * py, 0.0, 1.0), 0.34)
    rng_n = np.random.default_rng(42).normal(0.0, 0.02, (size, size)).astype(np.float32)
    h_arr = np.clip(pillow + rng_n, 0.0, 1.0)
    warm = np.array([0.84, 0.76, 0.60], dtype=np.float32)
    crease = np.array([0.32, 0.26, 0.20], dtype=np.float32)
    alb = crease[None, None, :] * (1.0 - pillow[..., None]) + warm[None, None, :] * pillow[..., None]
    save_pbr("cabin_padded_wall", (np.clip(alb, 0, 1) * 255).astype(np.uint8), height_to_normal(h_arr, 5.4), np.clip(0.42 + pillow * 0.58, 0, 1), np.clip(0.84 + (1.0 - pillow) * 0.12, 0.6, 0.96), np.zeros((size, size), np.float32))


def gen_cabin_tufted_leather(size=1024):
    sd = load_sozai_rgb("fabric_leather_02/fabric_leather_02_1k/fabric_leather_02_diff_1k.jpg", size)
    base = sd if sd is not None else np.full((size, size, 3), 0.48, dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / float(size)
    u = ((xx + yy) * 6.0) % 1.0
    v = ((xx - yy) * 6.0) % 1.0
    puff = np.power(np.clip(np.sin(u * math.pi) * np.sin(v * math.pi), 0.0, 1.0), 0.42)
    du = np.minimum(u, 1.0 - u); dv = np.minimum(v, 1.0 - v)
    btn = np.clip(1.0 - np.sqrt(du * du + dv * dv) * 9.5, 0.0, 1.0)
    h_arr = np.clip(puff * 0.9 + btn * 0.16, 0.0, 1.0)
    cognac = np.array([0.88, 0.44, 0.22], dtype=np.float32)[None, None, :]
    alb = base * cognac * 1.48 * (0.40 + puff[..., None] * 0.60) * (1.0 - btn[..., None] * 0.38)
    sn = load_sozai_rgb("fabric_leather_02/fabric_leather_02_1k/fabric_leather_02_nor_gl_1k.jpg", size)
    tn = height_to_normal(h_arr, 5.5)
    nrm = blend_normals(sn, tn, 0.72) if sn is not None else tn
    save_pbr("cabin_tufted_leather", (np.clip(alb, 0, 1) * 255).astype(np.uint8), nrm, np.clip(0.36 + puff * 0.64, 0, 1), np.clip(0.45 + (1.0 - puff) * 0.32, 0.32, 0.88), np.zeros((size, size), np.float32))


def gen_cabin_woven_rug(size=512):
    sd = load_sozai_rgb("Carpet004/Carpet004_1K-JPG/Carpet004_1K-JPG_Color.jpg", size)
    weave = sd.mean(axis=-1, keepdims=True) if sd is not None else np.full((size, size, 1), 0.72, dtype=np.float32)
    alb = np.zeros((size, size, 3), dtype=np.float32)
    alb[..., :] = [0.48, 0.24, 0.16]
    stroke_rect(alb, 14, 14, size - 14, size - 14, [0.15, 0.19, 0.25], thick=24)
    stroke_rect(alb, 42, 42, size - 42, size - 42, [0.76, 0.56, 0.32], thick=10)
    stroke_rect(alb, 64, 64, size - 64, size - 64, [0.14, 0.18, 0.24], thick=8)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    c = size * 0.5
    d = np.abs(xx - c) + np.abs(yy - c)
    alb[d < 155] = [0.17, 0.22, 0.29]
    alb[(d > 148) & (d < 158)] = [0.80, 0.60, 0.35]
    alb[d < 92] = [0.56, 0.26, 0.17]
    alb[(d > 86) & (d < 95)] = [0.86, 0.70, 0.46]
    alb[(xx - c) ** 2 + (yy - c) ** 2 < 32 ** 2] = [0.78, 0.58, 0.34]
    alb *= np.clip(0.72 + weave * 0.56, 0.45, 1.25)
    save_pbr("cabin_woven_rug", (np.clip(alb, 0, 1) * 255).astype(np.uint8), height_to_normal(weave[..., 0], 1.8), np.ones((size, size), np.float32), np.full((size, size), 0.94, np.float32), np.zeros((size, size), np.float32))


def gen_cockpit_console_panel(size=1024):
    sd = load_sozai_rgb("metal_plate/metal_plate_1k/metal_plate_diff_1k.jpg", size)
    base = (sd * 0.32 + 0.06) if sd is not None else np.full((size, size, 3), 0.14, dtype=np.float32)
    alb = np.clip(base, 0.0, 1.0).copy()
    em = np.zeros((size, size, 3), dtype=np.float32)
    h_arr = np.full((size, size), 0.58, dtype=np.float32)
    rng = random.Random(1980)

    for (x0, y0, x1, y1) in [(24, 24, 340, 480), (360, 24, 664, 480), (684, 24, 1000, 480),
                              (24, 500, 500, 1000), (520, 500, 1000, 1000)]:
        fill_rect(alb, x0, y0, x1, y1, [0.11, 0.12, 0.135])
        stroke_rect(alb, x0, y0, x1, y1, [0.28, 0.30, 0.33], thick=4)
        fill_rect(h_arr, x0, y0, x1, y1, 0.68)
        stroke_rect(h_arr, x0, y0, x1, y1, 0.32, thick=4)

    # Analog round dials (right panel)
    for gx, gy, gr, ncol in [(760, 155, 58, [1.0, 0.68, 0.24]), (910, 155, 58, [0.28, 0.88, 0.66]),
                             (760, 330, 54, [1.0, 0.34, 0.20]), (910, 330, 54, [0.34, 0.84, 1.0])]:
        draw_circle(alb, gx, gy, gr + 6, [0.42, 0.44, 0.47])
        draw_circle(alb, gx, gy, gr, [0.04, 0.055, 0.07])
        draw_circle(h_arr, gx, gy, gr + 6, 0.86)
        draw_circle(h_arr, gx, gy, gr, 0.26)
        for tk in range(11):
            ang = math.radians(140 + tk * 26)
            tx = int(gx + math.cos(ang) * (gr - 12))
            ty = int(gy + math.sin(ang) * (gr - 12))
            tc = ncol if tk >= 7 else [0.55, 0.62, 0.68]
            fill_rect(alb, tx - 3, ty - 3, tx + 3, ty + 3, tc)
            fill_rect(em, tx - 2, ty - 2, tx + 2, ty + 2, tc)
        nang = math.radians(rng.uniform(165, 345))
        for st in range(0, gr - 12, 2):
            nx = int(gx + math.cos(nang) * st)
            ny = int(gy + math.sin(nang) * st)
            fill_rect(alb, nx - 2, ny - 2, nx + 2, ny + 2, ncol)
            fill_rect(em, nx - 2, ny - 2, nx + 2, ny + 2, ncol)

    # Illuminated annunciator push-buttons
    pal = [[1.0, 0.68, 0.22], [0.28, 0.90, 0.44], [1.0, 0.26, 0.18], [0.26, 0.84, 1.0]]
    for bx in range(48, 310, 42):
        for by in range(56, 224, 34):
            lit = rng.random() < 0.72
            c = rng.choice(pal) if lit else [0.16, 0.17, 0.19]
            fill_rect(alb, bx, by, bx + 28, by + 20, c)
            fill_rect(h_arr, bx, by, bx + 28, by + 20, 0.84)
            if lit:
                fill_rect(em, bx + 3, by + 3, bx + 25, by + 17, c)

    # Rocker switches
    for row_y in (280, 370, 560, 680, 800):
        for sx in range(52, 470, 28):
            if row_y < 480 and sx > 315:
                continue
            fill_rect(alb, sx, row_y, sx + 18, row_y + 42, [0.22, 0.23, 0.25])
            stroke_rect(alb, sx, row_y, sx + 18, row_y + 42, [0.06, 0.06, 0.07], thick=2)
            fill_rect(h_arr, sx, row_y, sx + 18, row_y + 42, 0.90)
            if rng.random() < 0.28:
                c = rng.choice([[1.0, 0.68, 0.22], [0.28, 0.90, 0.44]])
                fill_rect(em, sx + 4, row_y + 6, sx + 14, row_y + 14, c)

    # Waveform oscilloscope monitor
    fill_rect(alb, 556, 548, 964, 796, [0.03, 0.09, 0.08])
    stroke_rect(alb, 552, 544, 968, 800, [0.36, 0.38, 0.42], thick=8)
    for gx in range(596, 944, 44):
        fill_rect(em, gx, 564, gx + 1, 780, [0.08, 0.34, 0.28])
    for gy in range(588, 780, 44):
        fill_rect(em, 572, gy, 948, gy + 1, [0.08, 0.34, 0.28])
    for x in range(572, 946, 3):
        wy = int(672 + math.sin((x - 560) * 0.045) * 46 + math.cos((x - 560) * 0.11) * 16)
        fill_rect(em, x, wy - 2, x + 3, wy + 2, [0.34, 0.96, 0.68])

    for i in range(6):
        by = 835 + i * 22
        bw = rng.randint(120, 360)
        fill_rect(em, 560, by, 560 + bw, by + 10, [0.96, 0.66, 0.22] if i < 4 else [1.0, 0.32, 0.18])

    save_pbr("cockpit_console_panel", (np.clip(alb, 0, 1) * 255).astype(np.uint8), height_to_normal(h_arr, 3.6), np.clip(0.55 + h_arr * 0.45, 0, 1), np.clip(0.38 + (1.0 - h_arr) * 0.36, 0.20, 0.85), np.full((size, size), 0.56, np.float32), (np.clip(em, 0, 1) * 255).astype(np.uint8))


def gen_capital_hull_greeble(size=2048):
    h_arr, ao_arr, scorch = make_panel_grid(size, seed=2027, gx=10, gy=10, sub_prob=0.72, rivet_step=0)
    sd = load_sozai_rgb("MetalPlates001/MetalPlates001_1K-JPG/MetalPlates001_1K-JPG_Color.jpg", size)
    detail = (sd.mean(axis=-1, keepdims=True) * 0.42 + 0.72) if sd is not None else np.ones((size, size, 1), dtype=np.float32)
    base_col = np.array([0.74, 0.75, 0.79], dtype=np.float32)[None, None, :]
    alb = base_col * detail * (0.82 + h_arr[..., None] * 0.34) * (0.50 + ao_arr[..., None] * 0.50)
    alb *= (1.0 - scorch[..., None] * 0.40)

    em = np.zeros((size, size, 3), dtype=np.float32)
    rng = random.Random(327)
    for row in range(44, size - 44, 52):
        if rng.random() < 0.40:
            continue
        x = rng.randint(20, 96)
        while x < size - 40:
            if rng.random() < 0.48:
                c = rng.choice([[1.0, 0.88, 0.62], [0.66, 0.90, 1.0], [1.0, 0.78, 0.48]])
                fill_rect(em, x, row, x + rng.randint(5, 11), row + 4, c)
                x += rng.randint(14, 28)
            else:
                x += rng.randint(28, 128)

    rough = np.clip(0.46 + (1.0 - detail[..., 0]) * 0.24 + scorch * 0.20, 0.26, 0.90)
    metal = np.full((size, size), 0.52, dtype=np.float32)
    save_pbr("capital_hull_greeble", (np.clip(alb, 0, 1) * 255).astype(np.uint8), height_to_normal(h_arr, 4.4), ao_arr, rough, metal, (np.clip(em, 0, 1) * 255).astype(np.uint8))


def main():
    gen_hull("hull_plated_ivory",    (0.84, 0.80, 0.72), "metal_plate/metal_plate_1k/metal_plate_diff_1k.jpg", "metal_plate/metal_plate_1k/metal_plate_nor_gl_1k.jpg", 101, metal_base=0.22, rough_base=0.56, chip_wear=0.0, gx=4, gy=4)
    gen_hull("hull_imperial_slate",  (0.56, 0.60, 0.66), "blue_metal_plate/blue_metal_plate_1k/blue_metal_plate_diff_1k.jpg", "blue_metal_plate/blue_metal_plate_1k/blue_metal_plate_nor_gl_1k.jpg", 202, metal_base=0.56, rough_base=0.44, chip_wear=0.22, gx=5, gy=5)
    gen_hull("hull_gunmetal_ribbed", (0.28, 0.30, 0.34), "MetalPlates001/MetalPlates001_1K-JPG/MetalPlates001_1K-JPG_Color.jpg", "MetalPlates001/MetalPlates001_1K-JPG/MetalPlates001_1K-JPG_NormalGL.jpg", 303, metal_base=0.76, rough_base=0.40, chip_wear=0.15, gx=6, gy=6)
    gen_hull("hull_painted_crimson", (0.72, 0.16, 0.13), "metal_plate/metal_plate_1k/metal_plate_diff_1k.jpg", "metal_plate/metal_plate_1k/metal_plate_nor_gl_1k.jpg", 404, metal_base=0.20, rough_base=0.54, chip_wear=0.55, gx=4, gy=4)
    gen_hull("hull_painted_cobalt",  (0.18, 0.42, 0.70), "blue_metal_plate/blue_metal_plate_1k/blue_metal_plate_diff_1k.jpg", "blue_metal_plate/blue_metal_plate_1k/blue_metal_plate_nor_gl_1k.jpg", 505, metal_base=0.22, rough_base=0.52, chip_wear=0.50, gx=4, gy=4)
    gen_hull("hull_painted_olive",   (0.35, 0.41, 0.28), "metal_plate/metal_plate_1k/metal_plate_diff_1k.jpg", "metal_plate/metal_plate_1k/metal_plate_nor_gl_1k.jpg", 606, metal_base=0.28, rough_base=0.58, chip_wear=0.60, gx=4, gy=4)
    gen_solar_hex_grid(1024)
    gen_cabin_grated_floor(1024)
    gen_cabin_padded_wall(1024)
    gen_cabin_tufted_leather(1024)
    gen_cabin_woven_rug(512)
    gen_cockpit_console_panel(1024)
    gen_capital_hull_greeble(2048)
    print("ALL_M62_SHIP_TEXTURES_DONE")


if __name__ == "__main__":
    main()
