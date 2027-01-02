"""
Star Wars: Wild Space - moisture vaporator, training turret and the barrels, jars and crates the Force can throw.
Run: python3 tools/blender_scripts/build_small_props.py [vaporator turret barrel amphora crate]

Ground at Z 0, front is +Y (Godot -Z). Sizes match the collision boxes in mos_vespera.gd; the turret fires from 1.68 m up.
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import clear_scene, make_pbr_mat, add_box, add_cyl, add_sphere, add_torus, export_glb
from build_fighters import beam, turned
from build_mission_table_and_grapple import sweep
from build_medium_ships import ROOT, IVORY, SLATE, GUN, CRIMSON, OLIVE, TAN, CYAN, AMBER, BRASS, COPPER, RUBBER, finish
from build_props_and_speeders import TEX_WORLD, RUST, BROWN, RED, GREEN, all_mats, rod, hose, slab

CLAY, GLAZE, ROPE, CORK = 38, 39, 40, 41
UP = Matrix.Rotation(math.radians(90), 4, 'X')     # turned() along Z, its Y becoming height


def prop_mats():
    return all_mats() + [
        make_pbr_mat("TerracottaPot", "adobe_plaster", tex_dir=TEX_WORLD, tint=(0.60, 0.25, 0.13, 1), metallic=0.0, roughness=0.86),
        make_pbr_mat("PotGlaze", None, tint=(0.03, 0.17, 0.20, 1), metallic=0.0, roughness=0.34),
        make_pbr_mat("PotRope", None, tint=(0.34, 0.23, 0.11, 1), metallic=0.0, roughness=0.95),
        make_pbr_mat("PotCork", None, tint=(0.25, 0.14, 0.07, 1), metallic=0.0, roughness=0.92),
    ]


def around(n, r, phase=0.0):
    for k in range(n):
        a = math.tau * (k + phase) / n
        yield math.degrees(a), math.cos(a) * r, math.sin(a) * r


def save(name, bm, path, uv_scale=0.8):
    obj = finish(name, bm, prop_mats(), uv_scale=uv_scale)
    print("TRIS", name, sum(len(p.vertices) - 2 for p in obj.data.polygons), [round(v, 2) for v in obj.dimensions])
    export_glb(os.path.join(ROOT, "assets", "models", "worlds", "mos_vespera", path + ".glb"))


def vaporator():
    """Tall condenser mast: footed base with pumps, segmented shaft, fin stacks, collector vanes, antennas."""
    bm = bmesh.new()
    turned(bm, [(0.0, 0.62, GUN), (0.05, 0.62, GUN), (0.07, 0.56, SLATE), (0.16, 0.54, SLATE), (0.18, 0.46, GUN), (0.24, 0.44, GUN)], (0, 0, 0), UP, 8)
    for a, x, y in around(4, 0.66, 0.5):
        add_box(bm, GUN, (0.30, 0.22, 0.05), (x, y, 0.025), (0, 0, a), bevel=0.012)
        beam(bm, SLATE, (x * 0.98, y * 0.98, 0.06), (x * 0.30, y * 0.30, 0.78), 0.10, 0.07, (0, 0, 1), 0.015)
        add_cyl(bm, BRASS, 0.030, 0.04, (x * 1.08, y * 1.08, 0.06), segs=6)
    # pump house and control panel in front, tank behind
    turned(bm, [(0.20, 0.30, TAN), (0.92, 0.29, GUN), (0.94, 0.33, GUN), (1.02, 0.33, SLATE), (1.05, 0.24, SLATE)], (0, 0, 0), UP, 24)
    add_box(bm, TAN, (0.42, 0.20, 0.52), (0, 0.34, 0.56), bevel=0.03)
    add_box(bm, GUN, (0.32, 0.02, 0.34), (0, 0.445, 0.58), bevel=0.006)
    add_box(bm, CYAN, (0.17, 0.010, 0.075), (-0.04, 0.458, 0.68), bevel=0.0)
    for k in range(3):
        add_box(bm, (GREEN, AMBER, RED)[k], (0.022, 0.012, 0.022), (0.10, 0.458, 0.70 - k * 0.034), bevel=0.003)
        add_cyl(bm, BRASS, 0.018, 0.03, (-0.10 + k * 0.06, 0.462, 0.53), (90, 0, 0), segs=12)
    add_torus(bm, CRIMSON, 0.050, 0.009, (0.10, 0.475, 0.50), (90, 0, 0), maj_segs=20, min_segs=6)
    for s in (-1, 1):
        turned(bm, [(0.16, 0.05, RUST), (0.20, 0.12, RUST), (0.72, 0.12, RUST), (0.78, 0.05, BRASS), (0.84, 0.03, BRASS)], (s * 0.34, -0.22, 0), UP, 18)
        for z in (0.30, 0.62):
            add_torus(bm, GUN, 0.122, 0.010, (s * 0.34, -0.22, z), maj_segs=20, min_segs=6)
        hose(bm, COPPER, [(s * 0.34, -0.22, 0.82), (s * 0.32, -0.18, 0.98), (s * 0.20, -0.14, 1.10), (s * 0.15, -0.10, 1.45)], 0.020, segs=8, steps=6)
        hose(bm, RUBBER, [(s * 0.18, 0.40, 0.33), (s * 0.34, 0.44, 0.16), (s * 0.44, 0.22, 0.14), (s * 0.36, -0.10, 0.20)], 0.020, segs=8, steps=6)
    # shaft with louvred condensers
    turned(bm, [(1.00, 0.17, SLATE), (1.10, 0.17, TAN), (1.90, 0.165, GUN), (1.92, 0.20, GUN), (1.98, 0.20, SLATE), (2.00, 0.13, SLATE), (3.05, 0.13, GUN), (3.07, 0.17, GUN), (3.13, 0.17, TAN), (3.15, 0.115, TAN),
                (4.02, 0.11, GUN), (4.04, 0.15, GUN), (4.10, 0.15, SLATE), (4.12, 0.075, SLATE), (5.10, 0.055, GUN), (5.12, 0.075, GUN), (5.18, 0.075, BRASS), (5.20, 0.022, BRASS), (6.10, 0.012, RED), (6.15, 0.012, RED)], (0, 0, 0), UP, 20)
    for base, n, r, step in ((2.10, 9, 0.32, 0.092), (3.24, 7, 0.26, 0.092)):
        for k in range(n):
            z = base + k * step
            turned(bm, [(z, 0.11, SLATE), (z + 0.004, r, IVORY), (z + 0.022, r * 0.96, IVORY), (z + 0.040, 0.11, IVORY)], (0, 0, 0), UP, 24)
        for a, x, y in around(4, r * 0.80):
            add_cyl(bm, GUN, 0.014, n * step, (x, y, base + (n - 1) * step / 2 + 0.02), segs=8)
    for a, x, y in around(3, 0.17, 0.25):       # cabling up the mast
        rod(bm, COPPER, (x, y, 1.10), (x * 0.82, y * 0.82, 2.05), 0.014, 6)
        add_box(bm, GUN, (0.09, 0.07, 0.20), (x * 1.08, y * 1.08, 1.62), (0, 0, a), bevel=0.012)
    # collector vanes and side pods
    for a, x, y in around(4, 1.0, 0.5):
        d = Vector((x, y, 0))
        beam(bm, GUN, d * 0.10 + Vector((0, 0, 4.30)), d * 0.62 + Vector((0, 0, 4.52)), 0.045, 0.035, (0, 0, 1), 0.008)
        side = Vector((-y, x, 0)) * 0.012
        slab(bm, TAN, [d * 0.20 + Vector((0, 0, 4.42)), d * 0.72 + Vector((0, 0, 4.60)), d * 0.72 + Vector((0, 0, 4.88)), d * 0.28 + Vector((0, 0, 4.98)), d * 0.13 + Vector((0, 0, 4.78))], 0.022, 0.006)
        slab(bm, RUST, [d * 0.60 + Vector((0, 0, 4.575)), d * 0.67 + Vector((0, 0, 4.60)), d * 0.67 + Vector((0, 0, 4.88)), d * 0.60 + Vector((0, 0, 4.90))], 0.030, 0.0)
    for s in (-1, 1):
        rod(bm, GUN, (0, 0, 4.07), (s * 0.40, 0, 4.07), 0.022, 8)
        turned(bm, [(3.90, 0.03, GUN), (3.93, 0.065, SLATE), (4.18, 0.065, GUN), (4.21, 0.03, BRASS), (4.50, 0.008, BRASS)], (s * 0.40, 0, 0), UP, 14)
    add_sphere(bm, AMBER, 0.045, (0, 0, 5.24), segs=12, rings=8)
    rod(bm, GUN, (0.05, 0, 5.10), (0.16, 0.02, 5.75), 0.008, 6)
    rod(bm, GUN, (-0.05, 0, 5.10), (-0.13, -0.03, 5.60), 0.008, 6)
    save("MoistureVaporatorV2", bm, "moisture_vaporator", 0.7)


def turret():
    """Practice turret: weighted tripod, swivel column, armoured head with one lens and two barrels."""
    bm = bmesh.new()
    for a, x, y in around(3, 1.0, 0.25):
        d = Vector((x, y, 0))
        beam(bm, SLATE, d * 0.12 + Vector((0, 0, 0.36)), d * 0.44 + Vector((0, 0, 0.09)), 0.15, 0.11, (0, 0, 1), 0.02)
        add_box(bm, GUN, (0.20, 0.22, 0.07), d * 0.44 + Vector((0, 0, 0.035)), (0, 0, a), bevel=0.015)
        add_cyl(bm, BRASS, 0.030, 0.03, d * 0.46 + Vector((0, 0, 0.08)), segs=8)
        rod(bm, BRASS, d * 0.36 + Vector((0, 0, 0.20)), d * 0.12 + Vector((0, 0, 0.66)), 0.022, 10)
    turned(bm, [(0.10, 0.16, GUN), (0.14, 0.22, GUN), (0.38, 0.22, CRIMSON), (0.46, 0.21, CRIMSON), (0.48, 0.17, GUN), (0.56, 0.14, SLATE), (0.94, 0.13, GUN), (0.96, 0.18, GUN), (1.02, 0.18, BRASS), (1.05, 0.18, GUN),
                (1.10, 0.27, GUN), (1.16, 0.29, SLATE), (1.22, 0.29, SLATE), (1.27, 0.22, GUN)], (0, 0, 0), UP, 28)
    for a, x, y in around(8, 0.265):
        add_cyl(bm, BRASS, 0.013, 0.02, (x, y, 1.225), segs=6)
    hose(bm, RUBBER, [(0.10, -0.12, 0.52), (0.24, -0.22, 0.72), (0.22, -0.24, 1.00), (0.14, -0.26, 1.34)], 0.020, segs=8, steps=6)
    hose(bm, COPPER, [(-0.10, -0.12, 0.52), (-0.21, -0.20, 0.74), (-0.20, -0.22, 1.00), (-0.12, -0.26, 1.34)], 0.014, segs=8, steps=6)
    # head
    add_box(bm, GUN, (0.44, 0.62, 0.42), (0, -0.04, 1.50), bevel=0.05)
    slab(bm, IVORY, [(-0.17, 0.27, 1.725), (0.17, 0.27, 1.725), (0.20, -0.28, 1.745), (-0.20, -0.28, 1.745)], 0.05, 0.014)
    for s in (-1, 1):
        slab(bm, IVORY, [(s * 0.235, 0.24, 1.36), (s * 0.235, 0.28, 1.56), (s * 0.225, 0.20, 1.69), (s * 0.225, -0.24, 1.69), (s * 0.235, -0.30, 1.40), (s * 0.235, -0.16, 1.32)], 0.05, 0.014)
        slab(bm, CRIMSON, [(s * 0.262, 0.02, 1.35), (s * 0.262, 0.10, 1.35), (s * 0.252, 0.02, 1.67), (s * 0.252, -0.06, 1.67)], 0.012, 0.0)
        # gun: cradle, cooling jacket, barrel, muzzle
        x = s * 0.375
        add_box(bm, GUN, (0.12, 0.34, 0.16), (s * 0.31, -0.02, 1.58), bevel=0.02)
        turned(bm, [(-0.36, 0.05, GUN), (-0.34, 0.085, GUN), (-0.20, 0.090, SLATE), (0.16, 0.090, GUN), (0.19, 0.062, GUN), (0.50, 0.056, SLATE), (0.52, 0.036, GUN), (0.68, 0.034, GUN), (0.69, 0.052, BRASS),
                    (0.80, 0.052, RUBBER), (0.81, 0.030, RUBBER), (0.72, 0.028, RED)], (x, 0, 1.62), None, 20)
        for k in range(5):
            add_torus(bm, SLATE, 0.062, 0.011, (x, 0.23 + k * 0.055, 1.62), (90, 0, 0), maj_segs=18, min_segs=6)
        turned(bm, [(-0.09, 0.07, GUN), (-0.085, 0.11, OLIVE), (0.085, 0.11, GUN), (0.09, 0.07, GUN)], (x, -0.12, 1.45), None, 20)     # power cell drum
        hose(bm, COPPER, [(x, -0.36, 1.62), (x * 0.9, -0.46, 1.58), (s * 0.18, -0.44, 1.50), (s * 0.12, -0.34, 1.46)], 0.014, segs=8, steps=6)
    # lens under a brow, sensor cluster, vents behind
    turned(bm, [(0.24, 0.135, SLATE), (0.33, 0.130, SLATE), (0.35, 0.115, GUN), (0.35, 0.095, RUBBER), (0.32, 0.088, RED), (0.345, 0.050, RED), (0.352, 0.01, RED)], (0, 0, 1.53), None, 32)
    slab(bm, GUN, [(-0.16, 0.26, 1.665), (0.16, 0.26, 1.665), (0.11, 0.42, 1.655), (-0.11, 0.42, 1.655)], 0.030, 0.008)
    for s in (-1, 1):
        add_cyl(bm, AMBER, 0.016, 0.02, (s * 0.165, 0.275, 1.42), (90, 0, 0), segs=12)
        add_cyl(bm, GUN, 0.022, 0.03, (s * 0.10, 0.275, 1.38), (90, 0, 0), segs=12)
    for k in range(5):
        add_box(bm, SLATE, (0.30, 0.03, 0.022), (0, -0.355, 1.40 + k * 0.05), (25, 0, 0), bevel=0.004)
    add_box(bm, GUN, (0.24, 0.22, 0.20), (0, -0.46, 1.50), bevel=0.03)
    rod(bm, BRASS, (0.12, -0.20, 1.76), (0.14, -0.24, 1.85), 0.007, 6)
    save("TrainingTurret", bm, "training_turret", 1.0)


def barrel():
    """Ribbed drum with clamp ring, filler cap, stencilled band and worn feet."""
    bm = bmesh.new()
    prof = [(0.0, 0.29, GUN), (0.012, 0.325, GUN), (0.055, 0.330, GUN), (0.065, 0.305, BROWN)]
    for z in (0.12, 0.24, 0.53, 0.65):          # pressed ribs, plain band in the middle
        prof += [(z, 0.305, BROWN), (z + 0.018, 0.328, BROWN), (z + 0.042, 0.328, BROWN), (z + 0.060, 0.305, TAN if z == 0.24 else BROWN)]
    prof += [(0.76, 0.302, BROWN), (0.80, 0.290, GUN), (0.805, 0.322, GUN), (0.845, 0.322, GUN), (0.855, 0.300, SLATE), (0.835, 0.285, SLATE), (0.832, 0.02, SLATE)]
    turned(bm, prof, (0, 0, 0), UP, 32)
    add_box(bm, BRASS, (0.09, 0.05, 0.05), (0, 0.325, 0.825), bevel=0.008)       # clamp lock
    rod(bm, GUN, (-0.05, 0.345, 0.825), (0.07, 0.350, 0.825), 0.009, 8)
    turned(bm, [(0.83, 0.062, BRASS), (0.862, 0.058, BRASS), (0.866, 0.048, GUN), (0.868, 0.02, GUN)], (0.13, 0.10, 0), UP, 16)
    turned(bm, [(0.83, 0.035, RUST), (0.858, 0.032, RUST), (0.861, 0.01, RUST)], (-0.15, -0.08, 0), UP, 12)
    for s in (-1, 1):
        add_torus(bm, GUN, 0.055, 0.009, (s * 0.315, 0, 0.71), (90, 0, 0), maj_segs=16, min_segs=6)
        add_box(bm, GUN, (0.02, 0.10, 0.05), (s * 0.306, 0, 0.745), bevel=0.006)
    for k in range(3):                           # stencil bars on the tan band
        a = math.radians(74 + k * 16)
        add_box(bm, CRIMSON if k == 1 else GUN, (0.052, 0.006, 0.13), (math.cos(a) * 0.306, math.sin(a) * 0.306, 0.415), (0, 0, math.degrees(a) - 90), bevel=0.0)
    save("PropBarrel", bm, "prop_barrel", 1.2)


def amphora():
    """Clay jar thrown on a wheel: rings, painted bands, two handles, corked neck bound with rope."""
    bm = bmesh.new()
    turned(bm, [(0.0, 0.110, CLAY), (0.012, 0.128, CLAY), (0.040, 0.124, CLAY), (0.055, 0.108, CLAY), (0.12, 0.168, CLAY), (0.20, 0.222, CLAY), (0.29, 0.258, GLAZE), (0.315, 0.264, CLAY), (0.325, 0.270, CLAY),
                (0.335, 0.266, GLAZE), (0.36, 0.268, CLAY), (0.42, 0.264, CLAY), (0.49, 0.240, CLAY), (0.55, 0.200, CLAY), (0.60, 0.148, GLAZE), (0.62, 0.126, CLAY), (0.65, 0.100, CLAY), (0.72, 0.090, CLAY),
                (0.755, 0.098, CLAY), (0.765, 0.122, CLAY), (0.790, 0.126, CLAY), (0.798, 0.112, CLAY), (0.785, 0.092, CORK), (0.820, 0.086, CORK), (0.830, 0.070, CORK)], (0, 0, 0), UP, 36)
    for k in range(3):
        add_torus(bm, ROPE, 0.100 - k * 0.003, 0.0085, (0, 0, 0.665 + k * 0.016), maj_segs=28, min_segs=6)
    for s in (-1, 1):
        sweep(bm, CLAY, [(s * 0.092, 0, 0.735), (s * 0.170, 0, 0.745), (s * 0.225, 0, 0.670), (s * 0.222, 0, 0.560), (s * 0.196, 0, 0.520)], [0.0175] * 5, 12)
    for a, x, y in around(16, 1.0):              # painted diamonds around the belly
        add_box(bm, GLAZE, (0.034, 0.006, 0.034), (x * 0.2585, y * 0.2585, 0.448), (0, 0, a - 90), bevel=0.0)
        add_box(bm, IVORY, (0.012, 0.010, 0.012), (x * 0.2585, y * 0.2585, 0.448), (0, 0, a - 90), bevel=0.0)
    save("PropAmphora", bm, "prop_amphora", 1.4)


def crate():
    """Cargo case with corner guards, ribbed walls, latches, carry bars and a lit seal."""
    bm = bmesh.new()
    w, d, h = 1.02, 0.74, 0.76
    add_box(bm, GUN, (w - 0.06, d - 0.06, 0.62), (0, 0, 0.36), bevel=0.02)
    add_box(bm, GUN, (w - 0.02, d - 0.02, 0.09), (0, 0, 0.075), bevel=0.02)
    add_box(bm, OLIVE, (w - 0.01, d - 0.01, 0.13), (0, 0, 0.735), bevel=0.03)            # lid
    add_box(bm, RUBBER, (w - 0.05, d - 0.05, 0.02), (0, 0, 0.662), bevel=0.0)
    slab(bm, SLATE, [(-0.36, -0.22, 0.805), (0.36, -0.22, 0.805), (0.36, 0.22, 0.805), (-0.36, 0.22, 0.805)], 0.022, 0.008)
    for k in range(4):
        add_box(bm, GUN, (0.030, 0.36, 0.014), (-0.24 + k * 0.16, 0, 0.813), bevel=0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(bm, SLATE, (0.13, 0.13, 0.56), (sx * (w / 2 - 0.055), sy * (d / 2 - 0.055), 0.36), bevel=0.018)
            for z in (0.075, 0.735):
                add_box(bm, SLATE, (0.17, 0.17, 0.15), (sx * (w / 2 - 0.070), sy * (d / 2 - 0.070), z), bevel=0.025)
                add_cyl(bm, BRASS, 0.016, 0.02, (sx * (w / 2 - 0.07), sy * (d / 2 + 0.013), z), (90, 0, 0), segs=6)
    for sy in (-1, 1):
        for k in range(3):                       # pressed panels
            add_box(bm, OLIVE, (0.215, 0.030, 0.42), ((k - 1) * 0.245, sy * (d / 2 - 0.028), 0.37), bevel=0.012)
            add_box(bm, TAN if k == 1 else GUN, (0.14, 0.010, 0.030), ((k - 1) * 0.245, sy * (d / 2 - 0.010), 0.50), bevel=0.003)
        for sx in (-1, 1):                       # latches
            add_box(bm, BRASS, (0.075, 0.030, 0.11), (sx * 0.245, sy * (d / 2 + 0.005), 0.655), bevel=0.010)
            add_box(bm, GUN, (0.045, 0.040, 0.030), (sx * 0.245, sy * (d / 2 + 0.010), 0.625), bevel=0.006)
        add_box(bm, GUN, (0.13, 0.030, 0.09), (0, sy * (d / 2 + 0.004), 0.655), bevel=0.010)
        add_box(bm, AMBER, (0.050, 0.010, 0.016), (0, sy * (d / 2 + 0.020), 0.670), bevel=0.0)
        for k in range(4):                       # stencilled number
            add_box(bm, IVORY, (0.012 + 0.008 * (k % 2), 0.006, 0.060), (-0.036 + k * 0.026, sy * (d / 2 - 0.012), 0.33), bevel=0.0)
    for sx in (-1, 1):
        add_box(bm, OLIVE, (0.030, 0.40, 0.42), (sx * (w / 2 - 0.028), 0, 0.37), bevel=0.012)
        for sy in (-1, 1):
            add_box(bm, GUN, (0.05, 0.04, 0.06), (sx * (w / 2 - 0.002), sy * 0.13, 0.46), bevel=0.008)
        rod(bm, SLATE, (sx * (w / 2 + 0.014), -0.14, 0.46), (sx * (w / 2 + 0.014), 0.14, 0.46), 0.014, 10)
    save("PropCrate", bm, "prop_crate", 1.0)


BUILD = {"vaporator": vaporator, "turret": turret, "barrel": barrel, "amphora": amphora, "crate": crate}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in BUILD] or BUILD:
        clear_scene()
        BUILD[name]()
