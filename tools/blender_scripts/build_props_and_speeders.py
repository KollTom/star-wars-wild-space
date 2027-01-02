"""
Star Wars: Wild Space — crates, lockers, ores, Force shrine, the three speeders and the Delta-7.
Run: python tools/blender_scripts/build_props_and_speeders.py [-- props speeder_74z landspeeder_x34 repulsor_skiff delta7]

Same axes and kit as build_medium_ships.py: bow is +Y (Godot -Z), ground at Z 0.
props.glb holds one mesh per prop; scripts/worlds/prop_models.gd looks them up by node name.
Sizes follow the collision boxes in salvage_crate.gd, resource_node.gd and enterable_house_builder.gd, and the
seats, cameras and upgrade mounts in vehicle_catalog.gd, ship_catalog.gd and modular_catalog.gd.
"""
import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector, noise

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import clear_scene, make_pbr_mat, add_box, add_cyl, add_sphere, add_torus, export_glb
from build_medium_ships import (
    ROOT, TEX, IVORY, SLATE, GUN, CRIMSON, OLIVE, TAN, GLASS, CYAN, AMBER, BRASS, GRATE, LEATHER, CONSOLE,
    COPPER, SCREEN, RUBBER, MIRROR, Hull, ship_mats, quad, tube, patch, plating, greebles, engine, gear, finish,
)

MODELS = os.path.join(ROOT, "assets", "models")
TEX_WORLD = os.path.join(ROOT, "assets", "textures", "kessara")
RUST, BROWN, ROCK, DARKROCK, STONE, BLUESTEEL, SILVER, KYBER, KYBERTIP, TIBANNA, PCB, GREEN, WINDSHIELD, RED, SADDLE, LINEN, CLOTH, SHEEN, PANE, BRONZE = range(21, 41)


def all_mats():
    def tex(name, key, metallic, roughness, tint, tex_dir=TEX):
        return make_pbr_mat(name, key, tex_dir=tex_dir, metallic=metallic, roughness=roughness, tint=(*tint, 1.0))

    def lit(name, col, em, strength, roughness=0.12):
        return make_pbr_mat(name, None, tint=(*col, 1.0), metallic=0.0, roughness=roughness, emission=((*em, 1.0), strength))
    return ship_mats() + [
        tex("PaintRust", "hull_plated_ivory", 0.20, 0.58, (0.64, 0.25, 0.15)),
        tex("PaintBrown", "hull_plated_ivory", 0.28, 0.56, (0.50, 0.31, 0.19)),
        tex("OreRock", "adobe_plaster", 0.0, 0.92, (0.17, 0.13, 0.11), TEX_WORLD),
        tex("OreRockDark", "adobe_plaster", 0.0, 0.88, (0.035, 0.040, 0.055), TEX_WORLD),
        tex("ShrineStone", "adobe_plaster", 0.0, 0.90, (0.30, 0.31, 0.32), TEX_WORLD),
        make_pbr_mat("OreDurasteel", None, tint=(0.20, 0.27, 0.37, 1.0), metallic=0.55, roughness=0.38),
        make_pbr_mat("OreBeskar", None, tint=(0.80, 0.84, 0.90, 1.0), metallic=0.62, roughness=0.20),
        lit("KyberCrystal", (0.10, 0.52, 0.80), (0.05, 0.55, 1.0), 0.55),
        lit("KyberTip", (0.55, 0.92, 1.0), (0.30, 0.85, 1.0), 1.3),
        lit("TibannaGas", (0.85, 0.20, 0.02), (1.0, 0.22, 0.02), 0.6),
        make_pbr_mat("RelayBoard", None, tint=(0.02, 0.17, 0.08, 1.0), metallic=0.1, roughness=0.45),
        lit("GlowGreen", (0.10, 0.60, 0.25), (0.12, 1.0, 0.38), 1.8),
        make_pbr_mat("Windshield", None, tint=(0.50, 0.68, 0.76, 1.0), metallic=0.2, roughness=0.05, alpha=0.20, double_sided=True),
        lit("GlowRed", (0.30, 0.02, 0.01), (1.0, 0.10, 0.04), 2.2),
        tex("SaddleLeather", "leather_worn", 0.0, 0.62, (0.62, 0.50, 0.42), os.path.join(ROOT, "assets", "textures", "characters")),
        make_pbr_mat("BedLinen", None, tint=(0.56, 0.50, 0.40, 1.0), metallic=0.0, roughness=0.95),
        tex("BedBlanket", "cloth_tunic", 0.0, 0.92, (0.42, 0.16, 0.10), os.path.join(ROOT, "assets", "textures", "characters")),
        make_pbr_mat("MirrorSheen", None, tint=(0.80, 0.90, 0.94, 1.0), metallic=0.3, roughness=0.15),
        make_pbr_mat("MirrorPane", None, tint=(0.16, 0.30, 0.36, 1.0), metallic=0.35, roughness=0.10, emission=((0.16, 0.34, 0.40, 1.0), 0.35)),
        make_pbr_mat("MirrorBronze", None, tint=(0.30, 0.13, 0.06, 1.0), metallic=0.40, roughness=0.42),
    ]


# ------------------------------------------------------------------ kit

def rod(bm, mat, p0, p1, r, segs=10, r2=None):
    a, b = Vector(p0), Vector(p1)
    temp = bmesh.new()
    bmesh.ops.create_cone(temp, cap_ends=True, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=(b - a).length)
    place(bm, temp, mat, Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat('Z', 'Y').to_matrix().to_4x4(), True)


def place(bm, temp, mat, m, smooth=False):
    """Move a temporary bmesh into bm. mat None keeps the material of each face."""
    vm = {v: bm.verts.new(m @ v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index, nf.smooth = f.material_index if mat is None else mat, smooth
    temp.free()


def hose(bm, mat, pts, r, segs=8, steps=6):
    """Pipe through points, rounded with a Catmull-Rom curve."""
    p = [Vector(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    path = []
    for i in range(1, len(p) - 2):
        for k in range(steps):
            t = k / steps
            path.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                               + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    path.append(p[-2])
    rings = []
    for i, c in enumerate(path):
        q = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).to_track_quat('Z', 'Y')
        rings.append([bm.verts.new(c + q @ Vector((math.cos(a) * r, math.sin(a) * r, 0))) for a in (math.tau * k / segs for k in range(segs))])
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            quad(bm, mat, (a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    quad(bm, mat, rings[0], False)
    quad(bm, mat, rings[-1], False)


def slab(bm, mat, pts, thick, bevel=0.0):
    """Flat polygon of 3D points, thickened both ways, with chamfered edges."""
    p = [Vector(q) for q in pts]
    n = (p[1] - p[0]).cross(p[2] - p[0]).normalized() * thick / 2
    temp = bmesh.new()
    lo, hi = [temp.verts.new(q - n) for q in p], [temp.verts.new(q + n) for q in p]
    temp.faces.new(lo[::-1])
    temp.faces.new(hi)
    for i in range(len(p)):
        j = (i + 1) % len(p)
        temp.faces.new((lo[i], lo[j], hi[j], hi[i]))
    if bevel:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
    place(bm, temp, mat, Matrix.Identity(4))


def rock(bm, mat, center, size, seed, rough=0.28, sub=2):
    """Chipped boulder with its underside cut flat just below the ground."""
    temp = bmesh.new()
    bmesh.ops.create_icosphere(temp, subdivisions=sub, radius=1.0)
    off = Vector((seed * 7.3, seed * 3.1, seed * 1.7))
    for v in temp.verts:
        k = 1.0 + noise.noise(v.co * 1.5 + off) * rough * 1.6 + noise.noise(v.co * 3.7 + off) * rough * 0.6
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, max(v.co.z * size[2] * k, -0.05 - center[2])))
    place(bm, temp, mat, Matrix.Translation(center))


def crystal(bm, mat, base, lean, r, length, sides=6, tip=0.28, tip_mat=None, seed=0):
    """Faceted prism with a pointed end. lean is (degrees from upright, compass degrees)."""
    rng = random.Random(seed)
    rot = Matrix.Rotation(math.radians(lean[1]), 4, 'Z') @ Matrix.Rotation(math.radians(lean[0]), 4, 'Y')
    m = Matrix.Translation(base) @ rot
    rad = [r * rng.uniform(0.82, 1.12) for _ in range(sides)]
    def ring(z, k):
        return [bm.verts.new(m @ Vector((math.cos(math.tau * i / sides) * rad[i] * k, math.sin(math.tau * i / sides) * rad[i] * k,
                                         z + (rng.uniform(-0.12, 0.12) * r if k > 0.95 else 0)))) for i in range(sides)]
    a, b = ring(0, 0.82), ring(length * (1 - tip), 1.0)
    top = bm.verts.new(m @ Vector((r * 0.12, 0, length)))
    quad(bm, mat, a, False)
    for i in range(sides):
        j = (i + 1) % sides
        quad(bm, mat, (a[i], a[j], b[j], b[i]), False)
        quad(bm, mat if tip_mat is None else tip_mat, (b[i], b[j], top), False)


def cut(bm, cutter, mats):
    """Boolean difference; the new walls keep the cutter's material."""
    objs = []
    for b in (bm, cutter):
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        me = bpy.data.meshes.new("cut")
        b.to_mesh(me)
        for m in mats:
            me.materials.append(m)
        objs.append(bpy.data.objects.new("cut", me))
        bpy.context.scene.collection.objects.link(objs[-1])
    mod = objs[0].modifiers.new("cut", 'BOOLEAN')
    mod.operation, mod.solver, mod.object = 'DIFFERENCE', 'EXACT', objs[1]
    done = objs[0].evaluated_get(bpy.context.evaluated_depsgraph_get())
    bm.clear()
    bm.from_mesh(done.to_mesh())
    cutter.free()
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)


# ------------------------------------------------------------------ props

def crate(name, mats, rare):
    """1.06 x 0.72 x 0.68, the size of the old box."""
    bm = bmesh.new()
    shell, frame, trim, glow = (SLATE, GUN, BRASS, CYAN) if rare else (BROWN, GUN, COPPER, AMBER)
    if rare:  # armoured strongbox: eight-sided, domed lid, thick bands
        tube(bm, shell, Hull('x', [(-0.48, 0, 0.30, 0.31, 0.22, 0.22, 5), (0.48, 0, 0.30, 0.31, 0.22, 0.22, 5)]), 1, 24)
        tube(bm, shell, Hull('x', [(-0.49, 0, 0.47, 0.32, 0.19, 0.04, 2.6), (0.49, 0, 0.47, 0.32, 0.19, 0.04, 2.6)]), 1, 24)
        for x in (-0.44, 0.0, 0.44):
            tube(bm, frame, Hull('x', [(x - 0.07, 0, 0.44, 0.345, 0.24, 0.38, 3.4), (x + 0.07, 0, 0.44, 0.345, 0.24, 0.38, 3.4)]), 1, 24)
        for s in (-1, 1):
            for x in (-0.22, 0.22):
                add_box(bm, glow, (0.20, 0.02, 0.05), (x, s * 0.318, 0.35), bevel=0.0)
                add_box(bm, frame, (0.24, 0.02, 0.09), (x, s * 0.311, 0.35), bevel=0.005)
            add_cyl(bm, trim, 0.085, 0.05, (0, s * 0.345, 0.40), (90, 0, 0), segs=20)
            add_cyl(bm, glow, 0.045, 0.06, (0, s * 0.348, 0.40), (90, 0, 0), segs=6)
            for x in (-0.44, 0.44):
                for z in (0.32, 0.50):
                    add_sphere(bm, trim, 0.022, (x, s * 0.338, z), segs=8, rings=6)
        for x in (-0.44, 0.44):
            add_box(bm, frame, (0.15, 0.56, 0.10), (x, 0, 0.05), bevel=0.02)
    else:  # scuffed cargo case: ribbed walls, steel corners, clamped lid
        add_box(bm, shell, (0.98, 0.64, 0.44), (0, 0, 0.28), bevel=0.03)
        add_box(bm, shell, (1.00, 0.66, 0.13), (0, 0, 0.585), bevel=0.04, segs=2)
        add_box(bm, RUBBER, (0.99, 0.65, 0.03), (0, 0, 0.51), bevel=0.0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                add_box(bm, frame, (0.13, 0.13, 0.64), (sx * 0.465, sy * 0.295, 0.33), bevel=0.025)
                add_box(bm, frame, (0.17, 0.17, 0.08), (sx * 0.445, sy * 0.275, 0.04), bevel=0.02)
        for s in (-1, 1):
            for x in (-0.31, -0.155, 0.0, 0.155, 0.31):
                add_box(bm, shell, (0.07, 0.03, 0.30), (x, s * 0.325, 0.24), bevel=0.012)
            for x in (-0.24, 0.24):
                add_box(bm, frame, (0.10, 0.05, 0.16), (x, s * 0.338, 0.51), bevel=0.012)
                add_box(bm, trim, (0.05, 0.03, 0.07), (x, s * 0.362, 0.50), bevel=0.008)
            add_box(bm, glow, (0.22, 0.02, 0.035), (0, s * 0.335, 0.455), bevel=0.0)
        add_box(bm, IVORY, (0.40, 0.30, 0.012), (0, 0, 0.652), bevel=0.004)
        add_box(bm, CRIMSON, (0.40, 0.07, 0.014), (0, 0, 0.654), bevel=0.0)
        for y in (-0.22, 0.22):
            add_box(bm, frame, (0.80, 0.05, 0.03), (0, y, 0.655), bevel=0.01)
    for s in (-1, 1):  # carry handles
        hose(bm, trim, [(s * 0.50, -0.13, 0.42), (s * 0.535, -0.11, 0.41), (s * 0.535, 0.11, 0.41), (s * 0.50, 0.13, 0.42)], 0.014, 6, 3)
    finish(name, bm, mats, uv_scale=0.8)


def supply_locker(mats):
    """1.1 x 0.55 x 1.65; the doors face -Y (into the room)."""
    bm = bmesh.new()
    add_box(bm, GUN, (1.08, 0.50, 0.12), (0, 0.01, 0.06), bevel=0.02)
    add_box(bm, OLIVE, (1.04, 0.46, 1.42), (0, 0.02, 0.83), bevel=0.05, segs=2)
    add_box(bm, GUN, (1.10, 0.53, 0.10), (0, 0.01, 1.58), bevel=0.03)
    for s in (-1, 1):
        add_box(bm, GUN, (0.07, 0.51, 1.46), (s * 0.51, 0.01, 0.84), bevel=0.02)
        add_box(bm, OLIVE, (0.44, 0.05, 1.28), (s * 0.235, -0.225, 0.84), bevel=0.02)   # door
        add_box(bm, IVORY, (0.32, 0.02, 0.30), (s * 0.235, -0.252, 0.36), bevel=0.01)   # kick plate
        for k in range(5):
            add_box(bm, RUBBER, (0.26, 0.02, 0.022), (s * 0.235, -0.250, 0.62 + k * 0.05), (18, 0, 0), bevel=0.0)
        for z in (0.34, 0.84, 1.34):
            add_cyl(bm, BRASS, 0.018, 0.10, (s * 0.462, -0.258, z), segs=8)
        hose(bm, BRASS, [(s * 0.065, -0.25, 0.80), (s * 0.065, -0.292, 0.82), (s * 0.065, -0.292, 1.00), (s * 0.065, -0.25, 1.02)], 0.013, 6, 3)
    add_box(bm, GUN, (0.72, 0.06, 0.27), (0, -0.238, 1.31), bevel=0.02)   # lit sign over both doors
    add_box(bm, AMBER, (0.40, 0.02, 0.16), (-0.12, -0.268, 1.31), bevel=0.0)
    for k, w in enumerate((0.30, 0.20, 0.26)):
        add_box(bm, GUN, (w, 0.022, 0.014), (-0.27 + w / 2, -0.270, 1.355 - k * 0.045), bevel=0.0)
    for i in range(3):
        for k in range(3):
            add_box(bm, IVORY, (0.036, 0.02, 0.036), (0.18 + i * 0.05, -0.270, 1.36 - k * 0.05), bevel=0.004)
    add_box(bm, CRIMSON, (0.10, 0.47, 0.10), (0.36, 0.02, 1.49), bevel=0.0)
    for x in (-0.36, -0.28):
        hose(bm, COPPER, [(x, 0.12, 1.60), (x, 0.12, 1.70), (x, 0.20, 1.74), (x, 0.38, 1.74)], 0.022, 8, 4)
    finish("SupplyLocker", bm, mats, uv_scale=0.7)


def wardrobe_mirror(mats):
    """1.42 x 0.52 x 2.3; the mirror faces -Y."""
    bm = bmesh.new()
    add_box(bm, GUN, (1.54, 0.60, 0.14), (0, 0, 0.07), bevel=0.03)
    add_box(bm, SLATE, (1.42, 0.46, 2.10), (0, 0.04, 1.16), bevel=0.06, segs=2)
    add_box(bm, GUN, (1.54, 0.60, 0.12), (0, 0, 2.25), bevel=0.04)
    for s in (-1, 1):
        for x, r in ((0.655, 0.04), (0.585, 0.022)):
            add_cyl(bm, BRASS, r, 1.96, (s * x, -0.23, 1.17), segs=12)
        add_box(bm, AMBER, (0.030, 0.03, 1.60), (s * 0.545, -0.225, 1.17), bevel=0.0)
    glass = Hull('y', [(-0.245, 0, 1.17, 0.50, 0.92, 0.92, 7), (-0.18, 0, 1.17, 0.50, 0.92, 0.92, 7)])
    rim = Hull('y', [(-0.232, 0, 1.17, 0.535, 0.955, 0.955, 7), (-0.18, 0, 1.17, 0.535, 0.955, 0.955, 7)])
    tube(bm, BRASS, rim, 1, 40)
    tube(bm, MIRROR, glass, 1, 40)
    add_box(bm, AMBER, (0.80, 0.03, 0.05), (0, -0.305, 2.25), bevel=0.0)
    for x in (-0.12, 0.0, 0.12):
        add_cyl(bm, CYAN if x == 0 else BRASS, 0.022, 0.03, (x, -0.30, 0.08), (90, 0, 0), segs=10)
    finish("WardrobeMirror", bm, mats, uv_scale=0.6)


def standing_mirror(mats):
    """Free-standing plaza mirror, 1.7 x 0.64 x 2.5, with glass on both sides."""
    bm = bmesh.new()
    add_box(bm, GUN, (1.70, 0.64, 0.12), (0, 0, 0.06), bevel=0.03)
    add_box(bm, BRONZE, (1.50, 0.50, 0.10), (0, 0, 0.16), bevel=0.03)
    for s in (-1, 1):
        for f in (-1, 1):
            add_box(bm, BRONZE, (0.16, 0.14, 0.08), (s * 0.74, f * 0.26, 0.14), bevel=0.02)
            rod(bm, GUN, (s * 0.72, f * 0.25, 0.16), (s * 0.72, f * 0.06, 0.78), 0.028)
        add_cyl(bm, BRONZE, 0.060, 2.02, (s * 0.72, 0, 1.20), segs=16)
        for z, r in ((0.27, 0.095), (0.80, 0.080), (1.32, 0.105), (2.18, 0.085)):
            add_cyl(bm, BRASS, r, 0.07, (s * 0.72, 0, z), segs=18)
        add_sphere(bm, BRASS, 0.085, (s * 0.72, 0, 2.29), segs=14, rings=8)
        add_cyl(bm, BRASS, 0.045, 0.16, (s * 0.645, 0, 1.32), (0, 90, 0), segs=12)     # the glass hangs on these
        for f in (-1, 1):
            add_box(bm, AMBER, (0.030, 0.02, 1.16), (s * 0.72, f * 0.062, 1.76 - 0.20), bevel=0.0)
    def oval(hw, hh, d, e=3.4):
        return Hull('y', [(-d, 0, 1.30, hw, hh, hh, e), (d, 0, 1.30, hw, hh, hh, e)])
    tube(bm, GUN, oval(0.625, 1.015, 0.050), 1, 48)
    for d, k in ((0.066, 0.0), (0.080, 0.022)):     # stepped rim around both panes
        for f in (-1, 1):
            ring = bmesh.new()
            tube(ring, BRASS if k else BRONZE, oval(0.610 - k, 1.000 - k, 0.030), 1, 48)
            hole = bmesh.new()
            tube(hole, BRASS, oval(0.535 - 0.004 * (k > 0), 0.925 - 0.004 * (k > 0), 0.08), 1, 48)
            cut(ring, hole, mats)
            place(bm, ring, None, Matrix.Translation((0, f * (d - 0.030), 0)), True)
    tube(bm, PANE, oval(0.545, 0.935, 0.056), 1, 48)
    for f in (-1, 1):     # bright sheen across the glass
        for x, w in ((-0.10, 0.10), (0.06, 0.035)):
            add_box(bm, SHEEN, (w, 0.004, 1.15), (x, f * 0.0565, 1.36), (0, 28 * f, 0), bevel=0.0)
        for k in range(5):
            a = math.radians(50 + k * 20)
            add_cyl(bm, AMBER, 0.022, 0.03, (math.cos(a) * 0.585, f * 0.080, 1.30 + math.sin(a) * 0.965), (90, 0, 0), segs=10)
    add_box(bm, BRONZE, (0.34, 0.14, 0.11), (0, 0, 2.37), bevel=0.03)
    add_box(bm, BRASS, (0.14, 0.17, 0.14), (0, 0, 2.42), (0, 45, 0), bevel=0.02)
    for f in (-1, 1):
        add_box(bm, CYAN, (0.06, 0.02, 0.06), (0, f * 0.09, 2.42), (0, 45, 0), bevel=0.0)
        for x in (-0.12, 0.0, 0.12):
            add_cyl(bm, CYAN if x == 0 else BRASS, 0.022, 0.03, (x, f * 0.325, 0.07), (90, 0, 0), segs=10)
    finish("StandingMirror", bm, mats, uv_scale=0.6)


def bed(mats):
    """1.15 x 2.05, mattress top at about 0.66; the pillow is at +Y (Godot -Z)."""
    bm = bmesh.new()
    for s in (-1, 1):
        add_box(bm, GUN, (0.10, 2.02, 0.16), (s * 0.525, 0, 0.36), bevel=0.02)
        for y in (-0.94, 0.94):
            add_box(bm, GUN, (0.12, 0.14, 0.38), (s * 0.505, y, 0.19), bevel=0.02)
        add_box(bm, BRASS, (0.012, 1.60, 0.03), (s * 0.578, 0, 0.38), bevel=0.0)
    for y in (-0.44, 0.44):   # two drawers under the mattress, on both sides
        add_box(bm, OLIVE, (0.98, 0.80, 0.22), (0, y, 0.17), bevel=0.02)
        for s in (-1, 1):
            add_box(bm, BRASS, (0.03, 0.22, 0.03), (s * 0.50, y, 0.19), bevel=0.006)
    add_box(bm, SLATE, (0.98, 1.92, 0.06), (0, 0, 0.36), bevel=0.0)
    def soft(mat, y0, y1, x, z, hw, up, down, e=5.0, r=0.06):
        tube(bm, mat, Hull('y', [(y0, x, z, hw - r, up * 0.6, down, e), (y0 + r, x, z, hw, up, down, e), (y1 - r, x, z, hw, up, down, e), (y1, x, z, hw - r, up * 0.6, down, e)]), 6, 20)
    soft(LINEN, -0.96, 0.96, 0, 0.50, 0.50, 0.12, 0.12)
    soft(CLOTH, -0.985, 0.34, 0, 0.51, 0.535, 0.145, 0.16, 6.0)        # blanket over the edges
    soft(LINEN, 0.24, 0.42, 0, 0.52, 0.54, 0.150, 0.14, 6.0, 0.03)     # turned-down sheet
    for y in (-0.70, -0.60):
        soft(TAN, y - 0.03, y + 0.03, 0, 0.51, 0.54, 0.150, 0.16, 6.0, 0.005)
    soft(LINEN, 0.56, 0.90, 0, 0.66, 0.34, 0.075, 0.06, 2.8, 0.05)     # pillow
    add_box(bm, GUN, (1.14, 0.07, 0.72), (0, 0.985, 0.50), bevel=0.03)
    add_box(bm, SADDLE, (0.90, 0.05, 0.30), (0, 0.945, 0.76 - 0.10), bevel=0.02)
    add_box(bm, AMBER, (0.36, 0.03, 0.03), (0, 0.945, 0.835), bevel=0.0)   # reading light
    finish("Bed", bm, mats, uv_scale=0.8)


def ore_durasteel(mats):
    """Stepped blue-steel cubes growing out of a rusty boulder."""
    bm = bmesh.new()
    rock(bm, ROCK, (0, 0, 0.12), (0.60, 0.56, 0.36), 1)
    rock(bm, ROCK, (0.38, -0.30, 0.05), (0.24, 0.20, 0.18), 2)
    rng = random.Random(5)
    for x, y, z, s, lean, yaw in ((0.0, 0.02, 0.62, 0.46, 14, 20), (-0.28, 0.16, 0.46, 0.34, -20, 50), (0.27, 0.14, 0.42, 0.32, 24, -15),
                                  (0.06, -0.30, 0.40, 0.30, 18, 80), (-0.24, -0.20, 0.34, 0.24, -12, 10), (0.03, 0.05, 0.94, 0.28, 14, 20)):
        add_box(bm, BLUESTEEL, (s, s, s), (x, y, z), (lean, lean * 0.6, yaw), bevel=s * 0.05)
        for _ in range(5):  # smaller cubes stepping out of each face
            d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.2, 1))).normalized() * s * 0.52
            k = s * rng.uniform(0.28, 0.52)
            add_box(bm, rng.choice((BLUESTEEL, BLUESTEEL, SLATE)), (k, k, k), (x + d.x, y + d.y, z + d.z), (lean, lean * 0.6, yaw), bevel=k * 0.06)
    finish("Ore_durasteel", bm, mats, uv_scale=0.8)


def ore_beskar(mats):
    """Tight bundle of polished silver columns breaking out of black rock."""
    bm = bmesh.new()
    rock(bm, DARKROCK, (-0.38, 0.10, 0.16), (0.24, 0.38, 0.34), 11)
    rock(bm, DARKROCK, (0.36, -0.14, 0.12), (0.24, 0.36, 0.28), 12)
    rock(bm, DARKROCK, (0.02, 0.02, 0.04), (0.56, 0.52, 0.20), 13)
    rng = random.Random(3)
    cells = [(0, 0)] + [(math.cos(k * math.pi / 3) * 0.215, math.sin(k * math.pi / 3) * 0.215) for k in range(6)]
    for k, (x, y) in enumerate(cells):
        h = 1.16 if k == 0 else (0.94, 0.70, 0.86, 0.58, 0.78, 0.48)[k - 1]
        lean = Matrix.Translation((x, y, 0.05)) @ Matrix.Rotation(x * 0.55, 4, 'Y') @ Matrix.Rotation(-y * 0.55, 4, 'X')
        col = bmesh.new()
        for z0, z1, r, m in ((0, h * 0.62, 0.116, SILVER), (h * 0.62, h * 0.62 + 0.03, 0.104, GUN), (h * 0.62 + 0.03, h - 0.03, 0.116, SILVER)):
            add_cyl(col, m, r, z1 - z0, (0, 0, (z0 + z1) / 2), segs=6, smooth=False)
        add_cyl(col, SILVER, 0.116, 0.03, (0, 0, h - 0.015), segs=6, r2=0.088, smooth=False)
        add_cyl(col, GUN, 0.050, 0.006, (0, 0, h + 0.001), segs=6, smooth=False)
        place(bm, col, None, lean)
    for x, y, z, s in ((-0.40, -0.36, 0.22, 0.05), (0.42, -0.36, 0.18, 0.045), (0.50, 0.20, 0.26, 0.04), (-0.50, 0.30, 0.30, 0.04)):
        crystal(bm, SILVER, (x, y, z), (50, math.degrees(math.atan2(y, x))), s, 0.16, 5, 0.3, seed=int(x * 100))
    finish("Ore_beskar", bm, mats, uv_scale=0.8)


def ore_kyber(mats):
    """Slim six-sided crystals with bright tips, spreading like a crown."""
    bm = bmesh.new()
    rock(bm, DARKROCK, (0, 0, 0.06), (0.52, 0.50, 0.24), 21)
    crystal(bm, KYBER, (0, 0, 0.12), (4, 40), 0.135, 1.24, tip_mat=KYBERTIP, seed=1)
    rng = random.Random(8)
    for k in range(6):
        crystal(bm, KYBER, (math.cos(k * 1.05) * 0.15, math.sin(k * 1.05) * 0.15, 0.12), (17 + rng.uniform(0, 11), k * 60 + rng.uniform(-9, 9)),
                rng.uniform(0.07, 0.10), rng.uniform(0.62, 0.96), tip_mat=KYBERTIP, seed=k + 2)
    for k in range(9):
        crystal(bm, KYBER, (math.cos(k * 0.7) * 0.32, math.sin(k * 0.7) * 0.32, 0.12), (38 + rng.uniform(0, 14), k * 40),
                rng.uniform(0.028, 0.05), rng.uniform(0.22, 0.40), tip_mat=KYBERTIP, seed=k + 20)
    finish("Ore_kyber", bm, mats, uv_scale=0.8)


def ore_tibanna(mats):
    """Three pressure canisters with glowing gas windows, strapped into a frame."""
    bm = bmesh.new()
    tube(bm, GUN, Hull('z', [(0.0, 0, 0, 0.54, 0.50, 0.50, 5), (0.12, 0, 0, 0.50, 0.46, 0.46, 5)]), 1, 24)
    for k, (x, y, h, yaw) in enumerate(((-0.21, 0.14, 1.16, 200), (0.23, 0.10, 0.98, 330), (0.0, -0.22, 0.84, 270))):
        add_cyl(bm, GUN, 0.20, 0.10, (x, y, 0.17), segs=20)
        add_cyl(bm, TIBANNA, 0.145, h - 0.44, (x, y, 0.22 + (h - 0.44) / 2), segs=20)
        add_cyl(bm, TAN, 0.185, 0.14, (x, y, h - 0.21), segs=20)
        add_sphere(bm, TAN, 0.185, (x, y, h - 0.14), (1, 1, 0.55), segs=20, rings=10)
        add_cyl(bm, CRIMSON, 0.19, 0.045, (x, y, h - 0.23), segs=20)
        for i in range(4):  # cage bars over the glass
            a = math.radians(yaw + 45 + i * 90)
            add_cyl(bm, GUN, 0.024, h - 0.40, (x + math.cos(a) * 0.165, y + math.sin(a) * 0.165, 0.20 + (h - 0.40) / 2), segs=8)
        add_torus(bm, GUN, 0.165, 0.020, (x, y, 0.20 + (h - 0.44) / 2), maj_segs=20, min_segs=6)
        add_cyl(bm, BRASS, 0.05, 0.12, (x, y, h - 0.01), segs=12)
        add_torus(bm, CRIMSON, 0.07, 0.014, (x, y, h + 0.06), maj_segs=16, min_segs=6)
        add_box(bm, BRASS, (0.14, 0.02, 0.014), (x, y, h + 0.06), (0, 0, yaw), bevel=0.0)
    hose(bm, COPPER, [(-0.21, 0.14, 1.12), (-0.10, 0.26, 1.20), (0.10, 0.26, 1.12), (0.23, 0.10, 0.94)], 0.022)
    hose(bm, RUBBER, [(0.23, 0.10, 0.94), (0.36, -0.10, 0.92), (0.20, -0.32, 0.86), (0.0, -0.22, 0.80)], 0.024)
    finish("Ore_tibanna", bm, mats, uv_scale=0.8)


def ore_circuits(mats):
    """Crashed relay: a cracked cabinet full of lit circuit boards under a bent dish."""
    bm = bmesh.new()
    rock(bm, ROCK, (0.05, 0.05, 0.0), (0.60, 0.54, 0.16), 31, rough=0.2)
    r = Matrix.Translation((-0.08, 0, 0.40)) @ Matrix.Rotation(math.radians(12), 4, 'Y') @ Matrix.Rotation(math.radians(-6), 4, 'X')
    box = bmesh.new()
    add_box(box, SLATE, (0.05, 0.46, 0.66), (-0.30, 0, 0), bevel=0.012)
    add_box(box, SLATE, (0.05, 0.46, 0.66), (0.30, 0, 0), bevel=0.012)
    add_box(box, GUN, (0.68, 0.52, 0.06), (0, 0, 0.34), bevel=0.015)
    add_box(box, GUN, (0.68, 0.52, 0.06), (0, 0, -0.34), bevel=0.015)
    rng = random.Random(4)
    for k in range(5):
        z = -0.24 + k * 0.12
        out = (0.02, 0.12, 0.0, 0.17, 0.05)[k]
        add_box(box, PCB, (0.52, 0.40, 0.022), (0, -out, z), bevel=0.0)
        for i in range(5):
            x = -0.20 + i * 0.10
            add_box(box, rng.choice((GUN, BRASS, GUN)), (0.06, rng.uniform(0.05, 0.10), 0.03), (x, -out - 0.12, z + 0.025), bevel=0.0)
            for y in (-0.201, 0.201):
                add_box(box, GREEN, (0.05, 0.012, 0.018), (x, y - out, z), bevel=0.0)
    place(bm, box, None, r)
    slab(bm, SLATE, [(-0.55, -0.40, 0.10), (-0.02, -0.52, 0.10), (0.06, -0.30, 0.42), (-0.46, -0.18, 0.44)], 0.035, 0.008)  # torn-off door
    rod(bm, GUN, (0.12, 0.10, 0.70), (0.26, 0.14, 1.06), 0.030)
    dish = Matrix.Translation((0.27, 0.12, 1.08)) @ Matrix.Rotation(math.radians(40), 4, 'Y') @ Matrix.Rotation(math.radians(24), 4, 'X')
    prof = [(0.04, 0.0), (0.15, 0.03), (0.25, 0.09), (0.31, 0.16), (0.30, 0.175), (0.24, 0.11), (0.14, 0.055), (0.03, 0.03)]
    rings = [[bm.verts.new(dish @ Vector((math.cos(a) * pr, math.sin(a) * pr, z))) for a in (math.tau * k / 20 for k in range(20))] for pr, z in prof]
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for k in range(20):
            quad(bm, IVORY if i >= 4 else GUN, (a[k], a[(k + 1) % 20], b[(k + 1) % 20], b[k]))
    quad(bm, GUN, rings[0], False)
    quad(bm, BRASS, rings[-1], False)
    rod(bm, BRASS, dish @ Vector((0, 0, 0.02)), dish @ Vector((0, 0, 0.24)), 0.012)
    add_sphere(bm, GREEN, 0.034, dish @ Vector((0, 0, 0.25)), segs=10, rings=8)
    for k, m in enumerate((CRIMSON, RUBBER, COPPER, RUBBER)):
        x = -0.24 + k * 0.13
        hose(bm, m, [(x, -0.16, 0.30 + k * 0.05), (x + 0.02, -0.34, 0.26), (x + 0.08, -0.44, 0.10), (x + 0.16, -0.50, 0.07)], 0.014, 6, 5)
    finish("Ore_circuits", bm, mats, uv_scale=0.8)


def force_shrine(mats):
    """Plinth radius 2.5, three 3.8 m monoliths around it; the holocron is its own node so it can turn."""
    bm = bmesh.new()
    for r0, r1, z0, z1 in ((2.50, 2.42, -0.10, 0.16), (2.16, 2.08, 0.16, 0.30), (1.78, 1.70, 0.30, 0.42)):
        tube(bm, STONE, Hull('z', [(z0, 0, 0, r0, r0, r0, 2), (z1, 0, 0, r1, r1, r1, 2)]), 1, 8)
    add_torus(bm, BRASS, 1.34, 0.035, (0, 0, 0.415), maj_segs=48, min_segs=6)
    add_torus(bm, CYAN, 1.20, 0.022, (0, 0, 0.415), maj_segs=48, min_segs=6)
    for k in range(12):  # rune inlays between the rings and the altar
        a = math.radians(k * 30 + 15)
        ln = 0.42 if k % 2 else 0.24
        add_box(bm, CYAN, (ln, 0.045, 0.02), (math.cos(a) * 0.86, math.sin(a) * 0.86, 0.418), (0, 0, math.degrees(a)), bevel=0.0)
        if k % 2:
            add_box(bm, CYAN, (0.045, 0.20, 0.02), (math.cos(a) * 1.02, math.sin(a) * 1.02, 0.418), (0, 0, math.degrees(a)), bevel=0.0)
    # altar
    tube(bm, STONE, Hull('z', [(0.40, 0, 0, 0.46, 0.46, 0.46, 2), (0.62, 0, 0, 0.30, 0.30, 0.30, 2), (0.94, 0, 0, 0.26, 0.26, 0.26, 2),
                               (1.16, 0, 0, 0.44, 0.44, 0.44, 2)]), 9, 8)
    add_torus(bm, BRASS, 0.40, 0.04, (0, 0, 1.17), maj_segs=32, min_segs=8)
    add_cyl(bm, CYAN, 0.30, 0.03, (0, 0, 1.17), segs=24)
    for i in range(3):
        a = math.tau * i / 3
        c, s = math.cos(a), -math.sin(a)   # -sin: same places as before once Y becomes Godot -Z
        side, deg = Vector((-s, c, 0)), math.degrees(math.atan2(s, c))
        def at(r, w, z):
            return Vector((c * r, s * r, z)) + side * w
        # tapering monolith that curves over the plinth like a claw, split by a glowing seam
        spine = [(0.10, 1.96, 0.36, 0.25), (0.9, 2.04, 0.35, 0.23), (1.8, 2.02, 0.32, 0.20), (2.7, 1.88, 0.27, 0.17), (3.4, 1.66, 0.20, 0.13), (3.8, 1.46, 0.09, 0.07)]
        rows = [[bm.verts.new(at(r + dr * d, dw * w, z)) for dr, dw in ((-1, -0.45), (-1, 0.45), (-0.5, 1), (0.7, 1), (1, 0.6), (1, -0.6), (0.7, -1), (-0.5, -1))]
                for z, r, w, d in spine]
        for p, q in zip(rows, rows[1:]):
            for k in range(8):
                quad(bm, STONE, (p[k], p[(k + 1) % 8], q[(k + 1) % 8], q[k]), False)
        quad(bm, STONE, rows[0], False)
        quad(bm, STONE, rows[-1], False)
        for (z0, r0, _, d0), (z1, r1, _, d1) in zip(spine[:-1], spine[1:-1]):
            p0, p1 = at(r0 - d0 - 0.004, 0, z0 + 0.06), at(r1 - d1 - 0.004, 0, z1 - 0.06)
            rod(bm, CYAN, p0, p1, 0.026, 6)
            m = (p0 + p1) / 2
            add_box(bm, CYAN, (0.03, 0.26, 0.035), m, (0, 0, deg), bevel=0.0)
        for z, r, w, d in ((0.62, 2.01, 0.37, 0.25), (2.28, 1.96, 0.31, 0.20)):
            add_box(bm, BRASS, (d * 2 + 0.04, w * 2 + 0.03, 0.10), at(r, 0, z), (0, 0, deg), bevel=0.03)
        rock(bm, STONE, at(2.30, 0.62, 0.10), (0.24, 0.20, 0.18), 41 + i, sub=2)
        rock(bm, STONE, at(2.10, -0.60, 0.16), (0.16, 0.18, 0.12), 45 + i, sub=2)
        b = a + math.pi / 3   # candles between the monoliths
        for k, h in enumerate((0.22, 0.14, 0.18)):
            x, y = math.cos(b + (k - 1) * 0.10) * 1.52, -math.sin(b + (k - 1) * 0.10) * 1.52
            add_cyl(bm, IVORY, 0.05, h, (x, y, 0.42 + h / 2), segs=10)
            add_sphere(bm, AMBER, 0.028, (x, y, 0.42 + h + 0.03), (1, 1, 1.9), segs=8, rings=6)
    finish("ForceShrine", bm, mats, uv_scale=0.35)

    bm = bmesh.new()
    h = 0.21
    add_box(bm, CYAN, (h * 1.62, h * 1.62, h * 1.62), bevel=0.0)
    for x in (-1, 1):
        for y in (-1, 1):
            for rot in ((0, 0, 0), (90, 0, 0), (0, 90, 0)):
                p = {0: (x * h, y * h, 0), 1: (x * h, 0, y * h), 2: (0, x * h, y * h)}[(rot[0] == 90) + 2 * (rot[1] == 90)]
                add_box(bm, BRASS, (0.055, 0.055, h * 2 + 0.055), p, rot, bevel=0.012)
            for z in (-1, 1):
                add_box(bm, BRASS, (0.13, 0.13, 0.13), (x * h, y * h, z * h), bevel=0.03)
    for ax in range(3):
        for s in (-1, 1):
            rot = ((0, 90, 0), (90, 0, 0), (0, 0, 0))[ax]
            p = [0, 0, 0]
            p[ax] = s * (h * 0.86)
            add_torus(bm, BRASS, 0.095, 0.014, p, rot, maj_segs=20, min_segs=6)
            add_cyl(bm, BRASS, 0.035, 0.03, p, rot, segs=6)
    finish("Holocron", bm, mats, uv_scale=1.0)


def build_props():
    clear_scene()
    mats = all_mats()
    crate("CrateCommon", mats, False)
    crate("CrateRare", mats, True)
    for f in (supply_locker, wardrobe_mirror, standing_mirror, bed, ore_durasteel, ore_circuits, ore_tibanna, ore_beskar, ore_kyber, force_shrine):
        f(mats)
    save(os.path.join(MODELS, "worlds", "props", "props.glb"))


def save(path):
    for o in bpy.data.objects:
        if o.type == 'MESH':
            d = o.dimensions
            print("TRIS %-22s %6d  %.2f x %.2f x %.2f" % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), *d))
    export_glb(path)


# ------------------------------------------------------------------ speeders

def build_speeder_74z():
    """Scout bike: saddle and engine at the back, twin booms out to four steering vanes."""
    clear_scene()
    mats = all_mats()
    bm = bmesh.new()
    body = Hull('y', [(-1.12, 0, 0.60, 0.17, 0.17, 0.15, 3.0), (-0.80, 0, 0.60, 0.25, 0.22, 0.20, 3.0), (-0.25, 0, 0.58, 0.25, 0.20, 0.20, 3.0),
                      (0.25, 0, 0.60, 0.21, 0.20, 0.17, 2.8), (0.62, 0, 0.60, 0.15, 0.17, 0.12, 2.6), (0.84, 0, 0.57, 0.08, 0.08, 0.08, 2.4)])
    tube(bm, GUN, body, 24, 28)
    plating(bm, body, 0.05, 0.92, -0.20, 0.20, 7, 4, (BROWN, BROWN, BROWN, TAN, GUN), 7, skip=0.06)
    # saddle with a stitched roll at the back
    seat = Hull('y', [(-0.98, 0, 0.86, 0.15, 0.10, 0.10, 2.6), (-0.80, 0, 0.84, 0.21, 0.09, 0.12, 2.6), (-0.40, 0, 0.80, 0.19, 0.06, 0.10, 2.6),
                      (-0.02, 0, 0.82, 0.13, 0.06, 0.10, 2.4), (0.10, 0, 0.82, 0.08, 0.04, 0.08, 2.2)])
    tube(bm, SADDLE, seat, 16, 24)
    add_cyl(bm, RUST, 0.115, 0.46, (0, -1.06, 0.90), (0, 90, 0), segs=16)
    for x in (-0.15, 0.15):
        add_torus(bm, SADDLE, 0.118, 0.018, (x, -1.06, 0.90), (0, 90, 0), maj_segs=16, min_segs=6)
    engine(bm, 0, -1.26, 0.58, 0.15, CYAN, depth=0.34, segs=20)
    for s in (-1, 1):
        # power cells slung on both flanks, with exhaust stubs
        cell = Hull('y', [(-0.98, s * 0.33, 0.52, 0.06, 0.06, 0.06, 2), (-0.86, s * 0.34, 0.52, 0.10, 0.10, 0.10, 2), (-0.10, s * 0.34, 0.52, 0.10, 0.10, 0.10, 2),
                          (0.06, s * 0.33, 0.52, 0.05, 0.05, 0.05, 2)])
        tube(bm, COPPER, cell, 10, 16)
        for y in (-0.76, -0.48, -0.20):
            add_torus(bm, GUN, 0.103, 0.018, (s * 0.34, y, 0.52), (90, 0, 0), maj_segs=16, min_segs=6)
        add_cyl(bm, CYAN, 0.042, 0.05, (s * 0.33, -0.99, 0.52), (90, 0, 0), segs=12)
        add_box(bm, SADDLE, (0.10, 0.30, 0.20), (s * 0.29, -0.86, 0.76), (0, s * -8, 0), bevel=0.03)   # saddle bags
        add_box(bm, BRASS, (0.02, 0.05, 0.05), (s * 0.347, -0.86, 0.76), bevel=0.008)
        # foot rests
        rod(bm, GUN, (s * 0.18, -0.02, 0.44), (s * 0.42, -0.10, 0.34), 0.022, 8)
        add_box(bm, GRATE, (0.14, 0.24, 0.025), (s * 0.42, -0.10, 0.335), (-8, 0, 0), bevel=0.008)
        # boom: main spar, thinner spar above it, struts between, a hose along it
        a, b = Vector((s * 0.13, 0.48, 0.55)), Vector((s * 0.27, 1.98, 0.49))
        rod(bm, GUN, a, b, 0.048, 12, r2=0.036)
        up = Vector((0, 0, 0.105))
        rod(bm, GUN, a + up, b + up * 0.6, 0.022, 8)
        for k in range(6):
            t0, t1 = 0.12 + k * 0.14, 0.19 + k * 0.14
            rod(bm, SLATE, a.lerp(b, t0), a.lerp(b, t1) + up * (1 - 0.4 * t1), 0.011, 6)
        hose(bm, COPPER, [a.lerp(b, t) + Vector((s * (0.052 + 0.01 * (k % 2)), 0, -0.02)) for k, t in enumerate((0.0, 0.25, 0.5, 0.75, 0.96))], 0.013, 6, 4)
        # vane pair on a hinge drum at the tip
        add_cyl(bm, BRASS, 0.062, 0.12, (b.x, b.y, b.z), segs=14)
        for z, tilt in ((1, 0.13), (-1, 0.10)):
            o = b + Vector((s * 0.02, 0, 0))
            slab(bm, BROWN, [o + Vector((0, -0.20, z * 0.03)), o + Vector((0, 0.20, z * 0.03)), o + Vector((s * tilt * 0.7, 0.42, z * 0.17)),
                             o + Vector((s * tilt, 0.38, z * 0.25)), o + Vector((s * tilt, -0.08, z * 0.25))], 0.032, 0.008)
            slab(bm, RUST, [o + Vector((s * tilt * 0.75, 0.38, z * 0.185)), o + Vector((s * tilt * 0.98, 0.35, z * 0.245)),
                            o + Vector((s * tilt * 0.98, -0.02, z * 0.245)), o + Vector((s * tilt * 0.75, -0.08, z * 0.185))], 0.040, 0.0)
        # handlebar arm and grip
        hose(bm, GUN, [(0, 0.40, 1.00), (s * 0.16, 0.42, 1.03), (s * 0.30, 0.36, 1.05), (s * 0.40, 0.30, 1.05)], 0.020, 8, 5)
        rod(bm, SADDLE, (s * 0.31, 0.355, 1.05), (s * 0.46, 0.265, 1.05), 0.032, 10)
        rod(bm, BRASS, (s * 0.29, 0.40, 1.075), (s * 0.42, 0.36, 1.07), 0.009, 6)
        add_cyl(bm, AMBER, 0.036, 0.04, (s * 0.115, 0.80, 0.60), (90, 0, 0), segs=12)    # lamps
        add_torus(bm, GUN, 0.040, 0.012, (s * 0.115, 0.82, 0.60), (90, 0, 0), maj_segs=12, min_segs=6)
        rod(bm, SLATE, (s * 0.16, 1.30, 0.55), (-s * 0.18, 1.52, 0.53), 0.014, 6)          # X brace between the booms
        add_box(bm, CYAN, (0.03, 0.70, 0.02), (s * 0.12, -0.35, 0.375), bevel=0.0)         # repulsor strips
    add_box(bm, GUN, (0.44, 0.09, 0.05), (0, 1.18, 0.545), bevel=0.015)
    # steering neck and instrument pod
    tube(bm, GUN, Hull('z', [(0.70, 0, 0.36, 0.09, 0.12, 0.12, 2.6), (0.98, 0, 0.42, 0.06, 0.06, 0.06, 2.6)]), 4, 16)
    pod = Hull('y', [(0.34, 0, 1.03, 0.10, 0.06, 0.05, 3), (0.44, 0, 1.03, 0.11, 0.07, 0.06, 3), (0.62, 0, 1.00, 0.04, 0.03, 0.03, 2.4)])
    tube(bm, BROWN, pod, 8, 20, cap=GUN)
    add_box(bm, CONSOLE, (0.15, 0.012, 0.07), (0, 0.336, 1.04), bevel=0.0)
    # belly blaster
    add_box(bm, GUN, (0.14, 0.34, 0.12), (0, 0.42, 0.36), bevel=0.03)
    add_cyl(bm, GUN, 0.034, 0.66, (0, 0.82, 0.35), (90, 0, 0), segs=12)
    for y in (0.70, 0.78, 0.86):
        add_torus(bm, SLATE, 0.036, 0.010, (0, y, 0.35), (90, 0, 0), maj_segs=12, min_segs=6)
    add_cyl(bm, BRASS, 0.046, 0.10, (0, 1.16, 0.35), (90, 0, 0), segs=12)
    finish("Speeder74ZHull", bm, mats, uv_scale=0.65)
    save(os.path.join(MODELS, "vehicles", "speeder_74z.glb"))


def nacelle(bm, x, y, z, r, ln, shell):
    """Turbine pod: intake with a spinner at +Y, thruster bell at -Y."""
    pod = Hull('y', [(y - ln * 0.42, x, z, r * 0.90, r * 0.90, r * 0.90, 2), (y - ln * 0.1, x, z, r * 1.06, r * 1.06, r * 1.06, 2),
                     (y + ln * 0.3, x, z, r * 1.04, r * 1.04, r * 1.04, 2), (y + ln * 0.48, x, z, r * 0.92, r * 0.92, r * 0.92, 2)])
    tube(bm, shell, pod, 12, 28)
    add_torus(bm, BRASS, r * 0.86, r * 0.13, (x, y + ln * 0.48, z), (90, 0, 0), maj_segs=28, min_segs=8)
    add_cyl(bm, RUBBER, r * 0.80, 0.02, (x, y + ln * 0.485, z), (90, 0, 0), segs=28)
    add_cyl(bm, GUN, r * 0.30, r * 0.5, (x, y + ln * 0.52, z), (-90, 0, 0), segs=16, r2=0.02)
    for k in range(9):
        a = math.tau * k / 9
        add_box(bm, SLATE, (r * 0.52, 0.02, r * 0.14), (x + math.cos(a) * r * 0.52, y + ln * 0.50, z + math.sin(a) * r * 0.52), (0, -math.degrees(a), 0), bevel=0.0)
    for f in (-0.22, 0.12):
        add_torus(bm, GUN, r * 1.05, r * 0.06, (x, y + ln * f, z), (90, 0, 0), maj_segs=28, min_segs=6)
    engine(bm, x, y - ln * 0.62, z, r * 0.78, CYAN, depth=ln * 0.24, segs=24)


def build_landspeeder_x34():
    """Open two-seater: rounded body, wraparound windshield, three turbines (the port one has lost its cowling)."""
    clear_scene()
    mats = all_mats()
    bm = bmesh.new()
    body = Hull('y', [(-1.84, 0, 0.62, 0.62, 0.14, 0.14, 3.0), (-1.55, 0, 0.62, 0.88, 0.25, 0.22, 3.2), (-0.70, 0, 0.61, 1.00, 0.27, 0.27, 3.4),
                      (0.35, 0, 0.60, 1.01, 0.27, 0.27, 3.2), (1.15, 0, 0.57, 0.92, 0.22, 0.23, 2.9), (1.62, 0, 0.54, 0.68, 0.15, 0.16, 2.6),
                      (1.86, 0, 0.53, 0.30, 0.06, 0.07, 2.2)])
    tube(bm, RUST, body, 32, 48)
    tub = bmesh.new()
    tube(tub, GUN, Hull('z', [(0.42, 0, -0.38, 0.74, 0.70, 0.62, 5), (0.74, 0, -0.38, 0.78, 0.76, 0.64, 5), (1.30, 0, -0.38, 0.80, 0.80, 0.66, 5)]), 6, 40)
    cut(bm, tub, mats)
    # hood stripe, engine lid and side plates follow the body curve
    patch(bm, IVORY, body, 0.70, 0.94, 0.185, 0.315, lift=0.018, nu=6, nv=8)
    patch(bm, RUST, body, 0.71, 0.90, 0.10, 0.165, lift=0.020, nu=6, nv=4, mirror=True)
    patch(bm, IVORY, body, 0.05, 0.18, 0.18, 0.32, lift=0.018, nu=3, nv=8)
    plating(bm, body, 0.06, 0.90, -0.045, 0.05, 6, 1, (RUST, RUST, BROWN, IVORY), 5, skip=0.0)
    for s in (-1, 1):
        for k in range(4):   # hood vents
            add_box(bm, RUBBER, (0.26, 0.030, 0.03), (s * 0.40, 0.88 + k * 0.07, 0.832 - k * 0.012), (24, 0, 0), bevel=0.0)
        add_cyl(bm, GUN, 0.085, 0.10, (s * 0.44, 1.70, 0.56), (90, 0, s * -16), segs=18)
        add_cyl(bm, AMBER, 0.064, 0.115, (s * 0.44, 1.705, 0.56), (90, 0, s * -16), segs=18)
        add_box(bm, RED, (0.16, 0.03, 0.05), (s * 0.42, -1.845, 0.64), bevel=0.008)
        # belly rail and repulsor strips
        hose(bm, BRASS, [(s * 0.86, -1.50, 0.44), (s * 1.02, -0.60, 0.42), (s * 1.03, 0.40, 0.42), (s * 0.90, 1.20, 0.41), (s * 0.50, 1.68, 0.42)], 0.028, 8, 6)
        add_box(bm, CYAN, (0.10, 1.9, 0.03), (s * 0.48, -0.10, 0.335), bevel=0.0)
        # side turbines on a wing stub
        slab(bm, GUN, [(s * 0.86, -1.36, 0.66), (s * 1.18, -1.28, 0.70), (s * 1.18, -0.66, 0.70), (s * 0.90, -0.46, 0.66)], 0.10, 0.02)
        # bucket seats
        x = s * 0.42
        tube(bm, SADDLE, Hull('y', [(-0.72, x, 0.60, 0.24, 0.09, 0.10, 4), (-0.44, x, 0.60, 0.26, 0.09, 0.10, 4), (-0.12, x, 0.62, 0.23, 0.07, 0.10, 3)]), 8, 24)
        tube(bm, SADDLE, Hull('z', [(0.56, x, -0.74, 0.23, 0.09, 0.09, 4), (0.90, x, -0.80, 0.25, 0.08, 0.08, 4), (1.14, x, -0.86, 0.19, 0.06, 0.06, 3)]), 10, 24)
        for k in (-0.10, 0.0, 0.10):
            rod(bm, BROWN, (x + k, -0.655, 0.66), (x + k, -0.76, 1.08), 0.010, 6)
    nacelle(bm, 1.32, -0.98, 0.70, 0.26, 1.24, RUST)
    # port turbine, cowling missing: bare core, ribs and pipes
    add_cyl(bm, GUN, 0.17, 0.95, (-1.32, -0.95, 0.70), (90, 0, 0), segs=20)
    add_torus(bm, BRASS, 0.225, 0.034, (-1.32, -0.385, 0.70), (90, 0, 0), maj_segs=28, min_segs=8)
    add_cyl(bm, RUBBER, 0.21, 0.02, (-1.32, -0.40, 0.70), (90, 0, 0), segs=28)
    add_cyl(bm, GUN, 0.08, 0.13, (-1.32, -0.33, 0.70), (-90, 0, 0), segs=16, r2=0.02)
    for y in (-0.52, -0.80, -1.08, -1.36):
        add_torus(bm, SLATE, 0.23, 0.020, (-1.32, y, 0.70), (90, 0, 0), maj_segs=24, min_segs=6)
    for k in range(6):
        a = math.tau * k / 6 + 0.3
        rod(bm, COPPER if k % 2 else BRASS, (-1.32 + math.cos(a) * 0.20, -0.42, 0.70 + math.sin(a) * 0.20), (-1.32 + math.cos(a) * 0.20, -1.46, 0.70 + math.sin(a) * 0.20), 0.016, 6)
    engine(bm, -1.32, -1.75, 0.70, 0.20, CYAN, depth=0.32, segs=24)
    nacelle(bm, 0.0, -1.36, 1.02, 0.25, 0.98, RUST)
    add_box(bm, GUN, (0.20, 0.70, 0.24), (0, -1.34, 0.80), bevel=0.05)
    # cockpit rim, dash, wheel
    rim = [Hull('z', [(0.80, 0, -0.38, 0.79, 0.77, 0.65, 5), (0.90, 0, -0.38, 0.79, 0.77, 0.65, 5)])(0.55, k / 40) for k in range(40)]
    rim = [Vector((p.x, p.y, 0.872)) for p in rim]
    hose(bm, SADDLE, rim + rim[:1], 0.034, 8, 1)
    dash = Hull('x', [(-0.72, 0.26, 0.80, 0.14, 0.10, 0.16, 3), (0.72, 0.26, 0.80, 0.14, 0.10, 0.16, 3)])
    tube(bm, SLATE, dash, 1, 20)
    add_box(bm, CONSOLE, (0.62, 0.03, 0.10), (-0.36, 0.125, 0.82), (-14, 0, 0), bevel=0.0)
    add_box(bm, CONSOLE, (0.34, 0.03, 0.10), (0.36, 0.125, 0.82), (-14, 0, 0), bevel=0.0)
    add_torus(bm, SADDLE, 0.12, 0.016, (-0.42, 0.02, 0.92), (68, 0, 0), maj_segs=24, min_segs=6)
    rod(bm, GUN, (-0.42, 0.02, 0.92), (-0.42, 0.20, 0.82), 0.020, 8)
    add_box(bm, GUN, (0.22, 0.03, 0.03), (-0.42, 0.02, 0.92), (-20, 0, 0), bevel=0.0)
    rod(bm, BRASS, (0.0, -0.20, 0.52), (0.02, -0.12, 0.78), 0.014, 6)
    add_sphere(bm, CRIMSON, 0.030, (0.02, -0.12, 0.79), segs=10, rings=8)
    # wraparound windshield
    n, lo, hi = 20, [], []
    for k in range(n + 1):
        a = math.radians(4 + 172 * k / n)
        lo.append(Vector((math.cos(a) * 0.88, 0.10 + math.sin(a) ** 0.8 * 0.50, 0.87)))
        hi.append(Vector((math.cos(a) * 0.80, -0.02 + math.sin(a) ** 0.8 * 0.36, 0.87 + 0.34 * math.sin(a) ** 0.35)))
    va, vb = [bm.verts.new(p) for p in lo], [bm.verts.new(p) for p in hi]
    for k in range(n):
        quad(bm, WINDSHIELD, (va[k], va[k + 1], vb[k + 1], vb[k]))
    hose(bm, BRASS, hi, 0.013, 6, 1)
    hose(bm, GUN, lo, 0.022, 6, 1)
    for k in (6, 14):
        rod(bm, BRASS, lo[k], hi[k], 0.010, 6)
    finish("LandspeederX34Hull", bm, mats, uv_scale=0.52)
    save(os.path.join(MODELS, "vehicles", "landspeeder_x34.glb"))


def build_repulsor_skiff():
    """Open desert barge. Deck at 0.92 stays clear for a squad (|x| < 1.1, y -1.0 to 1.5); the pilot stands behind the helm."""
    clear_scene()
    mats = all_mats()
    bm = bmesh.new()
    deck = 0.92
    hull = Hull('y', [(-2.70, 0, 0.72, 1.16, 0.16, 0.24, 5), (-2.30, 0, 0.74, 1.42, 0.16, 0.40, 5), (0.0, 0, 0.74, 1.50, 0.16, 0.46, 5),
                      (1.90, 0, 0.74, 1.46, 0.16, 0.42, 5), (2.75, 0, 0.78, 1.10, 0.15, 0.32, 4), (3.35, 0, 0.88, 0.62, 0.12, 0.18, 3.4), (3.66, 0, 0.98, 0.16, 0.06, 0.07, 3)])
    tube(bm, GUN, hull, 40, 40)
    plating(bm, hull, 0.03, 0.80, -0.13, 0.045, 9, 2, (BROWN, BROWN, TAN, BROWN, OLIVE), 21, skip=0.05)
    for s in (-1, 1):   # prow plates, a gap down the middle
        slab(bm, BROWN, [(s * 0.05, 2.52, 0.935), (s * 0.98, 2.52, 0.935), (s * 0.50, 3.34, 1.005), (s * 0.05, 3.56, 1.035)], 0.06, 0.015)
        slab(bm, RUST, [(s * 0.20, 2.62, 0.945), (s * 0.40, 2.62, 0.945), (s * 0.22, 3.36, 1.015), (s * 0.12, 3.40, 1.018)], 0.075, 0.0)
    # planked deck between steel edges
    for k in range(9):
        add_box(bm, SLATE if k % 3 == 1 else GRATE, (2.40, 0.50, 0.03), (0, -2.12 + k * 0.53, deck - 0.012), bevel=0.0)
    for s in (-1, 1):
        add_box(bm, GUN, (0.20, 4.86, 0.08), (s * 1.30, 0, deck - 0.01), bevel=0.02)
        add_box(bm, AMBER, (0.030, 4.4, 0.02), (s * 1.215, 0, deck + 0.012), bevel=0.0)
        # railing: leaning posts, two rails, canvas panels amidships
        posts = (-2.30, -1.38, -0.46, 0.46, 1.38, 2.30)
        for y in posts:
            rod(bm, GUN, (s * 1.33, y, deck - 0.02), (s * 1.42, y, 1.60), 0.032, 8, r2=0.024)
            add_box(bm, BRASS, (0.09, 0.10, 0.05), (s * 1.335, y, deck + 0.05), bevel=0.012)
        hose(bm, BRASS, [(s * 1.42, y, 1.60) for y in posts] + [(s * 1.30, 2.62, 1.40), (s * 1.12, 2.78, 1.02)], 0.034, 8, 4)
        hose(bm, GUN, [(s * 1.38, y, 1.28) for y in posts], 0.018, 6, 2)
        for y0, y1, m in ((-1.38, -0.46, RUST), (-0.46, 0.46, TAN), (0.46, 1.38, RUST)):
            slab(bm, m, [(s * 1.385, y0 + 0.06, 1.24), (s * 1.385, y1 - 0.06, 1.24), (s * 1.345, y1 - 0.06, deck + 0.05), (s * 1.345, y0 + 0.06, deck + 0.05)], 0.022, 0.0)
        # three repulsor pods along each side, glowing at the belly
        for y in (-1.55, 0.0, 1.55):
            pod = Hull('y', [(y - 0.62, s * 1.56, 0.46, 0.08, 0.09, 0.09, 2.6), (y - 0.40, s * 1.58, 0.46, 0.17, 0.17, 0.17, 2.6),
                             (y + 0.40, s * 1.58, 0.46, 0.17, 0.17, 0.17, 2.6), (y + 0.62, s * 1.56, 0.46, 0.08, 0.09, 0.09, 2.6)])
            tube(bm, SLATE, pod, 10, 20)
            add_box(bm, GUN, (0.34, 0.34, 0.12), (s * 1.42, y, 0.60), (0, s * 24, 0), bevel=0.03)
            for d in (-0.26, 0.26):
                add_torus(bm, BRASS, 0.175, 0.022, (s * 1.58, y + d, 0.46), (90, 0, 0), maj_segs=20, min_segs=6)
            add_box(bm, CYAN, (0.12, 0.42, 0.03), (s * 1.58, y, 0.285), bevel=0.0)
        # stern: thruster, rudder vane, its strut
        engine(bm, s * 0.72, -2.94, 0.66, 0.24, CYAN, depth=0.42, segs=24)
        slab(bm, BROWN, [(s * 1.18, -2.50, 0.62), (s * 1.18, -2.62, 1.22), (s * 1.30, -3.30, 1.46), (s * 1.36, -3.48, 1.20), (s * 1.30, -3.20, 0.52)], 0.07, 0.018)
        slab(bm, RUST, [(s * 1.255, -3.00, 1.30), (s * 1.30, -3.28, 1.41), (s * 1.345, -3.43, 1.20), (s * 1.32, -3.30, 0.90)], 0.09, 0.0)
        rod(bm, GUN, (s * 0.92, -2.56, 0.80), (s * 1.24, -3.05, 0.90), 0.035, 8)
        # bow lamp
        add_cyl(bm, GUN, 0.12, 0.18, (s * 1.02, 2.62, 1.05), (90, 0, s * -12), segs=16)
        add_cyl(bm, AMBER, 0.09, 0.195, (s * 1.02, 2.625, 1.05), (90, 0, s * -12), segs=16)
        rod(bm, GUN, (s * 1.02, 2.55, 0.86), (s * 1.02, 2.60, 1.00), 0.03, 8)
    # helm: pedestal desk with a windscreen and two steering levers, the pilot stands behind it at y -1.85
    add_box(bm, GUN, (0.96, 0.36, 0.72), (0, -1.36, deck + 0.36), bevel=0.05, taper_x=0.9)
    add_box(bm, BROWN, (0.86, 0.05, 0.56), (0, -1.165, deck + 0.34), bevel=0.02)
    add_box(bm, SLATE, (1.10, 0.46, 0.07), (0, -1.38, deck + 0.75), (14, 0, 0), bevel=0.02)
    add_box(bm, CONSOLE, (0.94, 0.34, 0.02), (0, -1.39, deck + 0.792), (14, 0, 0), bevel=0.0)
    slab(bm, WINDSHIELD, [(-0.52, -1.15, deck + 0.80), (0.52, -1.15, deck + 0.80), (0.42, -1.02, deck + 1.10), (-0.42, -1.02, deck + 1.10)], 0.012, 0.0)
    hose(bm, BRASS, [(-0.52, -1.15, deck + 0.78), (-0.43, -1.02, deck + 1.10), (0.43, -1.02, deck + 1.10), (0.52, -1.15, deck + 0.78)], 0.016, 6, 5)
    for s in (-1, 1):
        rod(bm, GUN, (s * 0.38, -1.52, deck + 0.70), (s * 0.40, -1.62, deck + 1.00), 0.018, 8)
        add_sphere(bm, CRIMSON, 0.040, (s * 0.40, -1.62, deck + 1.01), segs=10, rings=8)
    # stern engine housing, cargo in the bow
    add_box(bm, SLATE, (1.90, 0.30, 0.20), (0, -2.46, deck + 0.08), bevel=0.05)
    greebles(bm, 6, 0.1, 0.8, -2.54, -2.38, deck + 0.18, 8, tall=0.10)
    add_box(bm, OLIVE, (0.54, 0.38, 0.32), (0.62, 2.16, deck + 0.16), (0, 0, 8), bevel=0.03)
    add_box(bm, TAN, (0.44, 0.34, 0.26), (0.06, 2.20, deck + 0.13), (0, 0, -6), bevel=0.03)
    add_cyl(bm, GUN, 0.15, 0.40, (-0.62, 2.16, deck + 0.20), segs=18)
    add_cyl(bm, CRIMSON, 0.155, 0.06, (-0.62, 2.16, deck + 0.28), segs=18)
    finish("RepulsorSkiffHull", bm, mats, uv_scale=0.45)
    save(os.path.join(MODELS, "vehicles", "repulsor_skiff.glb"))


# ------------------------------------------------------------------ Delta-7

def build_delta7():
    """Flat Jedi dagger: long nose, cockpit far aft, astromech in the port wing."""
    clear_scene()
    mats = all_mats()
    bm = bmesh.new()
    hull = Hull('y', [(-3.30, 0, 0.62, 2.60, 0.10, 0.10, 1.7), (-2.75, 0, 0.62, 3.25, 0.22, 0.18, 1.5), (-1.60, 0, 0.62, 2.60, 0.25, 0.22, 1.4),
                      (0.20, 0, 0.62, 1.50, 0.22, 0.20, 1.4), (1.90, 0, 0.62, 0.86, 0.18, 0.17, 1.5), (3.40, 0, 0.62, 0.40, 0.12, 0.12, 1.8), (4.30, 0, 0.60, 0.13, 0.05, 0.05, 2.0)])
    tube(bm, SLATE, hull, 44, 48)
    # ivory skin split down the spine, crimson blades along both leading edges
    for u0, u1 in ((0.02, 0.165), (0.175, 0.33), (0.34, 0.50), (0.51, 0.67), (0.68, 0.83), (0.84, 0.985)):
        patch(bm, IVORY, hull, u0, u1, 0.120, 0.238, lift=0.030, nu=5, nv=8, mirror=True)
    for u0, u1 in ((0.02, 0.33), (0.34, 0.67), (0.68, 0.90)):
        patch(bm, CRIMSON, hull, u0, u1, 0.018, 0.108, lift=0.034, nu=9, nv=5, mirror=True)
    for u0, u1 in ((0.04, 0.33), (0.35, 0.66), (0.68, 0.94)):
        patch(bm, IVORY, hull, u0, u1, -0.225, -0.030, lift=0.022, nu=7, nv=8, mirror=True)
    # spine fairing that carries the canopy back to the drives
    spine = Hull('y', [(-3.20, 0, 0.78, 0.46, 0.14, 0.14, 2.8), (-2.50, 0, 0.82, 0.54, 0.30, 0.18, 2.6), (-1.95, 0, 0.82, 0.52, 0.30, 0.18, 2.4),
                       (-1.00, 0, 0.72, 0.44, 0.12, 0.10, 2.2), (0.30, 0, 0.70, 0.28, 0.10, 0.10, 2.0), (1.60, 0, 0.68, 0.10, 0.05, 0.05, 2.0)])
    tube(bm, IVORY, spine, 30, 28)
    patch(bm, CRIMSON, spine, 0.04, 0.36, 0.10, 0.20, lift=0.022, nu=5, nv=4, mirror=True)
    slab(bm, IVORY, [(0, -2.05, 1.08), (0, -2.55, 1.10), (0, -3.36, 1.52), (0, -3.46, 1.44), (0, -3.18, 0.86)], 0.06, 0.015)      # tail fin
    slab(bm, CRIMSON, [(0, -3.02, 1.31), (0, -3.36, 1.49), (0, -3.44, 1.42), (0, -3.36, 1.22)], 0.075, 0.0)
    for s in (-1, 1):
        # main drives between spine and wing
        nac = Hull('y', [(-3.26, s * 0.92, 0.66, 0.34, 0.22, 0.20, 2.6), (-2.50, s * 0.92, 0.68, 0.36, 0.25, 0.20, 2.6), (-1.55, s * 0.84, 0.70, 0.24, 0.16, 0.12, 2.4),
                         (-0.95, s * 0.76, 0.70, 0.08, 0.05, 0.05, 2.0)])
        tube(bm, SLATE, nac, 16, 24)
        patch(bm, IVORY, nac, 0.05, 0.62, 0.10, 0.40, lift=0.018, nu=6, nv=8)
        for dx in (-0.155, 0.155):
            engine(bm, s * 0.92 + dx, -3.44, 0.67, 0.145, CYAN, depth=0.26, segs=20)
        # laser cannon let into each leading edge
        add_box(bm, GUN, (0.20, 0.78, 0.15), (s * 1.06, 0.92, 0.62), (0, 0, s * 20), bevel=0.04)
        add_cyl(bm, GUN, 0.050, 1.10, (s * 1.06, 1.72, 0.62), (90, 0, 0), segs=12)
        for y in (1.55, 1.70, 1.85):
            add_torus(bm, SLATE, 0.052, 0.014, (s * 1.06, y, 0.62), (90, 0, 0), maj_segs=12, min_segs=6)
        add_cyl(bm, BRASS, 0.064, 0.16, (s * 1.06, 2.30, 0.62), (90, 0, 0), segs=12)
        # flap line, tip lamps, order mark on each wing
        slab(bm, GUN, [(s * 1.42, -3.20, 0.70), (s * 2.24, -3.16, 0.655), (s * 2.28, -3.42, 0.63), (s * 1.42, -3.46, 0.665)], 0.05, 0.012)
        add_sphere(bm, RED if s < 0 else GREEN, 0.045, (s * 3.22, -2.74, 0.63), segs=10, rings=8)
        gear(bm, s * 1.15, -1.90, 0.46, size=(0.34, 0.52))
    gear(bm, 0.0, 2.10, 0.48, size=(0.26, 0.42))
    m = Vector((1.62, -1.72, 0.80))   # order mark, laid on the starboard wing slope
    tilt = math.degrees(math.atan2(hull(0.26, 0.10).z - hull(0.26, 0.16).z, hull(0.26, 0.10).x - hull(0.26, 0.16).x))
    m.z = min((hull(0.21, v / 200).z for v in range(51) if hull(0.21, v / 200).x <= m.x), default=0.8) + 0.045
    add_torus(bm, IVORY, 0.27, 0.022, m, (0, -tilt, 0), maj_segs=32, min_segs=6)
    for k in range(4):
        add_box(bm, IVORY, (0.46, 0.035, 0.016), m, (0, -tilt, k * 45), bevel=0.0)
    # astromech in its socket on the port wing
    x, y, z = -0.80, 0.40, 0.76
    add_cyl(bm, GUN, 0.30, 0.10, (x, y, z), segs=28)
    add_torus(bm, BRASS, 0.29, 0.026, (x, y, z + 0.05), maj_segs=28, min_segs=6)
    dome = Hull('z', [(z + 0.02, x, y, 0.235, 0.235, 0.235, 2), (z + 0.09, x, y, 0.235, 0.235, 0.235, 2), (z + 0.20, x, y, 0.195, 0.195, 0.195, 2),
                      (z + 0.27, x, y, 0.12, 0.12, 0.12, 2), (z + 0.295, x, y, 0.03, 0.03, 0.03, 2)])
    tube(bm, IVORY, dome, 16, 28)
    for k in range(6):
        patch(bm, CRIMSON, dome, 0.30, 0.62, k / 6 + 0.03, k / 6 + 0.12, lift=0.008, nu=3, nv=3, chamfer=0.01)
    add_box(bm, GUN, (0.10, 0.06, 0.09), (x, y + 0.215, z + 0.14), (12, 0, 0), bevel=0.012)
    add_cyl(bm, RED, 0.026, 0.03, (x, y + 0.25, z + 0.145), (100, 0, 0), segs=12)
    add_cyl(bm, CYAN, 0.020, 0.03, (x + 0.11, y + 0.20, z + 0.10), (95, 0, -28), segs=10)
    # the skin around the pilot moves to the Canopy mesh: first person hides that, so it can't cover the instruments
    top = [f for f in bm.faces if all(-2.6 < v.co.y < 1.3 and abs(v.co.x) < 1.3 and v.co.z > 0.62 for v in f.verts) and (f.calc_center_median() - Vector((-0.8, 0.4, 0.9))).length > 0.42]
    lid = bmesh.new()
    vm = {v: lid.verts.new(v.co) for f in top for v in f.verts}
    for f in top:
        nf = lid.faces.new([vm[v] for v in f.verts])
        nf.material_index, nf.smooth = f.material_index, f.smooth
    bmesh.ops.delete(bm, geom=top, context='FACES')
    finish("Delta7Hull", bm, mats, uv_scale=0.42)

    bm = lid
    glass = Hull('y', [(-2.10, 0, 0.92, 0.38, 0.24, 0.10, 2.2), (-1.70, 0, 0.92, 0.42, 0.33, 0.12, 2.2), (-1.10, 0, 0.86, 0.38, 0.28, 0.12, 2.2),
                       (-0.45, 0, 0.80, 0.24, 0.11, 0.08, 2.0), (-0.20, 0, 0.78, 0.12, 0.03, 0.04, 2.0)])
    tube(bm, GLASS, glass, 22, 32)
    for u in (0.02, 0.30, 0.58):
        patch(bm, IVORY, glass, u, u + 0.045, -0.02, 0.52, lift=0.016, nu=1, nv=20, chamfer=0.006)
    patch(bm, IVORY, glass, 0.03, 0.96, 0.235, 0.265, lift=0.014, nu=16, nv=1, chamfer=0.004)
    patch(bm, GUN, glass, 0.0, 0.97, -0.03, 0.025, lift=0.018, nu=16, nv=2, chamfer=0.006, mirror=True)
    finish("Canopy", bm, mats, uv_scale=0.5)
    save(os.path.join(MODELS, "ships", "ship_delta7.glb"))


BUILDERS = {"props": build_props, "speeder_74z": build_speeder_74z, "landspeeder_x34": build_landspeeder_x34,
            "repulsor_skiff": build_repulsor_skiff, "delta7": build_delta7}

if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILDERS)
    for key in wanted:
        BUILDERS[key]()
