"""
The Jawas of the sandcrawler: a scavenger, a tinkerer and the chief, on the rig of the townspeople.
Run: python3 tools/blender_scripts/jawas/build_jawas.py [jawa tinker chief]     (needs bpy)  ->  assets/models/creatures/jawa_<name>.glb

They live in the animal system (scripts/creatures), so their clips are called like those of the animals: idle walk run
graze (rummaging) rest (warming the hands, sitting) alert attack (ion blaster) hit die, and talk, work (at a bench or the
wheel). The mesh "Blaster" is hidden unless they are angry,
"Load" unless they carry something home. Modelled at human size, scaled down to SCALE.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import build_enemies as E
import build_townspeople as T
from build_townspeople import mat, stand, skirt, strap, belt, bag, arms, arm_plate, torso, legs, held, CLOTH, LEATHER, BELLY, Body, build_rig, add_fists, HIPS, CHEST, HEAD, SIDES, UP, OPEN_R, OPEN_L
import aaa_humanoid_lib as ahl

OUT = os.path.join(E.ROOT, "models", "creatures")
SCALE = 0.66
SHORT = 0.30      # so much is taken out of the legs
ARMED = {"chest_rot": (6, 0, -16), "head_rot": (-4, 0, 14), "gun": ((0.12, 0.40, 1.26), (0, 1, 0.03)), "left": ((-0.02, 0.46, 1.20), (0.45, 0.88, 0.1), (0, 0, 1)),
         "foot_l": (-0.150, 0.15, 0.09), "foot_r": (0.170, -0.12, 0.09)}


def cowl(b, m, lining, big, peak):
    """Deep pointed hood: a wide collar on the shoulders, a rim rolled around the dark hole, the tip falling back."""
    def open_(gap):
        def fn(a, rx, ry):
            k = max(0.0, math.sin(a))
            crease = 1 + 0.018 * math.sin(a * 11)
            return math.cos(a) * rx * crease * (1 - 0.08 * k), math.sin(a) * ry * crease * (1.0 - gap * k ** 2.4)
        return fn
    n = {"Head": 0.5, "Chest": 0.5}
    k = big
    rings = [((0, -0.010, 1.300), 0.262, 0.222, CHEST, 0.0), ((0, -0.012, 1.390), 0.262, 0.226, CHEST, 0.0), ((0, -0.012, 1.455), 0.165 * k, 0.155 * k, n, 0.05), ((0, -0.010, 1.500), 0.136 * k, 0.146 * k, {"Head": 0.8, "Chest": 0.2}, 0.30),
             ((0, -0.012, 1.580), 0.143 * k, 0.162 * k, HEAD, 0.48), ((0, -0.016, 1.680), 0.144 * k, 0.168 * k, HEAD, 0.48), ((0, -0.022, 1.765), 0.130 * k, 0.156 * k, HEAD, 0.34), ((0, -0.034, 1.845), 0.104 * k, 0.136 * k, HEAD, 0.10),
             ((0, -0.070, 1.905), 0.070 * k, 0.100 * k, HEAD, 0.05), ((0, -0.125 - peak * 0.4, 1.935 + peak * 0.3), 0.036 * k, 0.050 * k, HEAD, 0.0), ((0, -0.190 - peak, 1.915), 0.008, 0.010, HEAD, 0.0)]
    ahl.add_lofted_tube(b.bm, [{"pos": p, "rx": rx, "ry": ry, "mat": b.ids[m], "w": w, "shape": open_(g)} for p, rx, ry, w, g in rings], b.vw, segs=36, cap_start=False, cap_end=False, hint_fwd=Vector((0, 1, 0)))
    # Rim around the face
    pts = []
    for i in range(25):
        a = math.tau * i / 24
        pts.append((math.sin(a) * 0.112 * k, 0.098 * k + 0.020 * math.cos(a) * k, 1.650 - math.cos(a) * 0.150 * k))
    b.tube(m, [(p, 0.021, 0.026, HEAD) for p in pts], 10, fwd=(0, 1, 0), caps=False)
    b.ball("dark", (0.124 * k, 0.108 * k, 0.156 * k), (0, 0.006, 1.648), HEAD, segs=24, rings=16)


def squat(z):
    """Height on the townspeople's body -> height on a Jawa: short legs, the rest as it was."""
    return z if z < 0.10 else (0.10 + (z - 0.10) * (0.85 - SHORT) / 0.85 if z < 0.95 else z - SHORT)


def shorten(arm, b):
    for v, _ in b.vw:
        v.co.z = squat(v.co.z)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    for bone in arm.data.edit_bones:
        if not bone.use_connect:
            bone.head.z = squat(bone.head.z)
        bone.tail.z = squat(bone.tail.z)
    bpy.ops.object.mode_set(mode='OBJECT')
    arm["short"] = True


plain_pose = E.pose


def pose(arm, k):
    if "short" in arm:
        k = dict(k)
        for h in ("gun", "left"):
            if h in k:
                k[h] = ((k[h][0][0], k[h][0][1], squat(k[h][0][2])),) + tuple(k[h][1:])
        for h, rest in (("hand_r", None), ("hand_l", None), ("knee_r", (0.135, 0.65, 0.52)), ("knee_l", (-0.135, 0.65, 0.52)), ("pole_r", (0.62, -0.35, 0.95)), ("pole_l", (-0.62, -0.30, 0.90))):
            p = k.get(h, rest)
            if p:
                k[h] = (p[0], p[1], squat(p[2]))
        if "hips_rot" in k and abs(k["hips_rot"][0]) > 60:       # flat on the ground: the hips start lower
            k["hips_pos"] = (k["hips_pos"][0], k["hips_pos"][1], k["hips_pos"][2] + SHORT)
    plain_pose(arm, k)


E.pose = pose


def eyes(b, k, r=0.021):
    for s in (-1, 1):
        b.ball("halo", (r * 1.55, 0.008, r * 1.45), (s * 0.044 * k, 0.110 * k, 1.650), HEAD, segs=14, rings=8)
        b.ball("eye", (r, 0.012, r * 0.95), (s * 0.044 * k, 0.113 * k, 1.650), HEAD, segs=14, rings=8)


def robe(b, m, wide, flare, hem, hem_mat):
    b.tube(m, [((0, 0.000, 1.480), 0.150, 0.130, CHEST), ((0, 0.000, 1.420), 0.226, 0.172, CHEST), ((0, 0.000, 1.320), 0.240 * wide, 0.186 * wide, CHEST), ((0, 0.004, 1.180), 0.226 * wide, 0.186 * wide, {"Chest": 0.8, "Hips": 0.2}), ((0, 0.004, 1.050), 0.216 * wide, 0.178 * wide, BELLY), ((0, 0.002, 0.980), 0.222 * wide, 0.182 * wide, HIPS)], 40,
           lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.030 * math.sin(a * 9)), math.sin(a) * ry * (1 + 0.030 * math.sin(a * 9))), caps=False)
    skirt(b, m, 1.06, hem, 1.24 * wide, flare, fold=0.055, waves=11, hem_mat=hem_mat, segs=48)
    for side, s in SIDES:       # sleeves as wide as a second pair of trousers
        arm_plate(b, m, side, 0.20, 0.62, 0.080, 0.088, "UpperArm")
        arm_plate(b, m, side, 0.44, 0.93, 0.074, 0.116, "Forearm", hem_mat)


def blaster(b):
    """Jawa ion blaster: a cut down rifle with a funnel, seen in the aiming pose."""
    def build(w):
        n = len(b.vw)
        x, y, z = 0.12, 0.40, 1.26
        b.box("leather", (0.040, 0.240, 0.060), (x, y - 0.110, z + 0.010), w, (6, 0, 0), 0.010)
        b.box("steel", (0.052, 0.300, 0.062), (x, y + 0.140, z + 0.046), w, (0, 0, 0), 0.008)
        b.cyl("steel", 0.019, 0.300, (x, y + 0.400, z + 0.050), w, (90, 0, 0), 14)
        b.tube("bone", [((x, y + 0.520, z + 0.050), 0.024, 0.024, w), ((x, y + 0.560, z + 0.050), 0.050, 0.050, w), ((x, y + 0.640, z + 0.050), 0.060, 0.060, w), ((x, y + 0.640, z + 0.050), 0.046, 0.046, w), ((x, y + 0.560, z + 0.050), 0.020, 0.020, w)], 18, fwd=(0, 0, 1), caps=False)
        b.cyl("ion", 0.030, 0.012, (x, y + 0.600, z + 0.050), w, (90, 0, 0), 14)
        for i in range(3):
            b.cyl("ion" if i == 1 else "bone", 0.027, 0.014, (x, y + 0.300 + i * 0.050, z + 0.050), w, (90, 0, 0), 14)
        b.cyl("bone", 0.024, 0.130, (x, y + 0.100, z + 0.098), w, (90, 0, 0), 12)
        for v, _ in b.vw[n:]:
            v.co.z -= SHORT
    return build


def clips(arm, carry, chief):
    bpy.context.scene.render.fps = 30
    key = lambda name, keys: E.cast.key_npc_action(arm, name, keys, E.pose)
    add = lambda k, x=0, y=0, z=0: {**k, "chest_rot": tuple(Vector(k.get("chest_rot", (0, 0, 0))) + Vector((x, y, z)))}
    look = lambda k, x, y, z: {**k, "head_rot": (x, y, z)}
    shift = lambda k, dx, dy, dz: {**k, **{h: (tuple(Vector(k[h][0]) + Vector((dx, dy, dz))),) + tuple(k[h][1:]) for h in ("gun", "left") if h in k}}
    c = carry
    # Never still: quick looks to both sides, a little hop of the shoulders
    key("idle", [(0, c), (14, look(shift(add(c, -1), 0, 0, 0.008), -2, 4, 26)), (30, look(c, 2, 0, 24)), (38, look(shift(add(c, 1, 0, 4), 0, 0, 0.012), -4, -6, -22)), (62, look(c, -2, 0, -20)), (72, c)])
    for name, n, stride, lift, lean, sway in (("walk", 18, 0.24, 0.10, 5, 7), ("run", 11, 0.38, 0.20, 16, 5)):
        keys = []
        for i in range(9):
            s, cc = math.sin(i / 8 * math.tau), math.cos(i / 8 * math.tau)
            up = abs(cc) * (0.030 if name == "walk" else 0.075)
            k = {**c, "hips_pos": (-cc * 0.022, 0, up - 0.035), "hips_rot": (0, cc * 4, 0), "chest_rot": (-lean, -cc * sway, -s * 7), "head_rot": (lean * 0.8, cc * sway * 0.7, s * 5),
                 "foot_r": (0.130, s * stride, 0.09 + max(0.0, cc) * lift), "foot_l": (-0.130, -s * stride, 0.09 + max(0.0, -cc) * lift),
                 "knee_r": (0.150, max(0.28, s * stride + 0.55), 0.50), "knee_l": (-0.150, max(0.28, -s * stride + 0.55), 0.50)}
            if name == "run":       # arms up, sleeves flapping
                k["gun"] = ((0.34, 0.22 + s * 0.06, 1.36 + cc * 0.07), (0.25, 0.55, 0.8), (-0.9, 0.1, 0.4))
                k["left"] = ((-0.34, 0.22 - s * 0.06, 1.36 - cc * 0.07), (-0.25, 0.55, 0.8), (0.9, 0.1, 0.4))
            else:
                k["gun"] = ((0.270, 0.10 - s * 0.13, 0.94 + max(0.0, -s) * 0.05), (0.10, 0.25 - s * 0.30, -1), (-0.15, 1, 0.1))
                k["left"] = ((-0.270, 0.10 + s * 0.13, 0.94 + max(0.0, s) * 0.05), (-0.10, 0.25 + s * 0.30, -1), (0.15, 1, 0.1))
            keys.append((round(i * n / 8), k))
        key(name, keys)
    # Rummaging: bent over, hands digging in turn, now and then something is held up to the light
    bent = {"hips_pos": (0, -0.06, -0.14), "hips_rot": (-14, 0, 0), "foot_r": (0.170, -0.06, 0.09), "foot_l": (-0.170, 0.08, 0.09), "knee_r": (0.34, 0.60, 0.50), "knee_l": (-0.34, 0.66, 0.50)}
    dig = lambda l, r, t=0: {**c, **bent, "chest_rot": (-46, 0, t), "head_rot": (16, 0, -t), "gun": ((0.13, 0.46 + r * 0.10, 0.62 + r * 0.14), (-0.1, 0.5, -0.85), (-0.9, 0.2, 0.1)), "left": ((-0.13, 0.46 + l * 0.10, 0.62 + l * 0.14), (0.1, 0.5, -0.85), (0.9, 0.2, 0.1))}
    find = {**c, **bent, "hips_pos": (0, -0.04, -0.14), "chest_rot": (-14, 0, -8), "head_rot": (-10, 10, 4), "gun": ((0.12, 0.40, 1.30), (0.0, 0.5, 0.85), (-0.9, 0.1, 0.3)), "left": ((-0.10, 0.34, 1.16), (0.3, 0.6, 0.7), (0.8, 0.1, 0.5))}
    key("graze", [(0, dig(0, 1)), (8, dig(1, 0, 6)), (16, dig(0, 1, -6)), (24, dig(1, 0, 4)), (32, dig(0, 1)), (46, find), (58, look(find, -12, -10, -4)), (70, dig(0, 1))])
    # Warming the hands: squatting, palms to the fire
    low = {"hips_pos": (0, -0.10, -0.24), "hips_rot": (-6, 0, 0), "chest_rot": (-20, 0, 0), "foot_r": (0.170, 0.02, 0.09), "foot_l": (-0.170, 0.02, 0.09), "knee_r": (0.44, 0.60, 0.62), "knee_l": (-0.44, 0.60, 0.62)}
    warm = lambda d: {**c, **low, "head_rot": (8, 0, d * 6), "gun": ((0.14 - d * 0.02, 0.46, 0.84 + d * 0.02), (0.1, 0.9, 0.5), (-0.9, 0, 0.3)), "left": ((-0.14 - d * 0.02, 0.46, 0.84 - d * 0.02), (-0.1, 0.9, 0.5), (0.9, 0, 0.3))}
    key("rest", [(0, warm(1)), (24, warm(-1)), (48, warm(1))])
    # Utinni: both arms up, hopping, one hand pointing
    shout = lambda h, a: {**c, "hips_pos": (0, 0, h), "foot_r": (0.150, 0, 0.09 + max(0, h)), "foot_l": (-0.150, 0.04, 0.09 + max(0, h)), "chest_rot": (6, 0, a), "head_rot": (-12, 0, -a),
                          "gun": ((0.26, 0.34, 1.62 + h), (0.1, 0.5, 0.9), (-0.9, 0.1, 0.3)), "left": ((-0.30, 0.20, 1.60 + h), (-0.2, 0.3, 0.9), (0.9, 0.1, 0.3))}
    key("alert", [(0, shout(-0.07, 0)), (5, shout(0.10, 6)), (10, shout(-0.07, 8)), (15, shout(0.09, -4)), (20, shout(-0.07, -8)), (34, {**shout(-0.03, 4), "gun": ((0.10, 0.52, 1.36), (0, 1, 0.1), (-0.9, 0, 0.3))}), (46, shout(-0.07, 0))])
    a = ARMED
    kick = E.nudge(add(a, 7), (0, -0.07, 0.05))
    key("attack", [(0, c), (7, a), (17, a), (19, kick), (27, a), (34, c)])
    hurt = {**shift(c, 0.02, 0.06, 0.04), "chest_rot": (22, 0, 14), "head_rot": (-16, 0, 12), "hips_pos": (0, -0.05, -0.05)}
    key("hit", [(0, c), (3, hurt), (12, c)])
    down = {"hips_rot": (86, 0, 6), "hips_pos": (0, -0.10, -0.74), "foot_r": (0.24, 0.66, 0.20), "foot_l": (-0.20, 0.72, 0.14), "knee_r": (0.34, 0.45, 0.9), "knee_l": (-0.2, 0.40, 0.9), "foot_r_dir": (0.4, 0.45, 0.9), "foot_l_dir": (-0.3, 0.45, 0.9), "hand_r": (0.58, -0.46, 0.16), "hand_l": (-0.56, -0.34, 0.16), "pole_r": (0.5, -0.2, 0.9), "pole_l": (-0.5, -0.2, 0.9)}
    key("die", [(0, {**c, "gun": c["gun"]}), (4, hurt), (9, {"hips_rot": (40, 0, 0), "hips_pos": (0, -0.12, -0.30), "chest_rot": (10, 0, 6), "hand_r": (0.46, 0.05, 1.20), "hand_l": (-0.46, 0.05, 1.20)}), (16, down), (30, down)])
    # Talking: fast hands, head on one side
    r1, l1 = ((0.25, 0.38, 1.26), (0.1, 0.8, 0.6), (-0.8, -0.1, 0.5)), ((-0.25, 0.36, 1.24), (-0.1, 0.8, 0.6), (0.8, -0.1, 0.5))
    rub = {"gun": ((0.07, 0.36, 1.16), (-0.5, 0.8, 0.2), (0.1, -0.3, 1)), "left": ((-0.07, 0.36, 1.14), (0.5, 0.8, 0.2), (0, -0.3, 1))}
    key("talk", [(0, {**c, **rub, "head_rot": (-8, 0, 0)}), (8, {**c, "gun": r1, "left": l1, "chest_rot": (4, 0, 6), "head_rot": (-12, 8, -6)}), (16, {**c, **rub, "chest_rot": (-3, 0, 0), "head_rot": (-4, 0, 4)}), (24, {**c, "gun": r1, "left": rub["left"], "chest_rot": (2, 0, -8), "head_rot": (-10, -10, 10)}),
                 (34, {**c, "gun": ((0.10, 0.46, 1.30), (0.0, 0.9, 0.4), (-0.9, 0, 0.3)), "left": rub["left"], "chest_rot": (-6, 0, -4), "head_rot": (-6, 0, 4)}), (46, {**c, **rub, "head_rot": (-8, 0, 0)})])
    bench = lambda y, t: {**c, "chest_rot": (-10, 0, t), "head_rot": (4, 0, -t), "gun": ((0.20, 0.38, 1.10 + y), (-0.3, 0.9, 0.0), (0, 0.1, 1)), "left": ((-0.20, 0.38, 1.10 - y * 0.6), (0.3, 0.9, 0.0), (0, 0.1, 1))}
    key("work", [(0, bench(0.0, 0)), (9, bench(0.13, 5)), (14, bench(-0.02, 0)), (25, bench(0.11, 4)), (30, bench(-0.02, -2)), (44, bench(-0.06, -7)), (54, bench(0.0, 0))])


def sack(b, seed):
    r = random.Random(seed)
    b.ball("leather", (0.155, 0.125, 0.180), (0, -0.290, 1.170), CHEST, segs=18, rings=12)
    b.tube("leather", [((0, -0.290, 1.320), 0.095, 0.085, CHEST), ((0, -0.290, 1.355), 0.072, 0.064, CHEST), ((0, -0.292, 1.400), 0.108, 0.095, CHEST)], 18, caps=False)
    for i in range(4):
        x, l = -0.055 + i * 0.037, r.uniform(0.14, 0.30)
        q, e = Vector((x, -0.290 + 0.02 * (i % 2), 1.32)), Vector((x * 1.9, -0.315, 1.33 + l))
        b.tube(("bone", "steel", "bone", "steel")[i], [(q, 0.014, 0.014, CHEST), (e, 0.012, 0.012, CHEST)], 8)
        b.ball("ion" if i == 1 else "steel", (0.022, 0.020, 0.024), e, CHEST, segs=10, rings=6)


def load_(b):
    """What one drags home: the head of a small droid on a bent motivator, hugged in both arms."""
    n, w, y, z = len(b.vw), CHEST, 0.385, 1.10
    b.cyl("steel", 0.085, 0.400, (0, y, z), w, (0, 90, 0), 18)
    for x in (-0.16, -0.05, 0.06, 0.17):
        b.cyl("bone" if x < 0 else "leather", 0.098, 0.030, (x, y, z), w, (0, 90, 0), 18)
    b.tube("bone", [((0.02, y, z + 0.06), 0.150, 0.150, w), ((0.02, y, z + 0.13), 0.152, 0.152, w), ((0.03, y, z + 0.20), 0.128, 0.128, w), ((0.04, y, z + 0.25), 0.080, 0.080, w), ((0.045, y, z + 0.275), 0.012, 0.012, w)], 24)
    b.tube("steel", [((0.02, y, z + 0.105), 0.156, 0.156, w), ((0.02, y, z + 0.125), 0.156, 0.156, w)], 24, caps=False)
    b.ball("dark", (0.036, 0.020, 0.036), (0.04, y + 0.136, z + 0.18), w, segs=14, rings=8)
    b.ball("ion", (0.012, 0.010, 0.012), (-0.05, y + 0.140, z + 0.16), w, segs=8, rings=6)
    for s, l in ((-1, 0.20), (1, 0.13)):
        b.tube("leather", [((s * 0.19, y, z), 0.014, 0.014, w), ((s * 0.24, y + 0.02, z - 0.05), 0.013, 0.013, w), ((s * 0.235, y + 0.03, z - l), 0.012, 0.012, w)], 8)
    for v, _ in b.vw[n:]:
        v.co.z -= SHORT


def build(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    tint = {"jawa": (0.95, 0.47, 0.22), "tinker": (0.95, 0.58, 0.33), "chief": (0.82, 0.34, 0.17)}[name]
    hem_t = {"jawa": (0.60, 0.28, 0.13), "tinker": (0.66, 0.38, 0.20), "chief": (0.42, 0.26, 0.11)}[name]
    m = {"robe": mat("JawaRobe", tint, 0.95, 0, CLOTH), "hem": mat("JawaHem", hem_t, 0.95, 0, CLOTH), "dark": mat("JawaShadow", (0.004, 0.003, 0.003), 1.0), "leather": mat("JawaLeather", (0.24, 0.19, 0.15), 0.65, 0, LEATHER),
         "eye": mat("JawaEye", (1.0, 0.66, 0.10), glow=3.4), "halo": mat("JawaHalo", (0.85, 0.30, 0.02), glow=0.9), "steel": mat("JawaSteel", (0.40, 0.40, 0.42), 0.4, 0.8), "bone": mat("JawaBone", (0.72, 0.64, 0.48), 0.75), "ion": mat("JawaIon", (0.25, 0.75, 1.0), glow=1.6)}
    if name == "chief":
        m["gold"] = mat("JawaGold", (0.80, 0.56, 0.22), 0.35, 0.85)
    arm, b = build_rig(), Body(m)
    torso(b, "robe", "robe", "robe", "robe", 1.08, 1.08)
    arms(b, "robe", "robe", 1.15)
    legs(b, "robe", "robe", "leather", "dark", 1.0, 1.0, 0.0)
    add_fists(b, arm, "leather")
    k = {"jawa": 1.74, "tinker": 1.68, "chief": 1.84}[name]
    robe(b, "robe", {"jawa": 1.22, "tinker": 1.18, "chief": 1.34}[name], 0.70, 0.07, "hem")
    cowl(b, "robe", "dark", k, {"jawa": 0.02, "tinker": -0.02, "chief": 0.08}[name])
    eyes(b, k, 0.024 if name == "chief" else 0.022)
    belt(b, "leather", "gold" if name == "chief" else "steel", [(-50, (0.070, 0.050, 0.085), "leather"), (58, (0.060, 0.050, 0.070), "leather"), (100, (0.055, 0.045, 0.080), "leather")], r=1.34, z=1.05)
    if name == "jawa":
        for a in (-1, 1):
            strap(b, "leather", a, 1.04, 0.064, 0.022)
            for i in range(5):
                t = 0.14 + i * 0.17
                x = a * (0.165 - 0.350 * t)
                b.box("leather" if i % 2 else "steel", (0.046, 0.032, 0.058), (x, 0.236 - 0.75 * x * x, 1.450 - 0.415 * t), CHEST if t < 0.6 else BELLY, (0, a * 38, 0), 0.008)
        sack(b, 1)
    elif name == "tinker":
        # Goggles pushed up the hood, leather apron full of tools, coil of wire on the shoulder
        z = 1.840
        for s in (-1, 1):
            b.cyl("steel", 0.040, 0.046, (s * 0.048, 0.205, z), HEAD, (64, 0, 0), 16)
            b.cyl("ion", 0.030, 0.010, (s * 0.048, 0.226, z + 0.011), HEAD, (64, 0, 0), 16)
        b.tube("leather", [((0, -0.030, z - 0.022), 0.196, 0.246, HEAD), ((0, -0.036, z + 0.020), 0.172, 0.222, HEAD)], 30, caps=False)
        for x, zz, w, h, ww in ((0, 1.24, 0.24, 0.28, CHEST), (0, 0.84, 0.30, 0.44, HIPS)):
            b.box("leather", (w, 0.016, h), (0, 0.236 if zz > 1 else 0.300, zz), ww, (-3 if zz > 1 else 5, 0, 0), 0.006, 1.0, 2)
        for i, x in enumerate((-0.09, -0.03, 0.035, 0.09)):
            b.cyl("steel" if i % 2 else "bone", 0.011, 0.130, (x, 0.262, 1.230 + (i % 2) * 0.02), CHEST, (0, 0, 0), 8)
            b.box("steel", (0.034, 0.014, 0.028), (x, 0.262, 1.300 + (i % 2) * 0.02), CHEST, (0, 0, 0), 0.004)
        bag(b, "leather", "steel", 0.285, 0.0, 0.93, (0.10, 0.19, 0.19))
    else:
        # Chain of office: droid parts and teeth on a cord, stole with a pattern, charms on the hood
        for i in range(11):
            t = i / 10 * 2 - 1
            x, zz = t * 0.165, 1.395 - 0.190 * (1 - t * t)
            b.ball("gold" if i % 2 else "bone", (0.024, 0.018, 0.026), (x, 0.238 + 0.028 * (1 - t * t), zz), CHEST, segs=12, rings=8)
        b.cyl("gold", 0.062, 0.020, (0, 0.276, 1.170), CHEST, (90, 0, 0), 20)
        b.cyl("ion", 0.030, 0.026, (0, 0.280, 1.170), CHEST, (90, 0, 0), 16)
        for s in (-1, 1):
            b.tube("hem", [((s * 0.150, 0.090, 1.470), 0.050, 0.012, CHEST), ((s * 0.150, 0.226, 1.380), 0.052, 0.012, CHEST), ((s * 0.140, 0.244, 1.200), 0.054, 0.012, CHEST), ((s * 0.130, 0.252, 1.060), 0.056, 0.012, BELLY), ((s * 0.145, 0.290, 0.800), 0.060, 0.012, {"Hips": 0.55, "Thigh." + ("R" if s > 0 else "L"): 0.45}), ((s * 0.155, 0.325, 0.560), 0.064, 0.012, {"Hips": 0.3, "Thigh." + ("R" if s > 0 else "L"): 0.7})], 12, fwd=(0, 1, 0))
            for i in range(4):
                b.box("gold", (0.070, 0.012, 0.014), (s * (0.150 - i * 0.004), 0.258 + 0.018 * (i == 3), 1.34 - i * 0.085), CHEST if i < 2 else BELLY, (0, 0, 0), 0.003)
            for i in range(3):
                b.ball("gold", (0.016, 0.014, 0.022), (s * (0.262 - 0.008 * i), 0.050 - i * 0.05, 1.72 - i * 0.015), HEAD, segs=10, rings=6)
        bag(b, "leather", "gold", -0.315, 0.0, 0.93, (0.10, 0.18, 0.17))
    shorten(arm, b)
    carry = stand(((0.085, 0.330, 1.130), (-0.55, 0.80, 0.1), (0, -0.2, 1)), ((-0.085, 0.330, 1.110), (0.55, 0.80, 0.1), (0, -0.2, 1)), "", head_rot=(-6, 0, 2), foot_l=(-0.140, 0.02, 0.09), foot_r=(0.145, 0, 0.09))
    if name == "chief":     # walks on a staff made of a droid leg; it stays in the left hand
        def staff(w):
            n = len(b.vw)
            x, y = -0.265, 0.370
            b.tube("steel", [((x, y, 0.27), 0.014, 0.014, w), ((x, y, 0.80), 0.016, 0.016, w), ((x, y, 1.60), 0.014, 0.014, w)], 10)
            for zz in (0.55, 1.28, 1.45):
                b.cyl("gold", 0.024, 0.040, (x, y, zz), w, segs=12)
            b.ball("steel", (0.060, 0.060, 0.062), (x, y, 1.66), w, segs=16, rings=10)
            b.cyl("ion", 0.030, 0.020, (x, y + 0.055, 1.665), w, (90, 0, 0), 14)
            for s in (-1, 1):
                b.tube("bone", [((x + s * 0.050, y, 1.70), 0.012, 0.012, w), ((x + s * 0.095, y, 1.78), 0.009, 0.009, w), ((x + s * 0.080, y, 1.86), 0.003, 0.003, w)], 8)
            for v, _ in b.vw[n:]:
                v.co.z -= SHORT - 0.06
        carry = stand(((0.140, 0.320, 1.130), (-0.3, 0.9, 0.1), (0, -0.2, 1)), ((-0.285, 0.310, 1.150), (0.30, 0.95, 0.0), (0, 0.1, 1)), "", head_rot=(-6, 0, 2), foot_l=(-0.140, 0.02, 0.09), foot_r=(0.145, 0, 0.09))
        held(b, arm, carry, "Hand.L", staff)
    clips(arm, carry, name == "chief")
    gun = Body(m)
    held(gun, arm_for(arm), ARMED, "Hand.R", blaster(gun))
    bodies = [("Jawa", b), ("Blaster", gun)]
    if name == "jawa":
        found = Body(m)
        load_(found)
        bodies.append(("Load", found))
    ship(arm, bodies, "jawa_" + name)


def arm_for(arm):
    """held() clears the animation data of the rig it poses: give it a twin."""
    twin = arm.copy()
    twin.data = arm.data.copy()
    twin.animation_data_clear()
    bpy.context.scene.collection.objects.link(twin)
    TWINS.append(twin)
    return twin


TWINS = []


def ship(arm, bodies, name):
    for img in bpy.data.images:
        if img.size[0] > 512:
            img.scale(512, 512)
    meshes = []
    for n, b in bodies:
        o = ahl.finalize_mesh_with_smooth_weights(n, b.bm, b.mats, b.vw, arm, uv_scale=1.35)
        bm = E.bmesh.new()
        bm.from_mesh(o.data)
        E.bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
        o.data.set_sharp_from_angle(angle=math.radians(38))
        meshes.append(o)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix()
    while TWINS:
        bpy.data.objects.remove(TWINS.pop())
    arm.scale = (SCALE,) * 3
    bpy.ops.object.select_all(action='DESELECT')
    for o in [arm] + meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    os.makedirs(OUT, exist_ok=True)
    ahl.export_glb_webp(os.path.join(OUT, name + ".glb"), anims=True)
    print("TRIS", name, [sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes])


if __name__ == "__main__":
    for n in sys.argv[1:] or ("jawa", "tinker", "chief"):
        build(n)
    print("JAWAS_OK")
