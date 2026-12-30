"""
Star Wars: Wild Space — Mission Table, Fabrication Workbench and Grappling Hook kit.
Run: blender --background --python tools/blender_scripts/build_mission_table_and_grapple.py [-- table workbench grapple]

Blender +Y exports to Godot -Z, so grapple parts are modelled firing along +Y.
  - worlds/mos_vespera/mission_table.glb   (2.2 x 1.3 m footprint, map readable from Godot +Z)
  - worlds/mos_vespera/fabrication_workbench.glb   (2.4 x 1.3 m, build pad at Y -0.04, top Z 1.06; hologram and sparks are added in code)
  - weapons/grapple_launcher.glb           (muzzle at Y +0.15, reel hub at X +0.036)
  - weapons/grapple_head_{claw,tensile,mag}.glb   (origin at the muzzle)
  - weapons/grapple_reel_{std,quick,turbo}.glb    (origin at the reel hub, axle along +X)
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import (
    clear_scene, make_pbr_mat, add_box, add_cyl, add_sphere, add_torus, finalize_mesh, export_glb,
)

ROOT = os.path.dirname(os.path.dirname(SCRIPT_DIR))
MODELS = os.path.join(ROOT, "assets", "models")
TEX = os.path.join(ROOT, "assets", "textures")
TEX_KESS = os.path.join(TEX, "kessara")
TEX_SHIPS = os.path.join(TEX, "ships")
TEX_CHAR = os.path.join(TEX, "characters")


def smooth_path(pts, radii, steps=4):
    """Catmull-Rom subdivision so bent tubes don't show elbows."""
    out_p, out_r = [], []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(steps):
            t = k / steps
            out_p.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            out_r.append(radii[i] + (radii[i + 1] - radii[i]) * t)
    return out_p + [pts[-1]], out_r + [radii[-1]]


def sweep(bm, mat, pts, radii, segs=8, squash=1.0):
    """Tapered tube through pts; squash flattens it sideways for blade-like prongs."""
    pts = [Vector(p) for p in pts]
    if len(pts) > 2:
        pts, radii = smooth_path(pts, radii)
    rings = []
    ref = (pts[1] - pts[0]).cross(pts[-1] - pts[0])
    if ref.length < 1e-6:
        ref = (pts[1] - pts[0]).orthogonal()
    ref.normalize()
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = (ref - t * ref.dot(t)).normalized()
        up = t.cross(side)
        rings.append([bm.verts.new(p + (side * math.cos(a) * squash + up * math.sin(a)) * radii[i])
                      for a in (math.tau * k / segs for k in range(segs))])
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            f = bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
            f.material_index, f.smooth = mat, True
    for ring in (rings[0], rings[-1]):
        bm.faces.new(ring).material_index = mat


def ycyl(bm, mat, r, y0, y1, r2=None, x=0.0, z=0.0, segs=24):
    """Cylinder along Y from y0 (radius r) to y1 (radius r2)."""
    add_cyl(bm, mat, r if r2 is None else r2, abs(y1 - y0), (x, (y0 + y1) / 2, z), (90, 0, 0), segs, r2=r)


def xcyl(bm, mat, r, x0, x1, r2=None, y=0.0, z=0.0, segs=28):
    """Cylinder along X from x0 (radius r) to x1 (radius r2)."""
    add_cyl(bm, mat, r, abs(x1 - x0), ((x0 + x1) / 2, y, z), (0, 90, 0), segs, r2=r2)


def finish(name, bm, mats, *path, uv_scale=1.0, export=True):
    obj = finalize_mesh(name, bm, mats, uv_scale=uv_scale)
    obj.data.set_sharp_from_angle(angle=math.radians(35))
    if export:
        export_glb(os.path.join(MODELS, *path))
    return obj


# ---------------------------------------------------------------- mission table

def build_map_sheet(mat, w=1.46, d=0.92, z=0.874):
    nx, ny = 28, 18
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    grid = []
    for iy in range(ny + 1):
        row = []
        for ix in range(nx + 1):
            u, v = ix / nx, iy / ny
            ex, ey = abs(u - 0.5) * 2, abs(v - 0.5) * 2
            curl = 0.055 * max(0.0, ex + ey - 1.62) ** 1.5 + 0.012 * max(0.0, ex - 0.9) * 10 * ex
            wave = 0.0022 * (1 + math.sin(u * 17 + v * 6) * math.cos(v * 13))
            ragged = 0.006 * math.sin(v * 41 + u * 5) * (ex > 0.99), 0.006 * math.sin(u * 47) * (ey > 0.99)
            row.append((bm.verts.new(((u - 0.5) * w + ragged[0], (v - 0.5) * d + ragged[1], z + wave + curl)), u, v))
        grid.append(row)
    for iy in range(ny):
        for ix in range(nx):
            quad = (grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix])
            f = bm.faces.new([q[0] for q in quad])
            f.smooth = True
            for loop, (_, u, v) in zip(f.loops, quad):
                loop[uv].uv = (0.01 + u * 0.98, 0.20 + v * 0.98 * d / w)
    me = bpy.data.meshes.new("MissionMap")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    obj = bpy.data.objects.new("MissionMap", me)
    bpy.context.scene.collection.objects.link(obj)


def build_mission_table():
    clear_scene()
    mats = [
        make_pbr_mat("TableWood", "weathered_wood", TEX_KESS, (0.80, 0.62, 0.46, 1), 0.0, 0.78),      # 0
        make_pbr_mat("TableWoodDark", "weathered_wood", TEX_KESS, (0.46, 0.32, 0.23, 1), 0.0, 0.82),  # 1
        make_pbr_mat("Iron", None, tint=(0.11, 0.11, 0.125, 1), metallic=0.78, roughness=0.46),       # 2
        make_pbr_mat("Brass", None, tint=(0.72, 0.50, 0.21, 1), metallic=0.88, roughness=0.30),       # 3
        make_pbr_mat("Parchment", None, tint=(0.56, 0.38, 0.18, 1), metallic=0.0, roughness=0.90),    # 4
        make_pbr_mat("Leather", None, tint=(0.24, 0.115, 0.06, 1), metallic=0.0, roughness=0.70),     # 5
        make_pbr_mat("Crimson", None, tint=(0.60, 0.07, 0.05, 1), metallic=0.0, roughness=0.60),      # 6
        make_pbr_mat("HoloCyan", None, tint=(0.01, 0.05, 0.07, 1), emission=((0.05, 0.62, 0.95, 1), 1.3)),  # 7
        make_pbr_mat("LampAmber", None, tint=(0.08, 0.04, 0.01, 1), emission=((1, 0.42, 0.08, 1), 1.5)), # 8
        make_pbr_mat("Steel", None, tint=(0.56, 0.58, 0.62, 1), metallic=0.90, roughness=0.26),       # 9
    ]
    bm = bmesh.new()

    # Plank top with uneven ends, iron end straps and rivets
    for i in range(6):
        w = 2.14 + (0.0, 0.05, 0.02, 0.06, 0.01, 0.04)[i]
        add_box(bm, 0, (w, 0.207, 0.075), ((-1) ** i * 0.008, -0.5225 + i * 0.209, 0.828 + (i % 3) * 0.0015), bevel=0.009)
    for sx in (-1, 1):
        add_box(bm, 2, (0.085, 1.29, 0.012), (sx * 0.965, 0, 0.873), bevel=0.003)
        for sy in (-1, 1):
            add_box(bm, 2, (0.085, 0.014, 0.10), (sx * 0.965, sy * 0.637, 0.828), bevel=0.003)
        for i in range(6):
            add_sphere(bm, 3, 0.014, (sx * 0.965, -0.5225 + i * 0.209, 0.879), (1, 1, 0.55), 10, 6)
    # Apron
    for sy in (-1, 1):
        add_box(bm, 1, (1.78, 0.05, 0.11), (0, sy * 0.50, 0.738), bevel=0.008)
    # Trestle ends: splayed legs, foot, cap and iron collars
    for sx in (-1, 1):
        x = sx * 0.80
        add_box(bm, 1, (0.17, 1.16, 0.10), (x, 0, 0.05), bevel=0.02)
        add_box(bm, 1, (0.15, 1.12, 0.09), (x, 0, 0.745), bevel=0.015)
        for sy in (-1, 1):
            add_box(bm, 1, (0.13, 0.13, 0.67), (x, sy * 0.37, 0.41), (sy * 9, 0, 0), bevel=0.018)
            add_box(bm, 2, (0.142, 0.142, 0.045), (x, sy * 0.335, 0.62), (sy * 9, 0, 0), bevel=0.004)
            add_box(bm, 2, (0.142, 0.142, 0.045), (x, sy * 0.41, 0.17), (sy * 9, 0, 0), bevel=0.004)
            # Knee brace from leg up to the top
            sweep(bm, 1, [(sx * 0.77, sy * 0.36, 0.44), (sx * 0.66, sy * 0.38, 0.60), (sx * 0.47, sy * 0.40, 0.72)], [0.036] * 3, 8)
        add_box(bm, 1, (0.10, 0.74, 0.09), (x, 0, 0.30), bevel=0.012)
    # Through-tenoned stretcher with wedges, and a lower shelf
    add_box(bm, 1, (1.92, 0.10, 0.10), (0, 0, 0.30), bevel=0.012)
    for sx in (-1, 1):
        add_box(bm, 0, (0.035, 0.05, 0.17), (sx * 0.905, 0, 0.30), (0, sx * 5, 0), bevel=0.006)
    for i in range(4):
        add_box(bm, 0, (1.46, 0.135, 0.028), (0, -0.216 + i * 0.144, 0.364), bevel=0.006)

    # Shelf: strongbox, spare scrolls
    add_box(bm, 1, (0.46, 0.32, 0.20), (-0.42, 0, 0.480), bevel=0.012)
    add_box(bm, 0, (0.48, 0.34, 0.055), (-0.42, 0, 0.605), bevel=0.018)
    for dx in (-0.16, 0.16):
        add_box(bm, 2, (0.035, 0.346, 0.266), (-0.42 + dx, 0, 0.503), bevel=0.003)
    add_box(bm, 3, (0.07, 0.02, 0.08), (-0.42, -0.170, 0.55), bevel=0.005)
    for k, (dy, dz) in enumerate(((-0.10, 0), (0.0, 0), (0.10, 0), (-0.05, 0.085), (0.05, 0.085))):
        ln = (0.52, 0.60, 0.48, 0.55, 0.50)[k]
        xcyl(bm, 4, 0.046, 0.34 - ln / 2, 0.34 + ln / 2, y=dy, z=0.425 + dz, segs=18)
        xcyl(bm, 6, 0.0485, 0.33, 0.36, y=dy, z=0.425 + dz, segs=18)
        for s in (-1, 1):
            xcyl(bm, 1, 0.017, 0.34 + s * ln / 2, 0.34 + s * (ln / 2 + 0.03), y=dy, z=0.425 + dz, segs=10)

    top = 0.868
    # Lantern, back left
    lx, ly = -0.90, 0.44
    add_cyl(bm, 2, 0.066, 0.022, (lx, ly, top + 0.022), segs=8)
    add_cyl(bm, 8, 0.036, 0.120, (lx, ly, top + 0.092), segs=12)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        add_cyl(bm, 2, 0.006, 0.130, (lx + math.cos(a) * 0.053, ly + math.sin(a) * 0.053, top + 0.095), segs=6)
    add_cyl(bm, 2, 0.070, 0.045, (lx, ly, top + 0.180), segs=8, r2=0.022)
    add_torus(bm, 3, 0.030, 0.005, (lx, ly, top + 0.226), (90, 0, 0), 18, 6)
    # Holoprojector with a small planet, back right
    hx, hy = 0.89, 0.40
    add_cyl(bm, 2, 0.105, 0.030, (hx, hy, top + 0.018), segs=28, r2=0.092)
    add_torus(bm, 3, 0.084, 0.006, (hx, hy, top + 0.034), maj_segs=28)
    add_cyl(bm, 7, 0.048, 0.006, (hx, hy, top + 0.036), segs=24)
    hz = top + 0.175
    for rot in ((0, 0, 0), (90, 0, 0), (90, 0, 60), (90, 0, 120)):
        add_torus(bm, 7, 0.082, 0.0016, (hx, hy, hz), rot, 32, 5)
    for lat in (-0.045, 0.045):
        add_torus(bm, 7, math.sqrt(0.082 ** 2 - lat ** 2), 0.0014, (hx, hy, hz + lat), maj_segs=28, min_segs=5)
    add_torus(bm, 7, 0.122, 0.0020, (hx, hy, hz), (20, 12, 0), 36, 5)
    add_sphere(bm, 7, 0.024, (hx, hy, hz), segs=14, rings=8)
    # Brass compass, front right
    cx, cy = 0.87, -0.36
    add_cyl(bm, 3, 0.076, 0.026, (cx, cy, top + 0.016), segs=28)
    add_cyl(bm, 4, 0.064, 0.004, (cx, cy, top + 0.030), segs=28)
    add_torus(bm, 3, 0.070, 0.007, (cx, cy, top + 0.031), maj_segs=28)
    add_box(bm, 6, (0.010, 0.052, 0.004), (cx + 0.009, cy + 0.022, top + 0.035), (0, 0, -22), bevel=0.001, taper_z=0.2)
    add_box(bm, 9, (0.010, 0.052, 0.004), (cx - 0.009, cy - 0.022, top + 0.035), (0, 0, 158), bevel=0.001, taper_z=0.2)
    add_sphere(bm, 3, 0.006, (cx, cy, top + 0.037), segs=8, rings=6)
    # Datapad, front left
    add_box(bm, 2, (0.15, 0.21, 0.020), (-0.89, -0.34, top + 0.014), (0, 0, 14), bevel=0.006)
    add_box(bm, 7, (0.112, 0.120, 0.003), (-0.897, -0.313, top + 0.0245), (0, 0, 14), bevel=0.001)
    for k in range(3):
        add_box(bm, 3, (0.024, 0.016, 0.006), (-0.912 + k * 0.036, -0.418 + k * 0.009, top + 0.025), (0, 0, 14), bevel=0.002)

    # Mission pins on the map, joined by red thread, plus a freighter token
    pins = [(-0.10, 0.02), (-0.42, 0.25), (0.33, 0.28), (0.50, -0.16), (0.02, -0.33)]
    pz = 0.880
    for k, (px, py) in enumerate(pins):
        add_cyl(bm, 9, 0.0028, 0.075, (px, py, pz + 0.036), segs=6)
        add_sphere(bm, 3 if k == 0 else 6, 0.0125, (px, py, pz + 0.077), segs=12, rings=8)
        if k:
            add_box(bm, 6, (0.052, 0.003, 0.028), (px + 0.028, py, pz + 0.054), bevel=0.0008)
    for a, b in zip(pins, pins[1:]):
        p, q = Vector((*a, pz + 0.064)), Vector((*b, pz + 0.064))
        sweep(bm, 6, [p, (p + q) / 2 - Vector((0, 0, 0.022)), q], [0.0022] * 3, 5)
    fx, fy = 0.20, -0.06
    add_cyl(bm, 9, 0.044, 0.014, (fx, fy, pz + 0.017), segs=22, r2=0.036)
    for s in (-1, 1):
        add_box(bm, 9, (0.018, 0.048, 0.010), (fx + s * 0.014, fy + 0.046, pz + 0.016), bevel=0.002)
    add_box(bm, 9, (0.014, 0.036, 0.010), (fx + 0.047, fy + 0.012, pz + 0.018), bevel=0.002)
    add_cyl(bm, 7, 0.010, 0.004, (fx, fy, pz + 0.026), segs=12)
    # Vibro-knife driven through the map's lower left corner
    kx, ky = -0.60, -0.30
    d = Vector((0.30, 0.12, 1)).normalized()
    p = Vector((kx, ky, top + 0.004))
    sweep(bm, 9, [p, p + d * 0.05, p + d * 0.115], [0.004, 0.013, 0.015], 6, 0.25)
    sweep(bm, 3, [p + d * 0.113, p + d * 0.127], [0.026, 0.026], 10)
    sweep(bm, 5, [p + d * 0.127, p + d * 0.18, p + d * 0.225], [0.013, 0.016, 0.013], 10)
    sweep(bm, 3, [p + d * 0.225, p + d * 0.238], [0.016, 0.012], 10)

    finish("MissionTable", bm, mats, uv_scale=0.9, export=False)
    map_mat = bpy.data.materials.new("MissionMap")
    map_mat.use_nodes = True
    map_mat.use_backface_culling = False
    nt = map_mat.node_tree
    img = nt.nodes.new("ShaderNodeTexImage")
    img.image = bpy.data.images.load(os.path.join(TEX, "maps", "kessara_surface_map.png"))
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.92
    # Aged tint keeps the paper from blowing out under the desert sun
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    mix.inputs[7].default_value = (0.74, 0.60, 0.42, 1)
    nt.links.new(img.outputs["Color"], mix.inputs[6])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    build_map_sheet(map_mat)
    export_glb(os.path.join(MODELS, "worlds", "mos_vespera", "mission_table.glb"))


# ---------------------------------------------------------------- fabrication workbench

def build_workbench():
    clear_scene()
    mats = [
        make_pbr_mat("BenchPlate", "durasteel_panel", TEX_KESS, (0.62, 0.60, 0.58, 1), 0.6, 0.5),       # 0
        make_pbr_mat("BenchBronze", "oxidized_bronze", TEX_KESS, (0.95, 0.80, 0.62, 1), 0.8, 0.4),      # 1
        make_pbr_mat("Iron", None, tint=(0.075, 0.077, 0.085, 1), metallic=0.75, roughness=0.48),       # 2
        make_pbr_mat("Brass", None, tint=(0.66, 0.46, 0.20, 1), metallic=0.88, roughness=0.32),         # 3
        make_pbr_mat("Steel", None, tint=(0.52, 0.54, 0.58, 1), metallic=0.90, roughness=0.28),         # 4
        make_pbr_mat("Rubber", None, tint=(0.030, 0.030, 0.034, 1), metallic=0.0, roughness=0.80),      # 5
        make_pbr_mat("Leather", None, tint=(0.24, 0.115, 0.06, 1), metallic=0.0, roughness=0.70),       # 6
        make_pbr_mat("Crimson", None, tint=(0.50, 0.06, 0.04, 1), metallic=0.1, roughness=0.55),        # 7
        make_pbr_mat("HoloCyan", None, tint=(0.01, 0.05, 0.07, 1), emission=((0.05, 0.62, 0.95, 1), 1.4)),   # 8
        make_pbr_mat("LampAmber", None, tint=(0.08, 0.04, 0.01, 1), emission=((1, 0.42, 0.08, 1), 1.6)),     # 9
        make_pbr_mat("Console", "cockpit_console_panel", TEX_SHIPS, metallic=0.5, roughness=0.4, use_emission_map=True, em_strength=1.4),  # 10
        make_pbr_mat("TableWood", "weathered_wood", TEX_KESS, (0.70, 0.52, 0.38, 1), 0.0, 0.78),        # 11
    ]
    PLATE, BRONZE, IRON, BRASS, STEEL, RUBBER, LEATHER, CRIMSON, CYAN, AMBER, CONSOLE, WOOD = range(12)
    bm = bmesh.new()

    # Pedestals: left drawers, right power unit, open knee space with the feed tank between them
    for sx in (-1, 1):
        x = sx * 0.80
        add_box(bm, IRON, (0.68, 1.12, 0.10), (x, 0, 0.05), bevel=0.02)
        add_box(bm, PLATE, (0.62, 1.06, 0.76), (x, 0, 0.48), bevel=0.03)
        for sy in (-1, 1):
            for dx in (-1, 1):
                add_box(bm, IRON, (0.07, 0.07, 0.80), (x + dx * 0.30, sy * 0.52, 0.48), bevel=0.012)
    for k, (z, h) in enumerate(((0.24, 0.24), (0.47, 0.18), (0.66, 0.16), (0.81, 0.10))):
        add_box(bm, BRONZE if k % 2 else PLATE, (0.50, 0.03, h - 0.02), (-0.80, -0.540, z), bevel=0.010)
        ycyl(bm, BRASS, 0.007, -0.590, -0.550, x=-0.90, z=z, segs=8)
        ycyl(bm, BRASS, 0.007, -0.590, -0.550, x=-0.70, z=z, segs=8)
        xcyl(bm, BRASS, 0.011, -0.93, -0.67, y=-0.592, z=z, segs=10)
    for x in (0.655, 0.80, 0.945):  # power cells behind a guard
        add_cyl(bm, AMBER, 0.046, 0.40, (x, -0.550, 0.42), segs=16)
        for z in (0.22, 0.42, 0.62):
            add_cyl(bm, IRON, 0.057, 0.05, (x, -0.550, z), segs=16)
    for z in (0.30, 0.54):
        add_box(bm, BRASS, (0.50, 0.018, 0.022), (0.80, -0.612, z), bevel=0.004)
    for x in (0.56, 1.04):
        add_box(bm, IRON, (0.03, 0.075, 0.46), (x, -0.578, 0.42), bevel=0.006)
    add_box(bm, CONSOLE, (0.46, 0.02, 0.12), (0.80, -0.540, 0.76), bevel=0.004)
    add_box(bm, IRON, (1.0, 0.08, 0.60), (0, 0.42, 0.52), bevel=0.02)
    xcyl(bm, BRONZE, 0.17, -0.36, 0.36, y=0.18, z=0.30)
    for x in (-0.26, 0.0, 0.26):
        xcyl(bm, BRASS, 0.178, x - 0.02, x + 0.02, y=0.18, z=0.30)
    add_box(bm, IRON, (0.92, 0.06, 0.05), (0, -0.40, 0.16), bevel=0.015)
    for x, m in ((-0.16, 7), (0.0, 5), (0.16, 3)):  # hoses from the tank to the pad
        sweep(bm, m, [(x, 0.18, 0.46), (x * 1.5, 0.10, 0.62), (x * 0.9, -0.02, 0.74), (x * 0.7, -0.04, 0.88)], [0.022] * 4, 10)

    # Top: steel plate, bronze lip, wooden edge for the hands, cutting mat
    add_box(bm, IRON, (2.32, 1.22, 0.06), (0, 0, 0.90), bevel=0.012)
    add_box(bm, PLATE, (2.34, 1.24, 0.07), (0, 0, 0.955), bevel=0.012)
    for sy in (-1, 1):
        add_box(bm, BRONZE, (2.40, 0.035, 0.105), (0, sy * 0.632, 0.94), bevel=0.010)
    for sx in (-1, 1):
        add_box(bm, BRONZE, (0.035, 1.30, 0.105), (sx * 1.183, 0, 0.94), bevel=0.010)
        for k in range(5):
            add_sphere(bm, BRASS, 0.013, (sx * 1.2, -0.5 + k * 0.25, 0.94), (0.6, 1, 1), 10, 6)
    add_box(bm, WOOD, (1.36, 0.10, 0.035), (0, -0.560, 1.000), bevel=0.012)
    top = 0.990

    # Build pad: heavy turntable, graduated ring, glowing emitter rings
    py = -0.04
    add_cyl(bm, IRON, 0.52, 0.030, (0, py, top + 0.015), segs=48, r2=0.50)
    add_cyl(bm, STEEL, 0.47, 0.024, (0, py, top + 0.040), segs=48)
    add_torus(bm, CYAN, 0.485, 0.011, (0, py, top + 0.034), maj_segs=56, min_segs=8)
    add_torus(bm, CYAN, 0.30, 0.006, (0, py, top + 0.052), maj_segs=48, min_segs=6)
    add_cyl(bm, IRON, 0.17, 0.010, (0, py, top + 0.055), segs=36)
    add_cyl(bm, CYAN, 0.10, 0.006, (0, py, top + 0.061), segs=28)
    for k in range(24):
        a = math.tau * k / 24
        ln = 0.07 if k % 6 == 0 else 0.035
        add_box(bm, BRASS if k % 6 == 0 else IRON, (ln, 0.008, 0.004), (math.cos(a) * 0.425, py + math.sin(a) * 0.425, top + 0.053), (0, 0, 360 * k / 24), bevel=0.0)

    # Gantry: braced posts, twin-rail beam, print head, cable chain, work lamps
    for sx in (-1, 1):
        x = sx * 1.02
        add_box(bm, IRON, (0.24, 0.26, 0.05), (x, 0.45, top + 0.025), bevel=0.012)
        add_box(bm, PLATE, (0.12, 0.14, 1.16), (x, 0.45, 1.58), bevel=0.022)
        add_box(bm, IRON, (0.145, 0.05, 0.98), (x, 0.45, 1.56), bevel=0.008)
        for z in (1.16, 2.04):
            add_box(bm, BRASS, (0.15, 0.17, 0.05), (x, 0.45, z), bevel=0.010)
        sweep(bm, BRONZE, [(x, 0.45, 1.78), (sx * 0.93, 0.45, 1.99), (sx * 0.72, 0.45, 2.10)], [0.030] * 3, 10)
        for dy in (-0.085, 0.085):
            sweep(bm, RUBBER, [(sx * 1.10, 0.45 + dy, 1.05), (sx * 1.115, 0.45 + dy, 1.5), (sx * 1.09, 0.45 + dy, 2.0), (sx * 0.9, 0.45 + dy, 2.18)], [0.013] * 4, 8)
    add_box(bm, BRONZE, (2.20, 0.17, 0.10), (0, 0.45, 2.19), bevel=0.022)
    for dy in (-0.065, 0.065):
        xcyl(bm, STEEL, 0.017, -0.96, 0.96, y=0.45 + dy, z=2.105, segs=12)
    add_box(bm, IRON, (0.34, 0.24, 0.13), (0, 0.45, 2.09), bevel=0.02)
    add_box(bm, PLATE, (0.17, 0.62, 0.09), (0, 0.19, 2.07), bevel=0.018)  # carriage arm over the pad
    add_box(bm, CRIMSON, (0.175, 0.16, 0.095), (0, 0.24, 2.07), bevel=0.018)
    add_cyl(bm, IRON, 0.075, 0.16, (0, py, 1.99), segs=24)
    add_cyl(bm, BRASS, 0.062, 0.07, (0, py, 1.885), segs=24, r2=0.075)
    add_cyl(bm, STEEL, 0.012, 0.09, (0, py, 1.82), segs=12, r2=0.028)
    add_torus(bm, CYAN, 0.074, 0.006, (0, py, 1.94), maj_segs=28, min_segs=6)
    for sx in (-1, 1):
        add_box(bm, IRON, (0.40, 0.10, 0.045), (sx * 0.52, 0.34, 2.10), (24, 0, 0), bevel=0.012)
        add_box(bm, AMBER, (0.34, 0.055, 0.012), (sx * 0.52, 0.330, 2.078), (24, 0, 0), bevel=0.0)

    # Folded assembly arms either side of the pad
    for sx in (-1, 1):
        bx, by = sx * 0.70, 0.30
        add_cyl(bm, IRON, 0.105, 0.05, (bx, by, top + 0.025), segs=24)
        add_cyl(bm, BRONZE, 0.080, 0.10, (bx, by, top + 0.10), segs=24)
        joints = [Vector((bx, by, top + 0.16)), Vector((sx * 0.80, 0.24, top + 0.52)), Vector((sx * 0.60, 0.02, top + 0.62)), Vector((sx * 0.50, -0.04, top + 0.42))]
        for (a, b), r in zip(zip(joints, joints[1:]), (0.040, 0.032, 0.022)):
            sweep(bm, PLATE, [a, b], [r, r * 0.8], 12)
            off = Vector((0, 0.045, 0.02))
            sweep(bm, STEEL, [a.lerp(b, 0.15) + off, a.lerp(b, 0.8) + off], [0.010, 0.010], 8)
        for j, r in zip(joints[:3], (0.062, 0.054, 0.044)):
            ycyl(bm, IRON, r, j.y - 0.05, j.y + 0.05, x=j.x, z=j.z)
            ycyl(bm, BRASS, r * 0.55, j.y - 0.058, j.y + 0.058, x=j.x, z=j.z)
        tip = joints[3]
        if sx < 0:  # welder
            add_cyl(bm, BRASS, 0.010, 0.08, (tip.x + 0.012, tip.y, tip.z - 0.035), (0, -18, 0), segs=12, r2=0.022)
            add_sphere(bm, AMBER, 0.010, (tip.x + 0.024, tip.y, tip.z - 0.076), segs=10, rings=6)
        else:  # gripper
            for d in (-1, 1):
                sweep(bm, STEEL, [tip, tip + Vector((0, d * 0.035, -0.035)), tip + Vector((0, d * 0.012, -0.085))], [0.012, 0.010, 0.005], 8)

    # Hand tools: vice and mallet left, parts bins and datapad right
    vx, vy = -0.96, -0.30
    add_box(bm, IRON, (0.15, 0.20, 0.035), (vx, vy, top + 0.018), bevel=0.008)
    add_box(bm, CRIMSON, (0.11, 0.12, 0.085), (vx, vy + 0.03, top + 0.075), bevel=0.014)
    for dy in (-0.075, -0.015):
        add_box(bm, STEEL, (0.15, 0.028, 0.055), (vx, vy + dy, top + 0.130), bevel=0.005)
    ycyl(bm, STEEL, 0.013, vy - 0.17, vy - 0.06, x=vx, z=top + 0.078, segs=12)
    xcyl(bm, BRASS, 0.007, vx - 0.07, vx + 0.07, y=vy - 0.165, z=top + 0.078, segs=8)
    ycyl(bm, WOOD, 0.013, -0.50, -0.24, x=-0.76, z=top + 0.018, segs=10)
    xcyl(bm, BRASS, 0.030, -0.815, -0.705, y=-0.235, z=top + 0.031, segs=16)
    for k in range(3):
        y = -0.36 + k * 0.17
        add_box(bm, (CRIMSON, BRONZE, PLATE)[k], (0.21, 0.145, 0.065), (0.99, y, top + 0.033), bevel=0.008)
        add_box(bm, RUBBER, (0.18, 0.115, 0.006), (0.99, y, top + 0.066), bevel=0.0)
        for j in range(6):
            px, qy = 0.93 + (j % 3) * 0.058, y - 0.028 + (j // 3) * 0.056
            if k == 0:
                add_cyl(bm, STEEL, 0.018, 0.018, (px, qy, top + 0.075), segs=6)
            elif k == 1:
                add_sphere(bm, BRASS, 0.020, (px, qy, top + 0.074), segs=10, rings=6)
            else:
                add_cyl(bm, CYAN if j % 2 else AMBER, 0.012, 0.05, (px, qy, top + 0.078), (90, 0, 0), segs=8)
    add_box(bm, IRON, (0.17, 0.23, 0.020), (0.70, -0.40, top + 0.014), (0, 0, -12), bevel=0.006)
    add_box(bm, CONSOLE, (0.135, 0.165, 0.004), (0.704, -0.385, top + 0.0255), (0, 0, -12), bevel=0.0)
    # Back rack: hanging tools and a readout, below the beam
    add_box(bm, IRON, (1.80, 0.035, 0.34), (0, 0.56, 1.24), bevel=0.010)
    for z in (1.08, 1.40):
        add_box(bm, BRASS, (1.82, 0.045, 0.022), (0, 0.56, z), bevel=0.005)
    add_box(bm, CONSOLE, (0.42, 0.02, 0.24), (0, 0.537, 1.24), bevel=0.004)
    for k in range(5):
        for sx in (-1, 1):
            x, ln = sx * (0.32 + k * 0.11), (0.20, 0.15, 0.22, 0.17, 0.19)[k]
            add_box(bm, (STEEL, BRASS, STEEL, LEATHER, STEEL)[k], (0.022, 0.014, ln), (x, 0.533, 1.36 - ln / 2), bevel=0.004)
            if k % 2 == 0:
                add_torus(bm, STEEL, 0.022, 0.007, (x, 0.533, 1.36 - ln), (90, 0, 0), 14, 6)
            else:
                add_box(bm, IRON, (0.060, 0.030, 0.030), (x, 0.533, 1.36), bevel=0.006)

    finish("FabricationWorkbench", bm, mats, "worlds", "mos_vespera", "fabrication_workbench.glb", uv_scale=0.9)


# ---------------------------------------------------------------- grappling hook

def grapple_mats(textured=False):
    return [
        make_pbr_mat("Gunmetal", "hull_gunmetal_ribbed" if textured else None, TEX_SHIPS, (0.20, 0.215, 0.24, 1) if not textured else (1, 1, 1, 1), 0.80, 0.36),  # 0
        make_pbr_mat("Steel", None, tint=(0.58, 0.61, 0.66, 1), metallic=0.90, roughness=0.25),      # 1
        make_pbr_mat("Brass", None, tint=(0.76, 0.53, 0.23, 1), metallic=0.88, roughness=0.28),      # 2
        make_pbr_mat("Dark", None, tint=(0.055, 0.058, 0.066, 1), metallic=0.55, roughness=0.50),    # 3
        make_pbr_mat("Leather", "leather_worn" if textured else None, TEX_CHAR, (0.52, 0.36, 0.30, 1) if textured else (0.16, 0.07, 0.035, 1), 0.0, 0.66),  # 4
        make_pbr_mat("Cable", None, tint=(0.36, 0.22, 0.09, 1), metallic=0.25, roughness=0.62),      # 5
        make_pbr_mat("GlowCyan", None, tint=(0.01, 0.05, 0.07, 1), emission=((0.05, 0.62, 0.95, 1), 1.3)), # 6
        make_pbr_mat("GlowAmber", None, tint=(0.08, 0.04, 0.01, 1), emission=((1, 0.36, 0.05, 1), 1.3)),# 7
        make_pbr_mat("Copper", None, tint=(0.72, 0.36, 0.17, 1), metallic=0.90, roughness=0.28),     # 8
        make_pbr_mat("SteelCable", None, tint=(0.36, 0.38, 0.42, 1), metallic=0.85, roughness=0.38), # 9
    ]


def start():
    clear_scene()
    return bmesh.new()


def build_launcher():
    bm = start()
    mats = grapple_mats(textured=True)
    z = 0.020
    # Launch tube: ribbed sleeve, brass muzzle, dark bore
    ycyl(bm, 1, 0.027, -0.100, 0.140, z=z)
    ycyl(bm, 0, 0.034, -0.085, 0.060, z=z)
    for k in range(5):
        ycyl(bm, 3, 0.0305, 0.068 + k * 0.011, 0.074 + k * 0.011, z=z)
    ycyl(bm, 2, 0.032, 0.124, 0.134, 0.038, z=z)
    ycyl(bm, 2, 0.038, 0.134, 0.150, z=z)
    ycyl(bm, 3, 0.026, 0.1495, 0.1515, z=z)
    for k in range(6):
        a = math.tau * k / 6
        add_box(bm, 3, (0.007, 0.018, 0.007), (math.cos(a) * 0.037, 0.142, z + math.sin(a) * 0.037), (0, -math.degrees(a), 0), bevel=0.001)
    # Rear cap, charging knob, lanyard ring
    ycyl(bm, 2, 0.026, -0.112, -0.100, 0.034, z=z)
    ycyl(bm, 3, 0.015, -0.130, -0.112, z=z, segs=12)
    add_torus(bm, 1, 0.014, 0.003, (0, -0.140, z - 0.008), (0, 90, 0), 18, 6)
    # Receiver
    add_box(bm, 0, (0.050, 0.165, 0.050), (0, -0.010, -0.016), bevel=0.007)
    add_box(bm, 1, (0.054, 0.090, 0.018), (0, -0.018, -0.004), bevel=0.003)
    for y in (-0.052, 0.018):
        xcyl(bm, 2, 0.0055, -0.0295, 0.0295, y=y, z=-0.004, segs=10)
    add_box(bm, 6, (0.003, 0.044, 0.006), (-0.028, -0.017, -0.004), bevel=0.001)
    # Gas canister under the tube
    ycyl(bm, 2, 0.019, 0.050, 0.128, z=-0.034)
    ycyl(bm, 3, 0.0205, 0.064, 0.072, z=-0.034)
    ycyl(bm, 3, 0.0205, 0.106, 0.114, z=-0.034)
    ycyl(bm, 6, 0.0195, 0.086, 0.091, z=-0.034)
    ycyl(bm, 1, 0.019, 0.128, 0.140, 0.008, z=-0.034)
    add_box(bm, 0, (0.018, 0.016, 0.030), (0, 0.110, -0.010), bevel=0.003)
    # Raked leather grip with brass studs and butt cap
    add_box(bm, 4, (0.036, 0.050, 0.118), (0, -0.080, -0.090), (-17, 0, 0), bevel=0.011, segs=2, smooth=True)
    add_box(bm, 2, (0.040, 0.055, 0.012), (0, -0.0985, -0.150), (-17, 0, 0), bevel=0.003)
    add_box(bm, 0, (0.012, 0.055, 0.108), (0, -0.082, -0.090), (-17, 0, 0), bevel=0.003)
    for dz in (-0.066, -0.116):
        xcyl(bm, 2, 0.006, -0.0205, 0.0205, y=-0.080 + (dz + 0.090) * 0.30, z=dz, segs=10)
    # Trigger and guard
    sweep(bm, 1, [(0, 0.034, -0.040), (0, 0.030, -0.066), (0, 0.006, -0.080), (0, -0.026, -0.078), (0, -0.056, -0.066)], [0.0035] * 5, 8)
    sweep(bm, 2, [(0, -0.010, -0.040), (0, -0.004, -0.053), (0, 0.003, -0.066)], [0.0055, 0.0045, 0.003], 8)
    # Top rail and flip-up sights
    add_box(bm, 3, (0.015, 0.120, 0.010), (0, -0.015, 0.057), bevel=0.002)
    for k in range(6):
        add_box(bm, 0, (0.019, 0.009, 0.005), (0, -0.065 + k * 0.020, 0.0635), bevel=0.001)
    for sx in (-1, 1):
        add_box(bm, 1, (0.004, 0.006, 0.018), (sx * 0.0065, -0.072, 0.071), bevel=0.001)
    add_box(bm, 1, (0.004, 0.006, 0.016), (0, 0.128, 0.064), bevel=0.001)
    add_sphere(bm, 7, 0.0035, (0, 0.128, 0.0735), segs=8, rings=6)
    # Reel mount on the right, with the cable feeding forward to the muzzle
    xcyl(bm, 0, 0.030, 0.022, 0.033)
    xcyl(bm, 2, 0.013, 0.033, 0.036, segs=16)
    sweep(bm, 5, [(0.052, 0.028, 0.026), (0.049, 0.062, 0.036), (0.044, 0.100, 0.030), (0.036, 0.128, 0.026)], [0.0035] * 4, 8)
    add_torus(bm, 1, 0.007, 0.0025, (0.044, 0.100, 0.030), (90, 0, 0), 14, 6)
    finish("GrappleLauncher", bm, mats, "weapons", "grapple_launcher.glb", uv_scale=3.0)


def prongs(bm, count, path, radii, mat, tip_mat, squash=0.6):
    """Hooked prongs from a (radial, forward) profile; the last segment is the barbed tip."""
    for k in range(count):
        a = math.tau * (k + 0.5) / count
        c, s = math.cos(a), math.sin(a)
        pts = [(c * r, y, s * r) for r, y in path]
        sweep(bm, mat, pts[:-1], radii[:-1], 8, squash)
        sweep(bm, tip_mat, pts[-2:], (radii[-2] * 1.12, 0.0012), 8, squash)


def build_head_claw():
    bm = start()
    ycyl(bm, 3, 0.022, -0.010, 0.010)
    ycyl(bm, 1, 0.011, 0.010, 0.085, segs=16)
    ycyl(bm, 2, 0.015, 0.022, 0.030, segs=16)
    add_torus(bm, 5, 0.0125, 0.0035, (0, 0.040, 0), (90, 0, 0), 18, 6)
    add_torus(bm, 5, 0.0125, 0.0035, (0, 0.047, 0), (90, 0, 0), 18, 6)
    ycyl(bm, 0, 0.017, 0.074, 0.106, 0.021)
    ycyl(bm, 6, 0.0212, 0.093, 0.097)
    ycyl(bm, 2, 0.021, 0.106, 0.116, 0.015)
    ycyl(bm, 1, 0.012, 0.116, 0.142, 0.002, segs=16)
    prongs(bm, 4, [(0.014, 0.096), (0.034, 0.122), (0.058, 0.124), (0.077, 0.106), (0.086, 0.078), (0.089, 0.046)],
           [0.0075, 0.0080, 0.0075, 0.0070, 0.0065, 0.001], 1, 2)
    finish("GrappleHeadClaw", bm, grapple_mats(), "weapons", "grapple_head_claw.glb")


def build_head_tensile():
    bm = start()
    # Spool of heavy steel cable in a guard cage, feeding a larger three-prong hook
    ycyl(bm, 3, 0.024, -0.010, 0.010)
    for y in (0.010, 0.074):
        ycyl(bm, 0, 0.046, y, y + 0.007)
        ycyl(bm, 2, 0.030, y - 0.002, y + 0.009)
    ycyl(bm, 3, 0.022, 0.012, 0.078)
    for k in range(8):
        add_torus(bm, 9, 0.032 + (k % 2) * 0.0015, 0.0045, (0, 0.0225 + k * 0.0070, 0), (90, 0, 0), 28, 8)
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 2
        ycyl(bm, 1, 0.0042, 0.008, 0.083, x=math.cos(a) * 0.043, z=math.sin(a) * 0.043, segs=10)
    ycyl(bm, 1, 0.014, 0.081, 0.130, segs=18)
    ycyl(bm, 0, 0.022, 0.118, 0.152, 0.026)
    ycyl(bm, 7, 0.0264, 0.138, 0.142)
    ycyl(bm, 2, 0.026, 0.152, 0.164, 0.018)
    ycyl(bm, 1, 0.015, 0.164, 0.194, 0.002, segs=16)
    path = [(0.018, 0.140), (0.044, 0.170), (0.074, 0.170), (0.097, 0.146), (0.106, 0.110), (0.108, 0.070)]
    prongs(bm, 3, path, [0.0105, 0.0110, 0.0105, 0.0095, 0.0085, 0.001], 1, 2, 0.7)
    prongs(bm, 3, [(r * 0.97 - 0.004, y - 0.007) for r, y in path[:4]] + [(0.092, 0.118)], [0.006, 0.0062, 0.006, 0.005, 0.001], 3, 3, 1.5)
    finish("GrappleHeadTensile", bm, grapple_mats(), "weapons", "grapple_head_tensile.glb")


def build_head_mag():
    bm = start()
    # Magnetic harpoon: copper coils on a glowing core, magnet fins, barbed spear tip
    ycyl(bm, 3, 0.024, -0.010, 0.014)
    ycyl(bm, 2, 0.026, 0.014, 0.022)
    ycyl(bm, 6, 0.0105, 0.022, 0.150, segs=16)
    for k in range(7):
        add_torus(bm, 8, 0.0165, 0.0042, (0, 0.034 + k * 0.0145, 0), (90, 0, 0), 24, 8)
    ycyl(bm, 0, 0.024, 0.134, 0.156, 0.020)
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 2
        deg = -math.degrees(a)
        c, s = math.cos(a), math.sin(a)
        add_box(bm, 0, (0.011, 0.128, 0.013), (c * 0.029, 0.080, s * 0.029), (0, deg, 0), bevel=0.002)
        add_box(bm, 1, (0.016, 0.036, 0.018), (c * 0.032, 0.132, s * 0.032), (0, deg, 0), bevel=0.003)
        add_box(bm, 6, (0.003, 0.070, 0.004), (c * 0.0355, 0.076, s * 0.0355), (0, deg, 0), bevel=0.0008)
        # Spear barbs swept back from the tip
        sweep(bm, 2, [(c * 0.010, 0.200, s * 0.010), (c * 0.026, 0.182, s * 0.026), (c * 0.046, 0.156, s * 0.046)], [0.0065, 0.0055, 0.001], 8, 0.5)
    ycyl(bm, 1, 0.013, 0.156, 0.196, segs=16)
    ycyl(bm, 1, 0.017, 0.196, 0.252, 0.0008, segs=6)
    ycyl(bm, 2, 0.018, 0.190, 0.197, segs=16)
    finish("GrappleHeadMag", bm, grapple_mats(), "weapons", "grapple_head_mag.glb")


def reel_drum(bm, width, r, cable, turns):
    xcyl(bm, 3, r * 0.72, 0, width)
    step = (width - 0.008) / turns
    for k in range(turns):
        add_torus(bm, cable, r * 0.80 + (k % 2) * 0.0012, step * 0.60, (0.004 + step * (k + 0.5), 0, 0), (0, 90, 0), 32, 8)


def build_reel_std():
    bm = start()
    reel_drum(bm, 0.034, 0.040, 5, 5)
    xcyl(bm, 0, 0.041, -0.001, 0.004)
    xcyl(bm, 0, 0.041, 0.033, 0.038)
    xcyl(bm, 2, 0.013, 0.038, 0.046, segs=16)
    for k in range(6):
        a = math.tau * k / 6
        xcyl(bm, 2, 0.0035, 0.038, 0.0405, y=math.cos(a) * 0.032, z=math.sin(a) * 0.032, segs=8)
    # Hand crank
    sweep(bm, 1, [(0.045, 0, 0), (0.047, -0.020, 0.018), (0.047, -0.036, 0.034)], [0.0055, 0.0045, 0.0055], 8)
    xcyl(bm, 4, 0.0075, 0.046, 0.072, 0.0065, y=-0.036, z=0.034, segs=14)
    finish("GrappleReelStd", bm, grapple_mats(), "weapons", "grapple_reel_std.glb")


def build_reel_quick():
    bm = start()
    reel_drum(bm, 0.036, 0.044, 9, 6)
    xcyl(bm, 1, 0.045, -0.001, 0.004)
    # Spoked outer flange around a glowing clutch
    add_torus(bm, 1, 0.042, 0.0045, (0.040, 0, 0), (0, 90, 0), 36, 8)
    for k in range(5):
        a = 360 * k / 5
        r = math.radians(a)
        add_box(bm, 1, (0.006, 0.028, 0.008), (0.040, math.cos(r) * 0.027, math.sin(r) * 0.027), (a, 0, 0), bevel=0.0015)
    xcyl(bm, 0, 0.017, 0.034, 0.048)
    add_torus(bm, 6, 0.0145, 0.0028, (0.048, 0, 0), (0, 90, 0), 24, 8)
    xcyl(bm, 2, 0.009, 0.046, 0.053, segs=14)
    add_torus(bm, 6, 0.0365, 0.0016, (0.0385, 0, 0), (0, 90, 0), 36, 6)
    # Quick-release lever
    sweep(bm, 2, [(0.050, 0, 0), (0.054, -0.024, 0.026), (0.050, -0.046, 0.050)], [0.0055, 0.0050, 0.0060], 8)
    add_sphere(bm, 6, 0.0075, (0.050, -0.048, 0.052), segs=14, rings=8)
    finish("GrappleReelQuick", bm, grapple_mats(), "weapons", "grapple_reel_quick.glb")


def build_reel_turbo():
    bm = start()
    reel_drum(bm, 0.032, 0.046, 9, 5)
    xcyl(bm, 0, 0.048, -0.001, 0.004)
    xcyl(bm, 0, 0.048, 0.031, 0.036)
    # Finned motor with copper windings and an amber turbine face
    xcyl(bm, 3, 0.034, 0.036, 0.080)
    for k in range(4):
        add_torus(bm, 8, 0.0335, 0.0036, (0.043 + k * 0.0075, 0, 0), (0, 90, 0), 32, 8)
    for k in range(8):
        a = 360 * (k + 0.5) / 8
        r = math.radians(a)
        add_box(bm, 1, (0.040, 0.010, 0.004), (0.056, math.cos(r) * 0.040, math.sin(r) * 0.040), (a, 0, 0), bevel=0.001)
    xcyl(bm, 2, 0.040, 0.074, 0.084, 0.036)
    xcyl(bm, 7, 0.028, 0.083, 0.0850)
    for k in range(6):
        add_box(bm, 3, (0.004, 0.056, 0.0045), (0.0860, 0, 0), (30 * k, 0, 0), bevel=0.001)
    xcyl(bm, 2, 0.009, 0.085, 0.093, 0.006, segs=14)
    # Twin exhausts sweeping rearwards
    for dz in (0.014, -0.014):
        sweep(bm, 1, [(0.056, -0.034, dz), (0.060, -0.052, dz * 1.1), (0.060, -0.074, dz * 1.4)], [0.0070, 0.0072, 0.0085], 12)
        ycyl(bm, 7, 0.0058, -0.0760, -0.0735, x=0.060, z=dz * 1.4, segs=12)
    finish("GrappleReelTurbo", bm, grapple_mats(), "weapons", "grapple_reel_turbo.glb")


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["table", "workbench", "grapple"]
    if "table" in want:
        build_mission_table()
    if "workbench" in want:
        build_workbench()
    if "grapple" in want:
        for fn in (build_launcher, build_head_claw, build_head_tensile, build_head_mag,
                   build_reel_std, build_reel_quick, build_reel_turbo):
            fn()
