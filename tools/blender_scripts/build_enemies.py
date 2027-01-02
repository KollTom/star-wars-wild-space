"""
Star Wars: Wild Space - the enemy cast. Eight fighters with their own body, outfit and way of holding their gun,
on the townspeople's rig plus Hand.R, Hand.L and WeaponSocket.R.
Run: python3 tools/blender_scripts/build_enemies.py [names]      (needs bpy)

Every pose is written from the gun: say where the gun is and where it points, and both arms are solved to hold it.
"""
import math
import os
import sys
import tempfile
import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.chdir(tempfile.mkdtemp())  # the shared libraries create their Windows folders in the working directory
import build_mos_cast_v2 as cast
ahl = cast.ahl
ROOT = os.path.join(HERE, "..", "..", "assets")
TEX = os.path.join(ROOT, "textures", "characters")
KESS = os.path.join(ROOT, "textures", "kessara")

HIPS, CHEST, HEAD = {"Hips": 1.0}, {"Chest": 1.0}, {"Head": 1.0}
SIDES = (("R", 1.0), ("L", -1.0))
UP = Vector((0, 0, 1))


class Body:
    """Collects weighted geometry. Materials are named, so a costume reads as plain shapes."""

    def __init__(self, mats):
        self.bm, self.vw, self.mats, self.ids = bmesh.new(), [], list(mats.values()), {k: i for i, k in enumerate(mats)}

    def tube(self, mat, rings, segs=18, shape=None, caps=True, fwd=(0, 1, 0)):
        """rings: (pos, rx, ry, weights). mat is one name or one per ring."""
        names = [mat] * len(rings) if isinstance(mat, str) else mat
        ahl.add_lofted_tube(self.bm, [{"pos": p, "rx": rx, "ry": ry, "mat": self.ids[m], "w": w, **({"shape": shape} if shape else {})}
                                      for (p, rx, ry, w), m in zip(rings, names)], self.vw, segs=segs, cap_start=caps, cap_end=caps, hint_fwd=Vector(fwd))

    def box(self, mat, size, at, w, rot=(0, 0, 0), bevel=0.006, taper=1.0, segs=1):
        ahl.add_weighted_box(self.bm, self.ids[mat], size, at, rot, min(bevel, min(size) * 0.42), taper, False, w, self.vw, segs=segs)

    def cyl(self, mat, r, depth, at, w, rot=(0, 0, 0), segs=16, r2=None):
        ahl.add_weighted_cyl(self.bm, self.ids[mat], r, depth, at, rot, segs, r2, True, w, self.vw)

    def ball(self, mat, radii, at, w, rot=(0, 0, 0), segs=16, rings=10, keep=None):
        """Ellipsoid; keep(v) drops the part of it where it returns False."""
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=segs, v_segments=rings, radius=1.0)
        if keep:
            bmesh.ops.delete(t, geom=[v for v in t.verts if not keep(v.co)], context='VERTS')
        turn = cast._eq(*rot).to_matrix()
        for v in t.verts:
            v.co = Vector(at) + turn @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
        ahl._commit_weighted(self.bm, t, self.ids[mat], True, w, self.vw)

    def rope(self, mat, pts, r, w, segs=8):
        n = len(pts)
        self.tube(mat, [(p, r, r, w[i] if isinstance(w, list) else w) for i, p in enumerate(pts)], segs, fwd=(0.3, 0.2, 1) if n else None)


# ---------------------------------------------------------------- skeleton, hands and holding a gun

GRIP = Vector((0, 0.066, 0.034))   # where a gun's origin sits, seen from the wrist (hand axes: X right, Y knuckles, Z thumb)


def build_rig():
    arm = cast.build_npc_rig_aaa()
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones
    for side, _ in SIDES:
        fore = eb[f"Forearm.{side}"]
        d = (fore.tail - fore.head).normalized()
        hand = eb.new(f"Hand.{side}")
        hand.head, hand.tail, hand.parent = fore.tail, fore.tail + d * 0.09, fore
        hand.align_roll(UP)
    hand = eb["Hand.R"]
    sock = eb.new("WeaponSocket.R")
    sock.head = hand.head + hand.matrix.to_3x3() @ GRIP
    sock.tail = sock.head + (hand.tail - hand.head)
    sock.parent = hand
    sock.align_roll(UP)
    bpy.ops.object.mode_set(mode='OBJECT')
    return arm


def add_fists(b, arm, mat, finger=None, guard=None):
    """Closed hands with real fingers around a grip-sized hole."""
    for side, s in SIDES:
        w = {f"Hand.{side}": 1.0}
        rest = arm.data.bones[f"Hand.{side}"].matrix_local
        at = lambda x, y, z: rest @ Vector((s * x, y, z))
        fwd = rest.to_3x3() @ UP
        b.tube(mat, [(at(0.004, -0.012, 0.000), 0.024, 0.034, {f"Hand.{side}": 0.5, f"Forearm.{side}": 0.5}), (at(0.010, 0.020, 0.000), 0.024, 0.042, w),
                     (at(0.020, 0.052, 0.000), 0.017, 0.044, w), (at(0.024, 0.076, 0.000), 0.013, 0.041, w)], 12, fwd=fwd)
        for i in range(4):
            z = 0.031 - i * 0.0205
            r = 0.0108 - 0.0008 * (i == 3)
            pts = [at(0.026, 0.070, z), at(0.026, 0.092, z), at(0.010, 0.106, z), at(-0.012, 0.104, z), at(-0.028, 0.088, z), at(-0.030, 0.068, z)]
            b.tube(finger or mat, [(p, r, r, w) for p in pts], 8, fwd=fwd)
        b.tube(finger or mat, [(at(-0.002, 0.014, 0.026), 0.013, 0.013, w), (at(-0.022, 0.040, 0.040), 0.0125, 0.0125, w), (at(-0.030, 0.066, 0.044), 0.011, 0.011, w), (at(-0.028, 0.088, 0.040), 0.009, 0.009, w)], 8, fwd=fwd)
        if guard:
            m = rest.to_3x3()
            e = m.to_euler('XYZ')
            t = bmesh.new()
            bmesh.ops.create_cube(t, size=1.0)
            for v in t.verts:
                v.co = at(0.038 + v.co.x * 0.014, 0.044 + v.co.y * (0.062 - 0.014 * (v.co.x > 0)), v.co.z * (0.080 - 0.018 * (v.co.x > 0)))
            ahl._commit_weighted(b.bm, t, b.ids[guard], False, w, b.vw)


def solve_hand(arm, side, wrist, knuckles, thumb, pole):
    shoulder = arm.pose.bones[f"UpperArm.{side}"].matrix.translation
    reach = (wrist - shoulder).length
    if reach > 0.497:
        print(f"REACH {arm.animation_data.action.name} {side} {reach:.3f}")
    ahl.solve_two_bone_ik_clean(arm, f"UpperArm.{side}", f"Forearm.{side}", wrist, Vector(pole))
    ahl.set_bone_world_axes(arm, f"Hand.{side}", knuckles, thumb)


def pose(arm, k):
    """cast.apply_npc_pose for legs and torso, then the arms: gun=(grip, direction[, up]), hold=(along, below, style) or left=(wrist, knuckles, thumb)."""
    cast.apply_npc_pose(arm, k)
    pole_r, pole_l = k.get("pole_r", (0.62, -0.35, 0.95)), k.get("pole_l", (-0.62, -0.30, 0.90))
    if "gun" not in k:
        for side, s in SIDES:
            hand, out = Vector(k["hand_" + side.lower()]), Vector((s * 0.12, 0.10, -1.0))
            solve_hand(arm, side, hand, out, Vector((0, 1, 0.1)), pole_r if side == "R" else pole_l)
        return
    grip, d, up = Vector(k["gun"][0]), Vector(k["gun"][1]).normalized(), Vector(k["gun"][2]) if len(k["gun"]) > 2 else UP
    m = ahl.mat_from_bone_axes(d, up)
    solve_hand(arm, "R", grip - m @ GRIP, m.col[1], m.col[2], pole_r)
    if "left" in k:
        wrist, kn, th = (Vector(v) for v in k["left"])
        solve_hand(arm, "L", wrist, kn, th, pole_l)
    else:
        along, below, style = k["hold"]
        p = grip + m @ Vector((0, along, -below))
        if style == "under":     # palm under the fore-end, fingers around it
            kn, th = m @ Vector((0.42, 0.25, 0.86)), m.col[1]
        elif style == "over":    # carrying handle
            kn, th = m @ Vector((0.55, 0.35, -0.70)), m @ Vector((0, 1, 0))
        else:                    # upright grip, or wrapped around the other hand
            kn, th = m @ Vector((0.50, 0.86, 0.0)), m.col[2]
        hm = ahl.mat_from_bone_axes(kn, th)
        shoulder = arm.pose.bones["UpperArm.L"].matrix.translation
        while style != "grip" and along > 0.13 and (p - hm @ Vector((0, 0.066, 0)) - shoulder).length > 0.49:  # slide back along the gun until the arm reaches
            along -= 0.01
            p = grip + m @ Vector((0, along, -below))
        solve_hand(arm, "L", p - hm @ Vector((0, 0.066, 0)), hm.col[1], hm.col[2], pole_l)


def loop3(a, b, n):
    return [(0, a), (n // 2, b), (n, a)]


def nudge(k, gun=(0, 0, 0), **more):
    """The same pose with the gun moved a little, for breathing, walking and recoil."""
    out = {**k, **more}
    if "gun" in k:
        out["gun"] = (tuple(Vector(k["gun"][0]) + Vector(gun)),) + tuple(k["gun"][1:])
    return out


def animate(arm, carry, aim, stride=0.28, bob=0.03, hunch=0.0, kick=(0, -0.045, 0.020), gesture=None, strike=None, fall=1):
    """All seven clips from two poses: how this fighter carries the gun and how it aims."""
    bpy.context.scene.render.fps = 30
    key = lambda name, keys: cast.key_npc_action(arm, name, keys, pose)
    lean = lambda k, x=0.0, z=0.0: {**k, "chest_rot": tuple(Vector(k.get("chest_rot", (0, 0, 0))) + Vector((x - hunch, 0, z)))}
    c, a = lean(carry), lean(aim)
    key("idle", loop3(c, nudge(lean(carry, -1.5, 2), (0, 0.004, 0.010), head_rot=tuple(Vector(carry.get("head_rot", (0, 0, 0))) + Vector((-2, 0, -14)))), 60))
    walk = []
    for i in range(9):
        s, cc = math.sin(i / 8 * math.tau), math.cos(i / 8 * math.tau)
        ry, ly = s * stride, -s * stride
        k = nudge(lean(carry, -4, -s * 5), (0.006 * s, 0.012 * s, 0.012 * abs(cc) - abs(s) * bob), hips_pos=(0, 0, -abs(s) * bob),
                  foot_r=(0.125, ry, 0.09 + max(0.0, cc) * 0.11), foot_l=(-0.125, ly, 0.09 + max(0.0, -cc) * 0.11),
                  knee_r=(0.135, max(0.28, ry + 0.55), 0.50), knee_l=(-0.135, max(0.28, ly + 0.55), 0.50))
        k.pop("hips_rot", None)
        if "gun" not in k:
            k["hand_r"], k["hand_l"] = (0.30, 0.04 - s * 0.16, 0.92), (-0.30, 0.04 + s * 0.16, 0.92)
        if "R" in k.get("swing", ""):     # townspeople: empty hands swing, the other one carries
            k["gun"] = ((0.30, 0.05 - s * 0.17, 0.86 + max(0.0, -s) * 0.05), (0.08, 0.12 - s * 0.30, -1), (-0.15, 1, 0.1))
        if "L" in k.get("swing", ""):
            k["left"] = ((-0.29, 0.04 + s * 0.16, 0.93 + max(0.0, s) * 0.05), (-0.08, 0.12 + s * 0.30, -1), (0.15, 1, 0.1))
        walk.append((i * 4, k))
    key("walk", walk)
    if isinstance(gesture, list):         # a slow round of poses instead of one gesture
        key("talk", [(i * 20, lean(g)) for i, g in enumerate(gesture + gesture[:1])])
    else:
        g = gesture or {**carry, "left": ((-0.30, 0.30, 1.16), (-0.2, 0.8, 0.45), (0.2, -0.4, 0.9))}
        g.pop("hold", None)
        up = {**g, "left": ((-0.27, 0.34, 1.26), (0.1, 0.8, 0.6), (0.2, -0.5, 0.9))} if gesture is None else g
        key("talk", loop3(lean(g, 0, -3), nudge(lean(up, -2, 4), (0, 0, 0.01), head_rot=tuple(Vector(g.get("head_rot", (0, 0, 0))) + Vector((-5, 0, 6)))), 28))
    key("aim_blaster", loop3(a, nudge(lean(aim, 0.6), (0, 0.003, 0.004)), 40))
    if strike:
        key("shoot_recoil", [(f, lean(k)) for f, k in strike])
    else:
        key("shoot_recoil", [(0, a), (2, nudge(lean(aim, 3), kick)), (10, a)])
    hurt = nudge(lean(carry, -20, 16), (0.02, 0.05, 0.02), head_rot=(-14, 0, 12))
    key("hit_stagger", [(0, c), (3, hurt), (12, c)])
    # Down on the back or on the face, the gun arm flung out
    arms = {"hand_r": (0.42, 0.16, 0.98), "hand_l": (-0.42, 0.10, 0.94)}
    drop = {"hips_rot": (88 * fall, 0, 4), "hips_pos": (0, 0, -0.77), "foot_r": (0.20, 0.80 * fall, 0.13), "foot_l": (-0.16, 0.76 * fall, 0.13), "knee_r": (0.30, 0.45 * fall, 0.9), "knee_l": (-0.2, 0.40 * fall, 0.9),
            "foot_r_dir": (0.3, 0.45 * fall, 0.9 * fall), "foot_l_dir": (-0.2, 0.45 * fall, 0.9 * fall), "hand_r": (0.60, -0.42 * fall, 0.14), "hand_l": (-0.56, -0.30 * fall, 0.14), "pole_r": (0.5, -0.2 * fall, 0.9), "pole_l": (-0.5, -0.2 * fall, 0.9)}
    mid = {"hips_rot": (40 * fall, 0, 0), "hips_pos": (0, -0.10 * fall, -0.34), "chest_rot": (10, 0, 6), "hand_r": (0.46, 0.05, 0.86), "hand_l": (-0.46, 0.05, 0.80)}
    key("defeated", [(0, {**c, **({} if "gun" in c else arms)}), (7, mid), (15, drop), (24, drop)])


def join_face(arm, body, path):
    """Puts a head from tools/character_sculpt on the body: moved from the heroes' eye height to this rig's."""
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    head = next(o for o in bpy.data.objects if o not in old and o.type == 'MESH' and o.data.materials)
    for o in [o for o in bpy.data.objects if o not in old and o is not head]:
        bpy.data.objects.remove(o)
    world = head.matrix_world.copy()
    head.parent = None
    head.matrix_world = Matrix()
    groups = {n: head.vertex_groups.new(name=n) for n in ("Head", "Chest")}
    for v in head.data.vertices:
        co = world @ v.co
        v.co = (co.x * 1.07, co.y * 1.05, (co.z - 1.676) * 1.05 + 1.650)
        up = min(1.0, max(0.0, (v.co.z - 1.40) / 0.12)) if v.co.y < 0.075 else 1.0     # a long beard moves with the head
        groups["Head"].add([v.index], up, 'REPLACE')
        groups["Chest"].add([v.index], 1.0 - up, 'REPLACE')
    head.data.uv_layers[0].name = body.data.uv_layers[0].name
    like = body.data.color_attributes[0]
    white = head.data.color_attributes.new(like.name, like.data_type, like.domain)
    white.data.foreach_set("color", [1.0] * (4 * len(white.data)))
    head.data.materials[0].name = "FaceSkin"     # "Skin": bounty targets get their own skin colour
    bpy.ops.object.select_all(action='DESELECT')
    head.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()


def ship(arm, b, name, face=None):
    mesh = ahl.finalize_mesh_with_smooth_weights(name, b.bm, b.mats, b.vw, arm, uv_scale=1.35)
    # The lofts can wind either way around; make every shell face outwards
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh.data)
    bm.free()
    mesh.data.set_sharp_from_angle(angle=math.radians(38))
    if face:
        join_face(arm, mesh, face)
    ahl.verify_rig_sanity(arm, [("idle", 0, False), ("walk", 0, False), ("aim_blaster", 0, True)], label=name)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix()
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    ahl.export_glb_webp(os.path.join(ROOT, "models", "characters", name + ".glb"), anims=True)
    print("TRIS", name, sum(len(p.vertices) - 2 for p in mesh.data.polygons))


# ---------------------------------------------------------------- shared body parts

def mat(name, tint, rough=0.6, metal=0.0, tex=None, glow=0.0):
    folder = KESS if tex and os.path.exists(os.path.join(KESS, tex + "_albedo.png")) else TEX
    c = (*tint, 1.0)
    return ahl.make_pbr_mat(name, folder, tex, tuple(v * 0.05 for v in tint) + (1.0,) if glow else c, rough, metal, (c, glow) if glow else None)


def torso(b, low, mid, top, neck, bulk=1.0, belly=1.0):
    w = bulk
    b.tube([low, low, mid, top, top, top, neck], [
        ((0, 0.000, 0.86), 0.148, 0.110, HIPS), ((0, 0.002, 0.96), 0.168 * belly, 0.124 * belly, HIPS),
        ((0, 0.002, 1.08), 0.156 * w * belly, 0.118 * w * belly, {"Hips": 0.6, "Chest": 0.4}), ((0, 0.004, 1.22), 0.172 * w, 0.124 * w, {"Hips": 0.15, "Chest": 0.85}),
        ((0, 0.006, 1.34), 0.198 * w, 0.134 * w, CHEST), ((0, 0.002, 1.43), 0.200 * w, 0.120 * w, CHEST), ((0, 0.000, 1.51), 0.074, 0.070, {"Chest": 0.6, "Head": 0.4})], 22)


def arms(b, sleeve, fore, bulk=1.0, cuff=None):
    for side, s in SIDES:
        u, f = f"UpperArm.{side}", f"Forearm.{side}"
        k = bulk
        b.tube([sleeve, sleeve, sleeve, sleeve, fore, fore, cuff or fore], [
            ((s * 0.150, 0, 1.418), 0.074 * k, 0.076 * k, {"Chest": 0.6, u: 0.4}), ((s * 0.225, 0, 1.404), 0.070 * k, 0.070 * k, {u: 0.9, "Chest": 0.1}), ((s * 0.340, 0, 1.360), 0.058 * k, 0.058 * k, {u: 1.0}),
            ((s * 0.450, 0, 1.320), 0.050 * k, 0.050 * k, {u: 0.5, f: 0.5}), ((s * 0.530, 0, 1.292), 0.051 * k, 0.050 * k, {f: 1.0}),
            ((s * 0.620, 0, 1.261), 0.040 * k, 0.041 * k, {f: 1.0}), ((s * 0.682, 0, 1.239), 0.033 * k, 0.036 * k, {f: 0.7, f"Hand.{side}": 0.3})], 14)


def arm_plate(b, m, side, t0, t1, r0, r1, bone, lip=None, flat=0.95):
    """Armour sleeve along the arm: t runs 0 at the shoulder joint to 1 at the wrist."""
    s = 1.0 if side == "R" else -1.0
    at = lambda t: Vector((s * (0.20 + 0.48 * t), 0, 1.41 - 0.17 * t))
    w = {f"{bone}.{side}": 1.0}
    tm = (t0 + t1) / 2
    b.tube(m, [(at(t0), r0 * 0.94, r0 * 0.94, w), (at(t0 + 0.015), r0, r0 * flat, w), (at(tm), (r0 + r1) * 0.515, (r0 + r1) * 0.515 * flat, w), (at(t1 - 0.015), r1, r1 * flat, w), (at(t1), r1 * 0.94, r1 * 0.94, w)], 14)
    if lip:
        b.tube(lip, [(at(t1 - 0.004), r1 * 1.05, r1 * 1.05 * flat, w), (at(t1 + 0.022), r1 * 1.05, r1 * 1.05 * flat, w)], 14)


def legs(b, thigh, shin, boot, sole, bulk=1.0, flare=1.0, shaft=0.40):
    for side, s in SIDES:
        t, sh, ft = f"Thigh.{side}", f"Shin.{side}", f"Foot.{side}"
        x, k = s * 0.112, bulk
        b.tube([thigh, thigh, thigh, thigh, shin, shin, shin], [
            ((x * 0.90, 0.000, 0.95), 0.094 * k, 0.100 * k, {"Hips": 0.55, t: 0.45}), ((x * (1 + 0.10 * (flare - 1)), 0.004, 0.80), 0.088 * k * flare, 0.094 * k * flare, {t: 1.0}),
            ((x, 0.008, 0.62), 0.072 * k * (1 + (flare - 1) * 0.4), 0.077 * k, {t: 0.9, sh: 0.1}), ((x, 0.012, 0.50), 0.063 * k, 0.068 * k, {t: 0.5, sh: 0.5}),
            ((x, 0.000, 0.38), 0.063 * k, 0.069 * k, {t: 0.05, sh: 0.95}), ((x, -0.010, 0.20), 0.051 * k, 0.056 * k, {sh: 1.0}), ((x, -0.010, 0.09), 0.048 * k, 0.054 * k, {sh: 0.8, ft: 0.2})], 16)
        ahl.add_sculpted_boot_foot_aaa(b.bm, b.vw, b.ids[boot], b.ids[sole], x, ft, sh)
        if shaft:
            b.tube(boot, [((x, -0.008, 0.085), 0.058 * k, 0.064 * k, {sh: 0.6, ft: 0.4}), ((x, -0.010, 0.16), 0.058 * k, 0.063 * k, {sh: 1.0}), ((x, -0.004, shaft - 0.05), 0.070 * k, 0.076 * k, {sh: 1.0}), ((x, -0.002, shaft), 0.071 * k, 0.077 * k, {sh: 1.0})], 16)


def leg_plate(b, m, side, z0, z1, r0, r1, bone, front=0.0, depth=1.06):
    s = 1.0 if side == "R" else -1.0
    w, x = {f"{bone}.{side}": 1.0}, s * 0.112
    y = lambda z: 0.006 if z > 0.45 else -0.004
    zm = (z0 + z1) / 2
    b.tube(m, [((x, y(z0), z0), r0 * 0.93, r0 * 0.93 * depth, w), ((x, y(z0), z0 - 0.012), r0, r0 * depth, w), ((x, y(zm) + front, zm), (r0 + r1) * 0.51, (r0 + r1) * 0.51 * depth, w), ((x, y(z1), z1 + 0.012), r1, r1 * depth, w), ((x, y(z1), z1), r1 * 0.93, r1 * 0.93 * depth, w)], 18)


def belt(b, leather, buckle, pouches=(), z=1.03, r=1.0, w=None):
    w = w or {"Hips": 0.85, "Chest": 0.15}
    b.tube(leather, [((0, 0.002, z - 0.034), 0.176 * r, 0.132 * r, w), ((0, 0.002, z - 0.028), 0.181 * r, 0.137 * r, w), ((0, 0.002, z + 0.028), 0.179 * r, 0.135 * r, w), ((0, 0.002, z + 0.034), 0.174 * r, 0.130 * r, w)], 24)
    if buckle:
        b.box(buckle, (0.070, 0.022, 0.056), (0, 0.140 * r, z), w)
    for ang, size, m in pouches:
        a = math.radians(ang)
        b.box(m, size, (math.sin(a) * 0.190 * r, math.cos(a) * 0.146 * r, z - 0.010), w, (0, 0, -ang))


def drape(fold, waves, front=0.35):
    """Section of a cape: a folded shell behind the body, its front half pressed against the back."""
    def fn(ang, rx, ry):
        ca, sa = math.cos(ang), math.sin(ang)
        return ca * rx, (sa * ry * (1.0 + fold * math.sin(ang * waves)) if sa < 0 else -sa * ry * front)
    return fn


def cape(b, m, top=1.50, hem=0.10, wide=1.0, fold=0.12, waves=9, ragged=False):
    leg = {"Hips": 0.70, "Thigh.L": 0.15, "Thigh.R": 0.15}
    zs = [top, top - 0.06, top - 0.27, 0.95, (0.95 + hem) / 2, hem] if hem < 0.8 else [top, top - 0.06, top - 0.16, (top + hem) / 2, hem]
    ws = [CHEST, CHEST, CHEST, {"Hips": 0.7, "Chest": 0.3}, leg, leg] if hem < 0.8 else [CHEST, CHEST, CHEST, CHEST, {"Chest": 0.6, "Hips": 0.4}]
    rx = [0.150, 0.250, 0.290, 0.300, 0.330, 0.370]
    ry = [0.062, 0.105, 0.128, 0.165, 0.215, 0.260]
    y = [-0.050, -0.066, -0.085, -0.090, -0.110, -0.135]
    n = len(zs)
    before = len(b.vw)
    # Each ring gets its own fold depth, deeper towards the hem
    for i in range(n - 1):
        pass
    names = b.ids[m]
    ahl.add_lofted_tube(b.bm, [{"pos": (0, y[i], zs[i]), "rx": rx[i] * wide, "ry": ry[i], "mat": names, "w": ws[i], "shape": drape(fold * i / (n - 1), waves)} for i in range(n)], b.vw, segs=44, cap_start=True, cap_end=False)
    if ragged:
        for v, _ in b.vw[before:]:
            if v.co.z < hem + 0.02:
                v.co.z += 0.075 * abs(math.sin(v.co.x * 37.0)) + 0.030 * math.sin(v.co.x * 91.0)


def hood(b, m, big=1.0, gap=0.55, peak=0.0):
    """Hood around the head, open at the face."""
    def fn(ang, rx, ry):
        ca, sa = math.cos(ang), math.sin(ang)
        k = max(0.0, sa)
        return ca * rx * (1 - 0.10 * k), sa * ry * (1.0 - gap * k ** 3)
    n = {"Head": 0.6, "Chest": 0.4}
    b.tube(m, [((0, -0.010, 1.440), 0.185 * big, 0.150 * big, CHEST), ((0, -0.012, 1.500), 0.142 * big, 0.136 * big, n), ((0, -0.014, 1.570), 0.120 * big, 0.136 * big, HEAD), ((0, -0.012, 1.680), 0.124 * big, 0.146 * big, HEAD), ((0, -0.012, 1.696), 0.119 * big, 0.140 * big, HEAD)], 28, fn, caps=False)
    b.tube(m, [((0, -0.012, 1.680), 0.124 * big, 0.146 * big, HEAD), ((0, -0.014, 1.760), 0.116 * big, 0.142 * big, HEAD), ((0, -0.022, 1.815), 0.086 * big, 0.112 * big, HEAD), ((0, -0.040 - peak, 1.838 + peak * 0.4), 0.030, 0.042, HEAD)], 28,
           lambda a, rx, ry: (math.cos(a) * rx * (1 - 0.10 * max(0.0, math.sin(a))), math.sin(a) * ry * (1.0 - 0.10 * max(0.0, math.sin(a)))))


def face(b, skin, hair, white, iris, **kw):
    ahl.add_sculpted_head_aaa(b.bm, b.vw, b.ids[skin], b.ids[hair], b.ids[white], b.ids[iris], base_z=1.48, head_bone="Head", neck_bone="Head", **kw)


DOME = ((0.0, 0.96), (0.06, 1.0), (0.40, 0.985), (0.60, 0.92), (0.78, 0.78), (0.90, 0.57), (0.97, 0.33), (1.0, 0.10))


def skull(b, m, z0=1.545, wide=1.0, deep=1.0, top=1.815, y=0.004, ridge=None, width=0.016):
    """Smooth helmet dome down to z0, with an optional raised ridge from brow to neck."""
    h = top - z0
    b.tube(m, [((0, y, z0 + h * t), 0.114 * wide * r, 0.132 * deep * r, HEAD) for t, r in DOME], 26)
    if ridge:
        side = lambda s, ts: [((0, y + s * 0.132 * deep * r, z0 + h * t), 0.008, width, HEAD) for t, r in ts]
        b.tube(ridge, side(1, DOME[4:]) + side(-1, DOME[:3:-1]), 10, fwd=(1, 0, 0))


# ---------------------------------------------------------------- poses shared by gun type

def rifle_poses(along, below=0.0, z=1.345, tilt=0.0):
    legs_apart = {"foot_l": (-0.135, 0.17, 0.09), "foot_r": (0.165, -0.15, 0.09), "foot_r_dir": (0.55, 0.85, -0.32), "knee_r": (0.32, 0.50, 0.50), "hips_pos": (0, 0, -0.035)}
    carry = {"chest_rot": (0, 0, -14), "head_rot": (0, 0, 10), "gun": ((0.150, 0.205, 1.175), (-0.72, 0.56, -0.30), (0.2, 0.3, 1)), "hold": (along * 0.86, below, "under"),
             "foot_l": (-0.135, 0.06, 0.09), "foot_r": (0.150, -0.05, 0.09), "foot_r_dir": (0.3, 0.95, -0.32)}
    aim = {"chest_rot": (3, 0, -40), "head_rot": (0, 8, 4), "gun": ((0.135, 0.245, z), (0, 1, tilt)), "hold": (along, below, "under"), **legs_apart}
    return carry, aim


# ---------------------------------------------------------------- the cast

def build_raider():
    """Desert marauder: horned iron mask, one huge spiked shoulder, bare wrapped arms, blood-red half cape."""
    m = {"cloth": mat("RaiderTunic", (0.42, 0.27, 0.16), 0.9, 0, "cloth_tunic"), "red": mat("RaiderPoncho", (0.42, 0.055, 0.035), 0.92, 0, "cloth_tunic"), "leather": mat("RaiderLeather", (0.42, 0.30, 0.22), 0.65, 0, "leather_worn"),
         "iron": mat("RaiderIron", (0.105, 0.105, 0.115), 0.42, 0.75), "rust": mat("RaiderRust", (0.30, 0.115, 0.045), 0.7, 0.45), "bone": mat("RaiderBone", (0.58, 0.49, 0.35), 0.7), "skin": mat("RaiderSkin", (0.33, 0.20, 0.13), 0.65),
         "wrap": mat("RaiderWrap", (0.36, 0.27, 0.18), 0.95), "eye": mat("RaiderEye", (1.0, 0.14, 0.01), glow=1.4), "paint": mat("RaiderPaint", (0.50, 0.035, 0.02), 0.6)}
    arm, b = build_rig(), Body(m)
    torso(b, "cloth", "leather", "leather", "cloth", 1.05)
    arms(b, "skin", "wrap", 1.08)
    legs(b, "cloth", "cloth", "leather", "iron", 1.06, 1.12, 0.36)
    add_fists(b, arm, "wrap", "skin")
    belt(b, "leather", "bone", [(-60, (0.070, 0.050, 0.085), "leather"), (75, (0.060, 0.050, 0.100), "leather"), (150, (0.080, 0.050, 0.070), "leather")])
    # Scrap-metal chest plate held by straps, bandolier with power cells
    b.box("iron", (0.250, 0.040, 0.190), (0.010, 0.128, 1.330), CHEST, (-6, 4, 0), 0.014, 0.88)
    b.box("rust", (0.110, 0.030, 0.120), (0.062, 0.150, 1.320), CHEST, (-6, -7, 0), 0.008)
    for x, z in ((0.018, 1.366), (0.104, 1.360), (0.022, 1.276), (0.100, 1.272)):
        b.cyl("bone", 0.0075, 0.012, (x, 0.170, z), CHEST, (90, 0, 0), 8)
    for i in range(9):
        t = i / 8
        x = -0.185 + 0.350 * t
        b.box("iron" if i % 2 else "bone", (0.026, 0.026, 0.066), (x, 0.170 - 0.55 * x * x, 1.420 - 0.330 * t), CHEST if t < 0.7 else {"Chest": 0.5, "Hips": 0.5}, (0, -47, 0))
    b.tube("leather", [((-0.190 + 0.360 * t, 0.152 - 0.55 * (-0.190 + 0.360 * t) ** 2, 1.425 - 0.340 * t), 0.012, 0.030, CHEST if t < 0.7 else {"Chest": 0.5, "Hips": 0.5}) for t in (0, 0.2, 0.4, 0.6, 0.8, 1.0)], 8)
    # Left shoulder: a cut wheel hub with spikes. Right one stays bare.
    w = {"UpperArm.L": 0.75, "Chest": 0.25}
    b.ball("iron", (0.135, 0.150, 0.120), (-0.245, 0, 1.418), w, (0, 18, 0), 20, 12, lambda v: v.z > -0.15)
    b.ball("rust", (0.140, 0.155, 0.090), (-0.262, 0, 1.392), w, (0, 26, 0), 20, 10, lambda v: -0.45 < v.z < 0.10)
    for ax, ay, l in ((-0.255, 0.0, 0.130), (-0.215, 0.085, 0.095), (-0.215, -0.085, 0.095), (-0.335, 0.045, 0.100), (-0.335, -0.050, 0.100)):
        d = (Vector((ax, ay, 1.51 if ax > -0.3 else 1.47)) - Vector((-0.235, 0, 1.38))).normalized()
        p = Vector((-0.245, 0, 1.415)) + d * 0.105
        b.tube("bone", [(p, 0.021, 0.021, w), (p + d * l * 0.6, 0.012, 0.012, w), (p + d * l, 0.0015, 0.0015, w)], 8)
    for side, t in (("R", 0.18), ("R", 0.30)):
        arm_plate(b, "leather", side, t, t + 0.06, 0.066, 0.063, "UpperArm")
    for side in "RL":
        for i in range(4):
            arm_plate(b, "wrap", side, 0.62 + i * 0.085, 0.70 + i * 0.085, 0.058 - i * 0.005, 0.054 - i * 0.005, "Forearm")
        leg_plate(b, "iron", side, 0.545, 0.445, 0.076, 0.072, "Shin", 0.010)
        b.box("rust", (0.070, 0.022, 0.150), (0.112 if side == "R" else -0.112, 0.082, 0.320), {f"Shin.{side}": 1.0}, (3, 0, 0), 0.008)
    # Fur collar, ragged red cape over the armoured side, loin cloth
    for i in range(16):
        a = math.tau * i / 16
        d = Vector((math.cos(a) * 1.0, math.sin(a) * 0.8, 0.28 + 0.12 * (i % 2)))
        p = Vector((0, -0.005, 1.478))
        b.tube("bone" if i % 3 == 0 else "wrap", [(p + d * 0.070, 0.028, 0.028, CHEST), (p + d * 0.135, 0.024, 0.024, CHEST), (p + d * 0.190 - UP * 0.040, 0.003, 0.003, CHEST)], 6)
    cape(b, "red", 1.485, 0.52, 0.98, 0.16, 11, True)
    b.box("red", (0.170, 0.018, 0.420), (0, 0.132, 0.800), {"Hips": 0.8, "Thigh.L": 0.1, "Thigh.R": 0.1}, (4, 0, 0), 0.006, 1.25)
    b.box("iron", (0.110, 0.012, 0.050), (0, 0.158, 0.940), HIPS, (4, 0, 0))
    # Mask: riveted iron plates, glowing slit, painted stripe, swept bone horns
    skull(b, "iron", 1.530, 0.98, 0.98, 1.808)
    b.tube("iron", [((0, 0.050, 1.500), 0.052, 0.058, HEAD), ((0, 0.056, 1.545), 0.082, 0.082, HEAD), ((0, 0.050, 1.620), 0.098, 0.096, HEAD), ((0, 0.040, 1.660), 0.102, 0.098, HEAD)], 8)
    b.box("eye", (0.120, 0.020, 0.013), (0, 0.133, 1.672), HEAD, bevel=0.002)
    b.box("iron", (0.176, 0.040, 0.034), (0, 0.126, 1.702), HEAD, (10, 0, 0), 0.006, 0.9)
    b.box("paint", (0.030, 0.014, 0.110), (0.030, 0.128, 1.745), HEAD, (-24, 0, 0), 0.003)
    b.box("paint", (0.030, 0.014, 0.090), (0.030, 0.147, 1.592), HEAD, (8, 0, 0), 0.003)
    for i in range(5):
        b.box("bone", (0.010, 0.016, 0.040), (-0.044 + i * 0.022, 0.146 - abs(i - 2) * 0.007, 1.548), HEAD, (10, 0, 0), 0.003)
    for s in (-1, 1):
        b.cyl("rust", 0.030, 0.026, (s * 0.112, 0.004, 1.690), HEAD, (0, 90, 0), 14)
        b.tube("bone", [((s * 0.112, 0.010, 1.700), 0.026, 0.026, HEAD), ((s * 0.185, 0.020, 1.730), 0.022, 0.022, HEAD), ((s * 0.222, 0.050, 1.800), 0.015, 0.015, HEAD), ((s * 0.205, 0.095, 1.870), 0.002, 0.002, HEAD)], 10)
    carry, aim = rifle_poses(0.235)
    animate(arm, carry, aim, 0.30)
    ship(arm, b, "enemy_raider")


def build_scavenger():
    """Junk dealer turned robber: bent under a tower of scrap, big round goggles, breather hose, patched hood."""
    m = {"cloth": mat("ScavTunic", (0.45, 0.36, 0.23), 0.92, 0, "cloth_tunic"), "hood": mat("ScavCloth", (0.36, 0.40, 0.27), 0.92, 0, "cloth_tunic"), "patch": mat("ScavFabric", (0.55, 0.28, 0.10), 0.92, 0, "cloth_tunic"), "leather": mat("ScavLeather", (0.50, 0.36, 0.24), 0.7, 0, "leather_worn"),
         "brass": mat("ScavBrass", (0.52, 0.34, 0.13), 0.38, 0.85), "steel": mat("ScavSteel", (0.25, 0.26, 0.28), 0.45, 0.75), "rubber": mat("ScavRubber", (0.030, 0.028, 0.028), 0.75), "lens": mat("ScavLens", (0.16, 0.85, 0.28), glow=0.9), "rust": mat("ScavRust", (0.28, 0.11, 0.045), 0.75, 0.4), "lamp": mat("ScavLamp", (1.0, 0.42, 0.06), glow=1.6), "skin": mat("ScavSkin", (0.40, 0.27, 0.18), 0.7)}
    arm, b = build_rig(), Body(m)
    torso(b, "cloth", "cloth", "cloth", "hood", 1.0, 1.12)
    arms(b, "cloth", "cloth", 1.05, "leather")
    legs(b, "cloth", "leather", "leather", "rubber", 1.04, 1.20, 0.30)
    add_fists(b, arm, "leather", "skin")
    belt(b, "leather", "brass", [(-50, (0.085, 0.060, 0.100), "leather"), (55, (0.085, 0.060, 0.100), "patch"), (100, (0.060, 0.060, 0.090), "leather"), (-105, (0.050, 0.050, 0.120), "steel")], r=1.10)
    # Patched poncho
    ahl.add_draped_poncho(b.bm, b.vw, b.ids["hood"], "Chest", "Chest", "Hips", True, 1.49, 1.13)
    for x, z, s, r in ((0.120, 1.240, 0.085, 9), (-0.090, 1.290, 0.070, -12), (0.030, 1.180, 0.060, 5)):
        b.box("patch", (s, 0.012, s * 0.9), (x, 0.166 - 0.6 * x * x, z), {"Chest": 0.7, "Hips": 0.3}, (4, 0, r), 0.004)
    for side, s in SIDES:
        arm_plate(b, "leather", side, 0.70, 0.97, 0.052, 0.046, "Forearm", "brass")
        b.ball("leather", (0.062, 0.040, 0.066), (s * 0.112, 0.060, 0.500), {f"Shin.{side}": 0.6, f"Thigh.{side}": 0.4}, keep=lambda v: v.y > -0.3)
    # The pack: crate frame, bedroll, pipes, a droid head, pan, coiled cable, lamp on a pole
    b.box("leather", (0.340, 0.190, 0.420), (0, -0.215, 1.300), CHEST, (0, 0, 0), 0.030)
    b.box("rust", (0.250, 0.150, 0.170), (0.020, -0.225, 1.590), CHEST, (0, 4, 6), 0.012)
    for z in (1.18, 1.42):
        b.box("steel", (0.360, 0.205, 0.020), (0, -0.215, z), CHEST, bevel=0.004)
    b.cyl("patch", 0.068, 0.420, (0, -0.225, 1.050), {"Chest": 0.7, "Hips": 0.3}, (0, 90, 0), 18)
    for x in (-0.12, 0.12):
        b.cyl("leather", 0.071, 0.026, (x, -0.225, 1.050), {"Chest": 0.7, "Hips": 0.3}, (0, 90, 0), 18)
    b.ball("steel", (0.095, 0.095, 0.090), (-0.080, -0.250, 1.700), CHEST, keep=lambda v: v.z > -0.2)
    b.cyl("steel", 0.095, 0.030, (-0.080, -0.250, 1.672), CHEST, segs=18)
    b.cyl("lens", 0.020, 0.020, (-0.095, -0.335, 1.735), CHEST, (90, 0, 0), 12)
    for x, l, m_ in ((0.130, 0.640, "steel"), (0.165, 0.520, "rust"), (0.148, 0.420, "brass")):
        b.cyl(m_, 0.016, l, (x, -0.300, 1.480 + l * 0.18), CHEST, (6, 7, 0), 10)
    b.cyl("brass", 0.095, 0.022, (-0.182, -0.215, 1.330), CHEST, (0, 90, 0), 20)
    b.tube("rubber", [((0.185 + 0.012 * (i % 2), -0.215 + math.cos(i * 0.9) * 0.070, 1.300 + math.sin(i * 0.9) * 0.070), 0.013, 0.013, CHEST) for i in range(15)], 8, fwd=(1, 0, 0))
    b.tube("steel", [((-0.140, -0.300, 1.440), 0.008, 0.008, CHEST), ((-0.160, -0.290, 1.900), 0.007, 0.007, CHEST), ((-0.140, -0.200, 2.010), 0.006, 0.006, CHEST), ((-0.110, -0.110, 1.985), 0.005, 0.005, CHEST)], 8)
    b.cyl("brass", 0.036, 0.012, (-0.105, -0.095, 1.970), CHEST, segs=14)
    b.cyl("lamp", 0.027, 0.055, (-0.105, -0.095, 1.935), CHEST, segs=14)
    b.cyl("brass", 0.032, 0.012, (-0.105, -0.095, 1.902), CHEST, segs=14)
    for s in (-1, 1):
        b.tube("leather", [((s * 0.120, -0.120, 1.460), 0.026, 0.010, CHEST), ((s * 0.130, 0.020, 1.520), 0.026, 0.010, CHEST), ((s * 0.125, 0.150, 1.400), 0.026, 0.010, CHEST), ((s * 0.130, 0.160, 1.200), 0.026, 0.010, CHEST)], 8, fwd=(0, 0.6, 1))
    # Head: skin only at the brow, two huge goggles, breather with a hose to the pack
    b.ball("skin", (0.088, 0.100, 0.125), (0, 0.006, 1.650), HEAD, segs=18, rings=12)
    hood(b, "hood", 1.0, 0.50, 0.03)
    b.tube("leather", [((0, 0.000, 1.655), 0.104, 0.112, HEAD), ((0, 0.000, 1.705), 0.104, 0.112, HEAD)], 22)
    for s in (-1, 1):
        b.cyl("brass", 0.043, 0.050, (s * 0.046, 0.116, 1.682), HEAD, (90, 0, 0), 20, 0.037)
        b.cyl("rubber", 0.047, 0.014, (s * 0.046, 0.098, 1.682), HEAD, (90, 0, 0), 20)
        b.cyl("lens", 0.031, 0.006, (s * 0.046, 0.141, 1.682), HEAD, (90, 0, 0), 20)
        b.cyl("rubber", 0.022, 0.040, (s * 0.052, 0.108, 1.582), HEAD, (70, 0, s * -36), 14)
        b.cyl("steel", 0.024, 0.010, (s * 0.064, 0.125, 1.575), HEAD, (70, 0, s * -36), 14)
    b.ball("rubber", (0.058, 0.050, 0.046), (0, 0.090, 1.592), HEAD)
    b.tube("rubber", [((0.0, 0.132, 1.575), 0.016, 0.016, HEAD), ((0.030, 0.185, 1.510), 0.016, 0.016, {"Head": 0.6, "Chest": 0.4}), ((0.120, 0.175, 1.430), 0.016, 0.016, CHEST), ((0.195, 0.050, 1.490), 0.016, 0.016, CHEST), ((0.170, -0.120, 1.470), 0.016, 0.016, CHEST)], 10, fwd=(0.2, 0.1, 1))
    carry, aim = rifle_poses(0.180, 0.000, 1.25)
    carry["gun"] = ((0.165, 0.260, 1.090), (-0.62, 0.68, -0.16), (0.2, 0.1, 1))
    aim["gun"] = ((0.165, 0.260, 1.190), (0, 1, 0.04))      # fires from the hip, bent forward
    for k in (carry, aim):
        k.update(hips_pos=(0, -0.02, -0.075), head_rot=(16, 0, 8 if k is carry else 34), knee_r=(0.26, 0.65, 0.50), knee_l=(-0.26, 0.65, 0.50))
    aim["chest_rot"] = (0, 0, -30)
    aim["head_rot"] = (16, 0, 26)
    animate(arm, carry, aim, 0.22, 0.045, hunch=17, kick=(0, -0.070, 0.050))
    ship(arm, b, "enemy_scavenger")


def build_poacher():
    """Kyber poacher: tall hat, long duster to the boots, scarf over the face, glowing crystals on the belt."""
    m = {"coat": mat("PoacherCoat", (0.215, 0.27, 0.24), 0.88, 0, "cloth_tunic"), "shirt": mat("PoacherTunic", (0.12, 0.11, 0.13), 0.9, 0, "cloth_tunic"), "leather": mat("PoacherLeather", (0.33, 0.23, 0.17), 0.6, 0, "leather_worn"), "scarf": mat("PoacherScarf", (0.30, 0.10, 0.36), 0.92, 0, "cloth_tunic"),
         "hat": mat("PoacherHat", (0.085, 0.062, 0.048), 0.82), "brass": mat("PoacherBrass", (0.52, 0.36, 0.15), 0.36, 0.85), "crystal": mat("PoacherKyber", (0.03, 0.50, 0.95), glow=1.5), "skin": mat("PoacherSkin", (0.42, 0.27, 0.19), 0.6), "hair": mat("PoacherHair", (0.10, 0.085, 0.08), 0.8),
         "white": mat("PoacherEye", (0.85, 0.83, 0.78), 0.25), "iris": mat("PoacherIris", (0.12, 0.35, 0.45), 0.2), "steel": mat("PoacherSteel", (0.35, 0.36, 0.38), 0.35, 0.85)}
    arm, b = build_rig(), Body(m)
    torso(b, "shirt", "shirt", "coat", "scarf", 0.98)
    arms(b, "coat", "coat", 1.04, "leather")
    legs(b, "shirt", "leather", "leather", "hat", 0.98, 1.0, 0.44)
    add_fists(b, arm, "leather")
    belt(b, "leather", "brass", [(-48, (0.050, 0.045, 0.080), "leather"), (100, (0.060, 0.050, 0.090), "leather")])
    b.box("shirt", (0.120, 0.020, 0.290), (0, 0.128, 1.260), CHEST, (-3, 0, 0), 0.006)
    for i in range(4):
        b.cyl("brass", 0.0085, 0.010, (0.0, 0.142, 1.150 + i * 0.065), CHEST, (90, 0, 0), 10)
    # Duster: collar, lapels and a skirt split at the front that hangs to the shins
    for s in (-1, 1):
        side = "R" if s > 0 else "L"
        b.box("coat", (0.115, 0.026, 0.300), (s * 0.108, 0.124, 1.280), CHEST, (-3, s * -7, s * -14), 0.010)
        b.box("coat", (0.075, 0.020, 0.150), (s * 0.070, 0.146, 1.395), CHEST, (-12, s * 22, s * -8), 0.006)
        b.box("coat", (0.060, 0.120, 0.100), (s * 0.090, -0.005, 1.505), CHEST, (0, s * -20, 0), 0.016, 0.8)
        w = {"Hips": 0.55, f"Thigh.{side}": 0.45}
        lo = {"Hips": 0.25, f"Thigh.{side}": 0.55, f"Shin.{side}": 0.20}
        def panel(ang, rx, ry, s=s):
            # Half ring from the front edge around the hip to the middle of the back, with thickness
            t = ang / math.tau
            inner = t > 0.5
            u = (t * 2) if not inner else (2 - t * 2)
            a = math.radians(68 - 158 * u)
            r = 0.90 if inner else 1.0 + 0.045 * math.sin(u * 19)
            return s * math.cos(a) * rx * r, math.sin(a) * ry * r
        b.tube("coat", [((0, 0.000, 1.075), 0.178, 0.136, {"Hips": 0.7, "Chest": 0.3}), ((0, 0.000, 0.960), 0.205, 0.160, HIPS), ((0, -0.004, 0.700), 0.245, 0.205, w), ((0, -0.010, 0.430), 0.280, 0.245, lo), ((0, -0.014, 0.265), 0.300, 0.265, lo)], 36, panel)
        b.box("coat", (0.150, 0.170, 0.030), (s * 0.205, 0.0, 1.462), {"Chest": 0.5, f"UpperArm.{side}": 0.5}, (0, s * 20, 0), 0.012)       # shoulder cape
        arm_plate(b, "leather", side, 0.74, 0.98, 0.054, 0.052, "Forearm", "brass")
    # Kyber he took: rack of crystals on the chest strap, and bundles on the hip
    b.tube("leather", [((0.180 - 0.360 * t, 0.158 - 0.55 * (0.180 - 0.360 * t) ** 2, 1.420 - 0.330 * t), 0.012, 0.026, CHEST if t < 0.7 else {"Chest": 0.5, "Hips": 0.5}) for t in (0, 0.2, 0.4, 0.6, 0.8, 1.0)], 8)
    for i, t in enumerate((0.22, 0.38, 0.54, 0.70)):
        x = 0.180 - 0.360 * t
        p = Vector((x, 0.178 - 0.55 * x * x, 1.420 - 0.330 * t))
        b.tube("crystal", [(p + Vector((0, 0, -0.030)), 0.003, 0.003, CHEST), (p + Vector((0, 0, -0.012)), 0.011, 0.011, CHEST), (p + Vector((0, 0, 0.022)), 0.010, 0.010, CHEST), (p + Vector((0, 0, 0.042)), 0.002, 0.002, CHEST)], 6)
    for k, (x, y, z, l) in enumerate(((0.200, 0.055, 0.960, 0.105), (0.220, 0.015, 0.950, 0.130), (0.196, 0.090, 0.945, 0.080))):
        b.tube("crystal", [((x, y, z), 0.012, 0.012, HIPS), ((x + 0.010, y, z - l * 0.6), 0.016, 0.016, HIPS), ((x + 0.014, y, z - l), 0.002, 0.002, HIPS)], 6)
    b.cyl("brass", 0.030, 0.020, (0.205, 0.050, 0.972), HIPS, segs=12)
    b.tube("steel", [((-0.190, 0.040, 0.980), 0.016, 0.026, HIPS), ((-0.200, 0.045, 0.860), 0.012, 0.024, HIPS), ((-0.205, 0.050, 0.720), 0.002, 0.004, HIPS)], 8)  # skinning knife
    # Scarf over nose and mouth, wide hat with a crystal in the band
    face(b, "skin", "hair", "white", "iris", jaw_width=0.98, brow_strength=1.3, add_hair=True, add_beard=False)
    b.tube("scarf", [((0, 0.004, 1.462), 0.125, 0.118, CHEST), ((0, 0.010, 1.500), 0.112, 0.112, {"Head": 0.4, "Chest": 0.6}), ((0, 0.016, 1.555), 0.090, 0.104, HEAD), ((0, 0.016, 1.612), 0.093, 0.110, HEAD), ((0, 0.016, 1.632), 0.090, 0.104, HEAD)], 22,
           lambda a, rx, ry: (math.cos(a) * rx * (1 + 0.03 * math.sin(a * 5)), math.sin(a) * ry * (1 + 0.03 * math.cos(a * 7)) + 0.012 * max(0.0, math.sin(a)) ** 6))
    b.tube("scarf", [((-0.080, -0.090, 1.500), 0.040, 0.014, CHEST), ((-0.110, -0.150, 1.360), 0.045, 0.012, CHEST), ((-0.120, -0.175, 1.150), 0.050, 0.010, CHEST), ((-0.125, -0.180, 1.020), 0.052, 0.006, {"Chest": 0.6, "Hips": 0.4})], 10)
    brim = lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry)
    b.tube("hat", [((0, 0.002, 1.722), 0.100, 0.112, HEAD), ((0, 0.004, 1.716), 0.180, 0.196, HEAD), ((0, 0.004, 1.722), 0.232, 0.248, HEAD), ((0, 0.004, 1.732), 0.232, 0.248, HEAD), ((0, 0.002, 1.738), 0.112, 0.124, HEAD), ((0, 0.000, 1.800), 0.104, 0.116, HEAD), ((0, -0.004, 1.866), 0.092, 0.104, HEAD), ((0, -0.006, 1.884), 0.060, 0.078, HEAD), ((0, -0.006, 1.868), 0.020, 0.040, HEAD)], 30, brim)
    b.tube("leather", [((0, 0.002, 1.742), 0.116, 0.128, HEAD), ((0, 0.001, 1.772), 0.112, 0.124, HEAD)], 26)
    b.ball("crystal", (0.012, 0.010, 0.020), (0.045, 0.116, 1.768), HEAD, segs=6, rings=5)
    # Bend the brim down at the front and up at the sides
    for v, w in b.vw:
        if w is HEAD and 1.71 < v.co.z < 1.74 and math.hypot(v.co.x, v.co.y) > 0.17:
            v.co.z += 0.75 * v.co.x ** 2 - 0.16 * max(0.0, abs(v.co.y) - 0.12)
    carry, aim = rifle_poses(0.225)
    carry["gun"] = ((0.200, 0.200, 1.110), (-0.42, 0.46, 0.62), (0.3, 0.4, 0.6))    # port arms, barrel up
    carry["hold"] = (0.20, 0.0, "under")
    aim["gun"] = ((0.135, 0.245, 1.355), (0, 1, 0.0))
    animate(arm, carry, aim, 0.26)
    ship(arm, b, "enemy_poacher")


def trooper_mats(plate=(0.83, 0.83, 0.80), suit=(0.018, 0.018, 0.022), rough=0.30):
    return {"plate": mat("TrooperPlate", plate, rough, 0.05), "suit": mat("TrooperSuit", suit, 0.72), "black": mat("TrooperBlack", (0.012, 0.012, 0.015), 0.25, 0.2), "grey": mat("TrooperGrey", (0.17, 0.18, 0.20), 0.5, 0.3), "lens": mat("TrooperLens", (0.010, 0.018, 0.020), 0.06, 0.4)}


def trooper_plates(b, plate="plate", bulk=1.0, blaster_belt=True):
    """Chest, back, belt and limb plates over the body suit."""
    k = bulk
    b.tube(plate, [((0, 0.004, 1.185), 0.168 * k, 0.130 * k, CHEST), ((0, 0.006, 1.200), 0.184 * k, 0.140 * k, CHEST), ((0, 0.010, 1.320), 0.212 * k, 0.154 * k, CHEST), ((0, 0.006, 1.400), 0.206 * k, 0.140 * k, CHEST), ((0, 0.000, 1.455), 0.150 * k, 0.108 * k, CHEST), ((0, 0.000, 1.475), 0.100 * k, 0.090 * k, CHEST)], 26,
           lambda a, rx, ry: (math.copysign(abs(math.cos(a)) ** 0.82, math.cos(a)) * rx, math.copysign(abs(math.sin(a)) ** 0.82, math.sin(a)) * ry * (1 + 0.04 * math.cos(a * 2) * (math.sin(a) > 0))))
    ab = {"Hips": 0.45, "Chest": 0.55}
    b.tube(plate, [((0, 0.003, 1.055), 0.170 * k, 0.130 * k, ab), ((0, 0.003, 1.068), 0.176 * k, 0.135 * k, ab), ((0, 0.003, 1.160), 0.172 * k, 0.133 * k, ab), ((0, 0.003, 1.172), 0.166 * k, 0.128 * k, ab)], 26)
    b.tube(plate, [((0, 0.000, 0.845), 0.090 * k, 0.108 * k, HIPS), ((0, 0.000, 0.900), 0.150 * k, 0.126 * k, HIPS), ((0, 0.000, 0.985), 0.178 * k, 0.136 * k, HIPS)], 22)
    belt(b, plate, "grey", [(a, (0.046, 0.030, 0.052), plate) for a in (-62, -38, 38, 62)] if blaster_belt else (), 1.025, 1.03 * k, HIPS)


def limb_plates(b, plate="plate", bulk=1.0, bells=1.0, shin_pads=True):
    k = bulk
    for side, s in SIDES:
        b.ball(plate, (0.088 * bells, 0.098 * bells, 0.090 * bells), (s * 0.238, 0, 1.408), {f"UpperArm.{side}": 0.85, "Chest": 0.15}, (0, s * 20, 0), 18, 12, lambda v: v.z > -0.35)
        arm_plate(b, plate, side, 0.20, 0.44, 0.068 * k, 0.062 * k, "UpperArm")
        arm_plate(b, plate, side, 0.61, 0.96, 0.061 * k, 0.050 * k, "Forearm", "suit")
        leg_plate(b, plate, side, 0.845, 0.575, 0.104 * k, 0.083 * k, "Thigh")
        leg_plate(b, plate, side, 0.440, 0.130, 0.079 * k, 0.066 * k, "Shin", 0.004)
        b.box(plate, (0.088 * k, 0.040, 0.098), (s * 0.112, 0.074 * k, 0.485), {f"Shin.{side}": 0.8, f"Thigh.{side}": 0.2}, (4, 0, 0), 0.014, 0.82)


def build_stormtrooper():
    """The classic: gloss white plates over black, the frowning helmet."""
    m = trooper_mats()
    m["blue"] = mat("TrooperBlue", (0.03, 0.09, 0.22), 0.4)
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "suit", "suit", "suit", 0.98)
    arms(b, "suit", "suit", 0.98)
    legs(b, "suit", "suit", "plate", "grey", 0.98, 1.0, 0.16)
    add_fists(b, arm, "suit", None, "plate")
    trooper_plates(b)
    limb_plates(b)
    # Chest seams, stomach buttons, thermal detonator on the back
    b.box("suit", (0.260, 0.010, 0.006), (0, 0.160, 1.300), CHEST, bevel=0.001)
    b.box("grey", (0.110, 0.014, 0.060), (0.015, 0.134, 1.115), {"Hips": 0.45, "Chest": 0.55}, bevel=0.004)
    for i in range(4):
        b.box("blue" if i % 2 else "suit", (0.014, 0.008, 0.014), (-0.024 + i * 0.026, 0.144, 1.122), {"Hips": 0.45, "Chest": 0.55}, bevel=0.002)
    b.box("plate", (0.250, 0.036, 0.190), (0, -0.142, 1.330), CHEST, bevel=0.012)
    b.cyl("suit", 0.042, 0.012, (0, -0.162, 1.340), CHEST, (90, 0, 0), 20)
    b.cyl("grey", 0.033, 0.180, (0, -0.160, 1.025), HIPS, (0, 90, 0), 18)
    for s in (-1, 1):
        b.cyl("plate", 0.035, 0.030, (s * 0.100, -0.160, 1.025), HIPS, (0, 90, 0), 18)
    helmet_stormtrooper(b)
    carry, aim = rifle_poses(0.250)
    animate(arm, carry, aim)
    ship(arm, b, "enemy_stormtrooper")


def helmet_stormtrooper(b, plate="plate"):
    b.tube("suit", [((0, 0.0, 1.470), 0.076, 0.074, {"Chest": 0.5, "Head": 0.5}), ((0, 0.004, 1.560), 0.074, 0.076, HEAD)], 16)
    def flare(a, rx, ry):   # wide at the cheeks, pulled in at the chin
        ca, sa = math.cos(a), math.sin(a)
        return ca * rx * (1 - 0.16 * max(0.0, sa) ** 2), sa * ry * (1 + 0.06 * max(0.0, sa) ** 3)
    b.tube(plate, [((0, 0.000, 1.505), 0.102, 0.100, HEAD), ((0, 0.000, 1.514), 0.126, 0.118, HEAD), ((0, 0.004, 1.545), 0.129, 0.130, HEAD), ((0, 0.008, 1.595), 0.121, 0.136, HEAD), ((0, 0.004, 1.650), 0.112, 0.130, HEAD), ((0, 0.000, 1.690), 0.111, 0.127, HEAD)], 28, flare)
    skull(b, plate, 1.600, 1.0, 1.0, 1.842, -0.002)
    b.tube("black", [((0, 0.000, 1.698), 0.1165, 0.135, HEAD), ((0, 0.000, 1.709), 0.1160, 0.1345, HEAD)], 28)                      # brow trim
    for s in (-1, 1):
        # Teardrop lenses, slanted down to the outside
        b.ball("lens", (0.040, 0.024, 0.028), (s * 0.048, 0.118, 1.660), HEAD, (0, s * 14, s * -22), 16, 10)
        b.box("black", (0.074, 0.022, 0.009), (s * 0.047, 0.126, 1.687), HEAD, (0, s * 14, s * -22), 0.003)
        b.cyl("grey", 0.017, 0.036, (s * 0.066, 0.112, 1.545), HEAD, (74, 0, s * -30), 14)                                        # filter tips
        b.cyl("black", 0.012, 0.004, (s * 0.076, 0.130, 1.540), HEAD, (74, 0, s * -30), 14)
        b.box("grey", (0.010, 0.030, 0.030), (s * 0.116, 0.036, 1.612), HEAD, (0, 0, s * -12), 0.003)
        b.cyl(plate, 0.027, 0.022, (s * 0.116, -0.012, 1.640), HEAD, (0, 90, 0), 18)
        b.cyl("black", 0.015, 0.026, (s * 0.117, -0.012, 1.640), HEAD, (0, 90, 0), 14)
        for i in range(3):
            b.box("grey", (0.030, 0.004, 0.004), (s * 0.072, 0.128 - i * 0.002, 1.742 - i * 0.009), HEAD, (-20, 0, s * -24), 0.001)
    b.box(plate, (0.030, 0.030, 0.062), (0, 0.138, 1.640), HEAD, (-10, 0, 0), 0.008, 0.7)
    b.box("black", (0.080, 0.018, 0.020), (0, 0.147, 1.596), HEAD, (-4, 0, 0), 0.004, 0.75)                                      # frown vent
    for s in (-1, 1):
        b.box("black", (0.040, 0.018, 0.015), (s * 0.048, 0.138, 1.583), HEAD, (0, s * 34, s * -10), 0.004)
    for i in range(5):
        b.box(plate, (0.005, 0.008, 0.016), (-0.026 + i * 0.013, 0.156, 1.597), HEAD, bevel=0.001)
    b.box("grey", (0.050, 0.012, 0.012), (0, 0.132, 1.535), HEAD, bevel=0.003)


def build_scout_trooper():
    """Light and quick: long visor helmet, bare black suit, cloth sash, short pistol."""
    m = trooper_mats((0.78, 0.77, 0.71))
    m["sash"] = mat("ScoutWeave", (0.50, 0.46, 0.36), 0.92, 0, "cloth_tunic")
    m["brown"] = mat("ScoutStrap", (0.14, 0.085, 0.050), 0.7)
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "sash", "suit", "suit", 0.92)
    arms(b, "suit", "suit", 0.90)
    legs(b, "suit", "suit", "plate", "grey", 0.90, 1.0, 0.30)
    add_fists(b, arm, "suit", None, "plate")
    # Short chest shell, quilted sash, tall belt with side pouches
    b.tube("plate", [((0, 0.006, 1.290), 0.180, 0.132, CHEST), ((0, 0.008, 1.302), 0.190, 0.140, CHEST), ((0, 0.008, 1.390), 0.192, 0.134, CHEST), ((0, 0.000, 1.450), 0.142, 0.104, CHEST), ((0, 0.000, 1.472), 0.092, 0.084, CHEST)], 24)
    for z in (1.10, 1.15, 1.20, 1.25):
        b.tube("sash", [((0, 0.004, z), 0.158, 0.120, CHEST), ((0, 0.004, z + 0.018), 0.168, 0.129, CHEST), ((0, 0.004, z + 0.044), 0.158, 0.120, CHEST)], 22)
    belt(b, "brown", "plate", [(-75, (0.085, 0.060, 0.130), "brown"), (75, (0.085, 0.060, 0.130), "brown"), (-30, (0.050, 0.030, 0.055), "plate"), (30, (0.050, 0.030, 0.055), "plate")], 1.025, 0.98, HIPS)
    b.box("sash", (0.130, 0.016, 0.300), (0, 0.120, 0.860), {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, (3, 0, 0), 0.005, 1.15)
    for side, s in SIDES:
        b.ball("plate", (0.070, 0.078, 0.076), (s * 0.236, 0, 1.408), {f"UpperArm.{side}": 0.9, "Chest": 0.1}, (0, s * 24, 0), 16, 10, lambda v: v.z > -0.2)
        arm_plate(b, "plate", side, 0.52, 0.62, 0.054, 0.052, "Forearm")
        b.ball("plate", (0.058, 0.042, 0.068), (s * 0.112, 0.050, 0.500), {f"Shin.{side}": 0.7, f"Thigh.{side}": 0.3}, keep=lambda v: v.y > -0.2)
        b.box("plate", (0.026, 0.100, 0.160), (s * 0.188, 0.010, 0.790), {f"Thigh.{side}": 1.0}, (0, s * -3, 0), 0.010)
    # Slim backpack with two canisters and an antenna
    b.box("plate", (0.200, 0.080, 0.230), (0, -0.160, 1.340), CHEST, bevel=0.018)
    for s in (-1, 1):
        b.cyl("grey", 0.034, 0.250, (s * 0.075, -0.205, 1.330), CHEST, segs=16)
        b.ball("plate", (0.034, 0.034, 0.026), (s * 0.075, -0.205, 1.455), CHEST, segs=14, rings=8)
    b.cyl("grey", 0.0045, 0.330, (0.092, -0.190, 1.610), CHEST, (4, 0, 0), 8)
    # Helmet: visor band, long snout, dome ridge
    b.tube("suit", [((0, 0.0, 1.470), 0.070, 0.068, {"Chest": 0.5, "Head": 0.5}), ((0, 0.004, 1.570), 0.070, 0.072, HEAD)], 16)
    skull(b, "plate", 1.560, 0.98, 1.02, 1.822, -0.008, "plate")
    b.tube("lens", [((0, 0.026, 1.628), 0.108, 0.118, HEAD), ((0, 0.030, 1.640), 0.114, 0.126, HEAD), ((0, 0.030, 1.690), 0.114, 0.128, HEAD), ((0, 0.026, 1.700), 0.108, 0.120, HEAD)], 26)
    b.tube("plate", [((0, 0.014, 1.700), 0.112, 0.134, HEAD), ((0, 0.040, 1.712), 0.118, 0.140, HEAD), ((0, 0.036, 1.728), 0.114, 0.134, HEAD), ((0, 0.000, 1.750), 0.106, 0.124, HEAD)], 26)   # peak over the visor
    b.box("plate", (0.128, 0.120, 0.082), (0, 0.098, 1.588), HEAD, (-6, 0, 0), 0.020, 0.92)
    b.box("grey", (0.074, 0.016, 0.044), (0, 0.160, 1.580), HEAD, (-6, 0, 0), 0.005)
    for i in range(4):
        b.box("black", (0.060, 0.008, 0.004), (0, 0.168, 1.567 + i * 0.009), HEAD, bevel=0.001)
    for s in (-1, 1):
        b.cyl("grey", 0.030, 0.026, (s * 0.110, -0.004, 1.640), HEAD, (0, 90, 0), 16)
        b.cyl("black", 0.014, 0.034, (s * 0.110, -0.004, 1.640), HEAD, (0, 90, 0), 12)
    b.cyl("grey", 0.0035, 0.120, (-0.122, -0.020, 1.720), HEAD, segs=8)
    carry = {"chest_rot": (0, 0, 8), "head_rot": (0, 0, -6), "gun": ((0.300, 0.160, 0.930), (0.10, 0.62, -0.75), (0, 0.8, 0.6)), "left": ((-0.265, 0.060, 0.955), (0.1, 0.35, -1), (0.2, 1, 0.3)),
             "foot_l": (-0.150, 0.09, 0.09), "foot_r": (0.150, -0.07, 0.09)}
    aim = {"chest_rot": (2, 0, 6), "head_rot": (0, 0, -6), "gun": ((0.045, 0.455, 1.370), (0, 1, 0)), "hold": (-0.012, 0.055, "grip"), "hips_pos": (0, 0, -0.085),
           "foot_l": (-0.175, 0.15, 0.09), "foot_r": (0.175, -0.10, 0.09), "knee_r": (0.30, 0.60, 0.50), "knee_l": (-0.28, 0.75, 0.50)}
    animate(arm, carry, aim, 0.33, 0.045, kick=(0, -0.035, 0.040))
    ship(arm, b, "enemy_scout_trooper")


def build_magma_trooper():
    """Ignis Prime garrison: dark heat armour with glowing seams, round vented helmet, coolant tanks, kilt."""
    m = {"plate": mat("MagmaPlate", (0.085, 0.080, 0.085), 0.42, 0.45), "suit": mat("MagmaSuit", (0.030, 0.022, 0.020), 0.8), "trim": mat("MagmaTrim", (0.30, 0.095, 0.025), 0.45, 0.5), "black": mat("MagmaBlack", (0.012, 0.011, 0.012), 0.3, 0.3), "glow": mat("MagmaGlow", (1.0, 0.15, 0.01), glow=1.9),
         "grey": mat("MagmaSteel", (0.24, 0.23, 0.23), 0.4, 0.8), "kilt": mat("MagmaWeave", (0.24, 0.11, 0.075), 0.95, 0, "cloth_tunic")}
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "suit", "suit", "suit", 1.08)
    arms(b, "suit", "suit", 1.10)
    legs(b, "suit", "suit", "plate", "black", 1.08, 1.0, 0.20)
    add_fists(b, arm, "suit", None, "plate")
    trooper_plates(b, "plate", 1.09, False)
    limb_plates(b, "plate", 1.12, 1.12)
    # Layered breastplate with a furnace vent and glowing cracks
    b.box("plate", (0.300, 0.050, 0.150), (0, 0.158, 1.370), CHEST, (-8, 0, 0), 0.018, 0.86)
    b.cyl("trim", 0.056, 0.026, (0, 0.186, 1.345), CHEST, (82, 0, 0), 22)
    b.cyl("glow", 0.043, 0.030, (0, 0.187, 1.345), CHEST, (82, 0, 0), 22)
    for i in range(4):
        b.box("black", (0.090, 0.008, 0.007), (0, 0.205, 1.319 + i * 0.017), CHEST, (-8, 0, 0), 0.001)
    for s in (-1, 1):
        b.box("glow", (0.085, 0.008, 0.007), (s * 0.112, 0.176, 1.310), CHEST, (0, s * 28, s * -16), 0.001)
        b.box("glow", (0.007, 0.008, 0.085), (s * 0.120, 0.146, 1.110), {"Hips": 0.45, "Chest": 0.55}, (0, 0, s * -30), 0.001)
        b.cyl("grey", 0.060, 0.330, (s * 0.090, -0.215, 1.320), CHEST, segs=20)                                # coolant tanks
        b.ball("grey", (0.060, 0.060, 0.045), (s * 0.090, -0.215, 1.485), CHEST)
        b.ball("grey", (0.060, 0.060, 0.045), (s * 0.090, -0.215, 1.155), CHEST)
        for z in (1.23, 1.40):
            b.cyl("trim", 0.0635, 0.022, (s * 0.090, -0.215, z), CHEST, segs=20)
        b.tube("black", [((s * 0.090, -0.215, 1.520), 0.014, 0.014, CHEST), ((s * 0.120, -0.150, 1.590), 0.014, 0.014, {"Chest": 0.6, "Head": 0.4}), ((s * 0.110, -0.020, 1.590), 0.014, 0.014, HEAD), ((s * 0.078, 0.085, 1.575), 0.014, 0.014, HEAD)], 10, fwd=(0.2, 0.1, 1))
    b.box("plate", (0.120, 0.060, 0.300), (0, -0.160, 1.310), CHEST, bevel=0.012)
    b.box("glow", (0.016, 0.010, 0.200), (0, -0.194, 1.320), CHEST, bevel=0.002)
    # Heat-proof kilt, open at the front
    for ang, ln in ((-62, 0.36), (-95, 0.40), (-130, 0.40), (180, 0.40), (130, 0.40), (95, 0.40), (62, 0.36)):
        a = math.radians(ang)
        side = "R" if ang > 0 else "L"
        w = {"Hips": 0.6, f"Thigh.{side}": 0.4} if abs(ang) < 170 else {"Hips": 0.8, "Thigh.R": 0.1, "Thigh.L": 0.1}
        b.box("kilt", (0.135, 0.018, ln), (math.sin(a) * 0.212, math.cos(a) * 0.172, 0.985 - ln / 2), w, (9 * math.cos(a), 0, 0) if abs(ang) > 170 else (0, -8 * math.copysign(1, ang), -ang), 0.006, 0.86)
    belt(b, "trim", "grey", [(-42, (0.060, 0.040, 0.070), "plate"), (42, (0.060, 0.040, 0.070), "plate")], 1.025, 1.13, HIPS)
    for side, s in SIDES:
        arm_plate(b, "trim", side, 0.60, 0.65, 0.074, 0.074, "Forearm")
        b.box("glow", (0.007, 0.010, 0.150), (s * 0.112, 0.093, 0.290), {f"Shin.{side}": 1.0}, (2, 0, 0), 0.001)
        for i in range(2):
            b.ball("trim" if i else "plate", (0.112 - i * 0.012, 0.118 - i * 0.012, 0.070), (s * (0.232 + i * 0.030), 0, 1.440 - i * 0.030), {f"UpperArm.{side}": 0.8, "Chest": 0.2}, (0, s * (18 + i * 14), 0), 18, 10, lambda v: v.z > -0.1)
    # Round pressure helmet: heavy collar, glowing slit eyes, vented jaw
    b.tube("plate", [((0, 0.000, 1.450), 0.150, 0.130, CHEST), ((0, 0.000, 1.500), 0.136, 0.126, CHEST), ((0, 0.000, 1.520), 0.120, 0.116, CHEST)], 24)
    skull(b, "plate", 1.525, 1.08, 1.02, 1.830, 0.000, "trim")
    b.tube("plate", [((0, 0.070, 1.520), 0.064, 0.068, HEAD), ((0, 0.072, 1.545), 0.080, 0.084, HEAD), ((0, 0.058, 1.620), 0.092, 0.088, HEAD), ((0, 0.036, 1.660), 0.090, 0.090, HEAD)], 20)
    b.tube("black", [((0, 0.022, 1.652), 0.112, 0.122, HEAD), ((0, 0.024, 1.660), 0.116, 0.128, HEAD), ((0, 0.024, 1.700), 0.116, 0.128, HEAD), ((0, 0.022, 1.708), 0.112, 0.122, HEAD)], 26)
    b.box("plate", (0.024, 0.030, 0.080), (0, 0.146, 1.685), HEAD, (-6, 0, 0), 0.006)
    for s in (-1, 1):
        b.box("glow", (0.066, 0.016, 0.017), (s * 0.052, 0.143, 1.680), HEAD, (0, s * 10, s * -22), 0.004)
        b.box("trim", (0.095, 0.034, 0.022), (s * 0.052, 0.134, 1.716), HEAD, (6, s * 12, s * -22), 0.006)
        b.cyl("grey", 0.034, 0.030, (s * 0.122, 0.0, 1.650), HEAD, (0, 90, 0), 18)
        b.cyl("trim", 0.020, 0.036, (s * 0.122, 0.0, 1.650), HEAD, (0, 90, 0), 14)
        b.cyl("grey", 0.022, 0.044, (s * 0.056, 0.140, 1.565), HEAD, (76, 0, s * -26), 14)
    for i in range(5):
        b.box("glow" if i == 2 else "black", (0.046, 0.010, 0.006), (0, 0.158, 1.560 + i * 0.012), HEAD, (-4, 0, 0), 0.001)
    carry, aim = rifle_poses(0.205, 0.034)
    aim["gun"] = ((0.150, 0.250, 1.300), (0, 1, 0))
    animate(arm, carry, aim, 0.26, 0.035)
    ship(arm, b, "enemy_magma_trooper")


def build_heavy_trooper():
    """Walking gun mount: double shoulder plates, blast collar, ammunition pack with a belt, repeater at the hip."""
    m = trooper_mats((0.72, 0.72, 0.69))
    m["mark"] = mat("HeavyMarking", (0.55, 0.13, 0.03), 0.5)
    m["brass"] = mat("HeavyBrass", (0.50, 0.34, 0.13), 0.35, 0.85)
    m["dark"] = mat("HeavyFrame", (0.085, 0.090, 0.100), 0.45, 0.6)
    m["eye"] = mat("HeavyVisor", (1.0, 0.03, 0.015), glow=1.4)
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "suit", "suit", "suit", 1.24, 1.10)
    arms(b, "suit", "suit", 1.28)
    legs(b, "suit", "suit", "plate", "dark", 1.22, 1.0, 0.20)
    add_fists(b, arm, "suit", None, "dark")
    trooper_plates(b, "plate", 1.24)
    limb_plates(b, "plate", 1.30, 1.25)
    # Second chest layer, blast collar and hazard stripes
    b.box("plate", (0.390, 0.070, 0.190), (0, 0.180, 1.345), CHEST, (-7, 0, 0), 0.028, 0.84)
    b.box("dark", (0.250, 0.040, 0.085), (0, 0.176, 1.175), CHEST, (4, 0, 0), 0.010)
    for i in range(4):
        b.cyl("brass", 0.015, 0.060, (-0.072 + i * 0.048, 0.200, 1.175), CHEST, segs=12)
    b.box("mark", (0.046, 0.012, 0.150), (-0.120, 0.214, 1.345), CHEST, (-7, 0, 0), 0.002)
    b.tube("dark", [((0, -0.005, 1.430), 0.205, 0.165, CHEST), ((0, -0.010, 1.500), 0.195, 0.165, CHEST), ((0, -0.016, 1.565), 0.186, 0.168, CHEST), ((0, -0.016, 1.560), 0.168, 0.150, CHEST), ((0, -0.010, 1.480), 0.140, 0.130, CHEST)], 26,
           lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1 - 0.16 * max(0.0, math.sin(a)))), caps=False)
    for side, s in SIDES:
        w = {f"UpperArm.{side}": 0.55, "Chest": 0.45}
        b.box("plate", (0.230, 0.270, 0.050), (s * 0.290, 0.0, 1.505), w, (0, s * 17, 0), 0.022, 0.90)
        b.box("plate", (0.050, 0.250, 0.170), (s * 0.402, 0.0, 1.410), w, (0, s * -10, 0), 0.022, 0.92)
        b.box("mark", (0.060, 0.274, 0.012), (s * 0.300, 0.0, 1.528), w, (0, s * 17, 0), 0.003)
        b.box("plate", (0.150, 0.062, 0.250), (s * 0.115, 0.082, 0.300), {f"Shin.{side}": 1.0}, (3, 0, 0), 0.022, 1.08)
        b.box("plate", (0.124, 0.150, 0.060), (s * 0.112, 0.075, 0.090), {f"Foot.{side}": 1.0}, (-12, 0, 0), 0.014)
    # Ammunition pack: two drums, a feed belt over the right hip to the gun, cooling fins
    b.box("dark", (0.380, 0.170, 0.400), (0, -0.270, 1.330), CHEST, bevel=0.022)
    for s in (-1, 1):
        b.cyl("plate", 0.105, 0.150, (s * 0.120, -0.340, 1.220), CHEST, (0, 90, 0), 24)
        b.cyl("mark", 0.108, 0.026, (s * 0.120, -0.340, 1.220), CHEST, (0, 90, 0), 24)
    for i in range(5):
        b.box("grey", (0.300, 0.030, 0.014), (0, -0.362, 1.390 + i * 0.030), CHEST, bevel=0.003)
    b.cyl("grey", 0.006, 0.420, (-0.165, -0.300, 1.700), CHEST, (-6, -4, 0), 8)
    path = [Vector(p) for p in ((0.190, -0.310, 1.190), (0.270, -0.230, 1.080), (0.300, -0.110, 1.000), (0.285, 0.020, 0.975), (0.240, 0.120, 0.990))]
    for i in range(18):
        t = i / 17 * (len(path) - 1)
        j = min(int(t), len(path) - 2)
        p = path[j].lerp(path[j + 1], t - j)
        d = path[j + 1] - path[j]
        b.box("brass" if i % 2 else "dark", (0.052, 0.018, 0.022), p, {"Chest": 0.6, "Hips": 0.4}, (0, 0, math.degrees(math.atan2(d.y, d.x)) + 90), 0.004)
    # Low armoured helmet with a single red visor slit
    skull(b, "plate", 1.515, 1.16, 1.06, 1.822, 0.002, "mark", 0.022)
    b.tube("plate", [((0, 0.050, 1.505), 0.080, 0.080, HEAD), ((0, 0.056, 1.540), 0.104, 0.098, HEAD), ((0, 0.046, 1.630), 0.112, 0.098, HEAD), ((0, 0.034, 1.665), 0.108, 0.094, HEAD)], 20)
    b.tube("black", [((0, 0.020, 1.655), 0.124, 0.130, HEAD), ((0, 0.022, 1.663), 0.128, 0.135, HEAD), ((0, 0.022, 1.694), 0.128, 0.135, HEAD), ((0, 0.020, 1.702), 0.124, 0.130, HEAD)], 26)
    b.box("eye", (0.150, 0.010, 0.010), (0, 0.157, 1.679), HEAD, bevel=0.002)
    b.box("plate", (0.236, 0.070, 0.046), (0, 0.128, 1.728), HEAD, (14, 0, 0), 0.014, 0.86)
    for s in (-1, 1):
        b.cyl("dark", 0.042, 0.036, (s * 0.136, 0.0, 1.640), HEAD, (0, 90, 0), 18)
        b.cyl("dark", 0.026, 0.070, (s * 0.060, 0.150, 1.560), HEAD, (78, 0, s * -20), 16)
    b.box("black", (0.060, 0.012, 0.050), (0, 0.156, 1.590), HEAD, bevel=0.004)
    # The repeater hangs at the hip: right hand on the grip, left hand on the carrying handle
    stance = {"foot_l": (-0.200, 0.14, 0.09), "foot_r": (0.205, -0.10, 0.09), "foot_r_dir": (0.4, 0.9, -0.32), "foot_l_dir": (-0.2, 1, -0.32), "knee_r": (0.34, 0.60, 0.50), "knee_l": (-0.30, 0.70, 0.50), "hips_pos": (0, 0, -0.045), "pole_r": (0.80, -0.70, 1.05), "pole_l": (-0.80, -0.10, 0.90)}
    aim = {"chest_rot": (3, 0, -24), "head_rot": (0, 0, 22), "gun": ((0.215, 0.150, 1.035), (0, 1, 0.02)), "hold": (0.035, -0.165, "over"), **stance}
    carry = {**aim, "chest_rot": (0, 0, -16), "head_rot": (0, 0, 12), "gun": ((0.225, 0.120, 1.005), (-0.36, 0.88, -0.20))}
    animate(arm, carry, aim, 0.23, 0.040, kick=(0.004, -0.030, 0.012), fall=1)
    ship(arm, b, "enemy_heavy_trooper")


def build_officer():
    """Imperial commander: grey-green uniform, peaked cap, flared breeches, tall boots, greatcoat over the shoulders."""
    m = {"uniform": mat("OfficerWeave", (0.215, 0.235, 0.205), 0.85, 0, "cloth_tunic"), "coat": mat("OfficerGreat", (0.060, 0.066, 0.072), 0.85, 0, "cloth_tunic"), "boot": mat("OfficerBoot", (0.014, 0.013, 0.014), 0.22, 0.1), "silver": mat("OfficerSilver", (0.55, 0.56, 0.58), 0.28, 0.9), "skin": mat("OfficerSkin", (0.53, 0.35, 0.26), 0.6), "hair": mat("OfficerHair", (0.20, 0.17, 0.15), 0.8),
         "white": mat("OfficerEye", (0.85, 0.84, 0.80), 0.25), "iris": mat("OfficerIris", (0.16, 0.26, 0.32), 0.2), "red": mat("OfficerRed", (0.60, 0.03, 0.02), 0.5), "blue": mat("OfficerBlue", (0.03, 0.12, 0.45), 0.5), "lining": mat("OfficerLining", (0.36, 0.030, 0.030), 0.85)}
    arm, b = build_rig(), Body(m)
    torso(b, "uniform", "uniform", "uniform", "uniform", 0.98)
    arms(b, "uniform", "uniform", 0.98)
    legs(b, "uniform", "boot", "boot", "boot", 0.98, 1.24, 0.47)
    add_fists(b, arm, "boot")
    # Double-breasted front, high collar, rank plaque, code cylinders, tunic skirt
    b.box("uniform", (0.150, 0.022, 0.360), (0.034, 0.128, 1.255), CHEST, (-2, 0, 0), 0.008)
    for i in range(4):
        b.cyl("silver", 0.0070, 0.010, (0.092, 0.142, 1.130 + i * 0.075), CHEST, (90, 0, 0), 10)
    b.tube("uniform", [((0, 0.002, 1.468), 0.086, 0.082, CHEST), ((0, 0.006, 1.538), 0.066, 0.066, {"Chest": 0.4, "Head": 0.6})], 20)
    b.box("silver", (0.088, 0.010, 0.040), (-0.082, 0.146, 1.372), CHEST, (-8, 0, 7), 0.002)
    for i in range(6):
        b.box("red" if i < 3 else "blue", (0.022, 0.006, 0.014), (-0.108 + (i % 3) * 0.026, 0.152, 1.381 - (i // 3) * 0.018), CHEST, (-8, 0, 7), 0.001)
    for s in (-1, 1):
        b.cyl("silver", 0.0065, 0.062, (s * 0.140, 0.134, 1.400), CHEST, segs=10)
    b.tube("uniform", [((0, 0.002, 1.010), 0.172, 0.130, HIPS), ((0, 0.002, 0.900), 0.190, 0.146, HIPS), ((0, 0.002, 0.815), 0.200, 0.156, {"Hips": 0.8, "Thigh.L": 0.1, "Thigh.R": 0.1}), ((0, 0.002, 0.820), 0.186, 0.142, {"Hips": 0.8, "Thigh.L": 0.1, "Thigh.R": 0.1})], 24, caps=False)
    belt(b, "boot", None, [(80, (0.055, 0.060, 0.150), "boot")], 1.03, 0.99)
    b.cyl("silver", 0.036, 0.016, (0, 0.142, 1.030), HIPS, (90, 0, 0), 20)
    b.cyl("boot", 0.022, 0.020, (0, 0.143, 1.030), HIPS, (90, 0, 0), 16)
    b.tube("boot", [((-0.170, 0.075, 1.420), 0.018, 0.008, CHEST), ((-0.060, 0.152, 1.260), 0.018, 0.008, CHEST), ((0.080, 0.140, 1.090), 0.018, 0.008, CHEST), ((0.150, 0.080, 1.045), 0.018, 0.008, HIPS)], 8, fwd=(0, 1, 0.2))
    # Greatcoat worn as a cape, red lining at the turned collar, silver chain and shoulder boards
    cape(b, "coat", 1.500, 0.30, 0.94, 0.07, 7)
    for s in (-1, 1):
        side = "R" if s > 0 else "L"
        w = {"Chest": 0.65, f"UpperArm.{side}": 0.35}
        b.tube("coat", [((s * 0.090, -0.040, 1.492), 0.070, 0.085, CHEST), ((s * 0.180, -0.030, 1.482), 0.055, 0.100, CHEST), ((s * 0.262, -0.028, 1.440), 0.035, 0.100, w), ((s * 0.292, -0.030, 1.370), 0.020, 0.092, w)], 14)
        b.box("silver", (0.110, 0.050, 0.010), (s * 0.196, -0.004, 1.536), CHEST, (0, s * 20, 0), 0.003)
        b.box("lining", (0.030, 0.130, 0.080), (s * 0.108, -0.010, 1.545), CHEST, (0, s * 26, s * 6), 0.008, 0.9)
        b.box("coat", (0.016, 0.140, 0.094), (s * 0.126, -0.014, 1.544), CHEST, (0, s * 26, s * 6), 0.006, 0.9)
    for i in range(7):
        x = -0.090 + i * 0.030
        b.box("silver", (0.026, 0.008, 0.008), (x, 0.118 + 0.010 * (3 - abs(i - 3)), 1.470 - 0.006 * (3 - abs(i - 3))), CHEST, bevel=0.002)
    face(b, "skin", "hair", "white", "iris", jaw_width=0.94, brow_strength=1.15, add_hair=False)
    b.tube("hair", [((0, -0.018, 1.610), 0.088, 0.088, HEAD), ((0, -0.016, 1.700), 0.093, 0.098, HEAD), ((0, -0.010, 1.722), 0.094, 0.102, HEAD)], 20, lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1.0 if math.sin(a) < 0.2 else 0.72)))
    # Cap: band with a disc, crown rising at the front, short glossy peak
    b.tube("uniform", [((0, 0.000, 1.706), 0.099, 0.112, HEAD), ((0, 0.000, 1.752), 0.101, 0.114, HEAD)], 26)
    b.tube("uniform", [((0, 0.000, 1.750), 0.102, 0.115, HEAD), ((0, 0.004, 1.800), 0.122, 0.136, HEAD), ((0, 0.006, 1.822), 0.120, 0.134, HEAD), ((0, 0.000, 1.832), 0.090, 0.104, HEAD)], 26)
    b.tube("boot", [((0, 0.052, 1.716), 0.090, 0.090, HEAD), ((0, 0.060, 1.706), 0.098, 0.106, HEAD), ((0, 0.058, 1.700), 0.092, 0.098, HEAD)], 24, lambda a, rx, ry: (math.cos(a) * rx, max(0.0, math.sin(a)) * ry))
    b.cyl("silver", 0.0125, 0.010, (0, 0.118, 1.778), HEAD, (80, 0, 0), 14)
    behind = ((-0.095, -0.165, 1.010), (0.75, -0.10, -0.25), (0, -0.1, 1))
    carry = {"chest_rot": (3, 0, 2), "head_rot": (2, 0, 0), "gun": ((0.300, 0.110, 0.910), (0.05, 0.42, -0.90), (0, 0.9, 0.4)), "left": behind, "pole_l": (-0.75, -0.45, 1.15), "foot_l": (-0.100, 0.03, 0.09), "foot_r": (0.110, -0.02, 0.09)}
    aim = {"chest_rot": (2, 0, 34), "head_rot": (0, 0, -30), "gun": ((0.130, 0.510, 1.410), (0, 1, 0)), "left": ((-0.200, -0.150, 1.020), (0.75, -0.10, -0.25), (0, -0.1, 1)), "pole_l": (-0.80, -0.45, 1.15), "pole_r": (0.60, 0.0, 1.0),
           "foot_r": (0.110, 0.13, 0.09), "foot_l": (-0.140, -0.12, 0.09), "foot_l_dir": (-0.7, 0.75, -0.32)}
    order = {**carry, "left": ((-0.200, 0.440, 1.330), (0.05, 1.0, 0.10), (0.6, 0, 1)), "chest_rot": (0, 0, -10)}     # sends the squad forward
    animate(arm, carry, aim, 0.24, 0.022, kick=(0, -0.030, 0.045), gesture=order)
    ship(arm, b, "enemy_officer")


def build_inquisitor():
    """Elite saber hunter: tall crested helmet, ribbed black armour, wide shoulder blades, long split cape."""
    m = {"armor": mat("InquisitorPlate", (0.030, 0.031, 0.036), 0.28, 0.65), "suit": mat("InquisitorSuit", (0.016, 0.015, 0.018), 0.75), "trim": mat("InquisitorSteel", (0.27, 0.28, 0.31), 0.32, 0.9), "cape": mat("InquisitorDrape", (0.018, 0.016, 0.020), 0.92), "lining": mat("InquisitorLining", (0.27, 0.012, 0.016), 0.9), "red": mat("InquisitorGlow", (1.0, 0.015, 0.010), glow=1.5)}
    arm, b = build_rig(), Body(m)
    torso(b, "suit", "suit", "suit", "suit", 1.02, 0.94)
    arms(b, "suit", "suit", 1.0)
    legs(b, "suit", "armor", "armor", "suit", 1.0, 1.0, 0.44)
    add_fists(b, arm, "suit", None, "armor")
    # Ribbed corset and winged breastplate with the red crest light
    for i in range(6):
        z = 1.060 + i * 0.030
        w = {"Hips": 0.55 - i * 0.09, "Chest": 0.45 + i * 0.09}
        b.tube("armor", [((0, 0.003, z), 0.150, 0.114, w), ((0, 0.003, z + 0.013), 0.164 + i * 0.002, 0.127, w), ((0, 0.003, z + 0.026), 0.152, 0.116, w)], 24)
    b.tube("armor", [((0, 0.008, 1.232), 0.160, 0.128, CHEST), ((0, 0.010, 1.250), 0.182, 0.144, CHEST), ((0, 0.012, 1.350), 0.214, 0.156, CHEST), ((0, 0.004, 1.430), 0.190, 0.126, CHEST), ((0, 0.000, 1.480), 0.098, 0.090, CHEST)], 26,
           lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1 + 0.13 * max(0.0, math.sin(a)) ** 10)))
    for s in (-1, 1):
        side = "R" if s > 0 else "L"
        b.box("trim", (0.150, 0.010, 0.014), (s * 0.085, 0.158, 1.330), CHEST, (0, s * -30, s * -26), 0.002)
        b.box("trim", (0.110, 0.010, 0.010), (s * 0.072, 0.160, 1.282), CHEST, (0, s * -30, s * -24), 0.002)
        # Shoulder blades sweeping up and out
        w = {"Chest": 0.55, f"UpperArm.{side}": 0.45}
        for i, (r, ln) in enumerate(((0.130, 0.300), (0.110, 0.225))):
            b.tube("armor", [((s * 0.120, 0.0, 1.462 - i * 0.030), 0.030, r * 0.75, CHEST), ((s * 0.220, 0.0, 1.486 - i * 0.045), 0.030, r, w), ((s * (0.120 + ln * 0.8), -0.004, 1.510 - i * 0.075), 0.017, r * 0.74, w), ((s * (0.120 + ln), -0.010, 1.550 - i * 0.090), 0.003, 0.018, w)], 14, fwd=(0, 1, 0))
        b.box("trim", (0.180, 0.012, 0.008), (s * 0.215, 0.118, 1.490), w, (0, s * -7, s * -4), 0.002)
        arm_plate(b, "armor", side, 0.22, 0.42, 0.062, 0.057, "UpperArm")
        arm_plate(b, "armor", side, 0.58, 0.97, 0.062, 0.046, "Forearm", "trim")
        for i in range(3):
            b.box("trim", (0.050, 0.050, 0.008), (s * (0.520 + i * 0.045), 0.0, 1.350 - i * 0.016), {f"Forearm.{side}": 1.0}, (0, s * 20, 0), 0.002)
        leg_plate(b, "armor", side, 0.830, 0.590, 0.099, 0.079, "Thigh")
        b.tube("trim", [((s * 0.112, 0.070, 0.440), 0.034, 0.018, {f"Shin.{side}": 1.0}), ((s * 0.112, 0.088, 0.500), 0.044, 0.020, {f"Shin.{side}": 0.7, f"Thigh.{side}": 0.3}), ((s * 0.112, 0.090, 0.590), 0.003, 0.004, {f"Shin.{side}": 0.3, f"Thigh.{side}": 0.7})], 10)
        b.box("cape", (0.150, 0.018, 0.560), (s * 0.120, 0.120, 0.725), {"Hips": 0.55, f"Thigh.{side}": 0.45}, (3, 0, s * -14), 0.006, 0.80)
        b.box("lining", (0.024, 0.020, 0.540), (s * 0.052, 0.134, 0.735), {"Hips": 0.55, f"Thigh.{side}": 0.45}, (3, s * -3, s * -14), 0.004)
    b.cyl("trim", 0.030, 0.016, (0, 0.176, 1.355), CHEST, (90, 0, 0), 6)
    b.cyl("red", 0.019, 0.020, (0, 0.177, 1.355), CHEST, (90, 0, 0), 6)
    belt(b, "suit", "trim", [(-50, (0.040, 0.030, 0.050), "armor"), (50, (0.040, 0.030, 0.050), "armor")], 1.030, 0.99)
    cape(b, "cape", 1.500, 0.08, 1.02, 0.14, 9)
    # Helmet: narrow, smooth, with a tall swept crest, a V-shaped red eye slit and a pointed chin
    b.tube("suit", [((0, 0.0, 1.470), 0.066, 0.064, {"Chest": 0.5, "Head": 0.5}), ((0, 0.004, 1.560), 0.066, 0.068, HEAD)], 16)
    skull(b, "armor", 1.560, 0.96, 1.02, 1.830, -0.006)
    b.tube("armor", [((0, 0.088, 1.488), 0.012, 0.018, HEAD), ((0, 0.072, 1.535), 0.056, 0.064, HEAD), ((0, 0.056, 1.600), 0.090, 0.092, HEAD), ((0, 0.044, 1.690), 0.098, 0.098, HEAD), ((0, 0.034, 1.730), 0.094, 0.094, HEAD)], 18,
           lambda a, rx, ry: (math.cos(a) * rx, math.sin(a) * ry * (1 + 0.10 * max(0.0, math.sin(a)) ** 8)))
    b.tube("trim", [((0, 0.150, 1.640), 0.007, 0.010, HEAD), ((0, 0.140, 1.740), 0.010, 0.014, HEAD), ((0, 0.085, 1.850), 0.010, 0.040, HEAD), ((0, -0.030, 1.935), 0.007, 0.052, HEAD), ((0, -0.150, 1.945), 0.001, 0.006, HEAD)], 10, fwd=(0, -0.4, 1))
    b.tube("armor", [((0, 0.090, 1.790), 0.012, 0.030, HEAD), ((0, -0.020, 1.850), 0.012, 0.060, HEAD), ((0, -0.110, 1.830), 0.010, 0.060, HEAD), ((0, -0.150, 1.760), 0.004, 0.030, HEAD)], 10, fwd=(0, -0.4, 1))
    for s in (-1, 1):
        b.box("red", (0.070, 0.014, 0.011), (s * 0.044, 0.139, 1.672), HEAD, (0, s * -16, s * -26), 0.002)
        b.box("armor", (0.092, 0.030, 0.020), (s * 0.050, 0.132, 1.694), HEAD, (4, s * -16, s * -26), 0.005)
        b.box("trim", (0.008, 0.016, 0.095), (s * 0.052, 0.128, 1.580), HEAD, (10, s * 24, s * -20), 0.002)
        b.tube("armor", [((s * 0.108, 0.020, 1.640), 0.012, 0.040, HEAD), ((s * 0.126, -0.040, 1.700), 0.010, 0.040, HEAD), ((s * 0.138, -0.130, 1.790), 0.002, 0.008, HEAD)], 10)
    # Saber poses: staff low at the side, guard across the body, a full swing as the attack
    stance = {"foot_l": (-0.150, 0.20, 0.09), "foot_r": (0.190, -0.18, 0.09), "foot_r_dir": (0.6, 0.8, -0.32), "knee_r": (0.36, 0.50, 0.50), "knee_l": (-0.18, 0.80, 0.50), "hips_pos": (0, 0, -0.080)}
    free = ((-0.330, 0.160, 1.020), (-0.15, 0.7, -0.6), (0.3, 0.6, 0.7))
    carry = {"chest_rot": (2, 0, -6), "head_rot": (0, 0, 4), "gun": ((0.360, 0.080, 0.980), (0.12, 0.96, -0.26), (0.9, 0, 0.3)), "left": free, "foot_l": (-0.125, 0.05, 0.09), "foot_r": (0.135, -0.05, 0.09)}
    aim = {"chest_rot": (2, 0, -26), "head_rot": (0, 0, 24), "gun": ((0.230, 0.330, 1.230), (-0.80, 0.42, 0.42), (0.4, 0.2, 0.9)), "left": ((-0.330, 0.330, 1.200), (-0.1, 0.9, 0.3), (0.4, -0.2, 0.9)), **stance}
    wind = {**aim, "chest_rot": (4, 0, -52), "head_rot": (0, 0, 46), "gun": ((0.330, 0.050, 1.480), (0.30, -0.35, 0.88), (0.2, 0.9, 0.2))}
    cut = {**aim, "chest_rot": (-8, 0, 30), "head_rot": (2, 0, -26), "gun": ((0.060, 0.480, 1.180), (-0.65, 0.75, -0.15), (0.2, 0.3, 0.9))}
    end = {**aim, "chest_rot": (-6, 0, 46), "head_rot": (2, 0, -40), "gun": ((-0.140, 0.380, 1.020), (-0.90, -0.20, -0.30), (-0.2, 0.3, 0.9))}
    animate(arm, carry, aim, 0.32, 0.035, strike=[(0, aim), (5, wind), (9, cut), (13, end), (22, aim)])
    ship(arm, b, "enemy_inquisitor")


BUILD = {"raider": build_raider, "scavenger": build_scavenger, "poacher": build_poacher, "stormtrooper": build_stormtrooper, "scout_trooper": build_scout_trooper,
         "magma_trooper": build_magma_trooper, "heavy_trooper": build_heavy_trooper, "officer": build_officer, "inquisitor": build_inquisitor}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in BUILD] or BUILD:
        ahl.clear_scene()
        BUILD[name]()
    print("ENEMIES_OK")
