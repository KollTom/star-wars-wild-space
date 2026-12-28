"""
Blender 5.3 headless Python utility:
Convert each hand-painted *_albedo.(png|jpg) in assets/textures/kessara and
assets/textures/characters into matched seamless:
  - *_normal.png  (OpenGL Y-up tangent-space normal map for Godot 4.7!)
  - *_orm.png     (R = Cavity AO, G = Roughness, B = Metallic)

Also resizes/normalizes albedo to clean power-of-two PNGs (1024 or 2048 max)
and preserves seamless tiling via wrap-around numpy rolling.
"""
import os
import sys
import numpy as np
import bpy

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"

# Per-texture PBR presets: (normal_strength, rough_min, rough_max, metallic_val)
PRESETS = {
    "adobe_plaster":    (2.4, 0.78, 0.96, 0.0),
    "cobble_flagstone": (3.8, 0.74, 0.96, 0.0),
    "canyon_strata":    (3.6, 0.80, 0.98, 0.0),
    "oxidized_bronze":  (2.8, 0.34, 0.62, 0.78),
    "bazaar_canvas":    (2.2, 0.84, 0.97, 0.0),
    "weathered_wood":   (3.0, 0.72, 0.92, 0.0),
    "durasteel_panel":  (3.2, 0.36, 0.68, 0.76),
    "cloth_tunic":      (2.0, 0.82, 0.96, 0.0),
    "leather_worn":     (2.5, 0.56, 0.80, 0.05),
    "raider_armor":     (3.0, 0.38, 0.66, 0.72),
    "droid_painted":    (2.6, 0.36, 0.62, 0.45),
}


def load_rgba(path, target_size=None):
    img = bpy.data.images.load(path, check_existing=False)
    if target_size is not None and (img.size[0] != target_size[0] or img.size[1] != target_size[1]):
        img.scale(target_size[0], target_size[1])
    w, h = img.size[0], img.size[1]
    px = np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
    bpy.data.images.remove(img)
    return px


def save_rgba(path, arr_rgba, colorspace="sRGB"):
    h, w, _ = arr_rgba.shape
    img = bpy.data.images.new(name=os.path.basename(path), width=w, height=h, alpha=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(np.clip(arr_rgba, 0.0, 1.0).astype(np.float32).ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    img.save()
    bpy.data.images.remove(img)


def make_seamless_blend(rgb, margin_frac=0.14):
    """Cross-fade wrapped half-shift edges smoothly so any painted image tiles seamlessly."""
    h, w, _ = rgb.shape
    shifted = np.roll(np.roll(rgb, h // 2, axis=0), w // 2, axis=1)
    yy = np.linspace(-1.0, 1.0, h, dtype=np.float32)[:, None]
    xx = np.linspace(-1.0, 1.0, w, dtype=np.float32)[None, :]
    d = np.maximum(np.abs(xx), np.abs(yy))
    start = 1.0 - margin_frac * 2.0
    t = np.clip((d - start) / max(1e-4, 1.0 - start), 0.0, 1.0)
    # Smoothstep
    t = t * t * (3.0 - 2.0 * t)
    return rgb * (1.0 - t[..., None]) + shifted * t[..., None]


def sobel_normal_map(gray, strength=2.6):
    """OpenGL (Y-up) seamless tangent-space normal map from grayscale height."""
    # Multi-scale Sobel via wrapped rolling
    gx = (
        np.roll(gray, -1, axis=1) - np.roll(gray, 1, axis=1)
    ) * 0.6 + (
        np.roll(gray, -2, axis=1) - np.roll(gray, 2, axis=1)
    ) * 0.4
    gy = (
        np.roll(gray, -1, axis=0) - np.roll(gray, 1, axis=0)
    ) * 0.6 + (
        np.roll(gray, -2, axis=0) - np.roll(gray, 2, axis=0)
    ) * 0.4
    # Blender pixel arrays are bottom-to-top, matching OpenGL UV V-up
    nx = -gx * strength
    ny = -gy * strength
    nz = np.ones_like(gray)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nrm = np.stack([(nx / length) * 0.5 + 0.5, (ny / length) * 0.5 + 0.5, (nz / length) * 0.5 + 0.5], axis=-1)
    return nrm


def box_blur_wrap(arr, radius=3):
    out = np.zeros_like(arr)
    count = 0
    for dy in (-radius, 0, radius):
        for dx in (-radius, 0, radius):
            out += np.roll(np.roll(arr, dy, axis=0), dx, axis=1)
            count += 1
    return out / float(count)


def process_texture(albedo_path, base_key, out_size=1024):
    folder = os.path.dirname(albedo_path)
    out_alb = os.path.join(folder, f"{base_key}_albedo.png")
    out_nrm = os.path.join(folder, f"{base_key}_normal.png")
    out_orm = os.path.join(folder, f"{base_key}_orm.png")

    rgba = load_rgba(albedo_path, (out_size, out_size))
    # Only cross-fade non-procedural painted images; procedural ones are already mathematically periodic!
    if base_key in ("adobe_plaster", "bazaar_canvas", "cloth_tunic"):
        rgb = make_seamless_blend(rgba[..., :3], 0.08)
    else:
        rgb = rgba[..., :3]
    alb_out = np.ones((out_size, out_size, 4), dtype=np.float32)
    alb_out[..., :3] = rgb
    save_rgba(out_alb, alb_out, "sRGB")

    n_str, r_min, r_max, met_val = PRESETS.get(base_key, (2.6, 0.72, 0.94, 0.0))
    gray = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    nrm_rgb = sobel_normal_map(gray, n_str)
    nrm_out = np.ones((out_size, out_size, 4), dtype=np.float32)
    nrm_out[..., :3] = nrm_rgb
    save_rgba(out_nrm, nrm_out, "Non-Color")

    # Cavity AO: darker recessed areas vs local neighborhood average
    blur_low = box_blur_wrap(gray, 10)
    cavity = np.clip(0.82 + (gray - blur_low) * 1.45, 0.40, 1.0)
    # Roughness: recessed darker areas slightly rougher, sunlit ridges smoother
    rough = np.clip(r_max - (gray - 0.15) * (r_max - r_min) * 1.15, r_min, r_max)
    metal = np.full_like(gray, met_val)

    orm_out = np.ones((out_size, out_size, 4), dtype=np.float32)
    orm_out[..., 0] = cavity
    orm_out[..., 1] = rough
    orm_out[..., 2] = metal
    save_rgba(out_orm, orm_out, "Non-Color")

    return {"key": base_key, "albedo": out_alb, "normal": out_nrm, "orm": out_orm, "size": out_size}


def bake_all():
    processed = []
    for sub, sz in (("kessara", 1024), ("characters", 1024)):
        d = os.path.join(PROJECT_ROOT, "assets", "textures", sub)
        if not os.path.isdir(d):
            continue
        for key in list(PRESETS.keys()):
            src_png = os.path.join(d, f"{key}_albedo.png")
            src_jpg = os.path.join(d, f"{key}_albedo.jpg")
            src = src_png if os.path.isfile(src_png) else (src_jpg if os.path.isfile(src_jpg) else None)
            if src is not None:
                processed.append(process_texture(src, key, sz))
                if src.endswith(".jpg") and os.path.isfile(src_png):
                    os.remove(src)
    # Normalize skybox to clean 2048x1024 PNG if present
    sky_dir = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
    for ext in ("jpg", "png"):
        sp = os.path.join(sky_dir, f"sky_kessara_twilight.{ext}")
        if os.path.isfile(sp):
            rgba = load_rgba(sp, (2048, 1024))
            out_sp = os.path.join(sky_dir, "sky_kessara_twilight.png")
            save_rgba(out_sp, rgba, "sRGB")
            if ext == "jpg":
                os.remove(sp)
            processed.append({"key": "sky_kessara_twilight", "albedo": out_sp, "size": "2048x1024"})
            break
    return processed


if __name__ == "__main__":
    res = bake_all()
    print("BAKE_PBR_OK", len(res))
    result = {"processed": res}
