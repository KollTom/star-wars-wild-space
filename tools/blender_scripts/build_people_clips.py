"""
Star Wars: Wild Space - what people do all day: sitting, hoeing, cooking, carrying ... One set of clips for everybody on
the townspeople's rig. The game adds them to each person's AnimationPlayer as the library "life" (see PeopleClips).
Run: python3 tools/blender_scripts/build_people_clips.py      (needs bpy)

Tools are held in the fist: their shaft runs along the thumb (+Z of WeaponSocket.R, the working end at -Z).
Blender axes: the person looks along +Y, Z is up. A seat is 0.47 m high.
"""
import math
import os
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_enemies as E
from build_enemies import Body, build_rig

T = math.tau
V = Vector
STAND = {"foot_l": (-0.125, 0.04, 0.09), "foot_r": (0.135, -0.04, 0.09), "foot_r_dir": (0.25, 0.95, -0.32), "foot_l_dir": (-0.18, 0.95, -0.32)}
REST_R, REST_L = ((0.30, 0.09, 0.87), (0.08, 0.15, -1), (-0.15, 1, 0.1)), ((-0.29, 0.07, 0.94), (-0.08, 0.15, -1), (0.15, 1, 0.1))
SEAT = {"hips_pos": (0, -0.02, -0.385), "chest_rot": (-3, 0, 0), "foot_r": (0.15, 0.40, 0.09), "foot_l": (-0.14, 0.44, 0.09), "knee_r": (0.22, 1.2, 0.95), "knee_l": (-0.22, 1.2, 0.95)}
LAP_R, LAP_L = ((0.15, 0.36, 0.66), (-0.25, 0.95, -0.15), (-0.8, 0.0, 0.5)), ((-0.15, 0.27, 0.68), (0.25, 0.95, -0.15), (0.8, 0.0, 0.5))
KNEEL = {"hips_pos": (0, -0.10, -0.50), "foot_r": (0.14, -0.42, 0.10), "foot_r_dir": (0, 0.35, -0.9), "knee_r": (0.16, 0.9, -0.6), "foot_l": (-0.15, 0.30, 0.09), "knee_l": (-0.2, 1.2, 0.8)}


def rot(k, chest=(0, 0, 0), head=(0, 0, 0), **more):
    """The pose k, turned a little further."""
    out = {**k, **more}
    for name, d in (("chest_rot", chest), ("head_rot", head)):
        out[name] = tuple(V(k.get(name, (0, 0, 0))) + V(d))
    return out


def fist(at, along, knuckles):
    """A hand closed around a shaft: where, the way the thumb points, the way the knuckles point."""
    u = V(along).normalized()
    k = V(knuckles) - u * V(knuckles).dot(u)
    return tuple(at), tuple(k.normalized()), tuple(u)


def both(at, along, apart, kr=(-0.6, 0.8, 0), kl=(0.6, 0.8, 0)):
    """Both hands on one shaft, the left one "apart" metres further up."""
    r = fist(at, along, kr)
    u = V(r[2])
    l = fist((0, 0, 0), along, kl)
    return {"gun": r, "left": (tuple(V(at) + u * apart - V(l[1]) * 0.066), l[1], l[2])}


def pose(arm, k):
    """E.pose, but the body bends forward as far as the hands need it, and a hand that is still too far away comes closer."""
    k = dict(k)
    k["chest_rot"] = tuple(k.get("chest_rot", (0, 0, 0)))
    for i in range(14):
        sys.stdout = open(os.devnull, "w")
        E.pose(arm, k)
        sys.stdout = sys.__stdout__
        bpy.context.view_layer.update()
        far = []
        for side, s in (("R", 1), ("L", -1)):
            if side == "R":
                m = E.ahl.mat_from_bone_axes(V(k["gun"][1]), V(k["gun"][2]) if len(k["gun"]) > 2 else E.UP)
                wrist = V(k["gun"][0]) - m @ E.GRIP
            elif "left" in k:
                wrist = V(k["left"][0])
            else:
                continue
            d = wrist - arm.pose.bones[f"UpperArm.{side}"].matrix.translation
            if d.length > 0.488:
                far.append((side, d))
        if not far:
            return
        if i < 10 and any(d.y > 0.15 and d.z < 0.1 for _, d in far):
            x, y, z = k["chest_rot"]
            k["chest_rot"] = (x - 4, y, z)
            x, y, z = k.get("head_rot", (0, 0, 0))
            k["head_rot"] = (x + 2, y, z)
        else:
            for side, d in far:
                name = "gun" if side == "R" else "left"
                k[name] = (tuple(V(k[name][0]) - d.normalized() * (d.length - 0.482)),) + tuple(k[name][1:])


def cycle(n, frames, fn):
    """n poses fn(phase) evenly over so many frames, and back to the first."""
    return [(round(i * frames / n), fn(T * i / n)) for i in range(n + 1)]


def through(*steps):
    """(frame, pose) ... and back to the first pose at the last frame, which is given alone."""
    return list(steps[:-1]) + [(steps[-1], steps[0][1])]


def stride(ph, reach=0.25, bob=0.026, deep=0.0):
    s, c = math.sin(ph), math.cos(ph)
    return {"hips_pos": (0, 0, -abs(s) * bob - deep), "foot_r": (0.125, s * reach, 0.09 + max(0.0, c) * 0.11), "foot_l": (-0.125, -s * reach, 0.09 + max(0.0, -c) * 0.11),
            "knee_r": (0.135, max(0.28, s * reach + 0.55) + deep, 0.50), "knee_l": (-0.135, max(0.28, -s * reach + 0.55) + deep, 0.50)}


def clips():
    c = {}
    breathe = lambda k, n=70, head=8: through((0, rot(k, (0, 0, -1), (0, 0, head))), (n // 2, rot(k, (-2, 0, 1), (-2, 0, -head))), n)
    # ---- on a seat
    sit = {**SEAT, "gun": LAP_R, "left": LAP_L}
    c["sit"] = breathe(sit, 110, 14)
    c["sit_talk"] = through((0, rot(sit, head=(0, 0, 5))), (22, rot(sit, (3, 0, 5), (-3, 0, 8), gun=((0.26, 0.42, 1.00), (0.2, 0.9, 0.3), (0.9, -0.2, 0.3)))),
                            (40, rot(sit, (3, 0, -3), (2, 0, -6), gun=((0.20, 0.45, 1.06), (0.0, 0.8, 0.5), (0.6, -0.3, 0.8)))), (62, rot(sit, (-2, 0, 0), (3, 3, 2))),
                            (84, rot(sit, (4, 0, 0), (-4, 0, 6), left=((-0.24, 0.36, 1.00), (-0.2, 0.9, 0.35), (-0.9, -0.2, 0.3)))), 110)
    bowl = ((-0.10, 0.23, 0.97), (0.55, 0.75, 0.0), (-0.1, 0.1, 1))
    dip, bite = fist((0.06, 0.36, 1.07), (0.55, -0.1, 0.8), (-0.6, 0.6, 0)), fist((0.10, 0.27, 1.17), (0.75, 0.3, 0.35), (-0.5, 0.2, 0.6))
    eat = {**SEAT, "left": bowl}
    c["sit_eat"] = through((0, rot(eat, (4, 0, 0), (12, 0, 0), gun=dip)), (14, rot(eat, (5, 0, 0), (9, 0, 0), gun=bite)), (20, rot(eat, (5, 0, 0), (5, 0, 0), gun=bite)),
                           (34, rot(eat, (2, 0, 0), (2, 0, 14), gun=dip)), (60, rot(eat, (1, 0, 0), (0, 0, 18), gun=dip)), 76)
    warm = lambda x, z: rot(SEAT, (11, 0, x * 40), (-6, 0, -x * 60), gun=((0.13 + x, 0.54, 0.86 + z), (-0.05, 0.9, 0.4), (-1, 0, 0.1)), left=((-0.13 + x, 0.50, 0.86 - z), (0.05, 0.9, 0.4), (1, 0, 0.1)))
    c["sit_warm"] = through((0, warm(0, 0)), (20, warm(0.02, 0.02)), (40, warm(-0.02, 0.0)), (60, warm(0.01, -0.02)), 84)
    mug = lambda at, along: fist(at, along, (-0.5, 0.85, 0.1))
    c["sit_drink"] = through((0, rot(sit, head=(4, 0, 0), gun=mug((0.18, 0.36, 0.80), (0, 0, 1)))), (60, rot(sit, (-1, 0, 2), (0, 0, 14), gun=mug((0.18, 0.36, 0.82), (0, 0, 1)))),
                             (76, rot(sit, (-3, 0, 0), (-10, 0, 0), gun=mug((0.07, 0.25, 1.15), (0.05, -0.6, 0.8)))), (92, rot(sit, (-4, 0, 0), (-16, 0, 0), gun=mug((0.07, 0.23, 1.18), (0.05, -0.85, 0.5)))), 112)
    # ---- in the field
    dig = {**STAND, "foot_l": (-0.15, 0.24, 0.09), "foot_r": (0.16, -0.16, 0.09)}
    low = {**dig, "hips_pos": (0, -0.04, -0.07), **both((0.08, 0.50, 0.84), (-0.06, -0.60, 0.80), 0.36)}
    pull = {**dig, "hips_pos": (0, -0.10, -0.05), **both((0.08, 0.36, 0.84), (-0.06, -0.48, 0.88), 0.36)}
    up = {**dig, "hips_pos": (0, 0.02, -0.02), **both((0.10, 0.54, 1.12), (-0.10, -0.93, 0.30), 0.34)}
    c["hoe"] = through((0, rot(pull, (20, 0, 4), (4, 0, 0))), (16, rot(up, (4, 0, -4), (10, 0, 0))), (24, rot(low, (24, 0, 2), (2, 0, 0))), (28, rot(low, (26, 0, 2), (0, 0, 0))), 44)
    down = {**KNEEL, "left": ((-0.17, 0.28, 0.60), (0.2, 0.9, -0.5), (0.8, 0, 0.5))}
    reach = lambda x, z: rot(down, (34, 0, -6), (2, 0, 0), gun=((0.08 + x, 0.62, z), (-0.1, 0.55, -0.9), (-0.8, 0.3, 0.3)))
    c["plant"] = through((0, rot(down, (14, 0, 0), (14, 0, 0), gun=((0.14, 0.40, 0.62), (-0.3, 0.9, 0.0), (-0.6, 0, 0.8)))), (16, reach(0, 0.19)), (24, reach(0.05, 0.13)), (32, reach(-0.04, 0.13)), (40, reach(0.03, 0.15)), (54, rot(down, (12, 0, 4), (6, 0, -12), gun=((0.20, 0.38, 0.66), (-0.2, 0.9, 0.0), (-0.6, 0, 0.8)))), 72)
    pour = lambda x: rot({**STAND, "left": ((-0.27, 0.10, 0.90), (-0.05, 0.25, -1), (0.15, 1, 0.1))}, (14, 0, -x * 50), (10, 0, x * 20), gun=((0.20 + x, 0.46, 0.92), (0, 0.35, -0.94), (0, 0.94, 0.20)))
    c["water"] = through((0, pour(-0.07)), (24, pour(0.09)), 48)
    bend = {**STAND, "foot_l": (-0.16, 0.16, 0.09), "hips_pos": (0, -0.08, -0.08)}
    take = lambda x, z: rot(bend, (24, 0, -6), (4, 0, 0), gun=((0.16 + x, 0.60, z), (0, 0.8, -0.6), (-0.8, 0.2, 0.4)), left=((-0.02 + x, 0.46, z + 0.04), (0.2, 0.9, -0.3), (0.8, 0.2, 0.4)))
    drop = lambda z: rot(bend, (30, 0, -22), (4, 0, -14), hips_pos=(0.02, -0.10, -0.14), gun=((0.40, 0.50, z), (0.1, 0.4, -0.9), (-0.6, 0.6, 0.2)), left=((0.18, 0.44, z + 0.10), (0.3, 0.5, -0.7), (0.6, 0.6, 0.2)))
    c["pick"] = through((0, take(0, 0.76)), (10, take(-0.04, 0.70)), (16, take(-0.02, 0.80)), (30, drop(0.56)), (38, drop(0.52)), 56)
    # ---- with a load
    load = {"gun": ((0.20, 0.37, 0.99), (-0.35, 0.90, -0.05), (0.15, 0.05, 1)), "left": ((-0.20, 0.30, 0.985), (0.35, 0.90, -0.05), (-0.15, 0.05, 1)), "chest_rot": (-7, 0, 0)}
    c["carry"] = breathe({**STAND, **load}, 70, 6)
    c["carry_walk"] = cycle(8, 32, lambda p: rot({**stride(p), **load}, (0, 0, -3 * math.sin(p)), (3, 0, 2 * math.sin(p))))
    pole = lambda p: {"gun": fist((0.20, 0.20 + 0.01 * math.sin(p), 1.50), (0, -1, 0), (-0.2, 0, 1)), "left": REST_L if p is None else ((-0.29, 0.04 + math.sin(p) * 0.15, 0.94), (-0.08, 0.12 + math.sin(p) * 0.3, -1), (0.15, 1, 0.1))}
    c["pole"] = breathe({**STAND, **pole(0.0), "pole_r": (0.9, 0.5, 0.9)}, 70, 8)
    c["pole_walk"] = cycle(8, 34, lambda p: rot({**stride(p, 0.24), **pole(p), "pole_r": (0.9, 0.5, 0.9)}, (4, 0, -3 * math.sin(p))))
    # ---- work
    bash = {**STAND, "left": ((-0.14, 0.40, 0.98), (0.4, 0.8, -0.3), (0.5, 0, 0.8))}
    c["hammer"] = through((0, rot(bash, (8, 0, 0), (12, 0, 0), gun=fist((0.14, 0.44, 1.06), (-0.15, 0.95, 0.05), (-0.1, 0, -1)))), (10, rot(bash, (2, 0, -9), (12, 0, 4), gun=fist((0.28, 0.30, 1.40), (0.0, -0.1, 1), (-0.2, 1, 0)))),
                          (15, rot(bash, (10, 0, 2), (12, 0, 0), gun=fist((0.14, 0.46, 1.04), (-0.15, 0.95, -0.05), (-0.1, 0, -1)))), 24)
    tinker = lambda x, y, z: rot({**STAND}, (10, 0, x * 60), (14, 0, -x * 60), gun=((0.12 + x, 0.44 + y, 1.04 + z), (-0.35, 0.85, 0.1), (-0.5, 0, 0.8)), left=((-0.13 + x * 0.4, 0.36 - y, 1.04 - z * 0.5), (0.35, 0.85, 0.0), (0.5, 0, 0.8)))
    c["work"] = through((0, tinker(0, 0, 0)), (12, tinker(0.03, 0.03, 0.03)), (22, tinker(-0.02, 0.01, 0)), (36, tinker(0.04, -0.03, 0.05)), (50, tinker(-0.01, 0.03, -0.01)), 64)
    fix = lambda x, z: rot(KNEEL, (12, 0, x * 50), (12, 0, -x * 50), gun=((0.13 + x, 0.48, 0.62 + z), (-0.3, 0.9, 0.0), (-0.5, 0, 0.8)), left=((-0.13 + x * 0.3, 0.40, 0.62 - z * 0.5), (0.3, 0.9, 0.0), (0.5, 0, 0.8)))
    c["fix"] = through((0, fix(0, 0)), (10, fix(0.03, 0.04)), (20, fix(-0.03, 0.0)), (32, fix(0.02, 0.06)), (46, fix(0.0, -0.02)), 58)
    broom = lambda x, y: rot({**STAND, **both((0.10 + x * 0.25, 0.34 + y, 0.92), (-0.05 - x, -0.42 + y, 0.88), 0.40)}, (10, 0, -x * 26), (8, 0, x * 10))
    c["sweep"] = through((0, broom(0.30, 0.0)), (14, broom(-0.10, 0.06)), (20, broom(-0.28, 0.08)), (30, broom(0.0, -0.04)), 40)
    ladle = lambda p: rot({**STAND, "left": ((-0.225, 0.030, 1.060), (0.55, 0.75, -0.35), (-0.3, 0.3, 1)), "pole_l": (-0.95, -0.35, 1.10)}, (14, 0, 4 * math.cos(p)), (12, 0, 0), gun=fist((0.12 + 0.05 * math.cos(p), 0.52 + 0.05 * math.sin(p), 1.14), (0.12 * math.cos(p), -0.25 + 0.12 * math.sin(p), 0.95), (-0.5, 0.85, 0)))
    c["stir"] = cycle(8, 56, ladle)
    c["drink"] = through((0, rot({**STAND, "left": REST_L}, (0, 0, 0), (4, 0, 4), gun=mug((0.20, 0.34, 1.08), (0, 0, 1)))), (50, rot({**STAND, "left": REST_L}, (-1, 0, 3), (0, 0, -10), gun=mug((0.20, 0.34, 1.10), (0, 0, 1)))),
                         (64, rot({**STAND, "left": REST_L}, (-4, 0, 0), (-8, 0, 0), gun=mug((0.07, 0.25, 1.52), (0.05, -0.6, 0.8)))), (80, rot({**STAND, "left": REST_L}, (-6, 0, 0), (-16, 0, 0), gun=mug((0.07, 0.22, 1.56), (0.05, -0.88, 0.45)))), 100)
    shade = lambda a: rot({**STAND, "left": ((-0.225, 0.030, 1.060), (0.55, 0.75, -0.35), (-0.3, 0.3, 1)), "pole_l": (-0.95, -0.35, 1.10), "pole_r": (0.9, 0.2, 1.2)}, (0, 0, a), (-4, 0, a * 1.4), gun=((0.13 - a * 0.0052, 0.20, 1.745), (-0.95, 0.25, 0.1), (0.1, 0.8, -0.6)))
    c["look"] = through((0, shade(0)), (30, shade(14)), (60, shade(12)), (90, shade(-14)), (118, shade(-12)), 140)
    hi = lambda x: rot({**STAND, "left": REST_L}, (-2, 0, 0), (-4, 0, 0), gun=((0.34 + x, 0.22, 1.66), (x * 2, 0.1, 1), (-1, 0.1, 0)))
    c["wave"] = [(0, rot({**STAND, "gun": REST_R, "left": REST_L})), (10, hi(0)), (17, hi(0.08)), (24, hi(-0.05)), (31, hi(0.08)), (38, hi(0)), (50, rot({**STAND, "gun": REST_R, "left": REST_L}))]
    flat = {"hips_rot": (84, 0, 0), "hips_pos": (0, 0, -0.80), "head_rot": (8, 0, 0), "foot_r": (0.13, 0.84, 0.13), "foot_l": (-0.13, 0.80, 0.13), "knee_r": (0.25, 0.45, 0.9), "knee_l": (-0.25, 0.40, 0.9), "foot_r_dir": (0.3, 0.35, 0.9), "foot_l_dir": (-0.3, 0.35, 0.9),
            "gun": ((0.10, -0.22, 0.34), (-0.9, 0.3, 0.05), (0, -0.9, 0.2)), "left": ((-0.16, -0.26, 0.31), (0.9, 0.3, 0.05), (0, -0.9, 0.2)), "pole_r": (0.8, -0.2, 0.2), "pole_l": (-0.8, -0.2, 0.2)}
    c["sleep"] = through((0, flat), (60, rot(flat, (1.5, 0, 0), (1, 0, 4))), 120)
    # ---- on the hunt, with a rifle
    low_ready = {"gun": ((0.17, 0.32, 1.12), (-0.55, 0.80, -0.22)), "hold": (0.24, 0.03, "under")}
    c["rifle"] = breathe({**STAND, **low_ready}, 80, 18)
    c["rifle_walk"] = cycle(8, 32, lambda p: rot({**stride(p), **low_ready}, (4, 0, -4 * math.sin(p)), (-2, 0, 3 * math.sin(p))))
    c["sneak"] = cycle(8, 44, lambda p: rot({**stride(p, 0.27, 0.01, 0.17), **{**low_ready, "gun": ((0.15, 0.34, 0.98), (-0.25, 0.95, -0.05))}}, (22, 0, -4 * math.sin(p)), (-14, 0, 3 * math.sin(p))))
    aim = {**KNEEL, "gun": ((0.13, 0.42, 0.93), (0, 1, 0.0)), "hold": (0.26, 0.03, "under")}
    c["kneel_aim"] = through((0, rot(aim, (5, 0, -16), (2, 0, 14))), (40, rot(aim, (6, 0, -16), (2, 0, 14))), 80)
    c["kneel_shoot"] = [(0, rot(aim, (5, 0, -16), (2, 0, 14))), (2, rot({**aim, "gun": ((0.13, 0.37, 0.96), (0, 1, 0.07))}, (1, 0, -16), (0, 0, 14))), (14, rot(aim, (5, 0, -16), (2, 0, 14)))]
    return c


def main():
    E.ahl.clear_scene()
    bpy.context.scene.render.fps = 30
    arm = build_rig()
    b = Body({"m": E.mat("m", (0.5, 0.5, 0.5))})
    for bone in arm.data.bones:  # a speck on every bone keeps the skeleton in the file
        b.box("m", (0.004, 0.004, 0.004), tuple(bone.head_local), {bone.name: 1.0})
    for name, keys in clips().items():
        if name != "sleep":  # written with + for leaning forward and looking down, the rig counts the other way
            keys = [(f, {**k, **{r: (-k[r][0],) + tuple(k[r][1:]) for r in ("chest_rot", "head_rot") if r in k}}) for f, k in keys]
        E.cast.key_npc_action(arm, name, keys, pose)
    mesh = E.ahl.finalize_mesh_with_smooth_weights("people_clips", b.bm, b.mats, b.vw, arm, uv_scale=1.0)
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    E.ahl.export_glb_webp(os.path.join(E.ROOT, "models", "characters", "people_clips.glb"), anims=True)


if __name__ == "__main__":
    main()
    print("CLIPS_OK")
