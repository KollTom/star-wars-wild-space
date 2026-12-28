"""
Generate crisp 1K character PBR texture sets blended from Sozai CC0-1.0 scans
(Poly Haven rough_linen, denim_fabric_02, fabric_leather_02, metal_plate, blue_metal_plate)
into assets/textures/characters/{cloth_tunic,leather_worn,raider_armor,droid_painted}_{albedo,normal,orm}.png.
Pure NumPy + bpy.data.images (no Pillow dependency).
"""
import os
import glob
import bpy
import numpy as np

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
SOZAI_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\8ee55203-da51-4968-b965-55e71512d1a5\scratch\sozai"
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "characters")
os.makedirs(OUT_DIR, exist_ok=True)
SIZE = 1024


def _find_tex(folder, token):
    hits = glob.glob(os.path.join(SOZAI_DIR, folder, "**", f"*{token}*"), recursive=True)
    for h in hits:
        if h.lower().endswith((".jpg", ".png", ".jpeg", ".webp")):
            return h
    return None


def _load_rgb(path, size=SIZE):
    if not path or not os.path.isfile(path):
        return None
    img = bpy.data.images.load(path, check_existing=False)
    img.scale(size, size)
    arr = np.array(img.pixels[:], dtype=np.float32).reshape((size, size, 4))[:, :, :3]
    bpy.data.images.remove(img)
    return arr


def _save_rgb(arr, out_path, colorspace="sRGB"):
    arr = np.clip(arr, 0.0, 1.0)
    h, w, _ = arr.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = arr
    img = bpy.data.images.new(os.path.basename(out_path), width=w, height=h, alpha=False)
    img.colorspace_settings.name = colorspace
    img.pixels[:] = rgba.ravel()
    img.filepath_raw = out_path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def _height_to_normal(h, strength=2.2):
    dx = np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
    dy = np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    return np.stack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5], axis=-1)


def _tile_noise(freq, seed):
    rng = np.random.default_rng(seed)
    g = rng.random((freq, freq), dtype=np.float32)
    yy = np.linspace(0, freq, SIZE, endpoint=False)
    xx = np.linspace(0, freq, SIZE, endpoint=False)
    yi = yy.astype(np.int32)
    xi = xx.astype(np.int32)
    yf = yy - yi
    xf = xx - xi
    sy = yf * yf * (3 - 2 * yf)
    sx = xf * xf * (3 - 2 * xf)
    y1 = (yi + 1) % freq
    x1 = (xi + 1) % freq
    a = g[np.ix_(yi, xi)]
    b = g[np.ix_(yi, x1)]
    c = g[np.ix_(y1, xi)]
    d = g[np.ix_(y1, x1)]
    return (a * (1 - sx) + b * sx) * (1 - sy[:, None]) + (c * (1 - sx) + d * sx) * sy[:, None]


def _fbm(seed, freqs=(4, 8, 16, 32)):
    out = np.zeros((SIZE, SIZE), dtype=np.float32)
    amp = 0.5
    tot = 0.0
    for i, f in enumerate(freqs):
        out += _tile_noise(f, seed + i * 17) * amp
        tot += amp
        amp *= 0.5
    return out / max(tot, 1e-6)


def build_cloth_tunic():
    linen_diff = _load_rgb(_find_tex("rough_linen", "_diff_"))
    linen_nrm = _load_rgb(_find_tex("rough_linen", "_nor_gl_"))
    denim_diff = _load_rgb(_find_tex("denim_fabric_02", "_diff_"))
    # Seamless stitched frontier linen base (neutral light grey-warm so material tints cleanly!)
    if linen_diff is not None:
        lum = linen_diff.mean(axis=-1, keepdims=True)
        base = 0.72 + (lum - lum.mean()) * 1.15
        if denim_diff is not None:
            dl = denim_diff.mean(axis=-1, keepdims=True)
            base = base * 0.72 + (0.76 + (dl - dl.mean()) * 0.85) * 0.28
        alb = np.repeat(base, 3, axis=-1)
    else:
        n = _fbm(101)
        alb = np.repeat((0.76 + 0.14 * n)[..., None], 3, axis=-1)
    # Subtle woven seam lines & desert dust wear
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    weave = 0.5 + 0.25 * np.sin(xx * (2 * np.pi / 4.0)) + 0.25 * np.sin(yy * (2 * np.pi / 4.0))
    stitch = ((np.abs((yy % 256) - 128) < 2) & ((xx % 16) < 8)).astype(np.float32)
    seam = (np.abs((yy % 256) - 128) < 2).astype(np.float32)
    wear = _fbm(203)
    alb = alb * (0.94 + 0.08 * weave[..., None]) * (1.0 - 0.14 * seam[..., None]) - 0.05 * stitch[..., None]
    alb += (wear[..., None] - 0.5) * 0.08
    if linen_nrm is not None:
        nrm = linen_nrm.copy()
        nrm[:, :, :2] = (nrm[:, :, :2] - 0.5) * 0.78 + 0.5
        seam_n = _height_to_normal(weave * 0.25 - seam * 0.65 - stitch * 0.3, strength=1.8)
        nrm = nrm * 0.68 + seam_n * 0.32
    else:
        nrm = _height_to_normal(weave * 0.2 + wear * 0.3 - seam * 0.7, strength=2.0)
    ao = np.clip(0.92 - 0.22 * seam - 0.08 * (1.0 - wear), 0.55, 1.0)
    rough = np.clip(0.84 + 0.12 * wear - 0.04 * weave, 0.70, 0.98)
    metal = np.zeros_like(ao)
    orm = np.stack([ao, rough, metal], axis=-1)
    _save_rgb(alb, os.path.join(OUT_DIR, "cloth_tunic_albedo.png"), "sRGB")
    _save_rgb(nrm, os.path.join(OUT_DIR, "cloth_tunic_normal.png"), "Non-Color")
    _save_rgb(orm, os.path.join(OUT_DIR, "cloth_tunic_orm.png"), "Non-Color")


def build_leather_worn():
    ldiff = _load_rgb(_find_tex("fabric_leather_02", "_diff_"))
    lnrm = _load_rgb(_find_tex("fabric_leather_02", "_nor_gl_"))
    wear = _fbm(307)
    if ldiff is not None:
        alb = ldiff * (0.92 + 0.18 * wear[..., None])
        # Shift slightly warmer saddle-brown for authentic Star Wars leather
        alb[:, :, 0] *= 1.12
        alb[:, :, 1] *= 0.96
        alb[:, :, 2] *= 0.82
    else:
        alb = np.stack([0.34 + 0.10 * wear, 0.22 + 0.08 * wear, 0.15 + 0.05 * wear], axis=-1)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    stitch = (((np.abs((xx % 256) - 18) < 2) | (np.abs((yy % 256) - 18) < 2)) & (((xx + yy) % 24) < 12)).astype(np.float32)
    alb = alb * (1.0 - 0.18 * stitch[..., None]) + stitch[..., None] * np.array([0.46, 0.36, 0.24])
    if lnrm is not None:
        nrm = lnrm
    else:
        nrm = _height_to_normal(wear * 0.65 - stitch * 0.45, strength=2.6)
    ao = np.clip(0.90 - 0.18 * stitch - 0.10 * (1.0 - wear), 0.55, 1.0)
    rough = np.clip(0.48 + 0.26 * (1.0 - wear), 0.34, 0.84)
    metal = np.full_like(ao, 0.04)
    _save_rgb(alb, os.path.join(OUT_DIR, "leather_worn_albedo.png"), "sRGB")
    _save_rgb(nrm, os.path.join(OUT_DIR, "leather_worn_normal.png"), "Non-Color")
    _save_rgb(np.stack([ao, rough, metal], axis=-1), os.path.join(OUT_DIR, "leather_worn_orm.png"), "Non-Color")


def build_metal_armor(name, src_folder, base_rgb, metallic_val, rough_base, seed, use_scan=True):
    mdiff = _load_rgb(_find_tex(src_folder, "_diff_")) if use_scan else None
    mnrm = _load_rgb(_find_tex(src_folder, "_nor_gl_")) if use_scan else None
    wear = _fbm(seed)
    scratch = _fbm(seed + 41, freqs=(16, 32, 64))
    # Subtle horizontal brushed beskar/durasteel grain (NO industrial floor diamond tread!)
    rng = np.random.default_rng(seed + 99)
    brush_row = rng.normal(0.0, 0.025, (SIZE, 1)).astype(np.float32)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    panel = ((xx % 512 < 3) | (yy % 512 < 3)).astype(np.float32)
    if mdiff is not None:
        lum = mdiff.mean(axis=-1, keepdims=True)
        alb = np.array(base_rgb)[None, None, :] * (0.82 + 0.36 * lum)
    else:
        alb = np.array(base_rgb)[None, None, :] * (0.90 + 0.16 * wear[..., None] + brush_row[..., None])
    edge_chip = np.clip((scratch - 0.68) * 3.2, 0.0, 1.0) * (0.35 + 0.65 * panel)
    alb = alb * (1.0 - 0.24 * panel[..., None]) + edge_chip[..., None] * 0.16
    h = wear * 0.16 + brush_row * 0.45 - panel * 0.55 - scratch * 0.10
    nrm_gen = _height_to_normal(h, strength=1.65)
    nrm = (mnrm * 0.35 + nrm_gen * 0.65) if mnrm is not None else nrm_gen
    ao = np.clip(0.96 - 0.28 * panel - 0.06 * (1.0 - wear), 0.55, 1.0)
    rough = np.clip(rough_base + 0.18 * (1.0 - wear) - 0.14 * edge_chip, 0.22, 0.78)
    metal = np.clip(np.full_like(ao, metallic_val) + 0.12 * edge_chip - 0.10 * panel, 0.0, 1.0)
    _save_rgb(alb, os.path.join(OUT_DIR, f"{name}_albedo.png"), "sRGB")
    _save_rgb(nrm, os.path.join(OUT_DIR, f"{name}_normal.png"), "Non-Color")
    _save_rgb(np.stack([ao, rough, metal], axis=-1), os.path.join(OUT_DIR, f"{name}_orm.png"), "Non-Color")


def main():
    build_cloth_tunic()
    build_leather_worn()
    build_metal_armor("raider_armor", "blue_metal_plate", (0.72, 0.74, 0.78), 0.80, 0.34, 409, use_scan=False)
    build_metal_armor("droid_painted", "blue_metal_plate", (0.82, 0.81, 0.78), 0.42, 0.44, 521, use_scan=True)
    print("CHARACTER_TEXTURES_OK")


if __name__ == "__main__":
    main()
