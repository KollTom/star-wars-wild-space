"""
Star Wars: Wild Space - gloved first-person hands with cuff and sleeve.
Run: python3 tools/blender_scripts/build_hands.py

Four poses in one file: HandGrip (lightsaber), HandPistol, HandBrace (left hand around the right one), HandBall (grenade).
Built in the game's own axes: the held thing stands along +Y through the origin, -Z is forward, the arm goes back to +Z.
The game replaces the materials FpGlove, FpCuff and FpSleeve with the hero's own colours.
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import clear_scene, make_pbr_mat, export_glb
from build_blasters import loft
from build_medium_ships import ROOT, finish
from build_mission_table_and_grapple import sweep

GLOVE, CUFF, SLEEVE, PAD, METAL = range(5)


def hand_mats():
    return [make_pbr_mat("FpGlove", None, tint=(0.05, 0.03, 0.02, 1), metallic=0.0, roughness=0.8),
            make_pbr_mat("FpCuff", None, tint=(0.09, 0.05, 0.03, 1), metallic=0.0, roughness=0.8),
            make_pbr_mat("FpSleeve", None, tint=(0.18, 0.10, 0.05, 1), metallic=0.0, roughness=0.95),
            make_pbr_mat("FpPad", None, tint=(0.035, 0.030, 0.027, 1), metallic=0.1, roughness=0.6),
            make_pbr_mat("FpBuckle", None, tint=(0.42, 0.34, 0.20, 1), metallic=0.9, roughness=0.35)]


def finger(bm, pts, r, segs=12):
    """Tube through pts, thicker at the joints, with rounded ends."""
    pts = [Vector(p) for p in pts]
    n = len(pts) - 1
    radii = [r * (1.10 - 0.26 * i / n + (0.05 if i % 2 == 0 else -0.03)) for i in range(n + 1)]
    end = (pts[-1] - pts[-2]).normalized()
    tip = radii[-1]
    root = (pts[0] - pts[1]).normalized() * radii[0]
    sweep(bm, GLOVE, [pts[0] + root * 0.9, pts[0] + root * 0.5] + pts + [pts[-1] + end * tip * 0.55, pts[-1] + end * tip * 0.90], [radii[0] * 0.35, radii[0] * 0.82] + radii + [tip * 0.80, tip * 0.34], segs)


def hand(bm, grip, pistol=False):
    """Right hand holding something of radius grip."""
    around = lambda a, r, y: Vector((math.cos(math.radians(a)) * r, y, -math.sin(math.radians(a)) * r))
    # palm: a slab on the outside of the grip, from the wrist to the knuckles, thicker towards the heel
    x = grip + 0.013
    loft(bm, GLOVE, [((x * 0.92, 0.000, -0.016), (0.006, 0, 0), (0, 0.034, 0)),
                     ((x, 0.000, -0.011), (0.0125, 0, 0), (0, 0.041, 0)),
                     ((x + 0.002, 0.000, 0.004), (0.0145, 0, 0), (0, 0.043, 0)),
                     ((x + 0.001, -0.002, 0.030), (0.0155, 0, 0), (0, 0.041, 0)),
                     ((x - 0.004, -0.006, 0.056), (0.0175, 0, 0), (0, 0.036, 0)),
                     ((x - 0.010, -0.012, 0.080), (0.0195, 0, 0), (0, 0.029, 0)),
                     ((x - 0.013, -0.019, 0.106), (0.0200, 0, 0), (0, 0.027, 0))], square=0.8, segs=28)
    # ball of the thumb and the web behind the grip
    loft(bm, GLOVE, [((x - 0.012, -0.014, 0.074), (0.012, 0, 0.004), (0, 0.022, 0)),
                     ((x - 0.022, 0.000, grip + 0.026), (0.015, 0, 0.008), (0, 0.025, 0)),
                     ((x - 0.034, 0.012, grip + 0.016), (0.011, 0, 0.010), (0, 0.021, 0)),
                     ((x - 0.046, 0.022, grip + 0.008), (0.005, 0, 0.007), (0, 0.012, 0))], square=0.9, segs=20)
    # thumb: lies around the back and the inner side of the grip; its length stays the same however thick the grip is
    base = Vector((x - 0.024, 0.010, grip + 0.026))
    c = grip + 0.0130
    start = -math.degrees(math.atan2(base.z, base.x))
    finger(bm, [base] + [around(start - math.degrees(0.054 * k / 4 / c), c + (0.0025 if k == 2 else 0.0), y) for k, y in ((1, 0.022), (2, 0.033), (3, 0.041), (4, 0.046))], 0.0142, 16)
    # four fingers; each one bends around the grip by its own length
    for i, (y, length, r) in enumerate(((0.031, 0.084, 0.0110), (0.0095, 0.092, 0.0113), (-0.0125, 0.086, 0.0108), (-0.0325, 0.068, 0.0096))):
        if i == 0 and pistol:
            finger(bm, [(x + 0.001, y, -0.006), (x - 0.004, y + 0.006, -0.026), (x - 0.008, y + 0.009, -0.046), (x - 0.011, y + 0.009, -0.064), (x - 0.013, y + 0.008, -0.078)], r)
        else:
            c = grip + r * 0.96
            total = math.degrees(length / c)
            finger(bm, [(x + 0.001, y, 0.0)] + [around(14 + total * k / 5, c + (0.0022 if k in (1, 3) else 0.0), y * (1 - 0.02 * k)) for k in range(6)], r)
        # raised leather pad over each knuckle
        out = 0.0118
        loft(bm, PAD, [((x + out, y, 0.012), (0.0010, 0, 0), (0, 0.0045, 0)), ((x + out + 0.0008, y, 0.008), (0.0042, 0, 0), (0, 0.0084, 0)),
                       ((x + out + 0.0002, y, -0.004), (0.0046, 0, 0.0010), (0, 0.0088, 0)), ((x + out - 0.0040, y, -0.0125), (0.0036, 0, 0.0030), (0, 0.0076, 0)),
                       ((x + out - 0.0075, y, -0.0165), (0.0010, 0, 0.0010), (0, 0.0040, 0))], square=0.7, segs=16)
    # plate on the back of the hand, with raised seams
    loft(bm, PAD, [((x + 0.0125, -0.001, 0.018), (0.0015, 0, 0), (0, 0.024, 0)), ((x + 0.0135, -0.001, 0.022), (0.0045, 0, 0), (0, 0.030, 0)),
                   ((x + 0.0115, -0.005, 0.052), (0.0048, 0, 0), (0, 0.024, 0)), ((x + 0.0100, -0.006, 0.058), (0.0015, 0, 0), (0, 0.018, 0))], square=0.6, segs=20)
    for s in (-1, 1):
        sweep(bm, CUFF, [(x + 0.0155, s * 0.020 - 0.001, 0.022), (x + 0.0150, s * 0.018 - 0.003, 0.038), (x + 0.0140, s * 0.015 - 0.005, 0.053)], [0.0014] * 3, 6)
    arm(bm, Vector((x - 0.013, -0.017, 0.098)))


def ring(bm, mat, stations, o, d, flat, segs):
    """Rounded tube of (distance, half-width) stations along direction d."""
    side = Vector((0, 1, 0)).cross(d).normalized()
    up = d.cross(side)
    loft(bm, mat, [(o + d * t, side * r * flat, up * r) for t, r in stations], square=0.95, segs=segs)


def arm(bm, o):
    """Cuff with two straps, then a wrinkled sleeve running back past the camera."""
    d = Vector((0.13, -0.34, 1.0)).normalized()
    ring(bm, CUFF, [(-0.016, 0.0285), (-0.013, 0.0325), (0.000, 0.0335), (0.030, 0.0360), (0.066, 0.0410), (0.070, 0.0440), (0.076, 0.0440), (0.079, 0.0405)], o, d, 0.86, 32)
    for t, r in ((0.008, 0.0345), (0.043, 0.0380)):
        ring(bm, PAD, [(t - 0.0065, r - 0.001), (t - 0.0055, r + 0.0018), (t + 0.0055, r + 0.0026), (t + 0.0065, r - 0.001)], o, d, 0.86, 32)
        side = Vector((0, 1, 0)).cross(d).normalized()
        up = d.cross(side)
        a = math.radians(52)
        n = (side * math.cos(a) * 0.86 + up * math.sin(a)).normalized()
        c = o + d * t + (side * math.cos(a) * 0.86 + up * math.sin(a)) * (r + 0.0018)
        w = n.cross(d)
        loft(bm, METAL, [(c - d * 0.0085, w * 0.0075, n * 0.0010), (c - d * 0.0075, w * 0.0090, n * 0.0024), (c + d * 0.0075, w * 0.0090, n * 0.0024), (c + d * 0.0085, w * 0.0075, n * 0.0010)], square=0.4, segs=16)
        loft(bm, PAD, [(c - d * 0.0045, w * 0.0055, n * 0.0030), (c + d * 0.0045, w * 0.0055, n * 0.0030)], square=0.4, segs=12)
    # sleeve: folds bunch up behind the cuff and get wider towards the elbow
    first = len(bm.verts)
    bm.verts.ensure_lookup_table()
    stations = [(0.060, 0.030), (0.062, 0.035), (0.078, 0.036)]
    t = 0.082
    while t < 0.44:
        u = (t - 0.066) / 0.374
        stations.append((t, 0.0400 + 0.020 * u))
        t += 0.0048
    ring(bm, SLEEVE, stations + [(0.445, 0.030)], o, d, 0.90, 40)
    bm.verts.ensure_lookup_table()
    side = Vector((0, 1, 0)).cross(d).normalized()
    up = d.cross(side)
    for v in list(bm.verts)[first:]:
        q = v.co - o
        t = q.dot(d)
        if t < 0.081 or t > 0.442:
            continue
        a = math.atan2(q.dot(up), q.dot(side))
        u = (t - 0.066) / 0.374
        fold = math.sin(t * (175 - 70 * u) + 1.5 * math.sin(a + 0.6) + 0.8 * math.sin(2 * a - t * 24))
        amount = (0.0030 - 0.0008 * u) * (0.55 + 0.45 * math.sin(a * 1.0 + t * 17))
        v.co += (q - d * t).normalized() * (fold * amount + 0.0012 * math.sin(3 * a + t * 40))


def main():
    clear_scene()
    mats = hand_mats()
    for name, grip, pistol, left in (("HandGrip", 0.0225, False, False), ("HandPistol", 0.0205, True, False),
                                     ("HandBrace", 0.0400, False, True), ("HandBall", 0.0660, False, False)):
        bm = bmesh.new()
        hand(bm, grip, pistol)
        turn = Matrix(((-1 if left else 1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # game axes to Blender's
        bm.transform(turn)
        obj = finish(name, bm, mats, uv_scale=9.0)
        print("TRIS", name, sum(len(p.vertices) - 2 for p in obj.data.polygons), [round(v, 3) for v in obj.dimensions])
    export_glb(os.path.join(ROOT, "assets", "models", "characters", "hands_first_person.glb"))


main()
