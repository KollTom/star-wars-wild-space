"""
Star Wars: Wild Space - the townspeople. Every job has its own body, face, clothes and tools, on the same rig as the enemies.
Run: python3 tools/blender_scripts/build_townspeople.py [names]      (needs bpy)

npc_frontier and npc_scout are also bounty targets: they keep closed fists, and their "...Tunic/Vest/Skin" materials get tinted by the game.
Materials with tunic, poncho, cloth, coat, armor, robe or fabric in the name take the outfit colour of the planet; name anything else differently.
"""
import math
import os
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "character_sculpt"))
import build_enemies as E
import town_faces
from build_enemies import Body, build_rig, torso, legs, belt, hood, cape, arm_plate, leg_plate, add_fists, HIPS, CHEST, HEAD, SIDES, UP

BELLY = {"Hips": 0.5, "Chest": 0.5}


# ---------------------------------------------------------------- poses

def R(pos, knuckles=(0.08, 0.15, -1), thumb=(-0.15, 1, 0.1)):
    return tuple(pos), knuckles, thumb


REST_R, REST_L = R((0.30, 0.09, 0.87)), ((-0.29, 0.07, 0.94), (-0.08, 0.15, -1), (0.15, 1, 0.1))
OPEN_R, OPEN_L = ((0.27, 0.36, 1.12), (0.25, 0.9, 0.25), (1, -0.2, 0.25)), ((-0.27, 0.30, 1.10), (-0.25, 0.9, 0.25), (-1, -0.2, 0.25))   # palm up
HIP_R, HIP_L = ((0.215, 0.095, 1.045), (-0.55, 0.75, -0.35), (0.3, 0.3, 1)), ((-0.225, 0.030, 1.060), (0.55, 0.75, -0.35), (-0.3, 0.3, 1))
OUT = {"pole_r": (0.95, -0.35, 1.10), "pole_l": (-0.95, -0.35, 1.10)}
AIM = {"chest_rot": (3, 0, -20), "head_rot": (0, 0, 18), "gun": ((0.12, 0.50, 1.36), (0, 1, 0)), "left": ((0.03, 0.41, 1.30), (0.45, 0.88, 0), (0, 0, 1)),
       "foot_l": (-0.135, 0.15, 0.09), "foot_r": (0.150, -0.10, 0.09)}


def stand(right=REST_R, left=REST_L, swing="", **more):
    return {"chest_rot": (1, 0, -2), "head_rot": (0, 0, 4), "gun": right, "left": left, "swing": swing, "foot_l": (-0.120, 0.03, 0.09), "foot_r": (0.135, -0.03, 0.09), "foot_r_dir": (0.25, 0.95, -0.32), "foot_l_dir": (-0.18, 0.95, -0.32), **more}


def talking(base, *steps):
    """A calm round of poses; each step is what changes from the resting one."""
    return [{**base, "swing": "", **s} for s in ({},) + steps]


CHAT = ({"gun": OPEN_R, "head_rot": (-3, 0, -6), "chest_rot": (0, 0, 4)}, {"gun": ((0.25, 0.38, 1.20), (0.1, 0.85, 0.5), (0.6, -0.3, 0.8)), "left": OPEN_L, "head_rot": (4, 0, 8)}, {"left": ((-0.26, 0.33, 1.17), (-0.1, 0.9, 0.4), (-1, -0.1, 0.4)), "head_rot": (0, 4, 10)})


# ---------------------------------------------------------------- shared shapes

def open_hands(b, arm, m, sides="RL", nail=None):
    """Relaxed hands with separate, slightly curled fingers."""
    for side, s in SIDES:
        if side not in sides:
            continue
        w = {f"Hand.{side}": 1.0}
        rest = arm.data.bones[f"Hand.{side}"].matrix_local
        at = lambda x, y, z: rest @ Vector((s * x, y, z))
        fwd = rest.to_3x3() @ UP
        b.tube(m, [(at(0.002, -0.014, 0), 0.023, 0.031, {f"Hand.{side}": 0.5, f"Forearm.{side}": 0.5}), (at(0.004, 0.022, 0), 0.020, 0.039, w), (at(0.005, 0.056, 0), 0.016, 0.043, w), (at(0.004, 0.078, 0), 0.012, 0.040, w)], 12, fwd=fwd)
        for i, l in enumerate((0.92, 1.0, 0.95, 0.76)):
            z = 0.030 - i * 0.0200
            r = 0.0098 - 0.0010 * (i == 3)
            c = 0.8 + 0.16 * i
            b.tube(m, [(at(0.004, 0.068, z), r, r, w), (at(0.000, 0.068 + 0.034 * l, z * 1.06), r, r, w), (at(-0.013 * c, 0.068 + 0.062 * l, z * 1.08), r * 0.92, r * 0.92, w), (at(-0.030 * c, 0.068 + 0.081 * l, z * 1.08), r * 0.66, r * 0.66, w)], 8, fwd=fwd)
        b.tube(m, [(at(-0.004, 0.010, 0.024), 0.0135, 0.0135, w), (at(-0.018, 0.038, 0.044), 0.0125, 0.0125, w), (at(-0.026, 0.064, 0.054), 0.0105, 0.0105, w), (at(-0.030, 0.086, 0.056), 0.0070, 0.0070, w)], 8, fwd=fwd)


def held(b, arm, pose, bone, build):
    """build() places things as seen in the given pose; they are then fixed to that bone."""
    act = bpy.data.actions.new("held")
    arm.animation_data_create()
    arm.animation_data.action = act
    E.pose(arm, pose)
    bpy.context.view_layer.update()
    back = arm.data.bones[bone].matrix_local @ arm.pose.bones[bone].matrix.inverted()
    n = len(b.vw)
    build({bone: 1.0})
    for v, _ in b.vw[n:]:
        v.co = back @ v.co
    arm.animation_data_clear()
    bpy.data.actions.remove(act)
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()


def arc(mid=270.0, span=320.0, fold=0.0, waves=8, thick=0.07):
    """Section of a sheet of cloth around the body: middle direction (90 is the front) and how far it reaches around."""
    def fn(ang, rx, ry):
        t = (ang / math.tau) % 1.0
        u = t * 2 if t <= 0.5 else 2 - t * 2
        a = math.radians(mid - span / 2 + span * u)
        r = 1.0 - thick if t > 0.5 else 1.0 + fold * math.sin(u * waves * math.tau)
        return math.cos(a) * rx * r, math.sin(a) * ry * r
    return fn


def leg_weights(co, top):
    """Cloth below the belt follows the nearer leg, more so towards the hem."""
    down = min(1.0, max(0.0, (top - co.z) / 0.45))
    right = min(1.0, max(0.0, 0.5 + co.x / 0.26))
    low = min(1.0, max(0.0, (0.52 - co.z) / 0.35)) * 0.55
    a = 0.80 * down
    return {k: v for k, v in {"Hips": 1 - a, "Thigh.R": a * right * (1 - low), "Thigh.L": a * (1 - right) * (1 - low), "Shin.R": a * right * low, "Shin.L": a * (1 - right) * low}.items() if v > 0.001}


def skirt(b, m, top=1.06, hem=0.14, wide=1.0, flare=1.0, shape=None, fold=0.04, waves=9, r=(0.172, 0.130), hem_mat=None, segs=40):
    """Robe, coat tails or apron from the belt down. shape=arc(...) leaves it open."""
    if shape is None:
        shape = lambda a, rx, ry: (math.cos(a) * rx * (1 + fold * math.sin(a * waves)), math.sin(a) * ry * (1 + fold * math.sin(a * waves)))
    zs = [top, top - 0.10, (top + hem) * 0.5 + 0.05, hem + 0.056, hem + 0.050, hem]
    grow = [1.0, 1.10, 1.10 + 0.26 * flare, 1.14 + 0.475 * flare, 1.15 + 0.48 * flare, 1.15 + 0.51 * flare]
    n = len(b.vw)
    b.tube([m, m, m, m, hem_mat or m, hem_mat or m], [((0, 0, z), r[0] * wide * g, r[1] * wide * g * (1 + 0.05 * min(i, 4)), HIPS) for i, (z, g) in enumerate(zip(zs, grow))], segs, shape, caps=False)
    b.vw[n:] = [(v, leg_weights(v.co, top)) for v, _ in b.vw[n:]]


def jacket(b, m, gap=30.0, z0=1.00, z1=1.475, k=1.0, belly=1.0, shape=None):
    """Vest or coat body, open at the front by gap degrees."""
    rows = [(1.00, 0.180, 0.136, {"Hips": 0.85, "Chest": 0.15}), (1.08, 0.168, 0.128, BELLY), (1.22, 0.182, 0.134, {"Hips": 0.15, "Chest": 0.85}), (1.34, 0.209, 0.145, CHEST), (1.43, 0.212, 0.131, CHEST), (1.475, 0.130, 0.104, CHEST)]
    b.tube(m, [((0, 0.004, z), rx * k * (belly if z < 1.25 else 1), ry * k * (belly if z < 1.25 else 1), w) for z, rx, ry, w in rows if z0 - 0.001 <= z <= z1 + 0.001], 44, shape or arc(270, 360 - gap, thick=0.05), caps=False)


def collar(b, m, big=1.0, z=1.475, h=0.06, gap=50):
    b.tube(m, [((0, 0.000, z), 0.098 * big, 0.090 * big, CHEST), ((0, -0.004, z + h * 0.6), 0.086 * big, 0.088 * big, CHEST), ((0, -0.010, z + h), 0.092 * big, 0.096 * big, CHEST)], 30, arc(270, 360 - gap, thick=0.10), caps=False)


def strap(b, m, a, z, over=0.0, width=0.022, thick=0.008, y=0.150):
    """Bag strap from the left shoulder (a=-1) or the right one (a=1) down to the other hip, front and back."""
    for f in (1, -1):
        b.tube(m, [((a * (0.165 - 0.350 * t), f * (y + over - 0.75 * (0.165 - 0.350 * t) ** 2) + 0.004, 1.455 - (1.455 - z) * t), thick, width, CHEST if t < 0.6 else BELLY) for t in (0, 0.15, 0.35, 0.55, 0.75, 1.0)], 8, fwd=(a * 0.7, 0, 0.7))
    b.tube(m, [((a * 0.165, f * (y - 0.021 + over) + 0.004, 1.455) if f else (a * 0.158, 0.004, 1.478), thick, width, CHEST) for f in (1, 0, -1)], 8, fwd=(1, 0, 0.2))


def bag(b, m, trim, x, y, z, size=(0.085, 0.160, 0.150), w=None):
    w = w or HIPS
    b.box(m, size, (x, y, z), w, (0, 0, 0), 0.022, 1.0, 2)
    out = 1 if x > 0 else -1
    b.box(m, (0.018, size[1] * 1.04, size[2] * 0.62), (x + out * size[0] * 0.50, y, z + size[2] * 0.20), w, (0, 0, 0), 0.007)
    b.box(trim, (0.012, 0.030, 0.026), (x + out * size[0] * 0.62, y, z - size[2] * 0.08), w, bevel=0.003)


def goggles(b, frame, lens, strap_m, z=1.735, y=0.112, tilt=78):
    b.tube(strap_m, [((0, -0.004, z - 0.013), 0.101, 0.112, HEAD), ((0, -0.004, z + 0.013), 0.100, 0.110, HEAD)], 24)
    for s in (-1, 1):
        b.cyl(frame, 0.030, 0.034, (s * 0.034, y, z), HEAD, (tilt, 0, 0), 16)
        b.cyl(lens, 0.022, 0.008, (s * 0.034, y + 0.017, z + 0.004), HEAD, (tilt, 0, 0), 16)


def mat(name, tint, rough=0.6, metal=0.0, tex=None, glow=0.0):
    """The tints below are written bright; the game's sun needs them darker."""
    return E.mat(name, tint if glow else tuple(min(0.86, 0.92 * c ** 1.25) for c in tint), rough, metal, tex, glow)


def skin(person):
    """Hands and neck, matched to the painted faces, which come out a little darker and redder than their base colour."""
    return E.mat(person.capitalize() + "Skin", tuple(c * k for c, k in zip(town_faces.FACES[person]["skin"], (0.80, 0.72, 0.68))), 0.60)


def arms(b, sleeve, fore, bulk=1.0, cuff=None):
    """Sleeves that start inside the shoulders, so vests and coats close over them."""
    k = bulk
    for side, s in SIDES:
        u, f = f"UpperArm.{side}", f"Forearm.{side}"
        b.tube([sleeve, sleeve, sleeve, sleeve, sleeve, fore, fore, cuff or fore], [
            ((s * 0.090, 0, 1.395), 0.040, 0.050, CHEST), ((s * 0.165, 0, 1.400), 0.063 * k, 0.074 * k, {"Chest": 0.6, u: 0.4}), ((s * 0.222, 0, 1.398), 0.066 * k, 0.072 * k, {u: 0.85, "Chest": 0.15}), ((s * 0.340, 0, 1.360), 0.058 * k, 0.058 * k, {u: 1.0}),
            ((s * 0.450, 0, 1.320), 0.050 * k, 0.050 * k, {u: 0.5, f: 0.5}), ((s * 0.530, 0, 1.292), 0.051 * k, 0.050 * k, {f: 1.0}),
            ((s * 0.620, 0, 1.261), 0.040 * k, 0.041 * k, {f: 1.0}), ((s * 0.682, 0, 1.239), 0.033 * k, 0.036 * k, {f: 0.7, f"Hand.{side}": 0.3})], 14)


CLOTH, LEATHER = "cloth_tunic", "leather_worn"


def finish(arm, b, name, carry, talk, stride=0.25, bob=0.026, **kw):
    E.animate(arm, carry, AIM, stride, bob, gesture=talk, **kw)
    for img in bpy.data.images:       # these people stand around in groups, half size keeps them cheap
        if img.size[0] > 512:
            img.scale(512, 512)
    person = name.split("_")[1]
    E.ship(arm, b, name, town_faces.build(person) if person in town_faces.FACES else None)


# ---------------------------------------------------------------- the two that bounty targets share

def build_frontier():
    """Moisture trader: striped turban, long open coat over a tunic, water flasks and a bundle on the back."""
    m = {"coat": mat("MerchCoat", (0.74, 0.40, 0.15), 0.88, 0, CLOTH), "tunic": mat("MerchTunic", (0.86, 0.76, 0.58), 0.9, 0, CLOTH), "leather": mat("MerchLeather", (0.62, 0.46, 0.34), 0.62, 0, LEATHER), "wrap": mat("MerchScarf", (0.72, 0.24, 0.09), 0.9), "stripe": mat("MerchBand", (0.88, 0.74, 0.48), 0.9),
         "skin": skin("frontier"), "brass": mat("MerchBrass", (0.62, 0.42, 0.16), 0.34, 0.85)}
    arm, b = build_rig(), Body(m)
    torso(b, "tunic", "tunic", "tunic", "skin", 0.98, 1.02)
    arms(b, "coat", "coat", 1.05, "leather")
    legs(b, "tunic", "leather", "leather", "leather", 1.0, 1.12, 0.34)
    add_fists(b, arm, "skin")
    skirt(b, "tunic", 1.04, 0.66, 1.0, 0.7, arc(90, 170, 0.02, 4), hem_mat="wrap")
    jacket(b, "coat", 46, k=1.04)
    skirt(b, "coat", 1.03, 0.36, 1.06, 0.9, arc(270, 300, 0.05, 8))
    collar(b, "coat", 1.05, gap=70)
    belt(b, "wrap", None, r=1.02)
    b.tube("wrap", [((-0.060, 0.148, 1.030), 0.030, 0.012, HIPS), ((-0.075, 0.165, 0.900), 0.034, 0.010, HIPS), ((-0.080, 0.172, 0.760), 0.038, 0.006, HIPS)], 10)
    for s in (-1, 1):
        arm_plate(b, "wrap", "R" if s > 0 else "L", 0.86, 0.98, 0.050, 0.049, "Forearm")
    # Three brass-capped water flasks on the hip, coin purse, bundle with a rolled blanket
    strap(b, "leather", -1, 1.02, 0.020)
    for i, (x, y) in enumerate(((0.215, 0.070), (0.236, -0.005), (0.215, -0.078))):
        b.cyl("leather", 0.031, 0.130, (x, y, 0.930), HIPS, segs=12, r2=0.028)
        b.cyl("brass", 0.015, 0.030, (x, y, 1.008), HIPS, segs=10)
    b.ball("leather", (0.040, 0.034, 0.048), (-0.200, 0.080, 0.965), HIPS)
    b.box("leather", (0.270, 0.130, 0.260), (0, -0.215, 1.270), CHEST, (0, 0, 0), 0.030, 0.9, 2)
    b.cyl("wrap", 0.062, 0.360, (0, -0.215, 1.450), CHEST, (0, 90, 0), 16)
    for x in (-0.115, 0, 0.115):
        b.cyl("stripe", 0.0635, 0.024, (x, -0.215, 1.450), CHEST, (0, 90, 0), 16)
    # Turban: overlapping bands of cloth, wound at an angle, with a loose end on the shoulder
    for i, (z, rx, ry, tilt) in enumerate(((1.712, 0.108, 0.120, 7), (1.740, 0.118, 0.130, -8), (1.768, 0.112, 0.124, 8), (1.795, 0.092, 0.104, -7), (1.815, 0.062, 0.074, 5))):
        n = len(b.vw)
        b.tube("stripe" if i % 2 else "wrap", [((0, -0.008, z - 0.022), rx * 0.90, ry * 0.90, HEAD), ((0, -0.008, z - 0.010), rx, ry, HEAD), ((0, -0.008, z + 0.012), rx, ry, HEAD), ((0, -0.008, z + 0.024), rx * 0.86, ry * 0.86, HEAD)], 26)
        for v, _ in b.vw[n:]:
            v.co.z += math.tan(math.radians(tilt)) * (v.co.x * 0.8 + v.co.y * 0.35)
    b.ball("brass", (0.017, 0.010, 0.021), (0, 0.127, 1.748), HEAD, segs=10, rings=6)
    b.tube("wrap", [((0.075, -0.080, 1.700), 0.030, 0.012, HEAD), ((0.110, -0.100, 1.560), 0.036, 0.012, {"Head": 0.5, "Chest": 0.5}), ((0.125, -0.030, 1.485), 0.040, 0.010, CHEST), ((0.110, 0.135, 1.380), 0.038, 0.008, CHEST), ((0.105, 0.160, 1.250), 0.036, 0.006, CHEST)], 10, fwd=(1, 0.2, 0))
    carry = stand(swing="RL")
    finish(arm, b, "npc_frontier", carry, talking(carry, *CHAT))


def build_scout():
    """Twi'lek pathfinder: long patterned lekku, short cape on one shoulder, macrobinoculars, thigh straps."""
    m = {"tunic": mat("ScoutTunic", (0.23, 0.30, 0.26), 0.88, 0, CLOTH), "poncho": mat("ScoutPoncho", (0.70, 0.36, 0.12), 0.9, 0, CLOTH), "leather": mat("ScoutLeather", (0.44, 0.30, 0.22), 0.6, 0, LEATHER), "mark": mat("TwilekMark", (0.015, 0.13, 0.19), 0.55),
         "brass": mat("ScoutBrass", (0.58, 0.40, 0.16), 0.34, 0.85), "glass": mat("ScoutLens", (0.95, 0.42, 0.06), 0.1, 0.4)}
    arm, b = build_rig(), Body(m)
    torso(b, "leather", "tunic", "tunic", "tunic", 0.90, 0.90)
    arms(b, "tunic", "leather", 0.86)
    legs(b, "tunic", "leather", "leather", "leather", 0.92, 1.0, 0.44)
    add_fists(b, arm, "leather")
    jacket(b, "leather", 34, 1.08, 1.43, 0.93, 0.92)
    belt(b, "leather", "brass", [(-55, (0.060, 0.045, 0.075), "leather"), (-85, (0.050, 0.045, 0.060), "leather"), (125, (0.090, 0.050, 0.070), "leather")], r=0.95)
    skirt(b, "poncho", 1.02, 0.62, 1.02, 0.35, arc(270, 150, 0.03, 4))
    for z in (0.74, 0.68):
        leg_plate(b, "leather", "R", z + 0.016, z - 0.016, 0.092, 0.090, "Thigh")
    b.box("leather", (0.030, 0.085, 0.130), (0.218, 0.012, 0.705), {"Thigh.R": 1.0}, (0, 4, 0), 0.010)
    b.box("brass", (0.020, 0.030, 0.050), (0.224, 0.020, 0.790), {"Thigh.R": 1.0}, (0, 4, 0), 0.005)
    # Half cape over the left shoulder, clasp, neck cloth
    n = len(b.vw)
    b.tube("poncho", [((-0.015, 0.002, 1.512), 0.092, 0.088, CHEST), ((-0.030, 0.000, 1.470), 0.176, 0.140, CHEST), ((-0.050, -0.004, 1.380), 0.226, 0.166, CHEST), ((-0.056, -0.010, 1.240), 0.246, 0.178, CHEST), ((-0.058, -0.016, 1.120), 0.254, 0.186, {"Chest": 0.6, "Hips": 0.4})], 40, arc(195, 215, 0.035, 6), caps=False)
    for i, (v, w) in enumerate(b.vw[n:]):
        if v.co.x < -0.15:
            b.vw[n + i] = (v, {"Chest": 0.55, "UpperArm.L": 0.45})
    b.ball("brass", (0.022, 0.012, 0.022), (0.068, 0.128, 1.430), CHEST, segs=12, rings=6)
    strap(b, "leather", 1, 1.02, 0.026, 0.015)
    # Macrobinoculars on the chest
    b.box("mark", (0.105, 0.050, 0.044), (0.030, 0.182, 1.245), CHEST, (-6, 0, 0), 0.010)
    for x in (-0.002, 0.062):
        b.cyl("brass", 0.021, 0.026, (x, 0.214, 1.243), CHEST, (84, 0, 0), 14)
        b.cyl("glass", 0.016, 0.006, (x, 0.228, 1.242), CHEST, (84, 0, 0), 14)
    carry = stand(HIP_R, REST_L, "RL", chest_rot=(0, 3, -6), hips_pos=(0.012, 0, -0.004), pole_r=OUT["pole_r"])
    up = ((0.30, 0.42, 1.36), (0.2, 0.95, 0.25), (-0.2, -0.2, 1))    # points the way
    finish(arm, b, "npc_scout", carry, talking(carry, {"gun": up, "head_rot": (0, 0, -18)}, {"gun": OPEN_R, "head_rot": (2, 0, 8)}, {"left": OPEN_L, "head_rot": (0, 5, 6)}), 0.29)


# ---------------------------------------------------------------- shopkeepers and quest givers

def build_barkeep():
    """Huge bald barkeep: walrus moustache, rolled sleeves, stained apron, towel on the shoulder, always polishing a glass."""
    m = {"shirt": mat("BarkeepTunic", (0.40, 0.13, 0.10), 0.88, 0, CLOTH), "apron": mat("BarkeepLinen", (0.72, 0.68, 0.58), 0.92), "trousers": mat("BarkeepWeave", (0.13, 0.12, 0.13), 0.9), "leather": mat("BarkeepLeather", (0.36, 0.25, 0.18), 0.6, 0, LEATHER), "skin": skin("barkeep"),
         "steel": mat("BarkeepSteel", (0.55, 0.56, 0.58), 0.28, 0.9), "drink": mat("BarkeepDrink", (0.05, 0.55, 0.85), glow=0.5)}
    arm, b = build_rig(), Body(m)
    torso(b, "trousers", "shirt", "shirt", "skin", 1.16, 1.24)
    b.ball("shirt", (0.190, 0.140, 0.180), (0, 0.075, 1.110), BELLY, segs=22, rings=14)
    arms(b, "shirt", "skin", 1.26)
    for side, _ in SIDES:
        for t in (0.48, 0.52, 0.56):
            arm_plate(b, "shirt", side, t, t + 0.05, 0.074, 0.072, "UpperArm" if t < 0.5 else "Forearm")
    legs(b, "trousers", "trousers", "leather", "leather", 1.16, 1.0, 0.20)
    open_hands(b, arm, "skin", "L")
    fist(b, arm, "skin", "R")
    # Apron with bib, straps crossed behind the neck, bow at the back
    skirt(b, "apron", 1.10, 0.46, 1.34, 0.12, arc(90, 160, 0.015, 5), r=(0.180, 0.170))
    b.tube("apron", [((0, 0.046, 1.090), 0.214, 0.178, BELLY), ((0, 0.040, 1.180), 0.208, 0.168, BELLY), ((0, 0.012, 1.290), 0.222, 0.160, CHEST), ((0, 0.010, 1.375), 0.218, 0.154, CHEST)], 30, arc(90, 100, thick=0.05), caps=False)
    for s in (-1, 1):
        b.tube("leather", [((s * 0.115, 0.146, 1.370), 0.016, 0.006, CHEST), ((s * 0.130, 0.085, 1.465), 0.016, 0.006, CHEST), ((s * 0.105, -0.040, 1.500), 0.016, 0.006, CHEST), ((s * 0.040, -0.120, 1.430), 0.016, 0.006, CHEST), ((-s * 0.120, -0.150, 1.200), 0.016, 0.006, CHEST)], 8, fwd=(0, 1, 0.5))
        b.ball("steel", (0.012, 0.008, 0.012), (s * 0.115, 0.155, 1.362), CHEST, segs=8, rings=6)
        b.ball("leather", (0.040, 0.014, 0.022), (s * 0.034, -0.158, 1.090), BELLY, (0, s * 20, 0), 10, 6)
        b.tube("leather", [((s * 0.008, -0.158, 1.085), 0.010, 0.005, BELLY), ((s * 0.030, -0.168, 0.990), 0.013, 0.004, HIPS)], 8)
    b.tube("leather", [((0, 0.030, 1.075), 0.222, 0.184, BELLY), ((0, 0.030, 1.105), 0.222, 0.184, BELLY)], 28)
    b.box("apron", (0.130, 0.014, 0.110), (0.020, 0.222, 0.960), HIPS, (4, 0, 0), 0.004)
    for i, (h, c) in enumerate(((0.070, "steel"), (0.095, "leather"), (0.060, "steel"))):
        b.cyl(c, 0.008, h, (-0.016 + i * 0.034, 0.226, 1.000 + h * 0.3), HIPS, segs=8)
    # Towel on the left shoulder
    b.tube("apron", [((-0.170, 0.185, 1.250), 0.052, 0.008, CHEST), ((-0.175, 0.160, 1.380), 0.054, 0.010, CHEST), ((-0.172, 0.060, 1.488), 0.056, 0.012, CHEST), ((-0.170, -0.060, 1.490), 0.056, 0.012, CHEST), ((-0.170, -0.150, 1.380), 0.054, 0.010, CHEST), ((-0.168, -0.170, 1.200), 0.052, 0.008, CHEST)], 10, fwd=(0, 1, 0.3))
    b.tube("shirt", [((-0.170, 0.190, 1.278), 0.0535, 0.0095, CHEST), ((-0.171, 0.187, 1.292), 0.0535, 0.0095, CHEST)], 10, fwd=(0, 1, 0.3))
    # Head: thick neck, bald with a shine, side hair, big moustache and one earring
    b.tube("skin", [((0, 0.000, 1.450), 0.096, 0.088, CHEST), ((0, 0.006, 1.510), 0.082, 0.080, {"Head": 0.6, "Chest": 0.4}), ((0, 0.014, 1.560), 0.078, 0.082, HEAD)], 20)
    b.tube("steel", [((0.092 + 0.004 * math.cos(a), 0.004 + 0.012 * math.sin(a), 1.606 + 0.012 * math.cos(a)), 0.0025, 0.0025, HEAD) for a in [i * math.tau / 8 for i in range(9)]], 6, fwd=(1, 0, 0))
    glass_r = ((0.110, 0.360, 1.190), (-0.55, 0.80, 0.15), (0.05, -0.1, 1))
    rub = lambda x, z: {"left": ((-0.045 + x, 0.330, z), (0.75, 0.65, -0.10), (-0.1, -0.35, 0.9))}
    carry = stand(glass_r, rub(0, 1.235)["left"], "", foot_l=(-0.170, 0.02, 0.09), foot_r=(0.175, 0, 0.09), head_rot=(8, 0, 0), **OUT)
    def tankard(w):
        b.cyl("steel", 0.036, 0.115, (0.110, 0.362, 1.215), w, segs=18, r2=0.041)
        b.cyl("drink", 0.036, 0.006, (0.110, 0.362, 1.272), w, segs=18)
        b.tube("steel", [((0.074, 0.362, 1.250), 0.006, 0.006, w), ((0.048, 0.362, 1.245), 0.006, 0.006, w), ((0.046, 0.362, 1.195), 0.006, 0.006, w), ((0.076, 0.362, 1.180), 0.006, 0.006, w)], 8)
    held(b, arm, carry, "Hand.R", tankard)
    held(b, arm, carry, "Hand.L", lambda w: b.ball("apron", (0.052, 0.046, 0.034), (0.052, 0.408, 1.240), w, (0, 20, 0), 12, 8))
    finish(arm, b, "town_barkeep", carry, talking(carry, rub(0.022, 1.262), rub(0.004, 1.225), {**rub(0.024, 1.240), "head_rot": (-4, 0, -10)}, {"head_rot": (-4, 0, 8)}), 0.20)


def build_grocer():
    """Market vendor: red headscarf, striped apron, basket of desert fruit on the arm."""
    m = {"dress": mat("GrocerTunic", (0.24, 0.42, 0.40), 0.9, 0, CLOTH), "apron": mat("GrocerApron", (0.86, 0.72, 0.46), 0.92), "scarf": mat("GrocerScarf", (0.66, 0.10, 0.07), 0.88), "leather": mat("GrocerLeather", (0.45, 0.31, 0.22), 0.65, 0, LEATHER), "skin": skin("grocer"),
         "straw": mat("GrocerStraw", (0.52, 0.36, 0.16), 0.9), "fruit": mat("GrocerFruit", (0.80, 0.20, 0.03), 0.45), "green": mat("GrocerGreen", (0.18, 0.42, 0.06), 0.55)}
    arm, b = build_rig(), Body(m)
    torso(b, "dress", "dress", "dress", "skin", 0.92, 1.08)
    b.ball("dress", (0.150, 0.075, 0.075), (0, 0.090, 1.320), CHEST, segs=20, rings=12)
    arms(b, "dress", "skin", 0.90)
    for side, _ in SIDES:
        arm_plate(b, "dress", side, 0.40, 0.62, 0.062, 0.066, "UpperArm" if side == "X" else "Forearm", "apron")
    legs(b, "dress", "leather", "leather", "leather", 0.94, 1.0, 0.20)
    open_hands(b, arm, "skin", "R")
    fist(b, arm, "skin", "L")
    skirt(b, "dress", 1.07, 0.17, 1.06, 0.95, hem_mat="scarf", fold=0.03, waves=11)
    skirt(b, "apron", 1.085, 0.42, 1.12, 0.86, arc(90, 112, 0.02, 4), hem_mat="scarf")
    b.tube("scarf", [((0, 0.002, 1.045), 0.222, 0.170, BELLY), ((0, 0.002, 1.100), 0.208, 0.160, BELLY)], 28)
    b.ball("scarf", (0.034, 0.018, 0.028), (0.160, -0.110, 1.075), BELLY, segs=10, rings=6)
    b.tube("apron", [((0, 0.012, 1.460), 0.190, 0.128, CHEST), ((0, 0.012, 1.400), 0.226, 0.176, CHEST), ((0, 0.012, 1.300), 0.220, 0.178, CHEST)], 36, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.03 * math.sin(a * 9)), math.sin(a) * ry * (1 + 0.03 * math.sin(a * 9))), caps=False)
    for s in (-1, 1):
        b.ball("green", (0.009, 0.009, 0.014), (s * 0.093, 0.004, 1.600), HEAD, segs=8, rings=6)
    # Headscarf tied at the back of the neck
    b.tube("scarf", [((0, -0.016, 1.690), 0.121, 0.128, HEAD), ((0, -0.010, 1.742), 0.120, 0.134, HEAD), ((0, -0.012, 1.785), 0.102, 0.117, HEAD), ((0, -0.018, 1.815), 0.062, 0.076, HEAD), ((0, -0.022, 1.824), 0.010, 0.012, HEAD)], 26, lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1 - 0.05 * max(0, math.sin(a))) + 0.0))
    b.ball("scarf", (0.030, 0.024, 0.024), (0, -0.128, 1.690), HEAD, segs=10, rings=6)
    for s in (-1, 1):
        b.tube("scarf", [((s * 0.008, -0.130, 1.685), 0.020, 0.008, HEAD), ((s * 0.040, -0.160, 1.600), 0.030, 0.007, HEAD), ((s * 0.050, -0.165, 1.520), 0.022, 0.005, HEAD)], 8)
    carry = stand(REST_R, ((-0.060, 0.265, 1.120), (0.93, 0.30, 0.02), (0, 0, 1)), "R", pole_l=(-0.85, -0.25, 1.0))
    def basket(w):
        c = Vector((-0.170, 0.225, 0.985))
        oval = lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.02 * math.sin(a * 14)), math.sin(a) * ry * (1 + 0.02 * math.sin(a * 14)))
        b.tube("straw", [(c + UP * z, r * 1.25, r, w) for z, r in ((-0.075, 0.070), (-0.060, 0.082), (-0.02, 0.098), (0.030, 0.108), (0.044, 0.112), (0.046, 0.100), (0.010, 0.092))], 28, oval)
        for s in (-1, 1):
            b.tube("straw", [(c + Vector((s * 0.045, 0.108 * math.cos(t), 0.040 + 0.135 * math.sin(t))), 0.009, 0.009, w) for t in [i * math.pi / 8 for i in range(9)]], 6, fwd=(1, 0, 0))
        for i, (x, y, z, r, f) in enumerate(((-0.075, 0.03, 0.040, 0.034, "fruit"), (-0.02, -0.045, 0.045, 0.036, "fruit"), (0.04, 0.035, 0.044, 0.035, "green"), (0.085, -0.02, 0.040, 0.032, "fruit"), (-0.015, 0.05, 0.050, 0.033, "green"), (-0.075, -0.035, 0.040, 0.030, "green"), (0.025, -0.005, 0.066, 0.034, "fruit"), (0.05, -0.058, 0.040, 0.028, "green"))):
            b.ball(f, (r, r, r * 0.94), c + Vector((x, y, z)), w, segs=12, rings=8)
    held(b, arm, carry, "Forearm.L", basket)
    pick = ((0.030, 0.300, 1.110), (-0.75, 0.55, -0.35), (0.2, 0.6, 0.7))
    finish(arm, b, "town_grocer", carry, talking(carry, {"gun": pick, "head_rot": (12, 0, 14)}, {"gun": OPEN_R, "head_rot": (-2, 0, -6)}, {"head_rot": (0, 6, 6)}), 0.20, 0.022)


def build_outfitter():
    """Exile contact: tall Togruta with striped montrals, long teal coat with rolled cuffs, tool roll and a datapad."""
    m = {"coat": mat("OutfitCoat", (0.10, 0.30, 0.34), 0.85, 0, CLOTH), "shirt": mat("OutfitLinen", (0.80, 0.74, 0.62), 0.9), "leather": mat("OutfitLeather", (0.42, 0.26, 0.17), 0.55, 0, LEATHER), "skin": skin("outfitter"), "mark": mat("OutfitMark", (0.86, 0.82, 0.74), 0.6), "stripe": mat("OutfitStripe", (0.055, 0.12, 0.30), 0.55),
         "brass": mat("OutfitBrass", (0.66, 0.46, 0.18), 0.32, 0.88), "screen": mat("OutfitScreen", (0.10, 0.80, 0.95), glow=0.9)}
    arm, b = build_rig(), Body(m)
    torso(b, "leather", "shirt", "shirt", "skin", 0.91, 0.90)
    b.ball("shirt", (0.145, 0.066, 0.068), (0, 0.086, 1.325), CHEST, segs=20, rings=12)
    arms(b, "coat", "shirt", 0.92)
    for side, _ in SIDES:
        arm_plate(b, "coat", side, 0.50, 0.70, 0.064, 0.066, "Forearm", "leather")
    legs(b, "leather", "leather", "leather", "leather", 0.94, 1.0, 0.46)
    open_hands(b, arm, "skin", "R")
    fist(b, arm, "skin", "L")
    jacket(b, "coat", 84, k=1.0, belly=0.96)
    skirt(b, "coat", 1.04, 0.24, 1.03, 0.95, arc(270, 268, 0.05, 7), hem_mat="brass")
    collar(b, "coat", 1.12, h=0.085, gap=90)
    for s in (-1, 1):
        b.box("coat", (0.060, 0.016, 0.210), (s * 0.110, 0.140, 1.350), CHEST, (-6, s * 14, s * -20), 0.006, 0.8)
    belt(b, "leather", "brass", [(-46, (0.052, 0.040, 0.066), "leather"), (46, (0.052, 0.040, 0.066), "leather")], r=0.97)
    strap(b, "leather", 1, 1.04, 0.006, 0.016)
    for i in range(6):       # tools in the chest strap
        t = 0.20 + i * 0.09
        x = 0.165 - 0.350 * t
        p = Vector((x, 0.172 - 0.75 * x * x, 1.455 - 0.415 * t + 0.012))
        b.cyl("brass" if i % 2 else "stripe", 0.007, 0.070, p, CHEST, (0, 0, 0), 8)
    # White markings, montrals and three head tails with blue bands
    b.tube("mark", [((0, -0.018, 1.690), 0.098, 0.104, HEAD), ((0, -0.016, 1.735), 0.102, 0.112, HEAD), ((0, -0.018, 1.780), 0.088, 0.098, HEAD), ((0, -0.022, 1.806), 0.030, 0.040, HEAD)], 26, lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1 - 0.13 * max(0, math.sin(a)))))
    b.tube("brass", [((0, -0.006, 1.706), 0.098, 0.106, HEAD), ((0, -0.008, 1.712), 0.106, 0.114, HEAD), ((0, -0.010, 1.726), 0.106, 0.114, HEAD), ((0, -0.010, 1.732), 0.098, 0.106, HEAD)], 26)
    band = lambda n: ["mark" if (i // 2) % 2 == 0 else "stripe" for i in range(n)]
    for s in (-1, 1):
        horn = [(0.050, -0.010, 1.765, 0.050), (0.072, -0.014, 1.815, 0.042), (0.090, -0.020, 1.865, 0.034), (0.104, -0.024, 1.910, 0.025), (0.112, -0.022, 1.950, 0.015), (0.112, -0.016, 1.978, 0.003)]
        b.tube(band(6), [((s * x, y, z), r, r, HEAD) for x, y, z, r in horn], 14)
        tail = [(0.082, -0.020, 1.725, 0.040, HEAD), (0.104, -0.006, 1.650, 0.041, HEAD), (0.108, 0.020, 1.570, 0.040, HEAD), (0.104, 0.075, 1.485, 0.038, {"Head": 0.5, "Chest": 0.5}), (0.098, 0.140, 1.400, 0.034, CHEST), (0.094, 0.168, 1.315, 0.028, CHEST), (0.090, 0.176, 1.240, 0.018, CHEST), (0.088, 0.174, 1.205, 0.003, CHEST)]
        b.tube(band(8), [((s * x, y, z), r, r * 0.9, w) for x, y, z, r, w in tail], 14)
    b.tube(band(8), [((0, y, z), r, r * 0.9, w) for y, z, r, w in ((-0.090, 1.740, 0.050, HEAD), (-0.128, 1.660, 0.052, HEAD), (-0.135, 1.570, 0.048, HEAD), (-0.150, 1.460, 0.044, {"Head": 0.4, "Chest": 0.6}), (-0.172, 1.340, 0.038, CHEST), (-0.180, 1.230, 0.030, CHEST), (-0.176, 1.140, 0.018, CHEST), (-0.170, 1.100, 0.003, CHEST))], 14)
    pad = ((-0.110, 0.300, 1.140), (0.45, 0.85, 0.25), (-0.75, 0.25, 0.60))
    carry = stand(HIP_R, pad, "R", chest_rot=(0, 2, -5), pole_r=OUT["pole_r"])
    def datapad(w):
        c = Vector((-0.060, 0.390, 1.200))
        b.box("stripe", (0.150, 0.210, 0.014), c, w, (28, -14, -14), 0.004)
        b.box("screen", (0.120, 0.160, 0.004), c + Vector((-0.002, -0.004, 0.0095)), w, (28, -14, -14), 0.001)
    held(b, arm, carry, "Hand.L", datapad)
    tap = ((0.055, 0.360, 1.250), (-0.45, 0.70, -0.45), (-0.4, 0.3, 0.8))
    finish(arm, b, "town_outfitter", carry, talking(carry, {"gun": tap, "head_rot": (14, 0, 8)}, {"gun": OPEN_R, "head_rot": (-2, 0, -4)}, {"gun": tap, "head_rot": (12, 0, 6)}), 0.25)


def build_rodian():
    """Guild informant: green Rodian with big star-filled eyes, snout and antennae, ribbed vest, holster."""
    m = {"vest": mat("RodianCoat", (0.58, 0.26, 0.07), 0.8, 0, LEATHER), "suit": mat("RodianTunic", (0.40, 0.40, 0.44), 0.88, 0, CLOTH), "skin": mat("RodianSkin", (0.13, 0.33, 0.11), 0.6), "dark": mat("RodianSpots", (0.045, 0.14, 0.05), 0.65), "eye": mat("RodianEye", (0.010, 0.012, 0.055), 0.04, 0.3), "star": mat("RodianIris", (0.40, 0.45, 0.75), 0.2),
         "black": mat("RodianBlack", (0.022, 0.020, 0.022), 0.5), "steel": mat("RodianSteel", (0.42, 0.43, 0.46), 0.32, 0.85), "card": mat("RodianHolo", (1.0, 0.30, 0.06), glow=1.0)}
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "suit", "suit", "skin", 0.90, 0.90)
    arms(b, "suit", "suit", 0.88, "black")
    legs(b, "suit", "black", "black", "black", 0.90, 1.0, 0.42)
    open_hands(b, arm, "skin", "R")
    fist(b, arm, "skin", "L")
    jacket(b, "vest", 26, 1.08, 1.475, 0.96, 0.96)
    for i in range(5):
        z = 1.125 + i * 0.058
        for s in (-1, 1):
            b.box("vest", (0.118, 0.022, 0.030), (s * 0.082, 0.134 + 0.004 * i - 0.01 * (i == 4), z), CHEST, (0, 0, s * -20), 0.008)
    for s in (-1, 1):
        b.ball("vest", (0.080, 0.090, 0.060), (s * 0.228, 0, 1.428), {f"UpperArm.{'R' if s > 0 else 'L'}": 0.7, "Chest": 0.3}, (0, s * 20, 0), 16, 10, lambda v: v.z > -0.4)
    collar(b, "black", 0.95, h=0.05, gap=60)
    belt(b, "black", "steel", [(-50, (0.050, 0.036, 0.060), "vest"), (-76, (0.050, 0.036, 0.060), "vest"), (120, (0.050, 0.036, 0.060), "vest")], r=0.96)
    b.box("black", (0.036, 0.075, 0.210), (0.205, 0.020, 0.810), {"Thigh.R": 0.8, "Hips": 0.2}, (0, 5, 0), 0.010)
    b.box("steel", (0.022, 0.036, 0.075), (0.212, 0.006, 0.945), {"Thigh.R": 0.8, "Hips": 0.2}, (14, 5, 0), 0.006)
    # Head: wide skull, side eyes, tapir snout, crest of spines, cup antennae, ear fins
    b.tube("skin", [((0, 0.000, 1.465), 0.062, 0.060, CHEST), ((0, 0.004, 1.540), 0.054, 0.056, {"Head": 0.6, "Chest": 0.4}), ((0, 0.012, 1.575), 0.072, 0.080, HEAD), ((0, 0.010, 1.630), 0.092, 0.094, HEAD), ((0, 0.004, 1.690), 0.104, 0.104, HEAD), ((0, -0.006, 1.750), 0.098, 0.104, HEAD), ((0, -0.014, 1.790), 0.066, 0.078, HEAD), ((0, -0.016, 1.804), 0.014, 0.020, HEAD)], 26)
    b.tube("skin", [((0, 0.070, 1.632), 0.050, 0.044, HEAD), ((0, 0.108, 1.618), 0.038, 0.034, HEAD), ((0, 0.140, 1.598), 0.028, 0.026, HEAD), ((0, 0.160, 1.582), 0.026, 0.024, HEAD), ((0, 0.166, 1.576), 0.014, 0.012, HEAD)], 16, fwd=(0, 0.3, 1))
    b.ball("dark", (0.013, 0.007, 0.007), (0, 0.166, 1.572), HEAD, (30, 0, 0), 10, 6)
    for s in (-1, 1):
        b.ball("dark", (0.040, 0.030, 0.043), (s * 0.060, 0.066, 1.680), HEAD, (0, 0, s * -38), 18, 12)
        b.ball("eye", (0.034, 0.028, 0.037), (s * 0.063, 0.074, 1.680), HEAD, (0, 0, s * -38), 18, 12)
        for dx, dz in ((0.004, 0.014), (-0.012, 0.004), (0.010, -0.010), (-0.004, -0.016), (0.014, 0.006)):
            b.ball("star", (0.0026, 0.0026, 0.0026), (s * (0.074 + dx * 0.8), 0.0985 - abs(dx) * 0.5 - (0.004 if dx > 0.006 else 0), 1.680 + dz), HEAD, segs=6, rings=4)
        b.tube("skin", [((s * 0.040, 0.004, 1.780), 0.012, 0.012, HEAD), ((s * 0.056, 0.012, 1.835), 0.009, 0.009, HEAD), ((s * 0.060, 0.020, 1.866), 0.010, 0.010, HEAD), ((s * 0.061, 0.026, 1.880), 0.020, 0.020, HEAD), ((s * 0.061, 0.030, 1.886), 0.013, 0.013, HEAD)], 10)
        b.tube("skin", [((s * 0.092, -0.022, 1.655), 0.012, 0.026, HEAD), ((s * 0.125, -0.044, 1.690), 0.007, 0.024, HEAD), ((s * 0.140, -0.056, 1.722), 0.002, 0.006, HEAD)], 8)
    for i in range(7):
        a = i / 6
        p = Vector((0, 0.020 - 0.115 * a, 1.798 - 0.135 * a * a))
        b.tube("dark", [(p, 0.011, 0.014, HEAD), (p + Vector((0, -0.020 - 0.045 * a, 0.044 - 0.030 * a)), 0.002, 0.003, HEAD)], 6)
    puck = ((-0.150, 0.310, 1.130), (0.25, 0.92, 0.20), (-1, 0.2, 0.2))
    carry = stand(HIP_R, puck, "R", hunch=4, pole_r=OUT["pole_r"])
    def bounty_puck(w):       # hologram of a wanted face
        c = Vector((-0.128, 0.392, 1.185))
        b.cyl("steel", 0.040, 0.018, c, w, segs=18)
        b.cyl("black", 0.031, 0.022, c, w, segs=18)
        b.cyl("card", 0.030, 0.003, c + UP * 0.012, w, segs=18)
        b.ball("card", (0.022, 0.024, 0.030), c + UP * 0.095, w, segs=10, rings=7)
        b.ball("card", (0.042, 0.026, 0.020), c + UP * 0.048, w, segs=10, rings=6)
    held(b, arm, carry, "Hand.L", bounty_puck)
    finish(arm, b, "town_rodian", carry, talking(carry, {"gun": ((0.040, 0.370, 1.220), (-0.5, 0.8, 0.0), (0, -0.1, 1)), "head_rot": (10, 0, 12)}, {"gun": OPEN_R, "head_rot": (0, 0, -8)}, {"head_rot": (4, 8, -14)}), 0.26)


def build_gambler():
    """Corellian drifter: swept hair, stubble, black vest over a cream shirt, red trouser stripe, a hand of Sabacc cards."""
    m = {"vest": mat("GamblerCoat", (0.060, 0.062, 0.085), 0.75, 0, CLOTH), "shirt": mat("GamblerLinen", (0.80, 0.75, 0.64), 0.9), "trousers": mat("GamblerWeave", (0.050, 0.055, 0.095), 0.85), "red": mat("GamblerStripe", (0.62, 0.045, 0.03), 0.7), "leather": mat("GamblerLeather", (0.30, 0.20, 0.15), 0.5, 0, LEATHER), "skin": skin("gambler"),
         "steel": mat("GamblerSteel", (0.50, 0.50, 0.53), 0.3, 0.9)}
    arm, b = build_rig(), Body(m)
    torso(b, "trousers", "shirt", "shirt", "skin", 1.0, 0.95)
    arms(b, "shirt", "shirt", 1.02)
    legs(b, "trousers", "leather", "leather", "leather", 0.98, 1.0, 0.45)
    open_hands(b, arm, "skin", "R")
    fist(b, arm, "skin", "L")
    for s in (-1, 1):
        side = "R" if s > 0 else "L"
        b.tube("red", [((s * 0.206, 0.0, 0.900), 0.006, 0.015, {f"Thigh.{side}": 0.7, "Hips": 0.3}), ((s * 0.202, 0.004, 0.760), 0.006, 0.014, {f"Thigh.{side}": 1.0}), ((s * 0.186, 0.008, 0.600), 0.006, 0.013, {f"Thigh.{side}": 1.0}), ((s * 0.180, 0.010, 0.470), 0.006, 0.012, {f"Shin.{side}": 0.6, f"Thigh.{side}": 0.4})], 6)
        arm_plate(b, "shirt", side, 0.88, 0.99, 0.050, 0.044, "Forearm")
    collar(b, "shirt", 1.02, 1.455, 0.055, 80)
    b.box("skin", (0.040, 0.030, 0.100), (0, 0.112, 1.405), CHEST, (-14, 0, 0), 0.010, 1.7)
    jacket(b, "vest", 40, 1.00, 1.43, 1.0, 0.96)
    for s in (-1, 1):
        for z in (1.14, 1.27):
            b.box("vest", (0.075, 0.018, 0.075), (s * 0.110, 0.136, z), CHEST, (0, 0, s * -28), 0.006)
            b.box("vest", (0.079, 0.012, 0.022), (s * 0.112, 0.146, z + 0.030), CHEST, (0, 0, s * -28), 0.004)
    belt(b, "leather", "steel", r=0.98)
    # Low gun belt and holster
    b.tube("leather", [((0.010, 0.002, 0.925), 0.196, 0.150, HIPS), ((0.010, 0.002, 0.965), 0.192, 0.146, HIPS)], 26, lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry))
    b.box("leather", (0.038, 0.080, 0.200), (0.212, 0.016, 0.800), {"Thigh.R": 0.8, "Hips": 0.2}, (0, 4, 0), 0.010)
    b.box("steel", (0.022, 0.034, 0.080), (0.218, 0.000, 0.930), {"Thigh.R": 0.8, "Hips": 0.2}, (14, 4, 0), 0.006)
    leg_plate(b, "leather", "R", 0.720, 0.700, 0.093, 0.092, "Thigh")
    b.tube("steel", [((0.050, 0.100, 1.420), 0.002, 0.002, CHEST), ((0, 0.134, 1.360), 0.003, 0.003, CHEST), ((-0.050, 0.100, 1.420), 0.002, 0.002, CHEST)], 6)
    fan = ((-0.130, 0.290, 1.170), (0.35, 0.75, 0.55), (-0.3, -0.45, 0.85))
    carry = stand(HIP_R, fan, "R", chest_rot=(-2, 0, 4), hips_pos=(-0.02, 0, -0.006), pole_r=OUT["pole_r"], foot_r=(0.170, 0.05, 0.09))
    def cards(w):
        for i in range(5):
            a = (i - 2) * 13
            p = Vector((-0.098, 0.352, 1.215)) + Vector((math.sin(math.radians(a)) * 0.075, -0.0022 * i, math.cos(math.radians(a)) * 0.075))
            b.box("red", (0.050, 0.0018, 0.092), p + Vector((0, 0.0012, 0)), w, (0, a, 0), 0.0005)
            b.box("shirt", (0.047, 0.0018, 0.088), p - Vector((0, 0.0010, 0)), w, (0, a, 0), 0.0005)
    held(b, arm, carry, "Hand.L", cards)
    chin = ((0.070, 0.225, 1.440), (-0.30, -0.10, 0.95), (-0.2, -0.95, -0.1))
    finish(arm, b, "town_gambler", carry, talking(carry, {"gun": ((0.010, 0.340, 1.250), (-0.55, 0.45, 0.70), (0.2, -0.6, 0.7)), "head_rot": (12, 0, 10)}, {"gun": OPEN_R, "head_rot": (-3, 4, -8)}, {"head_rot": (8, 0, 8)}), 0.27)


def build_noble():
    """Terrace trader: round, richly dressed; tall felt hat, plum and gold robe with a wide collar, rings and chains."""
    m = {"robe": mat("NobleRobe", (0.36, 0.10, 0.30), 0.75, 0, CLOTH), "gold": mat("NobleGold", (0.78, 0.52, 0.16), 0.28, 0.9), "sash": mat("NobleSilk", (0.86, 0.50, 0.10), 0.55), "hat": mat("NobleFelt", (0.13, 0.035, 0.13), 0.85), "fur": mat("NobleFur", (0.80, 0.74, 0.62), 0.95), "skin": skin("noble"),
         "gem": mat("NobleGem", (0.03, 0.70, 0.42), glow=0.6)}
    arm, b = build_rig(), Body(m)
    torso(b, "robe", "robe", "robe", "skin", 1.10, 1.24)
    b.ball("robe", (0.205, 0.150, 0.205), (0, 0.072, 1.120), BELLY, segs=24, rings=14)
    arms(b, "robe", "robe", 1.16)
    for side, _ in SIDES:
        arm_plate(b, "robe", side, 0.55, 0.93, 0.064, 0.098, "Forearm", "gold")
    legs(b, "robe", "robe", "hat", "gold", 1.0, 1.0, 0.0)
    open_hands(b, arm, "skin")
    skirt(b, "robe", 1.09, 0.10, 1.30, 0.62, hem_mat="gold", fold=0.018, waves=10, r=(0.180, 0.164))
    # Gold front panel with buttons, silk sash, fur-trimmed shoulder collar, chains with a green stone
    skirt(b, "sash", 1.09, 0.13, 1.40, 0.62, arc(90, 34, thick=0.03), r=(0.180, 0.164))
    b.tube("sash", [((0, 0.012, 1.005), 0.250, 0.232, BELLY), ((0, 0.012, 1.012), 0.284, 0.266, BELLY), ((0, 0.018, 1.070), 0.266, 0.252, BELLY), ((0, 0.020, 1.120), 0.236, 0.226, BELLY)], 30)
    b.ball("gold", (0.044, 0.018, 0.036), (0, 0.268, 1.068), BELLY, segs=14, rings=8)
    b.ball("gem", (0.020, 0.012, 0.016), (0, 0.282, 1.068), BELLY, segs=10, rings=6)
    b.tube("hat", [((0, 0.004, 1.520), 0.094, 0.090, CHEST), ((0, 0.002, 1.488), 0.180, 0.140, CHEST), ((0, 0.004, 1.430), 0.258, 0.176, CHEST), ((0, 0.010, 1.370), 0.280, 0.188, CHEST)], 32, caps=False)
    b.tube("fur", [((0, 0.012, 1.386), 0.280, 0.188, CHEST), ((0, 0.012, 1.372), 0.294, 0.204, CHEST), ((0, 0.012, 1.346), 0.294, 0.204, CHEST), ((0, 0.012, 1.334), 0.276, 0.186, CHEST)], 40, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.018 * math.sin(a * 19)), math.sin(a) * ry * (1 + 0.018 * math.sin(a * 19))), caps=False)
    for r, drop in ((0.115, 0.115), (0.145, 0.175)):
        b.tube("gold", [((math.cos(t) * r, 0.110 + 0.090 * math.sin(-t) + (0.012 if r > 0.12 else 0), 1.485 - drop * math.sin(-t)), 0.006, 0.006, CHEST) for t in [-i * math.pi / 12 for i in range(13)]], 6, fwd=(0, 1, 0.3))
    b.cyl("gold", 0.034, 0.012, (0, 0.226, 1.300), CHEST, (82, 0, 0), 18)
    b.ball("gem", (0.019, 0.010, 0.019), (0, 0.234, 1.300), CHEST, segs=10, rings=6)
    for side, s in SIDES:
        rest = arm.data.bones[f"Hand.{side}"].matrix_local
        for z in (0.030, 0.010, -0.030):
            b.tube("gold", [(rest @ Vector((s * 0.003, 0.084, z)), 0.0120, 0.0120, {f"Hand.{side}": 1.0}), (rest @ Vector((s * 0.002, 0.092, z)), 0.0120, 0.0120, {f"Hand.{side}": 1.0})], 8)
    b.tube("hat", [((0, -0.004, 1.722), 0.106, 0.118, HEAD), ((0, -0.006, 1.790), 0.108, 0.118, HEAD), ((0.004, -0.012, 1.880), 0.118, 0.124, HEAD), ((0.010, -0.020, 1.930), 0.112, 0.118, HEAD), ((0.014, -0.026, 1.945), 0.060, 0.064, HEAD)], 28)
    b.tube("fur", [((0, -0.004, 1.712), 0.106, 0.118, HEAD), ((0, -0.004, 1.722), 0.120, 0.132, HEAD), ((0, -0.004, 1.746), 0.120, 0.132, HEAD), ((0, -0.004, 1.758), 0.106, 0.118, HEAD)], 30)
    b.ball("gem", (0.018, 0.012, 0.024), (0, 0.120, 1.800), HEAD, segs=10, rings=6)
    b.ball("gold", (0.026, 0.010, 0.032), (0, 0.116, 1.800), HEAD, segs=12, rings=8)
    clasp = stand(((0.045, 0.330, 1.110), (-0.70, 0.70, 0.05), (0, 0.1, 1)), ((-0.085, 0.300, 1.105), (0.80, 0.58, 0.0), (0, 0.1, 1)), "", foot_l=(-0.150, 0.02, 0.09), foot_r=(0.155, 0, 0.09), head_rot=(-4, 0, 3), pole_r=(0.9, -0.2, 1.0), pole_l=(-0.9, -0.2, 1.0))
    wide_r, wide_l = ((0.36, 0.34, 1.16), (0.45, 0.8, 0.3), (0.9, -0.3, 0.2)), ((-0.36, 0.32, 1.16), (-0.45, 0.8, 0.3), (-0.9, -0.3, 0.2))
    finish(arm, b, "town_noble", clasp, talking(clasp, {"gun": wide_r, "left": wide_l, "head_rot": (-6, 0, -4)}, {"head_rot": (2, 5, 6)}, {"gun": OPEN_R, "head_rot": (0, 0, -8)}), 0.18, 0.018)


# ---------------------------------------------------------------- working people

def build_farmer():
    """Moisture farmer: wide straw hat, bleached wrap clothes, neck cloth, belt of gauges and a long wrench over the shoulder."""
    m = {"wrap": mat("FarmerTunic", (0.84, 0.76, 0.62), 0.92, 0, CLOTH), "over": mat("FarmerWeave", (0.40, 0.30, 0.20), 0.92), "leather": mat("FarmerLeather", (0.50, 0.36, 0.25), 0.65, 0, LEATHER), "straw": mat("FarmerStraw", (0.60, 0.43, 0.20), 0.92), "scarf": mat("FarmerScarf", (0.16, 0.30, 0.44), 0.9), "skin": skin("farmer"),
         "steel": mat("FarmerSteel", (0.42, 0.42, 0.44), 0.4, 0.8), "gauge": mat("FarmerGauge", (0.20, 0.85, 0.45), glow=0.7)}
    arm, b = build_rig(), Body(m)
    torso(b, "wrap", "wrap", "wrap", "skin", 0.94, 0.94)
    arms(b, "wrap", "wrap", 1.0, "leather")
    legs(b, "wrap", "leather", "leather", "leather", 0.96, 1.18, 0.30)
    open_hands(b, arm, "skin", "L")
    fist(b, arm, "skin", "R")
    skirt(b, "wrap", 1.05, 0.60, 1.02, 0.75, arc(275, 344, 0.05, 9))
    for s in (-1, 1):         # crossed tunic front
        b.tube("over", [((s * 0.100, 0.085, 1.485), 0.022, 0.008, CHEST), ((s * 0.066, 0.140, 1.390), 0.026, 0.008, CHEST), ((0, 0.150, 1.260), 0.026, 0.008, CHEST), ((-s * 0.085, 0.124, 1.080), 0.024, 0.008, BELLY)], 8, fwd=(0, 1, 0.2))
    belt(b, "leather", "steel", [(-52, (0.060, 0.045, 0.080), "leather"), (150, (0.080, 0.045, 0.080), "leather")], r=0.98)
    for i, a in enumerate((38, 62)):
        r = math.radians(a)
        p = Vector((math.sin(r) * 0.195, math.cos(r) * 0.150, 1.020))
        b.cyl("steel", 0.030, 0.022, p, HIPS, (90, 0, -a), 16)
        b.cyl("gauge", 0.023, 0.006, p + Vector((math.sin(r), math.cos(r), 0)) * 0.011, HIPS, (90, 0, -a), 16)
    strap(b, "leather", -1, 1.00, 0.010)
    b.cyl("leather", 0.062, 0.044, (0.225, -0.030, 0.900), HIPS, (0, 90, 0), 20)      # round canteen
    b.cyl("scarf", 0.054, 0.048, (0.225, -0.030, 0.900), HIPS, (0, 90, 0), 20)
    b.cyl("steel", 0.014, 0.030, (0.225, -0.030, 0.974), HIPS, segs=10)
    b.tube("scarf", [((0, 0.006, 1.462), 0.120, 0.112, CHEST), ((0, 0.010, 1.500), 0.108, 0.106, CHEST), ((0, 0.012, 1.535), 0.082, 0.082, {"Head": 0.5, "Chest": 0.5})], 24, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.04 * math.sin(a * 7)), math.sin(a) * ry * (1 + 0.04 * math.sin(a * 7)) + 0.02 * max(0, math.sin(a)) ** 5))
    cone = [(1.708, 0.095, 0.108), (1.690, 0.200, 0.208), (1.676, 0.272, 0.280), (1.684, 0.274, 0.282), (1.715, 0.200, 0.210), (1.752, 0.120, 0.132), (1.800, 0.100, 0.110), (1.838, 0.070, 0.078), (1.848, 0.016, 0.018)]
    b.tube("straw", [((0, 0.000, z), rx, ry, HEAD) for z, rx, ry in cone], 34, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.010 * math.sin(a * 17)), math.sin(a) * ry * (1 + 0.010 * math.sin(a * 17))))
    b.tube("scarf", [((0, 0, 1.752), 0.123, 0.135, HEAD), ((0, 0, 1.778), 0.112, 0.123, HEAD)], 26)
    grip = ((0.215, 0.250, 1.235), (0.05, 0.45, 0.90), (0.0, -0.88, 0.48))
    carry = stand(grip, REST_L, "L", pole_r=(0.75, -0.2, 0.85))
    def wrench(w):            # long-handled valve wrench on the shoulder
        a, d = Vector((0.215, 0.280, 1.290)), Vector((0.02, -0.88, 0.48)).normalized()
        b.tube("steel", [(a - d * 0.16, 0.013, 0.013, w), (a + d * 0.58, 0.013, 0.013, w)], 10)
        b.tube("leather", [(a - d * 0.17, 0.017, 0.017, w), (a + d * 0.08, 0.017, 0.017, w)], 10)
        e = a + d * 0.62
        b.cyl("steel", 0.050, 0.026, e, w, (0, 90, 0), 18)
        b.cyl("leather", 0.024, 0.030, e, w, (0, 90, 0), 14)
        for t in (-0.030, 0.030):
            b.box("steel", (0.024, 0.080, 0.022), e + d * 0.060 + Vector((0, 0.48, 0.88)) * t, w, (-28, 0, 0), 0.004)
    held(b, arm, carry, "Hand.R", wrench)
    finish(arm, b, "town_farmer", carry, talking(carry, {"left": OPEN_L, "head_rot": (-4, 0, 6)}, {"left": ((-0.34, 0.28, 1.05), (-0.4, 0.8, -0.2), (-0.8, 0, 0.6)), "head_rot": (6, 0, 14)}, {"head_rot": (0, 5, -4)}), 0.24)


def build_mechanic():
    """Mechanic: orange overalls with the top tied around the waist, tank top, goggles, messy bun, grease and a hydrospanner."""
    m = {"overall": mat("MechCloth", (0.78, 0.30, 0.06), 0.88, 0, CLOTH), "top": mat("MechShirt", (0.24, 0.25, 0.27), 0.9), "leather": mat("MechLeather", (0.32, 0.22, 0.16), 0.6, 0, LEATHER), "skin": skin("mechanic"), "grease": mat("MechGrease", (0.050, 0.040, 0.036), 0.5), "steel": mat("MechSteel", (0.48, 0.49, 0.51), 0.32, 0.88),
         "lens": mat("MechLens", (0.05, 0.30, 0.38), 0.08, 0.4), "lamp": mat("MechLamp", (0.20, 0.75, 1.0), glow=1.2)}
    arm, b = build_rig(), Body(m)
    torso(b, "overall", "top", "top", "skin", 0.90, 0.92)
    b.ball("top", (0.138, 0.062, 0.064), (0, 0.084, 1.322), CHEST, segs=20, rings=12)
    b.tube("skin", [((0, 0.000, 1.418), 0.186, 0.114, CHEST), ((0, -0.002, 1.452), 0.152, 0.100, CHEST), ((0, 0.000, 1.505), 0.066, 0.064, {"Chest": 0.6, "Head": 0.4})], 24)
    for s in (-1, 1):
        b.tube("top", [((s * 0.092, 0.122, 1.390), 0.026, 0.008, CHEST), ((s * 0.108, 0.076, 1.458), 0.024, 0.008, CHEST), ((s * 0.108, 0.000, 1.482), 0.024, 0.008, CHEST), ((s * 0.100, -0.088, 1.430), 0.024, 0.008, CHEST), ((s * 0.094, -0.112, 1.360), 0.022, 0.006, CHEST)], 8, fwd=(0, 1, 0.5))
    arms(b, "skin", "skin", 0.88)
    legs(b, "overall", "overall", "leather", "grease", 0.98, 1.20, 0.24)
    fist(b, arm, "leather", "R", "skin")
    open_hands(b, arm, "skin", "L")
    arm_plate(b, "leather", "L", 0.72, 0.96, 0.046, 0.044, "Forearm", "steel")
    arm_plate(b, "leather", "R", 0.86, 0.99, 0.046, 0.050, "Forearm")
    # Sleeves knotted in front, tool belt with real tools
    b.tube("overall", [((0, 0.002, 1.005), 0.184, 0.142, HIPS), ((0, 0.002, 1.035), 0.194, 0.152, HIPS), ((0, 0.002, 1.075), 0.176, 0.136, BELLY)], 28, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.025 * math.sin(a * 11)), math.sin(a) * ry * (1 + 0.025 * math.sin(a * 11))))
    b.ball("overall", (0.040, 0.030, 0.034), (0.010, 0.156, 1.035), HIPS, segs=12, rings=8)
    for s, l in ((-1, 0.27), (1, 0.32)):
        b.tube("overall", [((0.010 + s * 0.015, 0.160, 1.025), 0.024, 0.016, HIPS), ((0.010 + s * 0.050, 0.176, 1.025 - l * 0.5), 0.032, 0.018, {"Hips": 0.7, f"Thigh.{'R' if s > 0 else 'L'}": 0.3}), ((0.010 + s * 0.062, 0.172, 1.025 - l), 0.030, 0.014, {"Hips": 0.5, f"Thigh.{'R' if s > 0 else 'L'}": 0.5})], 10)
    b.tube("leather", [((0, 0.002, 0.948), 0.194, 0.148, HIPS), ((0, 0.002, 0.988), 0.190, 0.146, HIPS)], 26)
    for a, l, c in ((52, 0.13, "steel"), (66, 0.10, "leather"), (80, 0.15, "steel"), (-60, 0.12, "steel"), (-78, 0.09, "leather")):
        r = math.radians(a)
        b.cyl(c, 0.010, l, (math.sin(r) * 0.206, math.cos(r) * 0.160, 0.965), HIPS, segs=8)
    b.box("leather", (0.040, 0.110, 0.110), (0.205, 0.040, 0.905), HIPS, (0, 0, -8), 0.012)
    b.box("leather", (0.040, 0.100, 0.100), (-0.205, 0.040, 0.910), HIPS, (0, 0, 8), 0.012)
    for side, s in SIDES:
        b.ball("leather", (0.062, 0.036, 0.074), (s * 0.114, 0.062, 0.500), {f"Shin.{side}": 0.5, f"Thigh.{side}": 0.5}, segs=12, rings=8)
    goggles(b, "steel", "lens", "leather", 1.748, 0.112, 70)
    spin = ((0.170, 0.300, 1.090), (-0.35, 0.85, 0.15), (-0.55, 0.15, 0.82))
    carry = stand(spin, HIP_L, "L", chest_rot=(0, -2, 5), hips_pos=(-0.015, 0, -0.004), pole_l=OUT["pole_l"])
    def spanner(w):
        a, d = Vector((0.142, 0.352, 1.140)), Vector((-0.55, 0.15, 0.82)).normalized()
        b.tube("steel", [(a - d * 0.09, 0.013, 0.013, w), (a + d * 0.13, 0.013, 0.013, w), (a + d * 0.14, 0.022, 0.022, w), (a + d * 0.20, 0.022, 0.022, w), (a + d * 0.21, 0.012, 0.012, w), (a + d * 0.245, 0.012, 0.012, w)], 12)
        b.tube("leather", [(a - d * 0.10, 0.0165, 0.0165, w), (a + d * 0.05, 0.0165, 0.0165, w)], 12)
        b.tube("lamp", [(a + d * 0.165, 0.0235, 0.0235, w), (a + d * 0.178, 0.0235, 0.0235, w)], 12)
        for s in (-1, 1):
            b.tube("steel", [(a + d * 0.235 + Vector((0, s * 0.008, 0)), 0.007, 0.007, w), (a + d * 0.262 + Vector((0, s * 0.022, 0)), 0.007, 0.007, w), (a + d * 0.290 + Vector((0, s * 0.016, 0)), 0.005, 0.005, w)], 6)
    held(b, arm, carry, "Hand.R", spanner)
    finish(arm, b, "town_mechanic", carry, talking(carry, {"gun": ((0.25, 0.37, 1.20), (0.15, 0.9, 0.2), (-0.4, -0.1, 0.9)), "head_rot": (-3, 0, -8)}, {"left": OPEN_L, "head_rot": (2, 0, 10)}, {"gun": ((0.21, 0.33, 1.27), (-0.1, 0.8, 0.5), (-0.5, -0.4, 0.8)), "head_rot": (4, 6, -4)}), 0.27)


def build_foreman():
    """Drydock foreman: yellow hard hat with headset, reflective vest over a barrel chest, clipboard datapad, loud pointing."""
    m = {"shirt": mat("ForemanTunic", (0.20, 0.27, 0.36), 0.88, 0, CLOTH), "vest": mat("ForemanVest", (0.95, 0.36, 0.03), 0.75), "band": mat("ForemanBand", (0.80, 0.84, 0.70), 0.30, 0.2), "leather": mat("ForemanLeather", (0.36, 0.26, 0.18), 0.62, 0, LEATHER), "hat": mat("ForemanHat", (0.92, 0.62, 0.04), 0.35), "black": mat("ForemanBlack", (0.030, 0.030, 0.034), 0.6), "skin": skin("foreman"),
         "screen": mat("ForemanScreen", (1.0, 0.55, 0.10), glow=0.9)}
    arm, b = build_rig(), Body(m)
    torso(b, "black", "shirt", "shirt", "skin", 1.14, 1.12)
    b.ball("shirt", (0.172, 0.112, 0.160), (0, 0.062, 1.110), BELLY, segs=20, rings=12)
    arms(b, "shirt", "shirt", 1.20, "leather")
    legs(b, "black", "black", "leather", "black", 1.12, 1.10, 0.24)
    open_hands(b, arm, "leather", "R")
    fist(b, arm, "leather", "L")
    jacket(b, "vest", 30, 1.00, 1.475, 1.15, 1.13)
    for z, rx, ry, w in ((1.075, 0.236, 0.186, BELLY), (1.205, 0.232, 0.178, {"Hips": 0.2, "Chest": 0.8})):
        b.tube("band", [((0, 0.006, z), rx * 0.955, ry * 0.94, w), ((0, 0.006, z + 0.042), rx * 0.955, ry * 0.94, w)], 44, arc(270, 326, thick=0.04), caps=False)
    for s in (-1, 1):
        b.tube("band", [((s * 0.112, 0.160, 1.250), 0.020, 0.007, CHEST), ((s * 0.118, 0.156, 1.380), 0.020, 0.007, CHEST), ((s * 0.125, 0.080, 1.478), 0.020, 0.007, CHEST), ((s * 0.122, -0.060, 1.480), 0.020, 0.007, CHEST), ((s * 0.115, -0.148, 1.380), 0.020, 0.007, CHEST), ((s * 0.110, -0.156, 1.250), 0.020, 0.007, CHEST)], 8, fwd=(0, 1, 0.4))
    belt(b, "leather", "band", [(60, (0.060, 0.050, 0.090), "leather"), (-100, (0.050, 0.050, 0.130), "black")], 0.985, 1.12)
    for side, s in SIDES:
        b.box("black", (0.100, 0.040, 0.120), (s * 0.114, 0.082, 0.500), {f"Shin.{side}": 0.5, f"Thigh.{side}": 0.5}, (4, 0, 0), 0.016, 0.9)
    b.tube("skin", [((0, 0.000, 1.450), 0.090, 0.084, CHEST), ((0, 0.006, 1.520), 0.076, 0.074, {"Head": 0.6, "Chest": 0.4}), ((0, 0.012, 1.560), 0.072, 0.078, HEAD)], 20)
    # Hard hat with ridges, brim, lamp, and an ear set with a microphone
    E.skull(b, "hat", 1.715, 1.06, 1.02, 1.850, 0.000)
    b.tube("hat", [((0, 0.004, 1.712), 0.118, 0.134, HEAD), ((0, 0.004, 1.716), 0.134, 0.150, HEAD), ((0, 0.004, 1.724), 0.134, 0.150, HEAD), ((0, 0.004, 1.732), 0.118, 0.134, HEAD)], 30, lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1 + 0.16 * max(0, math.sin(a)) ** 2)))
    for x in (-0.042, 0, 0.042):
        b.tube("hat", [((x, y, z - abs(x) * 0.20), 0.011, 0.010, HEAD) for y, z in ((0.098, 1.812), (0.066, 1.836), (0.020, 1.853), (-0.040, 1.848), (-0.095, 1.812), (-0.122, 1.760))], 8, fwd=(1, 0, 0))
    b.box("band", (0.050, 0.030, 0.034), (0, 0.140, 1.762), HEAD, (-16, 0, 0), 0.006)
    b.cyl("screen", 0.013, 0.010, (0, 0.157, 1.766), HEAD, (74, 0, 0), 12)
    b.cyl("black", 0.034, 0.030, (0.104, 0.002, 1.650), HEAD, (0, 90, 0), 16)
    b.tube("black", [((0.112, 0.012, 1.640), 0.005, 0.005, HEAD), ((0.100, 0.080, 1.600), 0.004, 0.004, HEAD), ((0.052, 0.122, 1.586), 0.004, 0.004, HEAD)], 6)
    b.ball("black", (0.011, 0.009, 0.009), (0.046, 0.124, 1.586), HEAD, segs=8, rings=6)
    board = ((-0.120, 0.270, 1.090), (0.60, 0.75, 0.25), (-0.65, 0.35, 0.65))
    carry = stand(HIP_R, board, "R", chest_rot=(-3, 0, 0), foot_l=(-0.175, 0.02, 0.09), foot_r=(0.180, 0, 0.09), pole_r=OUT["pole_r"], pole_l=(-0.85, -0.2, 1.0))
    def clipboard(w):
        c = Vector((-0.050, 0.345, 1.165))
        b.box("black", (0.190, 0.240, 0.012), c, w, (30, -10, -8), 0.004)
        b.box("screen", (0.155, 0.090, 0.004), c + Vector((-0.002, 0.030, 0.026)), w, (30, -10, -8), 0.001)
        b.box("band", (0.155, 0.085, 0.004), c + Vector((0.006, -0.052, -0.022)), w, (30, -10, -8), 0.001)
    held(b, arm, carry, "Hand.L", clipboard)
    point = ((0.30, 0.44, 1.38), (0.25, 0.95, 0.15), (-0.2, -0.1, 1))
    finish(arm, b, "town_foreman", carry, talking(carry, {"gun": point, "head_rot": (0, 0, -20), "chest_rot": (0, 0, -8)}, {"head_rot": (16, 0, 10)}, {"gun": ((0.28, 0.36, 1.14), (0.1, 0.9, -0.1), (1, 0, 0.3)), "head_rot": (0, 0, 0)}), 0.24, 0.032)


def build_smith():
    """Forge hand: bare massive arms, scorched leather apron, raised welding mask, soot, tongs-and-hammer belt."""
    m = {"apron": mat("SmithLeather", (0.40, 0.25, 0.16), 0.55, 0, LEATHER), "shirt": mat("SmithTunic", (0.32, 0.29, 0.28), 0.9, 0, CLOTH), "iron": mat("SmithIron", (0.13, 0.13, 0.145), 0.38, 0.85), "glove": mat("SmithGlove", (0.52, 0.30, 0.11), 0.8), "skin": skin("smith"), "soot": mat("SmithSoot", (0.045, 0.035, 0.032), 0.8),
         "hot": mat("SmithEmber", (1.0, 0.28, 0.03), glow=1.6), "glass": mat("SmithGlass", (0.02, 0.10, 0.05), 0.06, 0.5)}
    arm, b = build_rig(), Body(m)
    torso(b, "shirt", "shirt", "shirt", "skin", 1.12, 1.02)
    arms(b, "skin", "skin", 1.34)
    for side, s in SIDES:
        b.ball("skin", (0.092, 0.094, 0.082), (s * 0.232, 0, 1.404), {f"UpperArm.{side}": 0.8, "Chest": 0.2}, (0, s * 20, 0), 16, 10)
        b.ball("skin", (0.078, 0.066, 0.066), (s * 0.345, 0.014, 1.362), {f"UpperArm.{side}": 1.0}, (0, s * 20, 0), 14, 10)
        arm_plate(b, "glove", side, 0.66, 0.99, 0.076, 0.060, "Forearm")
        arm_plate(b, "iron", side, 0.72, 0.76, 0.074, 0.073, "Forearm")
        b.ball("soot", (0.030, 0.012, 0.018), (s * 0.350, 0.074, 1.378), {f"UpperArm.{side}": 1.0}, segs=8, rings=5)
    legs(b, "shirt", "shirt", "soot", "iron", 1.10, 1.08, 0.30)
    fist(b, arm, "glove", "R")
    open_hands(b, arm, "glove", "L")
    b.tube("apron", [((0, 0.008, 1.020), 0.206, 0.160, BELLY), ((0, 0.008, 1.120), 0.196, 0.152, BELLY), ((0, 0.010, 1.250), 0.206, 0.156, CHEST), ((0, 0.010, 1.390), 0.226, 0.156, CHEST)], 34, arc(90, 126, thick=0.06), caps=False)
    skirt(b, "apron", 1.06, 0.34, 1.16, 0.42, arc(90, 190, 0.015, 4, 0.05))
    for s in (-1, 1):
        b.tube("apron", [((s * 0.120, 0.146, 1.380), 0.018, 0.007, CHEST), ((s * 0.128, 0.080, 1.470), 0.018, 0.007, CHEST), ((s * 0.080, -0.070, 1.480), 0.018, 0.007, CHEST), ((-s * 0.060, -0.135, 1.320), 0.018, 0.007, CHEST), ((-s * 0.170, -0.080, 1.070), 0.018, 0.007, BELLY)], 8, fwd=(0, 1, 0.4))
        b.cyl("iron", 0.015, 0.012, (s * 0.118, 0.158, 1.372), CHEST, (84, 0, 0), 12)
    b.box("soot", (0.150, 0.012, 0.100), (-0.010, 0.158, 1.265), CHEST, (0, 0, 0), 0.004)
    belt(b, "soot", "iron", r=1.13)
    b.tube("iron", [((-0.225, 0.050, 1.040), 0.008, 0.008, HIPS), ((-0.232, 0.055, 0.860), 0.007, 0.007, HIPS), ((-0.226, 0.090, 0.760), 0.006, 0.006, HIPS)], 8)
    b.tube("iron", [((-0.225, 0.020, 1.040), 0.008, 0.008, HIPS), ((-0.232, 0.050, 0.860), 0.007, 0.007, HIPS), ((-0.226, 0.010, 0.760), 0.006, 0.006, HIPS)], 8)
    b.tube("skin", [((0, 0.000, 1.450), 0.098, 0.088, CHEST), ((0, 0.006, 1.520), 0.080, 0.078, {"Head": 0.6, "Chest": 0.4}), ((0, 0.012, 1.560), 0.074, 0.080, HEAD)], 20)
    # Welding mask pushed up on top of the head
    b.tube("apron", [((0, -0.004, 1.712), 0.098, 0.110, HEAD), ((0, -0.004, 1.738), 0.097, 0.109, HEAD)], 24)
    n = len(b.vw)
    b.tube("iron", [((0, 0.000, 1.500), 0.060, 0.080, HEAD), ((0, 0.000, 1.530), 0.088, 0.106, HEAD), ((0, 0.000, 1.640), 0.108, 0.126, HEAD), ((0, 0.000, 1.730), 0.106, 0.122, HEAD), ((0, 0.000, 1.745), 0.094, 0.108, HEAD)], 26, arc(90, 190, thick=0.10), caps=False)
    b.box("soot", (0.128, 0.026, 0.062), (0, 0.122, 1.650), HEAD, bevel=0.006)
    b.box("glass", (0.108, 0.010, 0.044), (0, 0.137, 1.650), HEAD, bevel=0.002)
    turn = E.cast._eq(82, 0, 0).to_matrix()
    for v, _ in b.vw[n:]:
        v.co = Vector((0, 0.000, 1.715)) + turn @ (v.co - Vector((0, 0.000, 1.715))) + Vector((0, 0.028, 0.000))
    for s in (-1, 1):
        b.cyl("iron", 0.022, 0.016, (s * 0.104, 0.004, 1.722), HEAD, (0, 90, 0), 14)
    hammer_r = ((0.270, 0.180, 0.960), (0.0, 0.75, -0.65), (0.0, 0.62, 0.78))
    carry = stand(hammer_r, HIP_L, "L", chest_rot=(4, 0, 0), foot_l=(-0.165, 0.03, 0.09), foot_r=(0.170, -0.02, 0.09), pole_l=OUT["pole_l"])
    def hammer(w):
        a, d = Vector((0.270, 0.205, 0.937)), Vector((0.0, 0.62, 0.78)).normalized()
        b.tube("apron", [(a - d * 0.10, 0.014, 0.014, w), (a + d * 0.24, 0.013, 0.013, w)], 10)
        b.box("iron", (0.066, 0.150, 0.066), a + d * 0.265, w, (-38, 0, 0), 0.010)
        b.box("hot", (0.058, 0.010, 0.058), a + d * 0.265 + Vector((0, 0.788, -0.616)) * 0.074, w, (-38, 0, 0), 0.003)
    held(b, arm, carry, "Hand.R", hammer)
    finish(arm, b, "town_smith", carry, talking(carry, {"gun": ((0.26, 0.36, 1.12), (0.1, 0.95, 0.0), (0, 0.1, 1)), "head_rot": (-3, 0, -6)}, {"left": OPEN_L, "head_rot": (4, 0, 8)}, {"head_rot": (0, 6, 2)}), 0.24, 0.034)


def build_pilot():
    """Stranded pilot: worn orange flight suit, white chest box, life-support hose, cropped hair, helmet under the arm."""
    m = {"suit": mat("PilotCloth", (0.86, 0.32, 0.07), 0.88, 0, CLOTH), "vest": mat("PilotVest", (0.70, 0.69, 0.64), 0.6), "grey": mat("PilotGrey", (0.19, 0.20, 0.22), 0.55, 0.2), "black": mat("PilotBlack", (0.025, 0.024, 0.026), 0.4), "red": mat("PilotRed", (0.62, 0.05, 0.03), 0.4), "skin": skin("pilot"),
         "visor": mat("PilotVisor", (0.75, 0.40, 0.04), 0.08, 0.5), "light": mat("PilotLight", (0.20, 0.95, 0.45), glow=1.2)}
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "suit", "suit", "skin", 0.95, 0.98)
    arms(b, "suit", "suit", 1.0, "grey")
    legs(b, "suit", "suit", "black", "black", 0.98, 1.10, 0.36)
    open_hands(b, arm, "black", "R")
    fist(b, arm, "black", "L")
    b.tube("vest", [((0, 0.004, 1.200), 0.186, 0.140, CHEST), ((0, 0.006, 1.320), 0.210, 0.152, CHEST), ((0, 0.004, 1.420), 0.206, 0.138, CHEST), ((0, 0.000, 1.470), 0.130, 0.106, CHEST)], 30, caps=False)
    b.box("grey", (0.190, 0.050, 0.110), (0, 0.170, 1.290), CHEST, (-3, 0, 0), 0.010)
    for i in range(4):
        b.box("light" if i == 1 else ("red" if i == 2 else "vest"), (0.024, 0.012, 0.018), (-0.060 + i * 0.040, 0.198, 1.312), CHEST, (-3, 0, 0), 0.003)
    b.box("black", (0.140, 0.010, 0.030), (0, 0.197, 1.268), CHEST, (-3, 0, 0), 0.003)
    b.tube("black", [((0.095, 0.180, 1.280), 0.013, 0.013, CHEST), ((0.165, 0.185, 1.200), 0.013, 0.013, CHEST), ((0.200, 0.100, 1.100), 0.013, 0.013, BELLY), ((0.190, -0.010, 1.050), 0.013, 0.013, HIPS)], 10, fwd=(0, 0.3, 1))
    for s in (-1, 1):
        side = "R" if s > 0 else "L"
        b.tube("grey", [((s * 0.120, 0.146, 1.400), 0.020, 0.007, CHEST), ((s * 0.125, 0.076, 1.472), 0.020, 0.007, CHEST), ((s * 0.120, -0.060, 1.476), 0.020, 0.007, CHEST), ((s * 0.112, -0.140, 1.380), 0.020, 0.007, CHEST)], 8, fwd=(0, 1, 0.4))
        for z in (0.86, 0.66):
            leg_plate(b, "grey", side, z + 0.014, z - 0.014, 0.100 if z > 0.8 else 0.084, 0.099 if z > 0.8 else 0.083, "Thigh")
        b.box("suit", (0.030, 0.100, 0.130), (s * 0.196, 0.010, 0.745), {f"Thigh.{side}": 1.0}, (0, s * 4, 0), 0.010)
        b.box("red", (0.006, 0.060, 0.050), (s * 0.282, 0.0, 1.402), {f"UpperArm.{side}": 1.0}, (0, s * 20, 0), 0.002)
    for i in range(3):       # signal flares on the shin
        b.cyl("red" if i % 2 else "vest", 0.009, 0.100, (-0.112 + (i - 1) * 0.024, 0.074, 0.300), {"Shin.L": 1.0}, segs=8)
    belt(b, "grey", "vest", [(-55, (0.050, 0.040, 0.060), "grey"), (110, (0.060, 0.040, 0.070), "grey")], r=0.99)
    b.tube("suit", [((0, 0.000, 1.472), 0.092, 0.086, CHEST), ((0, -0.002, 1.520), 0.084, 0.082, {"Chest": 0.6, "Head": 0.4}), ((0, -0.004, 1.532), 0.074, 0.072, {"Chest": 0.6, "Head": 0.4})], 24, caps=False)
    b.box("vest", (0.038, 0.007, 0.014), (0.038, 0.105, 1.708), HEAD, (-8, 16, -14), 0.002)      # plaster over a cut
    hug = ((-0.215, 0.235, 1.030), (0.75, 0.55, -0.10), (0, 0.15, 1))
    carry = stand(REST_R, hug, "R", pole_l=(-0.95, -0.25, 1.05))
    def helmet(w):
        c = Vector((-0.300, 0.150, 1.120))
        b.ball("vest", (0.112, 0.128, 0.118), c, w, (0, 0, -20), 22, 14, lambda v: v.z > -0.75)
        b.ball("red", (0.030, 0.1305, 0.1205), c, w, (0, 0, -20), 14, 14, lambda v: v.z > 0.1)
        b.ball("visor", (0.098, 0.060, 0.050), c + Vector((0.024, 0.078, -0.010)), w, (0, 0, -20), 18, 10)
        for s in (-1, 1):
            b.cyl("grey", 0.040, 0.026, c + Vector((s * 0.104, s * -0.038, -0.030)), w, (0, 90, -20), 16)
        b.tube("black", [(c + Vector((0, 0, -0.088)), 0.080, 0.092, w), (c + Vector((0, 0, -0.100)), 0.078, 0.090, w)], 22)
    held(b, arm, carry, "Forearm.L", helmet)
    finish(arm, b, "town_pilot", carry, talking(carry, *[{k: v for k, v in s.items() if k != "left"} for s in CHAT]), 0.27)


def build_courier():
    """Courier: young Zabrak with horns and face tattoos, bright cropped jacket, parcel frame on the back, running shoes."""
    m = {"jacket": mat("CourierCoat", (0.95, 0.66, 0.10), 0.75, 0, CLOTH), "shirt": mat("CourierShirt", (0.10, 0.11, 0.14), 0.88), "trousers": mat("CourierWeave", (0.23, 0.26, 0.30), 0.9), "leather": mat("CourierLeather", (0.48, 0.32, 0.22), 0.6, 0, LEATHER), "white": mat("CourierWhite", (0.84, 0.82, 0.76), 0.5), "skin": skin("courier"), "ink": mat("CourierInk", (0.10, 0.045, 0.035), 0.6),
         "horn": mat("CourierHorn", (0.62, 0.53, 0.38), 0.6), "tag": mat("CourierTag", (0.10, 0.80, 0.95), glow=1.0)}
    arm, b = build_rig(), Body(m)
    torso(b, "trousers", "shirt", "shirt", "skin", 0.90, 0.88)
    arms(b, "jacket", "jacket", 0.96, "shirt")
    legs(b, "trousers", "trousers", "white", "ink", 0.90, 0.98, 0.14)
    fist(b, arm, "skin", "RL")
    jacket(b, "jacket", 52, 1.08, 1.475, 1.0)
    collar(b, "jacket", 1.10, h=0.070, gap=70)
    for side, s in SIDES:
        arm_plate(b, "shirt", side, 0.24, 0.30, 0.066, 0.065, "UpperArm")
        arm_plate(b, "white", side, 0.33, 0.35, 0.066, 0.065, "UpperArm")
        leg_plate(b, "leather", side, 0.36, 0.17, 0.076, 0.064, "Shin")
    belt(b, "leather", "white", [(55, (0.050, 0.040, 0.070), "leather")], r=0.94)
    # Pack frame with strapped parcels and a glowing address tag
    for x in (-0.110, 0.110):
        b.tube("trousers", [((x, -0.150, 1.020), 0.010, 0.010, CHEST), ((x, -0.160, 1.520), 0.010, 0.010, CHEST), ((x, -0.200, 1.600), 0.010, 0.010, CHEST)], 8)
        b.tube("leather", [((x, -0.135, 1.420), 0.020, 0.007, CHEST), ((x, 0.000, 1.488), 0.020, 0.007, CHEST), ((x * 1.05, 0.130, 1.400), 0.020, 0.007, CHEST), ((x * 1.25, 0.120, 1.200), 0.018, 0.007, CHEST), ((x * 1.4, -0.050, 1.100), 0.016, 0.007, CHEST)], 8, fwd=(0, 1, 0.4))
    b.box("leather", (0.300, 0.170, 0.200), (0, -0.250, 1.130), CHEST, bevel=0.008)
    b.box("white", (0.260, 0.160, 0.150), (0.012, -0.246, 1.308), CHEST, (0, 0, 4), 0.010)
    b.box("jacket", (0.220, 0.140, 0.110), (-0.010, -0.242, 1.440), CHEST, (0, 0, -6), 0.008)
    b.cyl("white", 0.036, 0.330, (0, -0.236, 1.534), CHEST, (0, 90, 0), 14)
    for x in (-0.070, 0.070):
        b.box("ink", (0.018, 0.182, 0.480), (x, -0.250, 1.270), CHEST, bevel=0.004)
    b.box("tag", (0.060, 0.006, 0.040), (0.012, -0.345, 1.310), CHEST, bevel=0.002)
    for x, y, z, l in ((0, 0.092, 1.738, 0.026), (0.042, 0.080, 1.748, 0.030), (-0.042, 0.080, 1.748, 0.030), (0.068, 0.036, 1.762, 0.034), (-0.068, 0.036, 1.762, 0.034), (0.024, 0.036, 1.782, 0.028), (-0.024, 0.036, 1.782, 0.028), (0.064, -0.030, 1.766, 0.032), (-0.064, -0.030, 1.766, 0.032), (0, -0.040, 1.788, 0.028)):
        d = (Vector((x, y * 0.7, (z - 1.690)))).normalized()
        p = Vector((x, y, z))
        b.tube("horn", [(p - d * 0.010, 0.0115, 0.0115, HEAD), (p + d * l * 0.5, 0.008, 0.008, HEAD), (p + d * l + Vector((0, -0.004, 0.004)), 0.0012, 0.0012, HEAD)], 8)
    grab_r, grab_l = ((0.125, 0.185, 1.250), (-0.35, 0.25, 0.90), (-0.9, 0.1, -0.35)), ((-0.128, 0.170, 1.235), (0.35, 0.25, 0.90), (0.9, 0.1, -0.35))    # thumbs in the pack straps
    carry = stand(grab_r, grab_l, "", chest_rot=(5, 0, 0))
    finish(arm, b, "town_courier", carry, talking(carry, {"gun": OPEN_R, "head_rot": (-2, 0, -8)}, {"head_rot": (0, 5, 6)}, {"left": OPEN_L, "head_rot": (0, 0, 10)}), 0.32, 0.034)


def build_ranger():
    """Lookout: sand-green hooded cloak, face wrap, long rifle on the back, macrobinoculars in the hand."""
    m = {"cloak": mat("RangerPoncho", (0.36, 0.40, 0.25), 0.92, 0, CLOTH), "shirt": mat("RangerWeave", (0.30, 0.24, 0.17), 0.9), "wrap": mat("RangerWrap", (0.74, 0.62, 0.42), 0.92), "leather": mat("RangerLeather", (0.40, 0.28, 0.20), 0.62, 0, LEATHER), "skin": skin("ranger"), "steel": mat("RangerSteel", (0.16, 0.165, 0.18), 0.4, 0.75), "wood": mat("RangerWood", (0.24, 0.11, 0.045), 0.55),
         "lens": mat("RangerLens", (0.95, 0.35, 0.05), glow=0.7)}
    arm, b = build_rig(), Body(m)
    torso(b, "shirt", "shirt", "shirt", "wrap", 0.96, 0.94)
    arms(b, "shirt", "wrap", 0.96, "leather")
    legs(b, "shirt", "leather", "leather", "steel", 0.95, 1.08, 0.40)
    fist(b, arm, "leather", "RL", "skin")
    belt(b, "leather", "steel", [(-50, (0.060, 0.045, 0.080), "leather"), (50, (0.060, 0.045, 0.080), "leather"), (0, (0.001, 0.001, 0.001), "leather")], r=0.98)
    skirt(b, "shirt", 1.03, 0.66, 1.02, 0.5, arc(270, 300, 0.04, 6))
    for side, s in SIDES:
        for i in range(4):
            arm_plate(b, "wrap", side, 0.60 + i * 0.09, 0.68 + i * 0.09, 0.056 - i * 0.004, 0.053 - i * 0.004, "Forearm")
    cape(b, "cloak", 1.490, 0.42, 1.02, 0.14, 9)
    b.tube("cloak", [((0, 0.002, 1.520), 0.120, 0.112, CHEST), ((0, 0.002, 1.470), 0.200, 0.156, CHEST), ((0, 0.000, 1.390), 0.246, 0.180, CHEST), ((0, -0.004, 1.290), 0.262, 0.190, CHEST), ((0, -0.006, 1.230), 0.266, 0.194, CHEST)], 40, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.035 * math.sin(a * 8)), math.sin(a) * ry * (1 + 0.035 * math.sin(a * 8))), caps=False)
    hood(b, "cloak", 1.05, 0.55, 0.02)
    b.tube("wrap", [((0, 0.008, 1.470), 0.110, 0.108, CHEST), ((0, 0.012, 1.530), 0.092, 0.098, {"Head": 0.5, "Chest": 0.5}), ((0, 0.016, 1.575), 0.082, 0.100, HEAD), ((0, 0.016, 1.622), 0.090, 0.108, HEAD), ((0, 0.016, 1.636), 0.088, 0.104, HEAD)], 24, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.025 * math.sin(a * 6)), math.sin(a) * ry * (1 + 0.025 * math.cos(a * 7)) + 0.014 * max(0, math.sin(a)) ** 6))
    b.tube("wrap", [((0, 0.002, 1.712), 0.092, 0.106, HEAD), ((0, 0.002, 1.752), 0.094, 0.108, HEAD)], 24)
    # Long rifle slung across the back
    d = Vector((-0.50, 0.0, 0.86)).normalized()
    c = Vector((0.030, -0.262, 1.260))
    b.tube("wood", [(c - d * 0.46, 0.016, 0.042, CHEST), (c - d * 0.36, 0.015, 0.036, CHEST), (c - d * 0.20, 0.014, 0.022, CHEST), (c + d * 0.20, 0.014, 0.020, CHEST)], 10, fwd=(0.86, 0, 0.5))
    b.tube("steel", [(c - d * 0.16, 0.012, 0.012, CHEST), (c + d * 0.62, 0.010, 0.010, CHEST), (c + d * 0.63, 0.015, 0.015, CHEST), (c + d * 0.69, 0.015, 0.015, CHEST)], 10)
    b.tube("steel", [(c - d * 0.08 + Vector((0.040, 0, 0.022)), 0.015, 0.015, CHEST), (c + d * 0.13 + Vector((0.040, 0, 0.022)), 0.018, 0.018, CHEST)], 12)
    strap(b, "leather", -1, 1.05, 0.056, 0.014)
    glass_r = ((0.175, 0.300, 1.170), (-0.25, 0.90, 0.30), (-0.3, 0, 1))
    carry = stand(glass_r, REST_L, "L", head_rot=(0, 0, 8))
    look = {"gun": ((0.085, 0.250, 1.590), (-0.35, 0.60, 0.55), (-0.2, -0.45, 0.85)), "left": ((-0.095, 0.235, 1.560), (0.35, 0.60, 0.60), (0.2, -0.5, 0.8)), "pole_r": (0.85, -0.05, 1.15), "pole_l": (-0.85, -0.05, 1.15)}
    def binoculars(w):
        for dx in (-0.034, 0.034):
            p = Vector((0.130 + dx, 0.385, 1.232))
            b.tube("steel", [(p + Vector((0, -0.050, -0.012)), 0.018, 0.018, w), (p + Vector((0, 0.030, 0.007)), 0.026, 0.026, w), (p + Vector((0, 0.058, 0.014)), 0.028, 0.028, w)], 14)
            b.tube("lens", [(p + Vector((0, 0.055, 0.0135)), 0.022, 0.022, w), (p + Vector((0, 0.0615, 0.015)), 0.022, 0.022, w)], 14)
        b.box("leather", (0.110, 0.055, 0.032), (0.130, 0.380, 1.234), w, (14, 0, 0), 0.006)
    held(b, arm, carry, "Hand.R", binoculars)
    finish(arm, b, "town_ranger", carry, talking(carry, {"head_rot": (0, 0, 22), "chest_rot": (0, 0, 10)}, {"left": OPEN_L, "head_rot": (0, 0, 6)}, {"left": ((-0.34, 0.40, 1.34), (-0.35, 0.93, 0.15), (0.2, -0.1, 1)), "head_rot": (0, 0, 26)}), 0.28)


def build_hermit():
    """Sanctuary keeper: very old, long white beard, layered hooded robe with a rope belt, crooked staff with a blue crystal."""
    m = {"robe": mat("HermitRobe", (0.40, 0.27, 0.17), 0.95, 0, CLOTH), "inner": mat("HermitLinen", (0.76, 0.68, 0.52), 0.92), "rope": mat("HermitRope", (0.62, 0.48, 0.28), 0.9), "skin": skin("hermit"), "wood": mat("HermitWood", (0.20, 0.115, 0.060), 0.85), "crystal": mat("HermitKyber", (0.10, 0.55, 1.0), glow=2.0)}
    arm, b = build_rig(), Body(m)
    torso(b, "inner", "inner", "inner", "skin", 0.92, 0.96)
    arms(b, "robe", "robe", 1.0)
    for side, _ in SIDES:
        arm_plate(b, "robe", side, 0.50, 0.90, 0.062, 0.094, "Forearm")
        arm_plate(b, "inner", side, 0.84, 0.97, 0.052, 0.048, "Forearm")
    legs(b, "inner", "inner", "wood", "wood", 0.9, 1.0, 0.0)
    fist(b, arm, "skin", "R")
    open_hands(b, arm, "skin", "L")
    skirt(b, "inner", 1.06, 0.10, 0.98, 0.72, arc(90, 130, 0.02, 4))
    jacket(b, "robe", 62, k=1.02)
    skirt(b, "robe", 1.05, 0.06, 1.08, 0.82, arc(270, 312, 0.05, 9))
    b.tube("rope", [((0, 0.003, 1.040), 0.190, 0.146, BELLY), ((0, 0.003, 1.052), 0.196, 0.152, BELLY), ((0, 0.003, 1.066), 0.190, 0.146, BELLY)], 28)
    for x, l in ((0.030, 0.36), (0.052, 0.28)):
        b.tube("rope", [((x, 0.152, 1.050), 0.009, 0.009, HIPS), ((x + 0.010, 0.186, 1.050 - l * 0.5), 0.009, 0.009, {"Hips": 0.8, "Thigh.R": 0.2}), ((x + 0.012, 0.192, 1.050 - l), 0.009, 0.009, {"Hips": 0.6, "Thigh.R": 0.4}), ((x + 0.012, 0.192, 1.030 - l), 0.016, 0.016, {"Hips": 0.6, "Thigh.R": 0.4})], 8)
    # Hood lying on the shoulders
    b.tube("robe", [((0, -0.004, 1.455), 0.182, 0.134, CHEST), ((0, -0.012, 1.500), 0.166, 0.142, CHEST), ((0, -0.026, 1.540), 0.134, 0.130, CHEST), ((0, -0.030, 1.548), 0.110, 0.108, CHEST), ((0, -0.016, 1.500), 0.096, 0.092, CHEST)], 32, lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1.0 if math.sin(a) < 0 else 0.86)), caps=False)
    b.tube("robe", [((0, -0.105, 1.545), 0.105, 0.055, CHEST), ((0, -0.165, 1.470), 0.090, 0.050, CHEST), ((0, -0.185, 1.360), 0.050, 0.030, CHEST), ((0, -0.185, 1.300), 0.008, 0.008, CHEST)], 16)
    staff_r = ((0.270, 0.300, 1.180), (-0.15, 0.98, 0.0), (0, 0, 1))
    carry = stand(staff_r, REST_L, "L", chest_rot=(0, 0, 0), head_rot=(6, 0, 0))
    def staff(w):
        x, y = 0.262, 0.302
        knots = [(-0.02, 0.012, 0.010), (0.30, 0.014, 0.004), (0.70, 0.013, -0.006), (1.10, 0.015, 0.0), (1.45, 0.017, 0.006), (1.68, 0.020, 0.000)]
        b.tube("wood", [((x + o, y, z + 0.045), r, r, w) for z, r, o in knots], 10)
        for k in range(3):
            a = k * math.tau / 3 + 0.4
            q = Vector((math.cos(a), math.sin(a), 0))
            b.tube("wood", [(Vector((x, y, 1.690)), 0.013, 0.013, w), (Vector((x, y, 1.740)) + q * 0.040, 0.011, 0.011, w), (Vector((x, y, 1.810)) + q * 0.046, 0.009, 0.009, w), (Vector((x, y, 1.865)) + q * 0.018, 0.003, 0.003, w)], 8)
        b.tube("crystal", [((x, y, 1.725), 0.003, 0.003, w), ((x, y, 1.755), 0.020, 0.020, w), ((x, y, 1.800), 0.018, 0.018, w), ((x, y, 1.845), 0.002, 0.002, w)], 6)
        for z in (1.26, 1.30, 1.34):
            b.tube("rope", [((x, y, z), 0.019, 0.019, w), ((x, y, z + 0.022), 0.019, 0.019, w)], 10)
    held(b, arm, carry, "Hand.R", staff)
    finish(arm, b, "town_hermit", carry, talking(carry, {"left": OPEN_L, "head_rot": (0, 0, 6)}, {"left": ((-0.055, 0.225, 1.330), (0.70, 0.05, 0.70), (0.3, 0.9, 0.2)), "head_rot": (10, 0, 0)}, {"head_rot": (-6, 0, -8)}), 0.18, 0.018, hunch=-5)


def build_ithorian():
    """Herbalist: gentle Ithorian with the long hammer head, moss-green wrap robe, shoulder garland and a satchel of living plants."""
    m = {"robe": mat("IthorianRobe", (0.20, 0.36, 0.22), 0.92, 0, CLOTH), "trim": mat("IthorianTrim", (0.78, 0.60, 0.26), 0.85), "skin": mat("IthorianSkin", (0.40, 0.245, 0.145), 0.75), "fold": mat("IthorianFold", (0.27, 0.15, 0.085), 0.8), "eye": mat("IthorianEye", (0.012, 0.010, 0.010), 0.06), "leather": mat("IthorianLeather", (0.44, 0.31, 0.21), 0.65, 0, LEATHER), "leaf": mat("IthorianLeaf", (0.12, 0.42, 0.07), 0.6), "bloom": mat("IthorianBloom", (0.85, 0.16, 0.42), 0.5), "glow": mat("IthorianSpore", (0.35, 1.0, 0.65), glow=1.1)}
    arm, b = build_rig(), Body(m)
    torso(b, "robe", "robe", "robe", "skin", 1.02, 1.06)
    arms(b, "robe", "skin", 1.02)
    for side, _ in SIDES:
        arm_plate(b, "robe", side, 0.44, 0.74, 0.064, 0.090, "Forearm", "trim")
    legs(b, "robe", "skin", "skin", "fold", 1.0, 1.0, 0.0)
    open_hands(b, arm, "skin")
    skirt(b, "robe", 1.08, 0.22, 1.10, 0.75, hem_mat="trim", fold=0.05, waves=8)
    b.tube("trim", [((0, 0.004, 1.036), 0.200, 0.154, BELLY), ((0, 0.004, 1.042), 0.216, 0.168, BELLY), ((0, 0.004, 1.110), 0.192, 0.150, BELLY)], 28)
    b.tube("trim", [((-0.150, 0.080, 1.460), 0.030, 0.008, CHEST), ((-0.060, 0.146, 1.340), 0.032, 0.008, CHEST), ((0.060, 0.150, 1.200), 0.032, 0.008, CHEST), ((0.140, 0.120, 1.090), 0.030, 0.008, BELLY)], 8, fwd=(0, 1, 0.2))
    # Long neck curving forward into the T-shaped head
    b.tube(["skin", "fold", "skin", "fold", "skin", "skin"], [((0, -0.010, 1.440), 0.110, 0.092, CHEST), ((0, 0.010, 1.500), 0.084, 0.078, {"Chest": 0.6, "Head": 0.4}), ((0, 0.050, 1.560), 0.074, 0.070, HEAD), ((0, 0.100, 1.610), 0.068, 0.062, HEAD), ((0, 0.150, 1.665), 0.068, 0.056, HEAD), ((0, 0.170, 1.720), 0.072, 0.052, HEAD)], 20, fwd=(0, 1, 0.4))
    b.tube("fold", [((0, 0.140, 1.560), 0.030, 0.034, HEAD), ((0, 0.175, 1.620), 0.046, 0.032, HEAD), ((0, 0.200, 1.690), 0.050, 0.024, HEAD)], 14)
    flat = lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry)
    b.tube("skin", [((-0.232, 0.215, 1.742), 0.010, 0.012, HEAD), ((-0.224, 0.214, 1.744), 0.042, 0.046, HEAD), ((-0.180, 0.206, 1.752), 0.056, 0.058, HEAD), ((-0.110, 0.186, 1.760), 0.050, 0.058, HEAD), ((-0.040, 0.166, 1.768), 0.052, 0.066, HEAD), ((0.040, 0.166, 1.768), 0.052, 0.066, HEAD), ((0.110, 0.186, 1.760), 0.050, 0.058, HEAD), ((0.180, 0.206, 1.752), 0.056, 0.058, HEAD), ((0.224, 0.214, 1.744), 0.042, 0.046, HEAD), ((0.232, 0.215, 1.742), 0.010, 0.012, HEAD)], 18, flat, fwd=(0, 1, 0))
    for s in (-1, 1):
        b.ball("fold", (0.030, 0.032, 0.036), (s * 0.196, 0.244, 1.758), HEAD, segs=14, rings=10)
        b.ball("eye", (0.024, 0.026, 0.028), (s * 0.202, 0.254, 1.758), HEAD, segs=14, rings=10)
        for i in range(3):
            b.tube("fold", [((s * (0.060 + i * 0.035), 0.160 + i * 0.008, 1.812), 0.005, 0.005, HEAD), ((s * (0.064 + i * 0.035), 0.226 + i * 0.006, 1.786 - i * 0.003), 0.005, 0.005, HEAD)], 6)
    # Garland, satchel with plants, a sprig in the hand
    for i in range(18):
        a = math.tau * i / 18
        p = Vector((math.cos(a) * 0.170, math.sin(a) * 0.140 - 0.005, 1.452 - 0.055 * max(0, math.sin(a))))
        d = Vector((math.cos(a), math.sin(a), 0.25 + 0.3 * (i % 2)))
        b.tube("leaf", [(p, 0.008, 0.005, CHEST), (p + d * 0.032, 0.020, 0.005, CHEST), (p + d * 0.070 - UP * 0.018, 0.002, 0.002, CHEST)], 6, fwd=UP)
        if i % 3 == 0:
            b.ball("bloom", (0.017, 0.017, 0.013), p + d * 0.022 + UP * 0.012, CHEST, segs=8, rings=6)
    strap(b, "leather", -1, 0.98, 0.016)
    bag(b, "leather", "trim", 0.250, 0.010, 0.900, (0.110, 0.210, 0.170))
    for i, (x, y, l, t) in enumerate(((0.225, -0.060, 0.20, "glow"), (0.250, 0.000, 0.26, "bloom"), (0.272, 0.055, 0.18, "glow"), (0.232, 0.075, 0.22, "leaf"), (0.270, -0.035, 0.16, "bloom"))):
        q = Vector((x, y, 0.975))
        lean = Vector((0.03, 0.03 * (i - 2), 1)) * l
        b.tube("leaf", [(q, 0.004, 0.004, HIPS), (q + lean, 0.003, 0.003, HIPS)], 6)
        b.ball(t, (0.016, 0.016, 0.018), q + lean, HIPS, segs=8, rings=6)
        for s in (-1, 1):
            e = q + lean * 0.55
            b.tube("leaf", [(e, 0.003, 0.003, HIPS), (e + Vector((0.01, s * 0.030, 0.022)), 0.012, 0.004, HIPS), (e + Vector((0.01, s * 0.062, 0.022)), 0.001, 0.001, HIPS)], 6)
    cup_l = ((-0.110, 0.310, 1.130), (0.45, 0.85, 0.10), (-0.85, 0.4, 0.3))
    carry = stand(REST_R, cup_l, "R", head_rot=(4, 0, 0))
    def seedling(w):
        c = Vector((-0.068, 0.405, 1.165))
        b.cyl("fold", 0.028, 0.044, c + UP * 0.012, w, segs=12, r2=0.036)
        b.tube("leaf", [(c + UP * 0.03, 0.005, 0.005, w), (c + UP * 0.120, 0.004, 0.004, w)], 6)
        for k in range(5):
            a = k * math.tau / 5
            d = Vector((math.cos(a), math.sin(a), 0.5))
            b.tube("leaf", [(c + UP * (0.05 + k * 0.012), 0.003, 0.003, w), (c + UP * (0.05 + k * 0.012) + d * 0.030, 0.013, 0.004, w), (c + UP * (0.05 + k * 0.012) + d * 0.062, 0.001, 0.001, w)], 6)
        b.ball("glow", (0.016, 0.016, 0.020), c + UP * 0.132, w, segs=10, rings=7)
    held(b, arm, carry, "Hand.L", seedling)
    finish(arm, b, "town_ithorian", carry, talking(carry, {"gun": ((0.060, 0.390, 1.240), (-0.6, 0.7, 0.2), (0.1, -0.3, 1)), "head_rot": (10, 0, 6)}, {"gun": OPEN_R, "head_rot": (0, 0, -8)}, {"head_rot": (0, 7, 8)}), 0.20, 0.022)


def build_jawa():
    """Scrap dealer: tiny in a huge brown hood with glowing eyes, bandolier of tins, ion blaster and a bag of finds. The game scales it down."""
    m = {"robe": mat("JawaRobe", (0.36, 0.21, 0.115), 0.95, 0, CLOTH), "dark": mat("JawaShadow", (0.004, 0.003, 0.003), 1.0), "leather": mat("JawaLeather", (0.40, 0.27, 0.18), 0.65, 0, LEATHER), "eye": mat("JawaEye", (1.0, 0.62, 0.06), glow=2.6), "steel": mat("JawaSteel", (0.36, 0.36, 0.38), 0.4, 0.8), "bone": mat("JawaBone", (0.70, 0.62, 0.46), 0.75), "lamp": mat("JawaLamp", (0.20, 0.80, 1.0), glow=1.2)}
    arm, b = build_rig(), Body(m)
    torso(b, "robe", "robe", "robe", "robe", 1.12, 1.12)
    arms(b, "robe", "robe", 1.20)
    for side, _ in SIDES:
        arm_plate(b, "robe", side, 0.46, 0.92, 0.070, 0.104, "Forearm")
    legs(b, "robe", "robe", "leather", "dark", 1.0, 1.0, 0.0)
    fist(b, arm, "leather", "RL")
    skirt(b, "robe", 1.10, 0.09, 1.22, 0.62, fold=0.045, waves=10)
    b.tube("robe", [((0, 0.000, 1.530), 0.150, 0.140, CHEST), ((0, 0.000, 1.470), 0.226, 0.172, CHEST), ((0, 0.000, 1.390), 0.262, 0.192, CHEST), ((0, 0.000, 1.350), 0.262, 0.194, CHEST)], 34, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.03 * math.sin(a * 9)), math.sin(a) * ry * (1 + 0.03 * math.sin(a * 9))), caps=False)
    b.ball("dark", (0.120, 0.120, 0.140), (0, 0.020, 1.660), HEAD, segs=20, rings=14)
    hood(b, "robe", 1.38, 0.42, 0.05)
    for s in (-1, 1):
        b.ball("eye", (0.020, 0.010, 0.019), (s * 0.046, 0.137, 1.640), HEAD, segs=12, rings=8)
    for a in (-1, 1):
        strap(b, "leather", a, 1.02, 0.030, 0.020)
        for i in range(5):
            t = 0.14 + i * 0.17
            x = a * (0.165 - 0.350 * t)
            b.box("leather" if i % 2 else "steel", (0.040, 0.028, 0.052), (x, 0.194 - 0.75 * x * x, 1.455 - 0.435 * t), CHEST if t < 0.6 else BELLY, (0, a * 38, 0), 0.007)
    belt(b, "leather", "bone", r=1.22, z=1.04)
    # Sack of finds: bones, a pipe and a droid eye
    b.ball("leather", (0.140, 0.120, 0.170), (0, -0.270, 1.200), CHEST, segs=18, rings=12)
    b.tube("leather", [((0, -0.270, 1.340), 0.090, 0.080, CHEST), ((0, -0.270, 1.380), 0.070, 0.062, CHEST), ((0, -0.272, 1.420), 0.100, 0.088, CHEST)], 18, caps=False)
    for x, y, l, c in ((-0.040, -0.265, 0.24, "bone"), (0.045, -0.290, 0.30, "steel"), (0.010, -0.240, 0.20, "bone")):
        q = Vector((x, y, 1.340))
        e = q + Vector((x * 1.6, -0.02, l))
        b.tube(c, [(q, 0.015, 0.015, CHEST), (e, 0.013, 0.013, CHEST)], 10)
        if c == "bone":
            for s in (-1, 1):
                b.ball("bone", (0.021, 0.018, 0.020), e + Vector((s * 0.014, 0, 0.006)), CHEST, segs=10, rings=6)
        else:
            b.cyl("lamp", 0.018, 0.020, e, CHEST, segs=10)
    grab = ((0.130, 0.330, 1.130), (-0.40, 0.85, 0.1), (0, 0, 1))
    carry = stand(grab, ((-0.130, 0.330, 1.130), (0.40, 0.85, 0.1), (0, 0, 1)), "", head_rot=(-10, 0, 4), foot_l=(-0.135, 0.02, 0.09), foot_r=(0.140, 0, 0.09))
    def scanner(w):
        b.box("steel", (0.120, 0.100, 0.064), (0.000, 0.410, 1.160), w, (10, 0, 0), 0.012)
        b.cyl("steel", 0.020, 0.110, (0.012, 0.490, 1.175), w, (80, 0, 0), 12, 0.030)
        b.cyl("lamp", 0.024, 0.006, (0.012, 0.545, 1.185), w, (80, 0, 0), 12)
        b.tube("leather", [((-0.045, 0.385, 1.190), 0.004, 0.004, w), ((-0.050, 0.380, 1.300), 0.003, 0.003, w)], 6)
    held(b, arm, carry, "Hand.R", scanner)
    up = {"gun": ((0.200, 0.330, 1.300), (0.0, 0.8, 0.5), (0, -0.4, 0.9)), "left": ((-0.300, 0.240, 1.380), (-0.2, 0.4, 0.9), (0.9, 0.2, 0.2))}
    finish(arm, b, "town_jawa", carry, talking(carry, {**up, "head_rot": (-14, 0, -8)}, {"head_rot": (-6, 8, 14)}, {**up, "head_rot": (-12, -6, 6)}), 0.20, 0.04)


def build_deserter():
    """Imperial deserter: scratched trooper leg and shoulder plates under a stolen poncho, tired face, no helmet."""
    m = {"plate": mat("DeserterPlate", (0.62, 0.60, 0.55), 0.55, 0.05), "suit": mat("DeserterSuit", (0.022, 0.022, 0.026), 0.75), "dirt": mat("DeserterDirt", (0.24, 0.17, 0.105), 0.9), "poncho": mat("DeserterPoncho", (0.42, 0.34, 0.24), 0.95, 0, CLOTH), "leather": mat("DeserterLeather", (0.36, 0.25, 0.18), 0.65, 0, LEATHER), "skin": skin("deserter"), "red": mat("DeserterRed", (0.45, 0.04, 0.03), 0.6)}
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "suit", "suit", "suit", 0.96)
    arms(b, "suit", "suit", 0.96)
    legs(b, "suit", "suit", "plate", "dirt", 0.96, 1.0, 0.16)
    fist(b, arm, "suit", "RL")
    for side, s in SIDES:
        leg_plate(b, "plate", side, 0.845, 0.575, 0.100, 0.080, "Thigh")
        leg_plate(b, "plate", side, 0.440, 0.130, 0.077, 0.064, "Shin", 0.004)
        b.box("dirt", (0.080, 0.010, 0.060), (s * 0.112, 0.064, 0.170), {f"Shin.{side}": 1.0}, (0, 0, 0), 0.004)
        b.box("dirt", (0.020, 0.008, 0.150), (s * 0.130, 0.098, 0.700), {f"Thigh.{side}": 1.0}, (4, s * 14, 0), 0.002)
        arm_plate(b, "plate", side, 0.61, 0.96, 0.059, 0.049, "Forearm", "suit")
    b.box("plate", (0.080, 0.036, 0.092), (-0.112, 0.076, 0.485), {"Shin.L": 0.8, "Thigh.L": 0.2}, (4, 0, 0), 0.014, 0.82)
    b.ball("plate", (0.090, 0.100, 0.090), (0.245, 0, 1.410), {"UpperArm.R": 0.85, "Chest": 0.15}, (0, 20, 0), 18, 12, lambda v: v.z > -0.35)
    b.box("red", (0.012, 0.050, 0.070), (0.330, 0.012, 1.420), {"UpperArm.R": 0.85, "Chest": 0.15}, (0, 28, 0), 0.003)    # scratched-out number
    belt(b, "leather", None, [(-52, (0.060, 0.045, 0.075), "leather"), (66, (0.050, 0.045, 0.060), "plate")], r=0.99)
    b.tube("poncho", [((0, 0.002, 1.515), 0.112, 0.104, CHEST), ((0, 0.002, 1.470), 0.200, 0.156, CHEST), ((0, 0.000, 1.390), 0.262, 0.182, CHEST), ((0, 0.000, 1.260), 0.286, 0.196, CHEST), ((0, 0.000, 1.110), 0.298, 0.206, {"Chest": 0.7, "Hips": 0.3})], 40, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.035 * math.sin(a * 8)), math.sin(a) * ry * (1 + 0.035 * math.sin(a * 8))), caps=False)
    for x, z in ((0.080, 1.300), (-0.110, 1.200)):
        b.box("red" if x > 0 else "leather", (0.070, 0.010, 0.060), (x, 0.196 - 0.6 * x * x, z), {"Chest": 0.8, "Hips": 0.2}, (4, 0, x * -90), 0.003)
    b.tube("suit", [((0, 0.002, 1.470), 0.080, 0.076, CHEST), ((0, 0.004, 1.545), 0.062, 0.062, {"Chest": 0.4, "Head": 0.6})], 20)
    for s in (-1, 1):
        b.ball("dirt", (0.016, 0.004, 0.0035), (s * 0.031, 0.103, 1.633), HEAD, segs=8, rings=5)
    carry = stand(((0.170, 0.250, 1.130), (-0.75, 0.55, -0.1), (0, 0.2, 1)), ((-0.150, 0.260, 1.150), (0.85, 0.45, -0.05), (0, 0.2, 1)), "RL", chest_rot=(6, 0, 0), head_rot=(4, 0, 10), pole_r=(0.8, -0.2, 0.9), pole_l=(-0.8, -0.2, 0.9))
    shy = {"head_rot": (0, 0, 34), "chest_rot": (6, 0, 8)}
    finish(arm, b, "town_deserter", carry, talking(carry, shy, {"gun": OPEN_R, "head_rot": (4, 0, 0)}, {"head_rot": (2, 0, -32), "chest_rot": (6, 0, -8)}), 0.26)


def build_citizen():
    """Townswoman: long wrapped dress in dusk blue, shawl over the hair, water jug on the hip."""
    m = {"dress": mat("CitizenRobe", (0.22, 0.30, 0.46), 0.9, 0, CLOTH), "shawl": mat("CitizenShawl", (0.82, 0.66, 0.44), 0.92), "trim": mat("CitizenTrim", (0.62, 0.20, 0.10), 0.88), "leather": mat("CitizenLeather", (0.46, 0.32, 0.22), 0.65, 0, LEATHER), "skin": skin("citizen"), "brass": mat("CitizenBrass", (0.66, 0.45, 0.17), 0.32, 0.88), "clay": mat("CitizenClay", (0.50, 0.21, 0.10), 0.7)}
    arm, b = build_rig(), Body(m)
    torso(b, "dress", "dress", "dress", "skin", 0.88, 0.92)
    b.ball("dress", (0.136, 0.062, 0.064), (0, 0.082, 1.318), CHEST, segs=20, rings=12)
    arms(b, "dress", "dress", 0.88)
    for side, _ in SIDES:
        arm_plate(b, "dress", side, 0.56, 0.90, 0.052, 0.072, "Forearm", "trim")
    legs(b, "dress", "dress", "leather", "leather", 0.9, 1.0, 0.0)
    open_hands(b, arm, "skin")
    skirt(b, "dress", 1.07, 0.12, 0.98, 0.95, hem_mat="trim", fold=0.05, waves=10)
    b.tube("trim", [((0, 0.002, 1.035), 0.194, 0.148, BELLY), ((0, 0.002, 1.105), 0.180, 0.138, BELLY)], 28)
    b.tube("trim", [((0.060, 0.142, 1.070), 0.022, 0.008, BELLY), ((0.074, 0.190, 0.880), 0.026, 0.008, {"Hips": 0.7, "Thigh.R": 0.3}), ((0.080, 0.205, 0.720), 0.028, 0.006, {"Hips": 0.5, "Thigh.R": 0.5})], 8)
    for s in (-1, 1):
        b.ball("brass", (0.008, 0.008, 0.018), (s * 0.092, 0.016, 1.592), HEAD, segs=8, rings=6)
    hood(b, "shawl", 0.98, 0.72)
    b.tube("shawl", [((0, 0.006, 1.535), 0.104, 0.102, CHEST), ((0, 0.004, 1.480), 0.184, 0.142, CHEST), ((0, 0.000, 1.400), 0.222, 0.160, CHEST), ((0, -0.004, 1.290), 0.232, 0.168, CHEST)], 36, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.035 * math.sin(a * 8)), math.sin(a) * ry * (1 + 0.035 * math.sin(a * 8))), caps=False)
    b.tube("trim", [((0, -0.004, 1.300), 0.232, 0.168, CHEST), ((0, -0.004, 1.284), 0.236, 0.172, CHEST)], 36, lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.035 * math.sin(a * 8)), math.sin(a) * ry * (1 + 0.035 * math.sin(a * 8))), caps=False)
    b.ball("brass", (0.020, 0.010, 0.020), (0.020, 0.136, 1.470), CHEST, segs=12, rings=6)
    hug = ((-0.160, 0.270, 1.060), (0.55, 0.60, -0.45), (0.3, 0.4, 0.85))
    carry = stand(REST_R, hug, "R", chest_rot=(0, 3, 4), hips_pos=(-0.012, 0, 0), pole_l=(-0.95, -0.15, 1.05))
    def jug(w):
        c = Vector((-0.265, 0.130, 1.030))
        b.tube("clay", [(c + UP * z, r, r, w) for z, r in ((-0.130, 0.040), (-0.120, 0.050), (-0.060, 0.088), (0.000, 0.098), (0.050, 0.082), (0.085, 0.044), (0.115, 0.036), (0.130, 0.048), (0.132, 0.034), (0.110, 0.028))], 22)
        for z, r in ((0.012, 0.0985), (-0.030, 0.0965)):
            b.tube("shawl", [(c + UP * (z - 0.006), r, r, w), (c + UP * (z + 0.006), r, r, w)], 22)
        b.tube("clay", [(c + Vector((0.034, 0.010, 0.112)), 0.009, 0.009, w), (c + Vector((0.084, 0.024, 0.105)), 0.009, 0.009, w), (c + Vector((0.092, 0.026, 0.050)), 0.009, 0.009, w), (c + Vector((0.080, 0.022, 0.030)), 0.009, 0.009, w)], 8)
    held(b, arm, carry, "Forearm.L", jug)
    finish(arm, b, "town_citizen", carry, talking(carry, {"gun": OPEN_R, "head_rot": (0, 0, -6)}, {"gun": ((0.070, 0.230, 1.330), (-0.75, 0.1, 0.65), (-0.3, 0.9, 0.2)), "head_rot": (4, 5, 4)}, {"head_rot": (0, -4, 10)}), 0.22, 0.020)


def fist(b, arm, m, sides, finger=None):
    """add_fists for one side: closed around whatever that hand carries."""
    n = len(b.vw)
    add_fists(b, arm, m, finger)
    if len(sides) == 2:
        return
    drop = {v for v, w in b.vw[n:] if any(k.startswith("Hand.") and not k.endswith(sides) for k in w)}
    b.vw[n:] = [(v, w) for v, w in b.vw[n:] if v not in drop]
    E.bmesh.ops.delete(b.bm, geom=list(drop), context='VERTS')


BUILD = {"frontier": build_frontier, "scout": build_scout, "barkeep": build_barkeep, "grocer": build_grocer, "outfitter": build_outfitter, "rodian": build_rodian, "gambler": build_gambler, "noble": build_noble, "farmer": build_farmer, "mechanic": build_mechanic,
         "foreman": build_foreman, "smith": build_smith, "pilot": build_pilot, "courier": build_courier, "ranger": build_ranger, "hermit": build_hermit, "ithorian": build_ithorian, "jawa": build_jawa, "deserter": build_deserter, "citizen": build_citizen}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in BUILD] or BUILD:
        E.ahl.clear_scene()
        BUILD[name]()
    print("TOWNSPEOPLE_OK")
