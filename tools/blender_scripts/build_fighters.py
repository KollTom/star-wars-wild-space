"""
Star Wars: Wild Space - X-Wing, TIE/ln and TIE Interceptor.
Run: python3 tools/blender_scripts/build_fighters.py [xwing tie_ln tie_in]

Same axes and kit as build_medium_ships.py: bow is +Y (Godot -Z), ground at Z 0. Sizes, S-foil hinges, droid socket and
seat follow ship_catalog.gd and six_dof_ship.gd. First person hides XWingFuselage and every mesh called Canopy or Viewport.
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import clear_scene, make_pbr_mat, add_box, add_cyl, add_torus
from build_blasters import lathe
from build_medium_ships import (TEX, IVORY, SLATE, GUN, CRIMSON, COBALT, GLASS, CYAN, BRASS, COPPER, RUBBER,
                                Hull, tube, patch, plating, engine, gear, finish, save)
from build_props_and_speeders import all_mats, place, rod, hose, slab, RED

SOLAR = 38
Y_TO_Z = Matrix.Rotation(math.radians(90), 4, 'X')


def fighter_mats():
    return all_mats() + [make_pbr_mat("SolarHex", "solar_hex_grid", tex_dir=TEX, metallic=0.30, roughness=0.40)]


def turned(bm, prof, loc, rot=None, segs=28):
    """Turned part along Y (or along rot's Y), through (y, radius, material)."""
    temp = bmesh.new()
    lathe(temp, prof, segs)
    m = Matrix.Translation(loc) @ (rot or Matrix.Identity(4))
    vm = {v: bm.verts.new(m @ v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index, nf.smooth = f.material_index, f.smooth
    temp.free()


def beam(bm, mat, p0, p1, width, thick, up, bevel=0.02):
    """Box from p0 to p1; thick is measured along up."""
    a, b, up = Vector(p0), Vector(p1), Vector(up)
    y = (b - a).normalized()
    x = y.cross(up).normalized()
    m = Matrix((x, y, x.cross(y))).transposed().to_4x4()
    m.translation = (a + b) / 2
    temp = bmesh.new()
    add_box(temp, mat, (width, (b - a).length, thick), bevel=bevel)
    place(bm, temp, mat, m)


# ------------------------------------------------------------------ X-Wing

def build_xwing():
    clear_scene()
    mats = fighter_mats()
    bm = bmesh.new()
    z0 = 1.15
    hull = Hull('y', [(-3.62, 0, z0, 0.84, 0.60, 0.58, 4.2), (-2.60, 0, z0, 0.92, 0.65, 0.64, 4.2), (-0.90, 0, z0, 0.92, 0.64, 0.66, 4.0), (0.70, 0, z0 - 0.01, 0.82, 0.50, 0.62, 3.8),
                      (2.20, 0, z0 - 0.03, 0.64, 0.36, 0.50, 3.6), (4.20, 0, z0 - 0.06, 0.48, 0.27, 0.36, 3.4), (5.90, 0, z0 - 0.09, 0.36, 0.20, 0.25, 3.2),
                      (6.75, 0, z0 - 0.11, 0.28, 0.15, 0.18, 2.8), (7.02, 0, z0 - 0.12, 0.17, 0.09, 0.11, 2.4)])
    tube(bm, SLATE, hull, 56, 48)
    # skin: top deck, chamfer and flank plates with dark seams between them
    top = [0.012, 0.115, 0.235, 0.345, 0.455, 0.570, 0.690, 0.805, 0.872]
    for u0, u1 in zip(top, top[1:]):
        g = 0.0035
        patch(bm, IVORY, hull, u0 + g, u1 - g, 0.130, 0.247, lift=0.022, nu=4, nv=5, chamfer=0.010, mirror=True)
        patch(bm, IVORY, hull, u0 + g, u1 - g, -0.118, -0.052, lift=0.022, nu=4, nv=3, chamfer=0.010, mirror=True)
        patch(bm, IVORY, hull, u0 + g, u1 - g, -0.246, -0.126, lift=0.020, nu=4, nv=5, chamfer=0.010, mirror=True)
    # squadron red along the flanks of the nose, grey numbers panel behind the cockpit
    for u0, u1, m in ((0.375, 0.485, IVORY), (0.492, 0.680, CRIMSON), (0.687, 0.868, CRIMSON)):
        patch(bm, m, hull, u0, u1, -0.044, 0.054, lift=0.026, nu=5, nv=5, chamfer=0.010, mirror=True)
        patch(bm, IVORY, hull, u0, u1, 0.062, 0.122, lift=0.022, nu=5, nv=3, chamfer=0.010, mirror=True)
    patch(bm, CRIMSON, hull, 0.580, 0.800, 0.236, 0.264, lift=0.034, nu=6, nv=2, chamfer=0.006)
    patch(bm, GUN, hull, 0.880, 0.892, 0.0, 0.9999, lift=0.030, nu=1, nv=48, chamfer=0.004)
    patch(bm, SLATE, hull, 0.897, 0.972, 0.02, 0.23, lift=0.018, nu=4, nv=8, chamfer=0.008, mirror=True)
    patch(bm, SLATE, hull, 0.897, 0.972, -0.23, -0.02, lift=0.018, nu=4, nv=8, chamfer=0.008, mirror=True)
    for s in (-1, 1):
        # proton torpedo launcher let into each flank
        turned(bm, [(-0.62, 0.05, GUN), (-0.50, 0.135, GUN), (0.0, 0.150, SLATE), (0.10, 0.150, BRASS), (0.13, 0.135, BRASS), (0.13, 0.105, RUBBER), (-0.08, 0.098, RED)], (s * 0.655, 1.95, z0 - 0.20))
        add_box(bm, GUN, (0.10, 0.80, 0.12), (s * 0.66, 1.60, z0 - 0.02), (0, 0, s * 5), bevel=0.03)
        # S-foil slot: dark bay, pistons, conduit, hinge collars
        add_box(bm, RUBBER, (0.14, 2.40, 0.74), (s * 0.90, -1.72, z0), bevel=0.02)
        for y in (-2.86, -0.58):
            add_box(bm, SLATE, (0.22, 0.12, 0.98), (s * 0.92, y, z0), bevel=0.03)
        for y in (-2.45, -1.72, -1.00):
            rod(bm, BRASS, (s * 0.99, y - 0.10, z0 - 0.17), (s * 0.99, y + 0.10, z0 + 0.17), 0.026)
            add_box(bm, GUN, (0.10, 0.18, 0.12), (s * 0.97, y, z0), bevel=0.02)
        hose(bm, COPPER, [(s * 0.985, -2.75, z0 + 0.02), (s * 1.005, -2.2, z0 - 0.05), (s * 1.005, -1.3, z0 + 0.05), (s * 0.985, -0.68, z0)], 0.022, segs=6, steps=4)
        # deck machinery beside the droid
        add_box(bm, GUN, (0.24, 1.10, 0.08), (s * 0.62, -1.75, z0 + 0.645), (0, s * 6, 0), bevel=0.02)
        for k in range(5):
            add_box(bm, SLATE, (0.26, 0.05, 0.05), (s * 0.62, -2.14 + k * 0.20, z0 + 0.68), (0, s * 6, 0), bevel=0.01)
        rod(bm, COPPER, (s * 0.42, -3.20, z0 + 0.66), (s * 0.42, -1.10, z0 + 0.68), 0.022, 8)
        gear(bm, s * 0.60, -2.10, 0.58, size=(0.34, 0.60))
    gear(bm, 0.0, 3.60, 0.78, size=(0.30, 0.52))
    # engine bulkhead with grille, vents and the aft beacon
    add_box(bm, GUN, (1.44, 0.16, 1.00), (0, -3.66, z0), bevel=0.05)
    for k in range(7):
        add_box(bm, SLATE, (1.10, 0.05, 0.05), (0, -3.75, z0 - 0.33 + k * 0.11), (28, 0, 0), bevel=0.008)
    for s in (-1, 1):
        add_box(bm, SLATE, (0.08, 0.10, 0.90), (s * 0.62, -3.74, z0), bevel=0.02)
        add_box(bm, RED, (0.05, 0.02, 0.10), (s * 0.62, -3.80, z0 + 0.36), bevel=0.005)
    # spine behind the droid: raised duct with fins
    add_box(bm, SLATE, (0.44, 1.10, 0.14), (0, -2.85, z0 + 0.69), bevel=0.04)
    for k in range(4):
        add_box(bm, GUN, (0.34, 0.06, 0.06), (0, -3.25 + k * 0.17, z0 + 0.77), bevel=0.01)
    # astromech in its socket at the catalog's droid_socket
    c = (0.0, -1.72)
    add_cyl(bm, GUN, 0.40, 0.12, (*c, z0 + 0.66), segs=32)
    add_torus(bm, BRASS, 0.375, 0.026, (*c, z0 + 0.73), maj_segs=32, min_segs=6)
    z = z0 + 0.72
    dome = Hull('z', [(z, *c, 0.30, 0.30, 0.30, 2), (z + 0.10, *c, 0.30, 0.30, 0.30, 2), (z + 0.21, *c, 0.262, 0.262, 0.262, 2), (z + 0.30, *c, 0.185, 0.185, 0.185, 2),
                      (z + 0.355, *c, 0.09, 0.09, 0.09, 2), (z + 0.37, *c, 0.02, 0.02, 0.02, 2)])
    tube(bm, IVORY, dome, 20, 32)
    patch(bm, SLATE, dome, 0.03, 0.10, 0.0, 0.9999, lift=0.007, nu=1, nv=32, chamfer=0.004)
    for k in range(8):
        patch(bm, COBALT, dome, 0.26, 0.44, k / 8 + 0.02, k / 8 + 0.105, lift=0.007, nu=3, nv=3, chamfer=0.006)
        patch(bm, COBALT, dome, 0.55, 0.76, k / 8 + 0.02, k / 8 + 0.105, lift=0.007, nu=3, nv=3, chamfer=0.006)
    add_box(bm, COBALT, (0.13, 0.07, 0.11), (0, c[1] + 0.245, z + 0.17), (14, 0, 0), bevel=0.012)
    add_cyl(bm, RUBBER, 0.034, 0.03, (0, c[1] + 0.285, z + 0.175), (104, 0, 0), segs=16)
    add_cyl(bm, RED, 0.022, 0.03, (0.13, c[1] + 0.245, z + 0.11), (98, 0, -28), segs=10)
    finish("XWingFuselage", bm, mats, uv_scale=0.40)

    # canopy with its frame and the coaming it closes on
    bm = bmesh.new()
    glass = Hull('y', [(-1.02, 0, 1.74, 0.46, 0.20, 0.06, 3.2), (-0.55, 0, 1.74, 0.52, 0.50, 0.08, 3.0), (0.10, 0, 1.70, 0.52, 0.56, 0.10, 2.8), (0.62, 0, 1.64, 0.46, 0.46, 0.10, 2.7),
                       (1.35, 0, 1.54, 0.35, 0.20, 0.10, 2.6), (1.72, 0, 1.48, 0.26, 0.05, 0.10, 2.4)])
    tube(bm, GLASS, glass, 30, 40)
    for u in (0.0, 0.215, 0.545, 0.955):
        patch(bm, SLATE, glass, u, u + 0.045, -0.02, 0.52, lift=0.022, nu=1, nv=24, chamfer=0.006)
    for v in (0.105, 0.355):
        patch(bm, SLATE, glass, 0.02, 0.97, v, v + 0.040, lift=0.018, nu=20, nv=2, chamfer=0.005)
    patch(bm, SLATE, glass, 0.0, 0.24, 0.12, 0.38, lift=0.016, nu=5, nv=12, chamfer=0.008)
    patch(bm, GUN, glass, 0.0, 1.0, -0.05, 0.020, lift=0.030, nu=24, nv=3, chamfer=0.010, mirror=True)
    finish("Canopy", bm, mats, uv_scale=0.5)

    for label, sx, sz in (("SFoil_TL", -1, 1), ("SFoil_TR", 1, 1), ("SFoil_BL", -1, -1), ("SFoil_BR", 1, -1)):
        pivot = bpy.data.objects.new(label, None)
        bpy.context.scene.collection.objects.link(pivot)
        pivot.location = (sx * 0.96, -1.65, z0 + sz * 0.26)
        bm = bmesh.new()
        _s_foil(bm, sx, sz)
        finish(label + "_Mesh", bm, mats, uv_scale=0.45, parent=pivot)
    save("xwing")


def _s_foil(bm, sx, sz):
    """One wing around its hinge: slab with plates, engine at the root, laser cannon at the tip."""
    lead = lambda x: 0.98 - 0.085 * x       # leading and trailing edge at distance x from the hinge
    trail = lambda x: -1.27 + 0.085 * x
    at = lambda x, f, z=0.0: (sx * x, trail(x) + (lead(x) - trail(x)) * f, z)
    turned(bm, [(-1.05, 0.10, GUN), (-1.03, 0.15, GUN), (-0.55, 0.15, BRASS), (-0.47, 0.17, SLATE), (0.20, 0.17, BRASS), (0.28, 0.15, GUN), (0.74, 0.15, GUN), (0.76, 0.10, GUN)], (sx * 0.02, 0, 0), segs=20)
    slab(bm, SLATE, [at(0.0, 0), at(4.24, 0), at(4.24, 1), at(0.0, 1)], 0.105, 0.022)
    # plates on both faces: chord rows by span columns, red bars near the tip
    rows = ((0.035, 0.20), (0.215, 0.60), (0.615, 0.90))
    cols = ((1.32, 2.02, IVORY), (2.05, 2.72, IVORY), (2.75, 2.93, CRIMSON), (2.99, 3.17, CRIMSON), (3.20, 4.06, IVORY))
    for face in (-1, 1):
        for i, (x0, x1, m) in enumerate(cols):
            for k, (f0, f1) in enumerate(rows):
                mat = GUN if (k == 0 and m == IVORY) else SLATE if (i, k) == (1, 1) and face != sz else m
                slab(bm, mat, [at(x0, f0, face * 0.060), at(x1, f0, face * 0.060), at(x1, f1, face * 0.060), at(x0, f1, face * 0.060)], 0.026, 0.008)
        for x in (1.66, 2.38, 3.62):   # rivet strips and flap actuators
            add_box(bm, SLATE, (0.07, 0.26, 0.045), at(x, 0.21, face * 0.075), bevel=0.012)
    beam(bm, IVORY, at(1.30, 0.955), at(4.10, 0.955), 0.12, 0.125, (0, 0, 1), 0.03)     # rounded leading edge
    # turbine: wide intake in front, slimmer reactor behind, pink exhaust
    n = Vector((sx * 0.82, 0, sz * 0.24))
    turned(bm, [(0.72, 0.10, RUBBER), (0.72, 0.36, RUBBER), (1.17, 0.375, GUN), (1.215, 0.40, GUN), (1.215, 0.435, SLATE), (1.17, 0.465, IVORY), (0.72, 0.470, GUN), (0.69, 0.455, GUN), (0.65, 0.455, IVORY),
                (0.62, 0.470, IVORY), (0.02, 0.465, SLATE), (-0.10, 0.415, GUN), (-0.14, 0.375, SLATE), (-0.72, 0.370, BRASS), (-0.75, 0.390, BRASS), (-0.83, 0.390, GUN), (-0.86, 0.365, GUN), (-1.52, 0.345, GUN)], n, segs=36)
    for k in range(12):
        a = math.tau * k / 12
        add_box(bm, SLATE, (0.26, 0.10, 0.022), n + Vector((math.cos(a) * 0.235, 0.98, math.sin(a) * 0.235)), (0, -math.degrees(a), 0), bevel=0.0)
        if k % 2:
            add_box(bm, SLATE, (0.035, 0.46, 0.05), n + Vector((math.cos(a) * 0.372, -0.42, math.sin(a) * 0.372)), (0, 90 - math.degrees(a), 0), bevel=0.01)
    turned(bm, [(0.70, 0.13, GUN), (0.95, 0.13, SLATE), (1.10, 0.07, SLATE), (1.13, 0.01, SLATE)], n, segs=20)
    engine(bm, n.x, -1.80, n.z, 0.335, RED, depth=0.30, segs=28)
    hose(bm, COPPER, [n + Vector((-sx * 0.36, 0.40, sz * 0.18)), n + Vector((-sx * 0.42, 0.0, sz * 0.12)), n + Vector((-sx * 0.34, -0.55, sz * 0.14)), n + Vector((-sx * 0.28, -1.1, sz * 0.16))], 0.026, segs=6, steps=4)
    add_box(bm, GUN, (0.50, 1.30, 0.16), (sx * 0.82, 0.0, sz * 0.02), bevel=0.03)
    # laser cannon: power housing, long barrel, cooling rings, flash dish
    t = Vector((sx * 4.30, 0, 0))
    turned(bm, [(-1.06, 0.06, GUN), (-1.05, 0.10, GUN), (-0.98, 0.135, GUN), (-0.45, 0.145, CRIMSON), (-0.36, 0.145, IVORY), (0.42, 0.140, GUN), (0.55, 0.105, SLATE), (1.10, 0.090, GUN), (1.14, 0.070, GUN),
                (2.35, 0.058, SLATE), (2.38, 0.085, SLATE), (2.44, 0.085, GUN), (2.47, 0.050, GUN), (3.20, 0.044, GUN)], t, segs=20)
    for y in (1.32, 1.46, 1.60, 1.74):
        add_torus(bm, SLATE, 0.074, 0.018, t + Vector((0, y, 0)), (90, 0, 0), maj_segs=16, min_segs=6)
    turned(bm, [(3.18, 0.044, BRASS), (3.24, 0.060, BRASS), (3.30, 0.135, BRASS), (3.325, 0.135, GUN), (3.30, 0.055, GUN), (3.90, 0.040, BRASS), (3.97, 0.040, RUBBER), (3.97, 0.022, RUBBER), (3.85, 0.020, RUBBER)], t, segs=20)
    rod(bm, COPPER, t + Vector((0, 0.45, 0.115)), t + Vector((0, 1.95, 0.080)), 0.013, 6)


# ------------------------------------------------------------------ TIE

def _tie_pod(cz, r):
    """Cockpit ball. Returns (hull bmesh, viewport bmesh): the window side goes to the viewport, first person hides that."""
    bm, win = bmesh.new(), bmesh.new()
    n = 14
    ball = Hull('y', [(-math.cos(math.pi * i / n) * r, 0, cz, max(0.02, math.sin(math.pi * i / n) * r), max(0.02, math.sin(math.pi * i / n) * r), max(0.02, math.sin(math.pi * i / n) * r), 2) for i in range(n + 1)])
    skin = bmesh.new()
    tube(skin, GUN, ball, 36, 48)
    cuts = (0.205, 0.335, 0.485, 0.630, 0.735)
    for i, (u0, u1) in enumerate(zip(cuts, cuts[1:])):
        rows = 8 if i % 2 else 12
        for k in range(rows):
            patch(skin, SLATE, ball, u0 + 0.004, u1 - 0.004, (k + 0.02) / rows, (k + 0.98) / rows, lift=0.024, nu=4, nv=5, chamfer=0.010)
    lens = [f for f in skin.faces if all(abs(v.co.y) > 0.70 * r for v in f.verts)]
    bmesh.ops.delete(skin, geom=lens, context='FACES')      # window and engine plate go here
    for f in skin.faces:                 # split the ball: window half and engine half
        f.tag = f.calc_center_median().y > 0.02
    for target, front in ((win, True), (bm, False)):
        vm = {}
        for f in skin.faces:
            if f.tag == front:
                nf = target.faces.new([vm.setdefault(v, None) or vm.update({v: target.verts.new(v.co)}) or vm[v] for v in f.verts])
                nf.material_index, nf.smooth = f.material_index, f.smooth
    skin.free()
    # window: heavy round frame, domed glass, eight spokes and the inner ring
    k = r / 1.18
    o = Vector((0, 0, cz))
    turned(win, [(0.72 * k, 0.93 * k, SLATE), (0.86 * k, 0.90 * k, SLATE), (1.00 * k, 0.845 * k, GUN), (1.015 * k, 0.80 * k, GUN), (1.04 * k, 0.79 * k, SLATE), (1.09 * k, 0.765 * k, SLATE), (1.095 * k, 0.70 * k, RUBBER),
                 (1.00 * k, 0.665 * k, RUBBER), (0.98 * k, 0.60 * k, RUBBER)], o, segs=48)
    turned(win, [(0.97 * k, 0.69 * k, GLASS), (1.03 * k, 0.50 * k, GLASS), (1.07 * k, 0.26 * k, GLASS), (1.08 * k, 0.02 * k, GLASS)], o, segs=48)
    turned(win, [(1.04 * k, 0.255 * k, SLATE), (1.115 * k, 0.250 * k, SLATE), (1.12 * k, 0.215 * k, GUN), (1.06 * k, 0.205 * k, GLASS)], o, segs=32)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        d = Vector((math.cos(a), 0, math.sin(a)))
        beam(win, SLATE, o + d * 0.24 * k + Vector((0, 1.085 * k, 0)), o + d * 0.71 * k + Vector((0, 1.035 * k, 0)), 0.050 * k, 0.060 * k, (0, 1, 0), 0.010)
        b = math.tau * i / 8
        add_cyl(win, GUN, 0.018, 0.02, o + Vector((math.cos(b) * 0.865 * k, 0.96 * k, math.sin(b) * 0.865 * k)), (90, 0, 0), segs=8)
    # chin lasers and the targeting sensor under the window
    for s in (-1, 1):
        g = o + Vector((s * 0.33, 0, -0.93 * k))
        add_box(win, GUN, (0.20, 0.42, 0.20), g + Vector((0, 0.60 * k, 0.03)), bevel=0.04)
        turned(win, [(0.60 * k, 0.075, GUN), (0.90 * k, 0.070, SLATE), (0.93 * k, 0.050, GUN), (1.16 * k, 0.045, BRASS), (1.24 * k, 0.045, RUBBER), (1.24 * k, 0.026, RUBBER), (1.18 * k, 0.024, RED)], g, segs=16)
    add_box(win, GUN, (0.24, 0.26, 0.10), o + Vector((0, 0.62 * k, -0.98 * k)), bevel=0.03)
    # hatch on top with ring, hinge, grab rails and lamp
    up = Matrix.Rotation(math.radians(90), 4, 'X')
    turned(bm, [(1.02 * k, 0.62, GUN), (1.13 * k, 0.56, GUN), (1.15 * k, 0.52, SLATE), (1.21 * k, 0.50, SLATE), (1.23 * k, 0.46, GUN), (1.20 * k, 0.43, SLATE), (1.25 * k, 0.40, SLATE), (1.27 * k, 0.33, SLATE)], o, up, 32)
    add_torus(bm, GUN, 0.20, 0.020, o + Vector((0, 0, 1.275 * k)), maj_segs=24, min_segs=6)
    add_box(bm, GUN, (0.34, 0.14, 0.09), o + Vector((0, -0.50, 1.17 * k)), bevel=0.02)
    # rear: armoured engine plate, twin ion drives, vents, tanks
    turned(bm, [(-0.70 * k, 0.98 * k, GUN), (-0.86 * k, 0.90 * k, SLATE), (-1.02 * k, 0.74 * k, SLATE), (-1.05 * k, 0.68 * k, GUN), (-1.03 * k, 0.64 * k, GUN)][::-1], o, segs=24)
    for s in (-1, 1):
        engine(bm, s * 0.37, -1.19 * k, cz, 0.185, RED, depth=0.16, segs=24)
        add_box(bm, SLATE, (0.09, 0.10, 0.86), o + Vector((s * 0.13, -1.07 * k, 0)), bevel=0.025)
        for i in range(4):
            for sz in (-1, 1):
                add_box(bm, SLATE, (0.26, 0.05, 0.030), o + Vector((s * 0.33, -1.06 * k, sz * (0.27 + i * 0.065))), (sz * 28, 0, 0), bevel=0.006)
    for z in (-0.30, 0.0, 0.30):
        add_cyl(bm, GUN, 0.045, 0.10, o + Vector((0, -1.09 * k, z)), (90, 0, 0), segs=12)
    # pylons, broad at the ball and narrow at the wing
    for s in (-1, 1):
        arm = Hull('x', [(s * 0.86, 0, cz, 0.60, 0.46, 0.46, 3.0), (s * 1.24, 0, cz, 0.52, 0.38, 0.38, 3.0), (s * 1.70, 0, cz, 0.38, 0.27, 0.27, 3.0), (s * 2.15, 0, cz, 0.32, 0.23, 0.23, 3.0), (s * 2.56, 0, cz, 0.36, 0.27, 0.27, 3.0)])
        tube(bm, GUN, arm, 16, 28)
        for v0, v1 in ((0.08, 0.42), (0.58, 0.92)):
            patch(bm, SLATE, arm, 0.25, 0.60, v0, v1, lift=0.022, nu=5, nv=8, chamfer=0.012)
            patch(bm, SLATE, arm, 0.63, 0.90, v0, v1, lift=0.022, nu=4, nv=8, chamfer=0.012)
        for dy in (-1, 1):
            rod(bm, GUN, (s * 1.18, dy * 0.52, cz), (s * 2.50, dy * 0.34, cz), 0.028, 8)
        rod(bm, SLATE, (s * 1.05, 0.0, cz + 0.60), (s * 2.50, 0.0, cz + 0.20), 0.045, 10)
        rod(bm, SLATE, (s * 1.05, 0.0, cz - 0.60), (s * 2.50, 0.0, cz - 0.20), 0.045, 10)
    return bm, win


def _solar(bm, cell, up, ribs=3):
    """Solar panel filling one cell of the wing frame; ribs run between its first and its opposite edge."""
    c = sum((Vector(p) for p in cell), Vector()) / len(cell)
    pts = [Vector(p) + (c - Vector(p)).normalized() * 0.03 for p in cell]
    slab(bm, SOLAR, pts, 0.070)
    a, b, d, e = pts[0], pts[1], pts[-2], pts[-1]
    for k in range(1, ribs + 1):
        t = k / (ribs + 1)
        p0, p1 = (a.lerp(b, t), e.lerp(d, t)) if len(pts) > 3 else (a.lerp(b, t), a.lerp(d, t))
        beam(bm, GUN, p0, p1, 0.028, 0.100, up, 0.0)


def _spar(bm, p0, p1, up, width=0.17):
    beam(bm, SLATE, p0, p1, width, 0.150, up, 0.024)
    beam(bm, GUN, p0, p1, width * 0.34, 0.176, up, 0.008)


def _wing(name, bm, mats):
    finish(name, bm, mats, uv_scale=0.50)


def build_tie_ln():
    clear_scene()
    mats = fighter_mats()
    cz = 2.5968
    bm, win = _tie_pod(cz, 1.18)
    finish("TieLnHull", bm, mats, uv_scale=0.38)
    finish("Viewport", win, mats, uv_scale=0.6)
    for s, name in ((-1, "TieWing_L"), (1, "TieWing_R")):
        bm = bmesh.new()
        x, up = s * 2.66, (1, 0, 0)
        at = lambda r, deg: Vector((x, math.cos(math.radians(deg)) * r, cz + math.sin(math.radians(deg)) * r))
        for k in range(6):
            a, b = k * 60, k * 60 + 60
            _solar(bm, [at(0.62, a), at(2.80, a), at(2.80, b), at(0.62, b)], up, 4)
            beam(bm, SLATE, at(2.84, a), at(2.84, b), 0.22, 0.23, up, 0.045)
            beam(bm, GUN, at(2.70, a), at(2.70, b), 0.05, 0.19, up, 0.0)
            _spar(bm, at(0.40, a), at(2.80, a), up)
            slab(bm, GUN, [at(2.84, a) + Vector((0, math.cos(math.radians(k * 60 + q)) * 0.17, math.sin(math.radians(k * 60 + q)) * 0.17)) for q in range(0, 360, 60)], 0.27, 0.03)
            for q in (0.33, 0.67):   # clamps on the frame
                m = at(2.84, a).lerp(at(2.84, b), q)
                beam(bm, GUN, m + (at(1, b) - at(1, a)) * -0.07, m + (at(1, b) - at(1, a)) * 0.07, 0.25, 0.26, up, 0.02)
        for r, thick, m in ((0.78, 0.17, SLATE), (0.60, 0.23, GUN), (0.44, 0.29, SLATE)):
            slab(bm, m, [at(r, q) for q in range(0, 360, 60)], thick, 0.03)
        turned(bm, [(-0.17, 0.10, SLATE), (-0.165, 0.20, GUN), (-0.13, 0.25, GUN), (0.13, 0.25, GUN), (0.165, 0.20, GUN), (0.17, 0.10, SLATE)], (x, 0, cz), Matrix.Rotation(math.radians(90), 4, 'Z'), 24)
        _wing(name, bm, mats)
    save("tie_ln")


def build_tie_in():
    clear_scene()
    mats = fighter_mats()
    cz = 2.40
    bm, win = _tie_pod(cz, 1.14)
    finish("TieInHull", bm, mats, uv_scale=0.38)
    finish("Viewport", win, mats, uv_scale=0.6)
    for s, name in ((-1, "TieWing_L"), (1, "TieWing_R")):
        bm = bmesh.new()
        # spine with the hub on it
        beam(bm, SLATE, (s * 2.66, -2.00, cz), (s * 2.66, 0.72, cz), 0.30, 0.24, (1, 0, 0), 0.05)
        beam(bm, GUN, (s * 2.66, -1.85, cz), (s * 2.66, 0.60, cz), 0.10, 0.28, (1, 0, 0), 0.02)
        for r, thick, m in ((0.56, 0.24, GUN), (0.40, 0.30, SLATE)):
            slab(bm, m, [(s * 2.66, math.cos(math.radians(q)) * r, cz + math.sin(math.radians(q)) * r) for q in range(0, 360, 60)], thick, 0.03)
        turned(bm, [(-0.17, 0.08, SLATE), (-0.165, 0.17, GUN), (-0.13, 0.22, GUN), (0.13, 0.22, GUN), (0.165, 0.17, GUN), (0.17, 0.08, SLATE)], (s * 2.66, 0, cz), Matrix.Rotation(math.radians(90), 4, 'Z'), 24)
        for sz in (-1, 1):
            p = lambda x, y, z: Vector((s * x, y, cz + sz * z))
            rr, rf, notch, tip, mid, tail = p(2.66, -1.95, 0.10), p(2.66, 0.65, 0.10), p(2.38, 1.55, 1.10), p(2.05, 3.15, 2.28), p(2.05, 0.75, 2.28), p(2.05, -2.05, 2.28)
            hub = p(2.66, -0.45, 0.10)
            up = (rf - rr).cross(mid - rr).normalized()
            _solar(bm, [tail, hub, rr], up, 3)
            _solar(bm, [hub, mid, tail], up, 4)
            _solar(bm, [hub, tip, mid], up, 4)
            _solar(bm, [rf, notch, tip, hub], up, 3)
            ring = [rr, rf, notch, tip, tail]
            for a, b in zip(ring, ring[1:] + ring[:1]):
                beam(bm, SLATE, a, b, 0.17, 0.18, up, 0.04)
            for b in (mid, tail, tip):
                _spar(bm, hub, b, up, 0.13)
            # joints
            for q in (notch, mid, tail):
                beam(bm, GUN, q - Vector((0, 0.13, 0)), q + Vector((0, 0.13, 0)), 0.22, 0.22, up, 0.035)
            # wingtip cannon
            g = Vector((tip.x, 0, tip.z))
            turned(bm, [(2.55, 0.05, GUN), (2.62, 0.105, GUN), (3.05, 0.115, SLATE), (3.10, 0.115, GUN), (3.16, 0.080, SLATE), (3.55, 0.066, GUN), (3.58, 0.050, GUN), (4.10, 0.042, BRASS), (4.14, 0.058, BRASS),
                        (4.28, 0.058, RUBBER), (4.29, 0.030, RUBBER), (4.20, 0.028, RED)], g, segs=18)
            for y in (3.24, 3.34, 3.44):
                add_torus(bm, SLATE, 0.074, 0.016, g + Vector((0, y, 0)), (90, 0, 0), maj_segs=14, min_segs=6)
        _wing(name, bm, mats)
    save("tie_in")


BUILD = {"xwing": build_xwing, "tie_ln": build_tie_ln, "tie_in": build_tie_in}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in BUILD] or BUILD:
        BUILD[name]()
