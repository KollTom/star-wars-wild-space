"""
Blender 5.3 script: AAA Stylized Clone Wars Mos Vespera Core Cast + Droids v3!
ROOT-CAUSE FIX: Replaces legacy inverted -X Euler forearm rotations with deterministic
world-space twist-free 2-bone IK (`aaa_humanoid_lib.solve_two_bone_ik_clean`) + proper
`Foot.R`/`Foot.L` bones + mandatory `verify_rig_sanity()` check before EVERY export!
NEVER calls read_factory_settings().
"""
import importlib
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion

SCRIPT_DIR = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space\tools\blender_scripts"
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)
import aaa_humanoid_lib as ahl
importlib.reload(ahl)

CHAR_DIR = os.path.join(ahl.PROJECT_ROOT, "assets", "models", "characters")
os.makedirs(CHAR_DIR, exist_ok=True)


def build_npc_rig_aaa():
    arm_data = bpy.data.armatures.new("NpcArmature")
    arm_obj = bpy.data.objects.new("NpcArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    def ab(n, h, t, z_hint=(0, 1, 0), p=None, conn=False):
        b = eb.new(n)
        b.head = Vector(h)
        b.tail = Vector(t)
        b.align_roll(Vector(z_hint))
        if p:
            b.parent = eb[p]
            b.use_connect = conn

    ab("Root",  (0, 0, 0),    (0, 0.2, 0),   (0, 0, 1))
    ab("Hips",  (0, 0, 0.94), (0, 0, 1.12),  (0, 1, 0), "Root")
    ab("Chest", (0, 0, 1.12), (0, 0, 1.48),  (0, 1, 0), "Hips", True)
    ab("Head",  (0, 0, 1.48), (0, 0, 1.78),  (0, 1, 0), "Chest", True)

    # T-pose-ish slightly angled arms aligned strictly with +Z up so IK never flips or mirrors!
    ab("UpperArm.R", (0.20, 0, 1.41), (0.45, 0, 1.32), (0, 0, 1), "Chest")
    ab("Forearm.R",  (0.45, 0, 1.32), (0.68, 0, 1.24), (0, 0, 1), "UpperArm.R", True)
    ab("UpperArm.L", (-0.20, 0, 1.41), (-0.45, 0, 1.32), (0, 0, 1), "Chest")
    ab("Forearm.L",  (-0.45, 0, 1.32), (-0.68, 0, 1.24), (0, 0, 1), "UpperArm.L", True)

    ab("Thigh.R", (0.112, 0, 0.94),     (0.112, 0.01, 0.50),  (0, 1, 0), "Hips")
    ab("Shin.R",  (0.112, 0.01, 0.50),  (0.112, -0.01, 0.09), (0, 1, 0), "Thigh.R", True)
    ab("Foot.R",  (0.112, -0.01, 0.09), (0.112, 0.17, 0.03),  (0, 0, 1), "Shin.R", True)

    ab("Thigh.L", (-0.112, 0, 0.94),     (-0.112, 0.01, 0.50),  (0, 1, 0), "Hips")
    ab("Shin.L",  (-0.112, 0.01, 0.50),  (-0.112, -0.01, 0.09), (0, 1, 0), "Thigh.L", True)
    ab("Foot.L",  (-0.112, -0.01, 0.09), (-0.112, 0.17, 0.03),  (0, 0, 1), "Shin.L", True)

    bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj


def _eq(rx=0, ry=0, rz=0):
    return (
        Matrix.Rotation(math.radians(rz), 3, 'Z')
        @ Matrix.Rotation(math.radians(ry), 3, 'Y')
        @ Matrix.Rotation(math.radians(rx), 3, 'X')
    ).to_quaternion()


def apply_npc_pose(arm_obj, spec):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()

    hp = arm_obj.pose.bones["Hips"]
    hm = hp.matrix.copy()
    base_t = hm.translation.copy()
    hm.translation = Vector((0, 0, 0))
    hm = _eq(*spec.get("hips_rot", (0, 0, 0))).to_matrix().to_4x4() @ hm
    hm.translation = base_t + Vector(spec.get("hips_pos", (0, 0, 0)))
    hp.matrix = hm
    bpy.context.view_layer.update()

    def rot_b(bn, deg):
        pb = arm_obj.pose.bones[bn]
        bpy.context.view_layer.update()
        m = pb.matrix.copy()
        t = m.translation.copy()
        m.translation = Vector((0, 0, 0))
        nm = _eq(*deg).to_matrix().to_4x4() @ m
        nm.translation = t
        pb.matrix = nm
        bpy.context.view_layer.update()

    if "chest_rot" in spec:
        rot_b("Chest", spec["chest_rot"])
    if "head_rot" in spec:
        rot_b("Head", spec["head_rot"])

    fr = Vector(spec.get("foot_r", (0.125, 0.0, 0.09)))
    fl = Vector(spec.get("foot_l", (-0.125, 0.0, 0.09)))
    kr = Vector(spec.get("knee_r", (0.135, 0.65, 0.52)))
    kl = Vector(spec.get("knee_l", (-0.135, 0.65, 0.52)))
    ahl.solve_two_bone_ik_clean(arm_obj, "Thigh.R", "Shin.R", fr, kr, is_leg=True)
    ahl.solve_two_bone_ik_clean(arm_obj, "Thigh.L", "Shin.L", fl, kl, is_leg=True)
    ahl.set_bone_world_axes(arm_obj, "Foot.R", Vector(spec.get("foot_r_dir", (0, 1.0, -0.32))), Vector((0, 0, 1)))
    ahl.set_bone_world_axes(arm_obj, "Foot.L", Vector(spec.get("foot_l_dir", (0, 1.0, -0.32))), Vector((0, 0, 1)))

    hr = Vector(spec.get("hand_r", (0.28, 0.09, 0.94)))
    hl = Vector(spec.get("hand_l", (-0.28, 0.09, 0.94)))
    pr = Vector(spec.get("pole_r", (0.56, -0.45, 1.18)))
    pl = Vector(spec.get("pole_l", (-0.56, -0.45, 1.18)))
    ahl.solve_two_bone_ik_clean(arm_obj, "UpperArm.R", "Forearm.R", hr, pr, is_leg=False)
    ahl.solve_two_bone_ik_clean(arm_obj, "UpperArm.L", "Forearm.L", hl, pl, is_leg=False)


def key_npc_action(arm_obj, name, keys, pose=apply_npc_pose):
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    if not arm_obj.animation_data:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act
    prev_q = {}
    for frame, spec in keys:
        bpy.context.scene.frame_set(frame)
        pose(arm_obj, spec)
        for pb in arm_obj.pose.bones:
            q = pb.rotation_quaternion.copy()
            if pb.name in prev_q and prev_q[pb.name].dot(q) < 0.0:
                q = -q
                pb.rotation_quaternion = q
            prev_q[pb.name] = q.copy()
            pb.keyframe_insert("location", frame=frame, group=pb.name)
            pb.keyframe_insert("rotation_quaternion", frame=frame, group=pb.name)
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(keys[0][0]), act)
    strip.action_frame_start = keys[0][0]
    strip.action_frame_end = keys[-1][0]
    arm_obj.animation_data.action = None


def add_npc_animations_aaa(arm_obj):
    bpy.context.scene.render.fps = 30
    key_npc_action(arm_obj, "idle", [
        (0,  {"chest_rot": (1, 0, -4), "head_rot": (0, 0, 5),  "hand_r": (0.28, 0.09, 0.94), "hand_l": (-0.28, 0.09, 0.94)}),
        (24, {"chest_rot": (-1, 0, 3), "head_rot": (-2, 0, -5), "hand_r": (0.29, 0.11, 0.96), "hand_l": (-0.29, 0.11, 0.96)}),
        (48, {"chest_rot": (1, 0, -4), "head_rot": (0, 0, 5),  "hand_r": (0.28, 0.09, 0.94), "hand_l": (-0.28, 0.09, 0.94)}),
    ])
    walk_keys = []
    for i in range(9):
        f = i * 4
        ph = (i / 8.0) * math.tau
        s, c = math.sin(ph), math.cos(ph)
        ry, ly = s * 0.28, -s * 0.28
        rz = 0.09 + max(0.0, c) * 0.11
        lz = 0.09 + max(0.0, -c) * 0.11
        walk_keys.append((f, {
            "hips_pos": (0, 0, -abs(s) * 0.03),
            "chest_rot": (4, 0, -s * 7),
            "head_rot": (-3, 0, s * 6),
            "foot_r": (0.125, ry, rz), "foot_l": (-0.125, ly, lz),
            "knee_r": (0.135, max(0.28, ry + 0.55), 0.50),
            "knee_l": (-0.135, max(0.28, ly + 0.55), 0.50),
            "hand_r": (0.28, 0.06 - s * 0.18, 0.98 + max(0.0, -s) * 0.06),
            "hand_l": (-0.28, 0.06 + s * 0.18, 0.98 + max(0.0, s) * 0.06),
        }))
    key_npc_action(arm_obj, "walk", walk_keys)
    key_npc_action(arm_obj, "talk", [
        (0,  {"chest_rot": (2, 0, -5), "head_rot": (4, 0, 8),   "hand_r": (0.26, 0.26, 1.12), "hand_l": (-0.26, 0.18, 1.04)}),
        (14, {"chest_rot": (0, 0, 4),  "head_rot": (-2, 0, -10), "hand_r": (0.30, 0.34, 1.24), "hand_l": (-0.24, 0.28, 1.16)}),
        (28, {"chest_rot": (2, 0, -5), "head_rot": (4, 0, 8),   "hand_r": (0.26, 0.26, 1.12), "hand_l": (-0.26, 0.18, 1.04)}),
    ])
    key_npc_action(arm_obj, "aim_blaster", [
        (0,  {"chest_rot": (5, 0, -12), "head_rot": (-4, 0, 12), "hand_r": (0.16, 0.52, 1.32), "hand_l": (0.04, 0.44, 1.26), "pole_r": (0.50, -0.22, 1.18), "pole_l": (-0.42, -0.18, 1.16)}),
        (20, {"chest_rot": (6, 0, -12), "head_rot": (-4, 0, 12), "hand_r": (0.16, 0.53, 1.33), "hand_l": (0.04, 0.45, 1.27), "pole_r": (0.50, -0.22, 1.18), "pole_l": (-0.42, -0.18, 1.16)}),
        (40, {"chest_rot": (5, 0, -12), "head_rot": (-4, 0, 12), "hand_r": (0.16, 0.52, 1.32), "hand_l": (0.04, 0.44, 1.26), "pole_r": (0.50, -0.22, 1.18), "pole_l": (-0.42, -0.18, 1.16)}),
    ])
    key_npc_action(arm_obj, "shoot_recoil", [
        (0,  {"chest_rot": (5, 0, -12),  "hand_r": (0.16, 0.52, 1.32), "hand_l": (0.04, 0.44, 1.26)}),
        (3,  {"chest_rot": (-4, 0, -14), "hand_r": (0.16, 0.46, 1.40), "hand_l": (0.04, 0.40, 1.32)}),
        (10, {"chest_rot": (5, 0, -12),  "hand_r": (0.16, 0.52, 1.32), "hand_l": (0.04, 0.44, 1.26)}),
    ])
    key_npc_action(arm_obj, "hit_stagger", [
        (0,  {"chest_rot": (0, 0, 0),    "hand_r": (0.28, 0.12, 0.98), "hand_l": (-0.28, 0.12, 0.98)}),
        (3,  {"chest_rot": (-22, 0, 16), "head_rot": (-14, 0, 12), "hand_r": (0.38, 0.24, 1.28), "hand_l": (-0.38, 0.24, 1.28)}),
        (12, {"chest_rot": (0, 0, 0),    "hand_r": (0.28, 0.12, 0.98), "hand_l": (-0.28, 0.12, 0.98)}),
    ])
    key_npc_action(arm_obj, "defeated", [
        (0,  {"hips_rot": (0, 0, 0),   "hips_pos": (0, 0, 0)}),
        (12, {"hips_rot": (-88, 0, 0), "hips_pos": (0, 0, -0.78)}),
        (24, {"hips_rot": (-88, 0, 0), "hips_pos": (0, 0, -0.78)}),
    ])


def build_seamless_npc_body_aaa(bm, vw, m_tunic, m_vest, m_leather, m_skin, m_accent):
    # Athletic continuous torso matching aligned rig
    torso_rings = [
        {"pos": (0, 0.000, 0.87), "rx": 0.145, "ry": 0.106, "mat": m_tunic, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 0.96), "rx": 0.166, "ry": 0.121, "mat": m_tunic, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 1.04), "rx": 0.158, "ry": 0.118, "mat": m_leather, "w": {"Hips": 0.70, "Chest": 0.30}},
        {"pos": (0, 0.003, 1.15), "rx": 0.154, "ry": 0.114, "mat": m_vest, "w": {"Hips": 0.25, "Chest": 0.75}},
        {"pos": (0, 0.006, 1.31), "rx": 0.192, "ry": 0.130, "mat": m_vest, "w": {"Chest": 1.0}},
        {"pos": (0, 0.004, 1.43), "rx": 0.208, "ry": 0.124, "mat": m_vest, "w": {"Chest": 1.0}},
        {"pos": (0, 0.002, 1.49), "rx": 0.112, "ry": 0.094, "mat": m_leather, "w": {"Chest": 0.75, "Head": 0.25}},
    ]
    ahl.add_lofted_tube(bm, torso_rings, vw, segs=20, cap_start=True, cap_end=True, smooth=True)
    # Utility belt, buckle, hip pouches & split cloth tabards
    belt_rings = [
        {"pos": (0, 0.002, 1.004), "rx": 0.174, "ry": 0.128, "mat": m_leather, "w": {"Hips": 0.85, "Chest": 0.15}},
        {"pos": (0, 0.002, 1.076), "rx": 0.170, "ry": 0.125, "mat": m_leather, "w": {"Hips": 0.65, "Chest": 0.35}},
    ]
    ahl.add_lofted_tube(bm, belt_rings, vw, segs=20, cap_start=True, cap_end=True, smooth=True)
    ahl.add_weighted_box(bm, m_accent, (0.074, 0.030, 0.052), (0, 0.134, 1.04), (0, 0, 0), 0.006, 1.0, False, {"Hips": 0.8, "Chest": 0.2}, vw)
    for sx in (-1.0, 1.0):
        ahl.add_weighted_box(bm, m_leather, (0.058, 0.048, 0.082), (sx * 0.165, 0.040, 1.015), (0, 0, sx * -14), 0.009, 1.0, True, {"Hips": 1.0}, vw)
    ahl.add_weighted_box(bm, m_tunic, (0.155, 0.024, 0.36), (0, 0.124, 0.82), (-7, 0, 0), 0.008, 0.78, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)
    ahl.add_weighted_box(bm, m_tunic, (0.240, 0.026, 0.40), (0, -0.124, 0.80), (9, 0, 0), 0.009, 0.76, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)

    # Arms lofted directly ALONG the aligned T-pose arm bones (ZERO twisted bind pose!)
    for s, sgn in (("R", 1.0), ("L", -1.0)):
        u, f = f"UpperArm.{s}", f"Forearm.{s}"
        arm_rings = [
            {"pos": (sgn * 0.165, 0.0, 1.422), "rx": 0.070, "ry": 0.072, "mat": m_vest, "w": {"Chest": 0.50, u: 0.50}},
            {"pos": (sgn * 0.245, 0.0, 1.394), "rx": 0.062, "ry": 0.062, "mat": m_tunic, "w": {u: 1.0}},
            {"pos": (sgn * 0.345, 0.0, 1.358), "rx": 0.054, "ry": 0.054, "mat": m_tunic, "w": {u: 0.90, f: 0.10}},
            {"pos": (sgn * 0.450, 0.0, 1.320), "rx": 0.048, "ry": 0.048, "mat": m_leather, "w": {u: 0.50, f: 0.50}},
            {"pos": (sgn * 0.555, 0.0, 1.284), "rx": 0.046, "ry": 0.046, "mat": m_leather, "w": {f: 1.0}},
            {"pos": (sgn * 0.655, 0.0, 1.248), "rx": 0.036, "ry": 0.036, "mat": m_leather, "w": {f: 1.0}},
        ]
        ahl.add_lofted_tube(bm, arm_rings, vw, segs=14, cap_start=True, cap_end=True, smooth=True, hint_fwd=Vector((0, 1, 0)))
        ahl.add_sculpted_hand(bm, vw, mat_idx=m_skin, hand_bone=f, center=(sgn * 0.695, 0.0, 1.236), side_sgn=sgn)

    # Legs + riding boots weighted strictly to Foot.R / Foot.L!
    for s, sgn in (("R", 1.0), ("L", -1.0)):
        t, sh, ft = f"Thigh.{s}", f"Shin.{s}", f"Foot.{s}"
        x = sgn * 0.112
        leg_rings = [
            {"pos": (x * 0.92, 0.000, 0.95), "rx": 0.092, "ry": 0.096, "mat": m_tunic, "w": {"Hips": 0.55, t: 0.45}},
            {"pos": (x,        0.004, 0.80), "rx": 0.085, "ry": 0.090, "mat": m_tunic, "w": {t: 1.0}},
            {"pos": (x,        0.008, 0.62), "rx": 0.070, "ry": 0.074, "mat": m_tunic, "w": {t: 0.88, sh: 0.12}},
            {"pos": (x,        0.012, 0.50), "rx": 0.066, "ry": 0.070, "mat": m_leather, "w": {t: 0.50, sh: 0.50}},
            {"pos": (x,       -0.002, 0.36), "rx": 0.065, "ry": 0.069, "mat": m_leather, "w": {t: 0.12, sh: 0.88}},
            {"pos": (x,       -0.010, 0.18), "rx": 0.053, "ry": 0.056, "mat": m_leather, "w": {sh: 1.0}},
            {"pos": (x,       -0.010, 0.095), "rx": 0.051, "ry": 0.054, "mat": m_leather, "w": {sh: 0.78, ft: 0.22}},
        ]
        ahl.add_lofted_tube(bm, leg_rings, vw, segs=16, cap_start=True, cap_end=True, smooth=True)
        ahl.add_sculpted_boot_foot_aaa(bm, vw, boot_mat=m_leather, trim_mat=m_leather, x_center=x, foot_bone=ft, shin_bone=sh)


def finish_npc(name, arm, bm, mats, vw, out_file, preview_name=None):
    mo = ahl.finalize_mesh_with_smooth_weights(name, bm, mats, vw, arm, uv_scale=1.35)
    add_npc_animations_aaa(arm)
    ahl.verify_rig_sanity(arm, [
        ("idle", 0, True),
        ("walk", 0, False),
        ("talk", 14, True),
        ("aim_blaster", 0, True),
    ], label=name)
    if preview_name:
        arm.animation_data.action = bpy.data.actions["talk"]
        bpy.context.scene.frame_set(14)
        bpy.context.view_layer.update()
        ahl.render_studio_preview(preview_name, (1.55, 2.35, 1.15), (0, 0.08, 0.96), lens=44.0)
        arm.animation_data.action = None
        for pb in arm.pose.bones:
            pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
            pb.location = Vector((0, 0, 0))
        bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True); mo.select_set(True)
    bpy.context.view_layer.objects.active = arm
    ahl.export_glb_webp(os.path.join(CHAR_DIR, out_file), anims=True)


def build_npc_merchant():
    ahl.clear_scene()
    arm = build_npc_rig_aaa()
    m_tunic   = ahl.make_pbr_mat("MerchTunic",   ahl.TEX_CHAR, "cloth_tunic",     (0.88, 0.78, 0.64, 1.0), 0.88)
    m_vest    = ahl.make_pbr_mat("MerchVest",    ahl.TEX_CHAR, "cloth_tunic",     (0.56, 0.34, 0.22, 1.0), 0.88)
    m_leather = ahl.make_pbr_mat("MerchLeather", ahl.TEX_CHAR, "leather_worn",    (0.72, 0.58, 0.48, 1.0), 0.62)
    m_skin    = ahl.make_pbr_mat("MerchSkin",    ahl.TEX_CHAR, None,              (0.72, 0.51, 0.39, 1.0), 0.64)
    m_accent  = ahl.make_pbr_mat("MerchScarf",   ahl.TEX_KESS, "bazaar_canvas",   (0.95, 0.78, 0.52, 1.0), 0.90)
    m_hair    = ahl.make_pbr_mat("MerchBeard",   ahl.TEX_CHAR, None,              (0.20, 0.14, 0.11, 1.0), 0.76)
    m_brass   = ahl.make_pbr_mat("MerchBrass",   ahl.TEX_KESS, "oxidized_bronze", (1.0, 0.90, 0.68, 1.0), 0.34, 0.82)
    m_ewhite  = ahl.make_pbr_mat("EyeWhite",     ahl.TEX_CHAR, None,              (0.92, 0.90, 0.86, 1.0), 0.22)
    m_eiris   = ahl.make_pbr_mat("EyeIris",      ahl.TEX_CHAR, None,              (0.24, 0.16, 0.10, 1.0), 0.16)
    mats = [m_tunic, m_vest, m_leather, m_skin, m_accent, m_hair, m_ewhite, m_eiris, m_brass]

    bm = bmesh.new(); vw = []
    build_seamless_npc_body_aaa(bm, vw, 0, 1, 2, 3, 4)
    ahl.add_sculpted_head_aaa(bm, vw, skin_mat=3, hair_mat=5, eye_white_mat=6, eye_iris_mat=7,
                              base_z=1.48, head_bone="Head", neck_bone="Head",
                              jaw_width=1.0, brow_strength=0.95, add_hair=False, add_beard=True)
    # Multi-fold desert turban + brass sand goggles pushed onto forehead + shoulder shawl!
    turban_rings = [
        {"pos": (0, -0.002, 1.66), "rx": 0.098, "ry": 0.108, "mat": 4, "w": {"Head": 1.0}},
        {"pos": (0, -0.008, 1.71), "rx": 0.120, "ry": 0.128, "mat": 4, "w": {"Head": 1.0}},
        {"pos": (0, -0.012, 1.77), "rx": 0.108, "ry": 0.116, "mat": 4, "w": {"Head": 1.0}},
        {"pos": (0, -0.010, 1.815), "rx": 0.056, "ry": 0.062, "mat": 4, "w": {"Head": 1.0}},
    ]
    ahl.add_lofted_tube(bm, turban_rings, vw, segs=20, cap_start=True, cap_end=True, smooth=True)
    for gx in (-0.036, 0.036):
        ahl.add_weighted_cyl(bm, 8, 0.025, 0.028, (gx, 0.118, 1.705), (90, 0, 0), segs=12, wdict={"Head": 1.0}, vw=vw)
    ahl.add_draped_poncho(bm, vw, mat_idx=4, chest_bone="Chest", spine_bone="Chest", hips_bone="Hips", asym_left=False, collar_z=1.50, hem_z=1.22)
    finish_npc("NpcMerchantV3", arm, bm, mats, vw, "npc_frontier.glb", "npc_merchant_aaa.png")


def build_npc_twilek_scout():
    ahl.clear_scene()
    arm = build_npc_rig_aaa()
    m_tunic   = ahl.make_pbr_mat("ScoutTunic",   ahl.TEX_CHAR, "cloth_tunic",     (0.68, 0.59, 0.48, 1.0), 0.88)
    m_poncho  = ahl.make_pbr_mat("ScoutPoncho",  ahl.TEX_CHAR, "cloth_tunic",     (0.78, 0.46, 0.22, 1.0), 0.90)
    m_leather = ahl.make_pbr_mat("ScoutLeather", ahl.TEX_CHAR, "leather_worn",    (0.66, 0.52, 0.42, 1.0), 0.60)
    m_skin    = ahl.make_pbr_mat("TwilekSkin",   ahl.TEX_CHAR, None,              (0.30, 0.64, 0.72, 1.0), 0.58)
    m_brass   = ahl.make_pbr_mat("ScoutBrass",   ahl.TEX_KESS, "oxidized_bronze", (1.0, 0.88, 0.68, 1.0), 0.36, 0.82)
    m_brow    = ahl.make_pbr_mat("TwilekMark",   ahl.TEX_CHAR, None,              (0.14, 0.34, 0.40, 1.0), 0.64)
    m_ewhite  = ahl.make_pbr_mat("EyeWhite",     ahl.TEX_CHAR, None,              (0.94, 0.92, 0.88, 1.0), 0.20)
    m_eiris   = ahl.make_pbr_mat("EyeGold",      ahl.TEX_CHAR, None,              (0.86, 0.58, 0.16, 1.0), 0.15)
    mats = [m_tunic, m_poncho, m_leather, m_skin, m_brass, m_brow, m_ewhite, m_eiris]

    bm = bmesh.new(); vw = []
    build_seamless_npc_body_aaa(bm, vw, 0, 1, 2, 3, 4)
    ahl.add_draped_poncho(bm, vw, mat_idx=1, chest_bone="Chest", spine_bone="Chest", hips_bone="Hips", asym_left=True, collar_z=1.50, hem_z=1.14)
    ahl.add_weighted_box(bm, 2, (0.054, 0.34, 0.38), (0.0, 0.01, 1.30), (0, 32, 0), 0.010, 1.0, True, {"Chest": 1.0}, vw)
    ahl.add_sculpted_head_aaa(bm, vw, skin_mat=3, hair_mat=5, eye_white_mat=6, eye_iris_mat=7,
                              base_z=1.48, head_bone="Head", neck_bone="Head",
                              jaw_width=0.88, brow_strength=0.65, add_hair=False, add_beard=False)
    wrap_rings = [
        {"pos": (0, 0.002, 1.69), "rx": 0.094, "ry": 0.106, "mat": 2, "w": {"Head": 1.0}},
        {"pos": (0, -0.004, 1.74), "rx": 0.092, "ry": 0.104, "mat": 2, "w": {"Head": 1.0}},
    ]
    ahl.add_lofted_tube(bm, wrap_rings, vw, segs=20, cap_start=True, cap_end=True, smooth=True)
    for sgn in (-1.0, 1.0):
        # Brass ear-cone studs
        ahl.add_weighted_cyl(bm, 4, 0.026, 0.036, (sgn * 0.096, 0.0, 1.66), (0, 90, 0), segs=12, r2=0.018, wdict={"Head": 1.0}, vw=vw)
        lekku_rings = [
            {"pos": (sgn * 0.044, -0.025, 1.71), "rx": 0.052, "ry": 0.054, "mat": 3, "w": {"Head": 1.0}},
            {"pos": (sgn * 0.072, -0.095, 1.67), "rx": 0.046, "ry": 0.048, "mat": 3, "w": {"Head": 1.0}},
            {"pos": (sgn * 0.088, -0.140, 1.59), "rx": 0.042, "ry": 0.043, "mat": 3, "w": {"Head": 0.90, "Chest": 0.10}},
            {"pos": (sgn * 0.093, -0.150, 1.56), "rx": 0.046, "ry": 0.046, "mat": 4, "w": {"Head": 0.82, "Chest": 0.18}},
            {"pos": (sgn * 0.097, -0.158, 1.53), "rx": 0.040, "ry": 0.040, "mat": 3, "w": {"Head": 0.72, "Chest": 0.28}},
            {"pos": (sgn * 0.104, -0.168, 1.44), "rx": 0.036, "ry": 0.036, "mat": 3, "w": {"Head": 0.45, "Chest": 0.55}},
            {"pos": (sgn * 0.110, -0.172, 1.30), "rx": 0.026, "ry": 0.026, "mat": 3, "w": {"Head": 0.20, "Chest": 0.80}},
            {"pos": (sgn * 0.108, -0.164, 1.18), "rx": 0.014, "ry": 0.014, "mat": 3, "w": {"Chest": 1.0}},
        ]
        ahl.add_lofted_tube(bm, lekku_rings, vw, segs=14, cap_start=True, cap_end=True, smooth=True)
    finish_npc("NpcTwilekScoutV3", arm, bm, mats, vw, "npc_scout.glb", "npc_scout_aaa.png")


def build_npc_armored_raider():
    ahl.clear_scene()
    arm = build_npc_rig_aaa()
    m_under   = ahl.make_pbr_mat("RaiderCloth",   ahl.TEX_CHAR, "cloth_tunic",     (0.32, 0.27, 0.25, 1.0), 0.88)
    m_armor   = ahl.make_pbr_mat("RaiderPlate",   ahl.TEX_CHAR, "raider_armor",    (0.95, 0.84, 0.78, 1.0), 0.38, 0.78)
    m_leather = ahl.make_pbr_mat("RaiderLeather", ahl.TEX_CHAR, "leather_worn",    (0.50, 0.42, 0.38, 1.0), 0.60)
    m_dark    = ahl.make_pbr_mat("RaiderTrim",    ahl.TEX_KESS, "durasteel_panel", (0.24, 0.23, 0.26, 1.0), 0.46, 0.80)
    m_visor   = ahl.make_pbr_mat("RaiderVisor",   ahl.TEX_CHAR, None,              (1.0, 0.52, 0.18, 1.0),  0.14, 0.0, ((1.0, 0.44, 0.12, 1.0), 3.6))
    mats = [m_under, m_armor, m_leather, m_dark, m_visor]

    bm = bmesh.new(); vw = []
    build_seamless_npc_body_aaa(bm, vw, 0, 1, 2, 3, 4)
    # Sleek layered Mandalorian-style beskar pectoral plates, ab plate, collar & pauldrons!
    for sx in (-1.0, 1.0):
        ahl.add_weighted_box(bm, 1, (0.145, 0.036, 0.135), (sx * 0.082, 0.132, 1.365), (-6, sx * -10, sx * 10), 0.014, 1.12, True, {"Chest": 1.0}, vw)
    ahl.add_weighted_box(bm, 1, (0.195, 0.030, 0.085), (0, 0.128, 1.245), (-2, 0, 0), 0.012, 1.08, True, {"Chest": 1.0}, vw)
    ahl.add_weighted_box(bm, 3, (0.048, 0.024, 0.056), (0, 0.152, 1.365), (-6, 0, 0), 0.006, 0.90, True, {"Chest": 1.0}, vw)
    ahl.add_weighted_box(bm, 1, (0.26, 0.088, 0.255), (0, -0.148, 1.35), (0, 0, 0), 0.020, 0.90, True, {"Chest": 1.0}, vw)
    for s, sgn in (("R", 1.0), ("L", -1.0)):
        ahl.add_weighted_box(bm, 1, (0.145, 0.165, 0.105), (sgn * 0.238, 0, 1.435), (0, sgn * 18, 0), 0.022, 0.84, True, {f"UpperArm.{s}": 0.80, "Chest": 0.20}, vw)
        ahl.add_weighted_box(bm, 1, (0.11, 0.12, 0.10), (sgn * 0.112, 0.046, 0.50), (0, 0, 0), 0.016, 0.92, True, {f"Shin.{s}": 0.65, f"Thigh.{s}": 0.35}, vw)
    helm_rings = [
        {"pos": (0, 0.002, 1.49), "rx": 0.068, "ry": 0.068, "mat": 3, "w": {"Chest": 0.4, "Head": 0.6}},
        {"pos": (0, 0.008, 1.56), "rx": 0.106, "ry": 0.116, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, 0.008, 1.66), "rx": 0.108, "ry": 0.118, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, 0.004, 1.73), "rx": 0.096, "ry": 0.108, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, 0.000, 1.78), "rx": 0.062, "ry": 0.068, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, -0.002, 1.805), "rx": 0.022, "ry": 0.026, "mat": 1, "w": {"Head": 1.0}},
    ]
    ahl.add_lofted_tube(bm, helm_rings, vw, segs=22, cap_start=True, cap_end=True, smooth=True)
    # Recessed dark helmet brow rim + angular mandibles framing glowing T-visor!
    ahl.add_weighted_box(bm, 3, (0.168, 0.036, 0.022), (0, 0.112, 1.678), (0, 0, 0), 0.006, 1.0, True, {"Head": 1.0}, vw)
    ahl.add_weighted_box(bm, 4, (0.146, 0.026, 0.024), (0, 0.112, 1.652), (0, 0, 0), 0.004, 1.0, False, {"Head": 1.0}, vw)
    ahl.add_weighted_box(bm, 4, (0.026, 0.026, 0.088), (0, 0.112, 1.608), (0, 0, 0), 0.004, 1.0, False, {"Head": 1.0}, vw)
    for sx in (-1.0, 1.0):
        ahl.add_weighted_box(bm, 3, (0.056, 0.034, 0.072), (sx * 0.052, 0.106, 1.592), (0, sx * 12, 0), 0.008, 0.85, True, {"Head": 1.0}, vw)
    ahl.add_weighted_box(bm, 3, (0.016, 0.016, 0.18), (0.112, 0.01, 1.72), (0, 0, 0), 0.004, 1.0, False, {"Head": 1.0}, vw)
    ahl.add_weighted_box(bm, 3, (0.044, 0.026, 0.022), (0.112, 0.01, 1.815), (0, 0, 0), 0.004, 1.0, False, {"Head": 1.0}, vw)
    finish_npc("NpcRaiderV3", arm, bm, mats, vw, "npc_raider.glb", "npc_raider_aaa.png")


def main():
    build_npc_merchant()
    build_npc_twilek_scout()
    build_npc_armored_raider()
    print("ALL_3_AAA_HUMANOID_NPCS_DONE")


if __name__ == "__main__":
    main()
