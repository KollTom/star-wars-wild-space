"""
Blender 5.3 script: AAA Stylized Clone Wars / Jedi: Fallen Order Hero Exile v3.
Fixes backwards feet permanently (explicit bone align_roll + twist-free 2-bone IK +
boots weighted directly to Foot.R/L + mandatory verify_rig_sanity() before export).
Exports ALL 23 required clips + 6 climbing clips = 29 clips total!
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

OUT_GLB = os.path.join(ahl.PROJECT_ROOT, "assets", "models", "characters", "hero_exile.glb")
os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)


def build_armature():
    arm_data = bpy.data.armatures.new("HeroArmature")
    arm_obj = bpy.data.objects.new("HeroArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, z_hint=(0, 1, 0), parent=None, connect=False):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.align_roll(Vector(z_hint))
        if parent is not None:
            b.parent = eb[parent]
            b.use_connect = connect
        return b

    add_bone("Root",  (0, 0, 0),    (0, 0.25, 0), (0, 0, 1))
    add_bone("Hips",  (0, 0, 0.96), (0, 0, 1.09), (0, 1, 0), "Root")
    add_bone("Spine", (0, 0, 1.09), (0, 0, 1.24), (0, 1, 0), "Hips", True)
    add_bone("Chest", (0, 0, 1.24), (0, 0, 1.48), (0, 1, 0), "Spine", True)
    add_bone("Neck",  (0, 0, 1.48), (0, 0, 1.56), (0, 1, 0), "Chest", True)
    add_bone("Head",  (0, 0, 1.56), (0, 0, 1.80), (0, 1, 0), "Neck", True)

    add_bone("Shoulder.R",     (0.06, 0, 1.43),     (0.19, 0, 1.43),     (0, 0, 1), "Chest")
    add_bone("UpperArm.R",     (0.19, 0, 1.43),     (0.47, 0, 1.38),     (0, 0, 1), "Shoulder.R", True)
    add_bone("Forearm.R",      (0.47, 0, 1.38),     (0.72, 0, 1.34),     (0, 0, 1), "UpperArm.R", True)
    add_bone("Hand.R",         (0.72, 0, 1.34),     (0.81, 0, 1.32),     (0, 0, 1), "Forearm.R", True)
    add_bone("WeaponSocket.R", (0.77, 0.03, 1.32),  (0.77, 0.21, 1.32),  (0, 0, 1), "Hand.R")

    add_bone("Shoulder.L",     (-0.06, 0, 1.43),    (-0.19, 0, 1.43),    (0, 0, 1), "Chest")
    add_bone("UpperArm.L",     (-0.19, 0, 1.43),    (-0.47, 0, 1.38),    (0, 0, 1), "Shoulder.L", True)
    add_bone("Forearm.L",      (-0.47, 0, 1.38),    (-0.72, 0, 1.34),    (0, 0, 1), "UpperArm.L", True)
    add_bone("Hand.L",         (-0.72, 0, 1.34),    (-0.81, 0, 1.32),    (0, 0, 1), "Forearm.L", True)

    add_bone("Thigh.R", (0.112, 0, 0.94),     (0.112, 0.01, 0.50),  (0, 1, 0), "Hips")
    add_bone("Shin.R",  (0.112, 0.01, 0.50),  (0.112, -0.01, 0.09), (0, 1, 0), "Thigh.R", True)
    add_bone("Foot.R",  (0.112, -0.01, 0.09), (0.112, 0.17, 0.03),  (0, 0, 1), "Shin.R", True)

    add_bone("Thigh.L", (-0.112, 0, 0.94),     (-0.112, 0.01, 0.50),  (0, 1, 0), "Hips")
    add_bone("Shin.L",  (-0.112, 0.01, 0.50),  (-0.112, -0.01, 0.09), (0, 1, 0), "Thigh.L", True)
    add_bone("Foot.L",  (-0.112, -0.01, 0.09), (-0.112, 0.17, 0.03),  (0, 0, 1), "Shin.L", True)

    bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj


def build_hero_mesh(arm_obj):
    mat_tunic   = ahl.make_pbr_mat("TunicSand",      ahl.TEX_CHAR, "cloth_tunic",     (0.95, 0.88, 0.78, 1.0), 0.86)
    mat_poncho  = ahl.make_pbr_mat("PonchoOchre",    ahl.TEX_CHAR, "cloth_tunic",     (0.68, 0.36, 0.20, 1.0), 0.90)
    mat_leather = ahl.make_pbr_mat("LeatherDark",    ahl.TEX_CHAR, "leather_worn",    (0.76, 0.62, 0.52, 1.0), 0.56)
    mat_armor   = ahl.make_pbr_mat("ArmorDurasteel", ahl.TEX_CHAR, "raider_armor",    (0.78, 0.80, 0.84, 1.0), 0.40, 0.72)
    mat_brass   = ahl.make_pbr_mat("TrimBrass",      ahl.TEX_KESS, "oxidized_bronze", (1.0, 0.92, 0.74, 1.0), 0.34, 0.82)
    mat_skin    = ahl.make_pbr_mat("SkinWarm",       ahl.TEX_CHAR, None,              (0.78, 0.57, 0.44, 1.0), 0.62)
    mat_hair    = ahl.make_pbr_mat("HairUmber",      ahl.TEX_CHAR, None,              (0.18, 0.11, 0.08, 1.0), 0.72)
    mat_glow    = ahl.make_pbr_mat("JetpackGlow",    ahl.TEX_CHAR, None,              (0.30, 0.78, 1.0, 1.0),  0.16, 0.0, ((0.25, 0.74, 1.0, 1.0), 3.6))
    mat_ewhite  = ahl.make_pbr_mat("EyeWhite",       ahl.TEX_CHAR, None,              (0.92, 0.90, 0.88, 1.0), 0.22)
    mat_eiris   = ahl.make_pbr_mat("EyeIris",        ahl.TEX_CHAR, None,              (0.18, 0.42, 0.58, 1.0), 0.16)
    mats = [mat_tunic, mat_poncho, mat_leather, mat_armor, mat_brass, mat_skin, mat_hair, mat_glow, mat_ewhite, mat_eiris]

    bm = bmesh.new()
    vw = []

    # 1. Athletic 7.5-head Clone Wars Hero Torso with sculpted V-taper, pectoral ridge & layered collar
    torso_rings = [
        {"pos": (0, 0.000, 0.87), "rx": 0.145, "ry": 0.106, "mat": 0, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 0.96), "rx": 0.166, "ry": 0.122, "mat": 0, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 1.04), "rx": 0.156, "ry": 0.118, "mat": 2, "w": {"Hips": 0.72, "Spine": 0.28}},
        {"pos": (0, 0.004, 1.13), "rx": 0.145, "ry": 0.108, "mat": 0, "w": {"Hips": 0.22, "Spine": 0.78}},
        {"pos": (0, 0.006, 1.24), "rx": 0.172, "ry": 0.124, "mat": 0, "w": {"Spine": 0.45, "Chest": 0.55}},
        {"pos": (0, 0.010, 1.36), "rx": 0.205, "ry": 0.136, "mat": 0, "w": {"Chest": 1.0}},
        {"pos": (0, 0.006, 1.44), "rx": 0.214, "ry": 0.126, "mat": 0, "w": {"Chest": 1.0}},
        {"pos": (0, 0.002, 1.495), "rx": 0.116, "ry": 0.096, "mat": 1, "w": {"Chest": 0.78, "Neck": 0.22}},
    ]
    ahl.add_lofted_tube(bm, torso_rings, vw, segs=22, cap_start=True, cap_end=True, smooth=True)

    # Diagonal Jedi/Exile chest bandolier strap + brass clasps (cleanly layered flush outside torso & poncho!)
    ahl.add_weighted_box(bm, 2, (0.056, 0.022, 0.36), (-0.015, 0.146, 1.29), (4, -28, 0), 0.005, 1.0, False, {"Chest": 0.85, "Spine": 0.15}, vw)
    ahl.add_weighted_box(bm, 4, (0.060, 0.026, 0.028), (0.018, 0.154, 1.31), (4, -28, 0), 0.003, 1.0, False, {"Chest": 1.0}, vw)

    # Stitched leather utility belt, brass buckle, pouches & holstered saber clip
    belt_rings = [
        {"pos": (0, 0.002, 1.002), "rx": 0.174, "ry": 0.130, "mat": 2, "w": {"Hips": 0.85, "Spine": 0.15}},
        {"pos": (0, 0.002, 1.080), "rx": 0.168, "ry": 0.126, "mat": 2, "w": {"Hips": 0.65, "Spine": 0.35}},
    ]
    ahl.add_lofted_tube(bm, belt_rings, vw, segs=22, cap_start=True, cap_end=True, smooth=True)
    ahl.add_weighted_box(bm, 4, (0.084, 0.032, 0.058), (0, 0.134, 1.042), (0, 0, 0), 0.007, 1.0, False, {"Hips": 0.8, "Spine": 0.2}, vw)
    for sx in (-1.0, 1.0):
        ahl.add_weighted_box(bm, 2, (0.064, 0.054, 0.090), (sx * 0.164, 0.044, 1.015), (0, 0, sx * -15), 0.010, 1.0, True, {"Hips": 1.0}, vw)
        ahl.add_weighted_box(bm, 4, (0.052, 0.018, 0.016), (sx * 0.166, 0.072, 1.038), (0, 0, sx * -15), 0.003, 1.0, False, {"Hips": 1.0}, vw)

    # Split draped tunic tabards
    ahl.add_weighted_box(bm, 1, (0.165, 0.024, 0.38), (0, 0.126, 0.82), (-8, 0, 0), 0.009, 0.72, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)
    ahl.add_weighted_box(bm, 1, (0.265, 0.026, 0.44), (0, -0.128, 0.79), (11, 0, 0), 0.010, 0.70, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)

    # Asymmetric sculpted poncho + sleek angular flat-beveled beskar chest guard + dual-nozzle thruster pack
    ahl.add_draped_poncho(bm, vw, mat_idx=1, chest_bone="Chest", spine_bone="Spine", hips_bone="Hips", asym_left=True, collar_z=1.50, hem_z=1.18)
    for sx in (-1.0, 1.0):
        ahl.add_weighted_box(bm, 3, (0.118, 0.020, 0.092), (sx * 0.068, 0.146, 1.372), (-6, sx * -10, sx * 8), 0.004, 0.88, False, {"Chest": 1.0}, vw)
    ahl.add_weighted_box(bm, 4, (0.026, 0.022, 0.048), (0.0, 0.156, 1.372), (-6, 0, 0), 0.004, 0.90, False, {"Chest": 1.0}, vw)
    ahl.add_weighted_box(bm, 3, (0.20, 0.082, 0.235), (0, -0.178, 1.350), (0, 0, 0), 0.016, 0.88, False, {"Chest": 1.0}, vw)
    for sx in (-1.0, 1.0):
        ahl.add_weighted_cyl(bm, 4, 0.032, 0.195, (sx * 0.082, -0.205, 1.335), (0, 0, 0), segs=12, smooth=True, wdict={"Chest": 1.0}, vw=vw)
        ahl.add_weighted_cyl(bm, 7, 0.024, 0.026, (sx * 0.082, -0.205, 1.225), (0, 0, 0), segs=12, smooth=True, wdict={"Chest": 1.0}, vw=vw)

    # 2. AAA Sculpted Head (nose bridge/tip, cheekbones, lips, ears, eyelids, swept hair locks)
    ahl.add_sculpted_head_aaa(bm, vw, skin_mat=5, hair_mat=6, eye_white_mat=8, eye_iris_mat=9,
                              base_z=1.49, head_bone="Head", neck_bone="Neck",
                              jaw_width=0.95, brow_strength=1.08, add_hair=True, hair_style="exile", add_beard=True)

    # 3. Seamless Muscular Arms + Armored Vambraces + Sculpted Gloved Hands with Thumb & Fingers!
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        u, f, h, sh = f"UpperArm.{side}", f"Forearm.{side}", f"Hand.{side}", f"Shoulder.{side}"
        arm_rings = [
            {"pos": (sgn * 0.155, 0.0, 1.430), "rx": 0.074, "ry": 0.076, "mat": 0, "w": {"Chest": 0.45, sh: 0.55}},
            {"pos": (sgn * 0.220, 0.0, 1.432), "rx": 0.070, "ry": 0.070, "mat": 3 if side == "L" else 1, "w": {sh: 0.30, u: 0.70}},
            {"pos": (sgn * 0.305, 0.0, 1.412), "rx": 0.060, "ry": 0.058, "mat": 0, "w": {u: 1.0}},
            {"pos": (sgn * 0.405, 0.0, 1.392), "rx": 0.052, "ry": 0.050, "mat": 0, "w": {u: 0.85, f: 0.15}},
            {"pos": (sgn * 0.470, 0.0, 1.380), "rx": 0.048, "ry": 0.048, "mat": 2, "w": {u: 0.50, f: 0.50}},
            {"pos": (sgn * 0.530, 0.0, 1.370), "rx": 0.053, "ry": 0.052, "mat": 3, "w": {u: 0.15, f: 0.85}},
            {"pos": (sgn * 0.640, 0.0, 1.352), "rx": 0.046, "ry": 0.045, "mat": 3, "w": {f: 1.0}},
            {"pos": (sgn * 0.715, 0.0, 1.340), "rx": 0.036, "ry": 0.035, "mat": 2, "w": {f: 0.50, h: 0.50}},
        ]
        ahl.add_lofted_tube(bm, arm_rings, vw, segs=16, cap_start=True, cap_end=True, smooth=True, hint_fwd=Vector((0, 1, 0)))
        ahl.add_sculpted_hand(bm, vw, mat_idx=2, hand_bone=h, center=(sgn * 0.745, 0.0, 1.335), side_sgn=sgn)

    # 4. Seamless Athletic Legs + Strapped Knee Guards + Riding Boots STRICTLY WEIGHTED TO Foot.R / Foot.L!
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        t, s, ft = f"Thigh.{side}", f"Shin.{side}", f"Foot.{side}"
        x = sgn * 0.112
        leg_rings = [
            {"pos": (x * 0.92, 0.000, 0.96), "rx": 0.095, "ry": 0.098, "mat": 0, "w": {"Hips": 0.55, t: 0.45}},
            {"pos": (x,        0.004, 0.82), "rx": 0.088, "ry": 0.095, "mat": 0, "w": {t: 1.0}},
            {"pos": (x,        0.008, 0.62), "rx": 0.072, "ry": 0.076, "mat": 0, "w": {t: 0.90, s: 0.10}},
            {"pos": (x,        0.012, 0.50), "rx": 0.068, "ry": 0.074, "mat": 3, "w": {t: 0.50, s: 0.50}},
            {"pos": (x,        0.002, 0.43), "rx": 0.074, "ry": 0.076, "mat": 4, "w": {t: 0.12, s: 0.88}},
            {"pos": (x,       -0.006, 0.34), "rx": 0.069, "ry": 0.073, "mat": 2, "w": {s: 1.0}},
            {"pos": (x,       -0.012, 0.18), "rx": 0.056, "ry": 0.058, "mat": 2, "w": {s: 1.0}},
            {"pos": (x,       -0.010, 0.095), "rx": 0.053, "ry": 0.056, "mat": 2, "w": {s: 0.78, ft: 0.22}},
        ]
        ahl.add_lofted_tube(bm, leg_rings, vw, segs=16, cap_start=True, cap_end=True, smooth=True)
        # Strapped knee guard plate (sleek flat-beveled armor, no pillowing!)
        ahl.add_weighted_box(bm, 3, (0.088, 0.022, 0.078), (x, 0.076, 0.50), (0, 0, 0), 0.004, 0.84, False, {t: 0.35, s: 0.65}, vw)
        # CRITICAL FIX: boot foot weighted directly to Foot.R / Foot.L facing +Y forward!
        ahl.add_sculpted_boot_foot_aaa(bm, vw, boot_mat=2, trim_mat=4, x_center=x, foot_bone=ft, shin_bone=s)

    return ahl.finalize_mesh_with_smooth_weights("HeroExileMesh", bm, mats, vw, arm_obj, uv_scale=1.4)


def euler_quat(rx=0.0, ry=0.0, rz=0.0):
    return (
        Matrix.Rotation(math.radians(rz), 3, 'Z')
        @ Matrix.Rotation(math.radians(ry), 3, 'Y')
        @ Matrix.Rotation(math.radians(rx), 3, 'X')
    ).to_quaternion()


def apply_pose(arm_obj, spec):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()

    hips_offset = Vector(spec.get("hips_pos", (0, 0, 0)))
    hips_rot = spec.get("hips_rot", (0, 0, 0))
    hp = arm_obj.pose.bones["Hips"]
    hm = hp.matrix.copy()
    base_t = hm.translation.copy()
    hm.translation = Vector((0, 0, 0))
    hm = euler_quat(*hips_rot).to_matrix().to_4x4() @ hm
    hm.translation = base_t + hips_offset
    hp.matrix = hm
    bpy.context.view_layer.update()

    def rot_local_world(name, deg_xyz):
        pb = arm_obj.pose.bones[name]
        bpy.context.view_layer.update()
        dq = euler_quat(*deg_xyz).to_matrix().to_4x4()
        m = pb.matrix.copy()
        t = m.translation.copy()
        m.translation = Vector((0, 0, 0))
        nm = dq @ m
        nm.translation = t
        pb.matrix = nm
        bpy.context.view_layer.update()

    for k, bn in (("spine_rot", "Spine"), ("chest_rot", "Chest"), ("neck_rot", "Neck"), ("head_rot", "Head")):
        if k in spec:
            rot_local_world(bn, spec[k])

    foot_r = Vector(spec.get("foot_r", (0.12, 0.0, 0.09)))
    foot_l = Vector(spec.get("foot_l", (-0.12, 0.0, 0.09)))
    knee_r = Vector(spec.get("knee_r", (0.135, 0.65, 0.52)))
    knee_l = Vector(spec.get("knee_l", (-0.135, 0.65, 0.52)))
    ahl.solve_two_bone_ik_clean(arm_obj, "Thigh.R", "Shin.R", foot_r, knee_r, is_leg=True)
    ahl.solve_two_bone_ik_clean(arm_obj, "Thigh.L", "Shin.L", foot_l, knee_l, is_leg=True)
    # Foot strictly points forward (+Y world, +Z up) so toes NEVER flip backwards!
    ahl.set_bone_world_axes(arm_obj, "Foot.R", Vector(spec.get("foot_r_dir", (0, 1.0, -0.32))), Vector((0, 0, 1)))
    ahl.set_bone_world_axes(arm_obj, "Foot.L", Vector(spec.get("foot_l_dir", (0, 1.0, -0.32))), Vector((0, 0, 1)))

    if "saber" in spec:
        saber = spec["saber"]
        hilt_pos = Vector(saber["hilt_pos"])
        blade_dir = Vector(saber["blade_dir"]).normalized()
        two_handed = saber.get("two_handed", True)
        pole_r = Vector(saber.get("pole_r", (0.65, -0.36, 1.12)))
        pole_l = Vector(saber.get("pole_l", (-0.65, -0.36, 1.12)))
        ahl.solve_two_bone_ik_clean(arm_obj, "UpperArm.R", "Forearm.R", hilt_pos + blade_dir * 0.055, pole_r, is_leg=False)
        ahl.set_bone_world_axes(arm_obj, "Hand.R", blade_dir, Vector((0, 0, 1)))
        ws = arm_obj.pose.bones["WeaponSocket.R"]
        bpy.context.view_layer.update()
        ws_m = ahl.mat_from_bone_axes(blade_dir, Vector((0, 0, 1))).to_4x4()
        ws_m.translation = hilt_pos
        ws.matrix = ws_m
        bpy.context.view_layer.update()
        if two_handed:
            ahl.solve_two_bone_ik_clean(arm_obj, "UpperArm.L", "Forearm.L", hilt_pos - blade_dir * 0.115, pole_l, is_leg=False)
            ahl.set_bone_world_axes(arm_obj, "Hand.L", blade_dir, Vector((0, 0, 1)))
        else:
            l_target = Vector(spec.get("hand_l", (-0.34, 0.12, 1.05)))
            ahl.solve_two_bone_ik_clean(arm_obj, "UpperArm.L", "Forearm.L", l_target, pole_l, is_leg=False)
            ahl.set_bone_world_axes(arm_obj, "Hand.L", Vector(spec.get("hand_l_dir", (-0.12, 0.92, -0.22))), Vector((0, 0, 1)))
    else:
        hand_r = Vector(spec.get("hand_r", (0.28, 0.08, 0.94)))
        hand_l = Vector(spec.get("hand_l", (-0.28, 0.08, 0.94)))
        pole_r = Vector(spec.get("pole_r", (0.58, -0.45, 1.18)))
        pole_l = Vector(spec.get("pole_l", (-0.58, -0.45, 1.18)))
        ahl.solve_two_bone_ik_clean(arm_obj, "UpperArm.R", "Forearm.R", hand_r, pole_r, is_leg=False)
        ahl.solve_two_bone_ik_clean(arm_obj, "UpperArm.L", "Forearm.L", hand_l, pole_l, is_leg=False)
        r_dir = Vector(spec.get("hand_r_dir", (0.0, 0.72, -0.68)))
        l_dir = Vector(spec.get("hand_l_dir", (0.0, 0.72, -0.68)))
        ahl.set_bone_world_axes(arm_obj, "Hand.R", r_dir, Vector((0, 0, 1)))
        ahl.set_bone_world_axes(arm_obj, "Hand.L", l_dir, Vector((0, 0, 1)))
        ws = arm_obj.pose.bones["WeaponSocket.R"]
        bpy.context.view_layer.update()
        ws_m = ahl.mat_from_bone_axes(Vector(spec.get("weapon_dir", (0, 1, 0))), Vector((0, 0, 1))).to_4x4()
        ws_m.translation = hand_r + r_dir.normalized() * 0.03
        ws.matrix = ws_m
        bpy.context.view_layer.update()


def keyframe_action(arm_obj, name, keyframes, smooth=True):
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    if not arm_obj.animation_data:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    prev_quats = {}
    for frame, pose_spec in keyframes:
        bpy.context.scene.frame_set(frame)
        apply_pose(arm_obj, pose_spec)
        for pb in arm_obj.pose.bones:
            q = pb.rotation_quaternion.copy()
            if pb.name in prev_quats and prev_quats[pb.name].dot(q) < 0.0:
                q = -q
                pb.rotation_quaternion = q
            prev_quats[pb.name] = q.copy()
            pb.keyframe_insert(data_path="location", frame=frame, group=pb.name)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=pb.name)

    interp = 'BEZIER' if smooth else 'LINEAR'
    fcurves = []
    if hasattr(act, "fcurves"):
        fcurves.extend(act.fcurves)
    if hasattr(act, "layers"):
        for layer in act.layers:
            for strip in getattr(layer, "strips", []):
                for cb in getattr(strip, "channelbags", []):
                    fcurves.extend(getattr(cb, "fcurves", []))
    for fc in fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = interp
            kp.handle_left_type = 'AUTO_CLAMPED'
            kp.handle_right_type = 'AUTO_CLAMPED'

    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(keyframes[0][0]), act)
    strip.action_frame_start = keyframes[0][0]
    strip.action_frame_end = keyframes[-1][0]
    arm_obj.animation_data.action = None
    return act


def make_run_cycle_keys(total_frames, stride_y, lift_z, lean_x, arm_swing, crouch_z=0.0, saber_trail=False):
    keys = []
    steps = 8
    for i in range(steps + 1):
        f = int(round((i / float(steps)) * total_frames))
        phase = (i / float(steps)) * math.tau
        s, c = math.sin(phase), math.cos(phase)
        bounce = -abs(s) * 0.045 - 0.02 + crouch_z
        ry, ly = s * stride_y, -s * stride_y
        rz = 0.09 + max(0.0, c) * lift_z
        lz = 0.09 + max(0.0, -c) * lift_z
        twist = s * 10.0
        arm_ry, arm_ly = -s * arm_swing, s * arm_swing
        arm_rz = 1.08 + max(0.0, arm_ry) * 0.25 + crouch_z * 0.85
        arm_lz = 1.08 + max(0.0, arm_ly) * 0.25 + crouch_z * 0.85
        pose = {
            "hips_pos": (0.0, 0.02, bounce),
            "spine_rot": (lean_x, 0.0, twist),
            "chest_rot": (lean_x * 0.85, 0.0, twist * 0.85),
            "head_rot": (-lean_x * 1.4, 0.0, -twist * 1.5),
            "foot_r": (0.125, ry, rz), "foot_l": (-0.125, ly, lz),
            "knee_r": (0.135, max(0.28, ry + 0.55), 0.50 + crouch_z * 0.4),
            "knee_l": (-0.135, max(0.28, ly + 0.55), 0.50 + crouch_z * 0.4),
            "pole_r": (0.56, -0.52, 1.15 + crouch_z * 0.5),
            "pole_l": (-0.56, -0.52, 1.15 + crouch_z * 0.5),
        }
        if saber_trail:
            pose["saber"] = {
                "hilt_pos": (0.34, -0.06 - s * 0.04, 1.07 + abs(c) * 0.02),
                "blade_dir": (0.48, -0.78, 0.38),
                "two_handed": False,
                "pole_r": (0.62, -0.35, 1.12),
                "pole_l": (-0.56, -0.52, 1.15),
            }
            pose["hand_l"] = (-0.28, arm_ly * 0.92, arm_lz)
            pose["hand_l_dir"] = (-0.08, 0.88, 0.25 if arm_ly > 0 else -0.35)
        else:
            pose["hand_r"] = (0.28, arm_ry, arm_rz)
            pose["hand_l"] = (-0.28, arm_ly, arm_lz)
            pose["hand_r_dir"] = (0.08, 0.88, 0.25 if arm_ry > 0 else -0.35)
            pose["hand_l_dir"] = (-0.08, 0.88, 0.25 if arm_ly > 0 else -0.35)
        keys.append((f, pose))
    return keys


def build_all_animations(arm_obj):
    st_r_idle = (0.14, 0.04, 0.09)
    st_l_idle = (-0.14, 0.06, 0.09)
    cb_r = (0.20, -0.22, 0.09)
    cb_l = (-0.18, 0.22, 0.09)

    keyframe_action(arm_obj, "idle_unarmed", [
        (0,  {"hips_pos": (0, 0, -0.01), "chest_rot": (2, 0, -5), "head_rot": (-1, 0, 5), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.29, 0.08, 0.94), "hand_l": (-0.29, 0.08, 0.94)}),
        (27, {"hips_pos": (0, 0, 0.015), "chest_rot": (-1, 0, -4), "head_rot": (2, 0, 4), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.30, 0.10, 0.97), "hand_l": (-0.30, 0.10, 0.97)}),
        (54, {"hips_pos": (0, 0, -0.01), "chest_rot": (2, 0, -5), "head_rot": (-1, 0, 5), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.29, 0.08, 0.94), "hand_l": (-0.29, 0.08, 0.94)}),
    ])
    keyframe_action(arm_obj, "run_unarmed",    make_run_cycle_keys(24, 0.40, 0.16, 9.0,  0.26, 0.0,   False))
    keyframe_action(arm_obj, "sprint",         make_run_cycle_keys(18, 0.50, 0.24, 14.0, 0.34, -0.02, False))
    keyframe_action(arm_obj, "crouch_walk",    make_run_cycle_keys(24, 0.28, 0.10, 14.0, 0.14, -0.28, False))
    keyframe_action(arm_obj, "saber_run_hold", make_run_cycle_keys(24, 0.40, 0.16, 11.0, 0.24, -0.01, True))

    keyframe_action(arm_obj, "crouch_idle", [
        (0,  {"hips_pos": (0, -0.06, -0.30), "spine_rot": (14, 0, -6), "chest_rot": (12, 0, -6), "head_rot": (-22, 0, 10),
              "foot_r": (0.18, -0.15, 0.09), "foot_l": (-0.18, 0.20, 0.09), "knee_r": (0.22, 0.65, 0.42), "knee_l": (-0.22, 0.72, 0.45),
              "hand_r": (0.25, 0.25, 0.80), "hand_l": (-0.25, 0.28, 0.78)}),
        (24, {"hips_pos": (0, -0.06, -0.28), "spine_rot": (12, 0, -6), "chest_rot": (10, 0, -6), "head_rot": (-19, 0, 10),
              "foot_r": (0.18, -0.15, 0.09), "foot_l": (-0.18, 0.20, 0.09), "knee_r": (0.22, 0.65, 0.42), "knee_l": (-0.22, 0.72, 0.45),
              "hand_r": (0.25, 0.25, 0.82), "hand_l": (-0.25, 0.28, 0.80)}),
        (48, {"hips_pos": (0, -0.06, -0.30), "spine_rot": (14, 0, -6), "chest_rot": (12, 0, -6), "head_rot": (-22, 0, 10),
              "foot_r": (0.18, -0.15, 0.09), "foot_l": (-0.18, 0.20, 0.09), "knee_r": (0.22, 0.65, 0.42), "knee_l": (-0.22, 0.72, 0.45),
              "hand_r": (0.25, 0.25, 0.80), "hand_l": (-0.25, 0.28, 0.78)}),
    ])
    keyframe_action(arm_obj, "jump_start", [
        (0,  {"hips_pos": (0, 0, -0.18), "spine_rot": (14, 0, 0), "foot_r": (0.14, 0.05, 0.09), "foot_l": (-0.14, 0.05, 0.09), "hand_r": (0.30, 0.05, 0.90), "hand_l": (-0.30, 0.05, 0.90)}),
        (6,  {"hips_pos": (0, 0.04, 0.08), "spine_rot": (-6, 0, 0), "foot_r": (0.14, -0.10, 0.08), "foot_l": (-0.14, 0.24, 0.32), "hand_r": (0.36, 0.28, 1.56), "hand_l": (-0.36, 0.20, 1.48)}),
        (12, {"hips_pos": (0, 0.02, 0.04), "spine_rot": (-4, 0, 0), "foot_r": (0.14, -0.16, 0.16), "foot_l": (-0.14, 0.22, 0.38), "hand_r": (0.38, 0.20, 1.44), "hand_l": (-0.38, 0.16, 1.40)}),
    ])
    keyframe_action(arm_obj, "fall", [
        (0,  {"hips_pos": (0, 0, 0.0), "spine_rot": (6, 0, 0), "foot_r": (0.15, -0.14, 0.18), "foot_l": (-0.15, 0.20, 0.34), "hand_r": (0.48, 0.18, 1.48), "hand_l": (-0.48, 0.14, 1.44)}),
        (15, {"hips_pos": (0, 0, 0.02), "spine_rot": (8, 0, 0), "foot_r": (0.16, -0.18, 0.22), "foot_l": (-0.16, 0.24, 0.38), "hand_r": (0.52, 0.20, 1.52), "hand_l": (-0.52, 0.16, 1.48)}),
        (30, {"hips_pos": (0, 0, 0.0), "spine_rot": (6, 0, 0), "foot_r": (0.15, -0.14, 0.18), "foot_l": (-0.15, 0.20, 0.34), "hand_r": (0.48, 0.18, 1.48), "hand_l": (-0.48, 0.14, 1.44)}),
    ])
    keyframe_action(arm_obj, "double_jump_flip", [
        (0,  {"hips_pos": (0, 0, 0.0), "hips_rot": (0, 0, 0), "foot_r": (0.14, 0.20, 0.42), "foot_l": (-0.14, 0.24, 0.46), "hand_r": (0.28, 0.30, 1.15), "hand_l": (-0.28, 0.30, 1.15)}),
        (5,  {"hips_pos": (0, 0, 0.06), "hips_rot": (-120, 0, 0), "foot_r": (0.14, 0.25, 0.50), "foot_l": (-0.14, 0.25, 0.50), "hand_r": (0.24, 0.24, 1.02), "hand_l": (-0.24, 0.24, 1.02)}),
        (10, {"hips_pos": (0, 0, 0.08), "hips_rot": (-240, 0, 0), "foot_r": (0.14, 0.20, 0.44), "foot_l": (-0.14, 0.22, 0.48), "hand_r": (0.28, 0.28, 1.12), "hand_l": (-0.28, 0.28, 1.12)}),
        (15, {"hips_pos": (0, 0, 0.0), "hips_rot": (-358, 0, 0), "foot_r": (0.14, -0.10, 0.18), "foot_l": (-0.14, 0.22, 0.34), "hand_r": (0.42, 0.20, 1.38), "hand_l": (-0.42, 0.18, 1.38)}),
    ])
    keyframe_action(arm_obj, "dodge_roll", [
        (0,  {"hips_pos": (0, 0.05, -0.25), "hips_rot": (-35, 0, 0), "spine_rot": (22, 0, 0), "foot_r": (0.14, 0.12, 0.12), "foot_l": (-0.14, 0.18, 0.18), "hand_r": (0.22, 0.38, 0.85), "hand_l": (-0.22, 0.38, 0.85)}),
        (5,  {"hips_pos": (0, 0.0, -0.35), "hips_rot": (-165, 0, 0), "spine_rot": (25, 0, 0), "foot_r": (0.14, 0.18, 0.40), "foot_l": (-0.14, 0.18, 0.40), "hand_r": (0.20, 0.22, 1.00), "hand_l": (-0.20, 0.22, 1.00)}),
        (10, {"hips_pos": (0, 0.0, -0.32), "hips_rot": (-290, 0, 0), "spine_rot": (20, 0, 0), "foot_r": (0.16, 0.22, 0.28), "foot_l": (-0.16, 0.22, 0.28), "hand_r": (0.24, 0.30, 0.96), "hand_l": (-0.24, 0.30, 0.96)}),
        (14, {"hips_pos": (0, 0.0, -0.05), "hips_rot": (-358, 0, 0), "spine_rot": (4, 0, 0), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.28, 0.18, 1.08), "hand_l": (-0.26, 0.18, 1.06)}),
    ])
    keyframe_action(arm_obj, "jetpack_hover", [
        (0,  {"hips_pos": (0, -0.03, 0.0), "spine_rot": (14, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-20, 0, 0), "foot_r": (0.14, -0.18, 0.16), "foot_l": (-0.14, 0.02, 0.26), "hand_r": (0.36, 0.18, 1.24), "hand_l": (-0.36, 0.18, 1.24)}),
        (15, {"hips_pos": (0, -0.03, 0.02), "spine_rot": (16, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-22, 0, 0), "foot_r": (0.14, -0.22, 0.20), "foot_l": (-0.14, 0.06, 0.30), "hand_r": (0.38, 0.20, 1.26), "hand_l": (-0.38, 0.20, 1.26)}),
        (30, {"hips_pos": (0, -0.03, 0.0), "spine_rot": (14, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-20, 0, 0), "foot_r": (0.14, -0.18, 0.16), "foot_l": (-0.14, 0.02, 0.26), "hand_r": (0.36, 0.18, 1.24), "hand_l": (-0.36, 0.18, 1.24)}),
    ])

    # Lightsaber combat set (2-handed Clone Wars swordsmanship)
    keyframe_action(arm_obj, "saber_ignite", [
        (0,  {"hips_pos": (0, 0, -0.04), "chest_rot": (4, 0, -18), "head_rot": (-2, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.28, 0.12, 0.94), "blade_dir": (0.32, 0.85, 0.42), "two_handed": False}}),
        (5,  {"hips_pos": (0, 0, -0.06), "chest_rot": (8, 0, -28), "head_rot": (-4, 0, 26), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.22, 0.34, 1.12), "blade_dir": (-0.35, 0.72, 0.58), "two_handed": True}}),
        (12, {"hips_pos": (0, 0, -0.05), "chest_rot": (6, 0, -32), "head_rot": (-4, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_idle_hold", [
        (0,  {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
        (24, {"hips_pos": (0, 0, -0.025), "spine_rot": (4, 0, -16), "chest_rot": (4, 0, -13), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.15, 0.38, 1.19), "blade_dir": (-0.40, 0.57, 0.72), "two_handed": True}}),
        (48, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_swing_1", [
        (0,  {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
        (4,  {"hips_pos": (0, -0.06, -0.06), "spine_rot": (-6, 0, -34), "chest_rot": (-10, 0, -28), "head_rot": (10, 0, 56), "foot_r": (0.24, -0.28, 0.09), "foot_l": (-0.18, 0.26, 0.09), "saber": {"hilt_pos": (0.36, 0.02, 1.56), "blade_dir": (0.55, -0.22, 0.80), "two_handed": True}}),
        (8,  {"hips_pos": (0, 0.08, -0.09), "spine_rot": (14, 0, 8), "chest_rot": (12, 0, 12), "head_rot": (-20, 0, -18), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.22, 0.36, 0.09), "saber": {"hilt_pos": (0.04, 0.48, 1.24), "blade_dir": (-0.22, 0.94, 0.14), "two_handed": True}}),
        (11, {"hips_pos": (0, 0.10, -0.11), "spine_rot": (18, 0, 28), "chest_rot": (14, 0, 28), "head_rot": (-24, 0, -52), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.38, 0.09), "saber": {"hilt_pos": (-0.30, 0.26, 0.98), "blade_dir": (-0.72, 0.45, -0.52), "two_handed": True}}),
        (15, {"hips_pos": (0, 0.06, -0.09), "spine_rot": (12, 0, 22), "chest_rot": (10, 0, 22), "head_rot": (-16, 0, -40), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.36, 0.09), "saber": {"hilt_pos": (-0.26, 0.28, 1.00), "blade_dir": (-0.68, 0.50, -0.44), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_swing_2", [
        (0,  {"hips_pos": (0, 0.06, -0.09), "spine_rot": (12, 0, 22), "chest_rot": (10, 0, 22), "head_rot": (-16, 0, -40), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.36, 0.09), "saber": {"hilt_pos": (-0.26, 0.28, 1.00), "blade_dir": (-0.68, 0.50, -0.44), "two_handed": True}}),
        (4,  {"hips_pos": (0, -0.02, -0.12), "spine_rot": (16, 0, 34), "chest_rot": (14, 0, 32), "head_rot": (-20, 0, -60), "foot_r": (0.22, -0.22, 0.09), "foot_l": (-0.24, 0.34, 0.09), "saber": {"hilt_pos": (-0.38, 0.08, 0.90), "blade_dir": (-0.82, -0.15, -0.55), "two_handed": True}}),
        (8,  {"hips_pos": (0, 0.10, -0.05), "spine_rot": (4, 0, -8), "chest_rot": (2, 0, -10), "head_rot": (-4, 0, 18), "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09), "saber": {"hilt_pos": (0.08, 0.48, 1.28), "blade_dir": (0.48, 0.80, 0.36), "two_handed": True}}),
        (11, {"hips_pos": (0, 0.12, -0.02), "spine_rot": (-8, 0, -32), "chest_rot": (-8, 0, -28), "head_rot": (12, 0, 56), "foot_r": (0.22, 0.28, 0.09), "foot_l": (-0.20, -0.18, 0.09), "saber": {"hilt_pos": (0.34, 0.22, 1.54), "blade_dir": (0.64, 0.30, 0.70), "two_handed": True}}),
        (15, {"hips_pos": (0, 0.08, -0.04), "spine_rot": (-4, 0, -24), "chest_rot": (-4, 0, -20), "head_rot": (8, 0, 40), "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09), "saber": {"hilt_pos": (0.30, 0.24, 1.48), "blade_dir": (0.58, 0.38, 0.70), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_swing_3", [
        (0,  {"hips_pos": (0, 0.04, -0.04), "spine_rot": (-4, 0, -22), "chest_rot": (-4, 0, -18), "head_rot": (8, 0, 38), "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09), "saber": {"hilt_pos": (0.30, 0.24, 1.48), "blade_dir": (0.58, 0.38, 0.70), "two_handed": True}}),
        (6,  {"hips_pos": (0, -0.08, 0.02), "spine_rot": (-18, 0, 0), "chest_rot": (-18, 0, 0), "head_rot": (24, 0, 0), "foot_r": (0.20, -0.22, 0.09), "foot_l": (-0.20, 0.22, 0.09), "saber": {"hilt_pos": (0.0, 0.08, 1.88), "blade_dir": (0.0, -0.68, 0.73), "two_handed": True}}),
        (11, {"hips_pos": (0, 0.14, -0.16), "spine_rot": (28, 0, 8), "chest_rot": (20, 0, 8), "head_rot": (-38, 0, -14), "foot_r": (0.22, -0.26, 0.09), "foot_l": (-0.22, 0.42, 0.09), "saber": {"hilt_pos": (0.02, 0.50, 0.96), "blade_dir": (-0.12, 0.92, -0.36), "two_handed": True}}),
        (15, {"hips_pos": (0, 0.14, -0.18), "spine_rot": (30, 0, 12), "chest_rot": (20, 0, 12), "head_rot": (-40, 0, -20), "foot_r": (0.22, -0.26, 0.09), "foot_l": (-0.22, 0.42, 0.09), "saber": {"hilt_pos": (-0.06, 0.46, 0.82), "blade_dir": (-0.24, 0.72, -0.65), "two_handed": True}}),
        (21, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_block_idle", [
        (0,  {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (15, {"hips_pos": (0, -0.02, -0.075), "spine_rot": (8, 0, -9), "chest_rot": (7, 0, -8), "head_rot": (-12, 0, 17), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.40, 1.30), "blade_dir": (-0.68, 0.26, 0.68), "two_handed": True}}),
        (30, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_deflect_high_left", [
        (0, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (2, {"hips_pos": (0, -0.06, -0.10), "spine_rot": (-2, 0, 18), "chest_rot": (-4, 0, 16), "head_rot": (4, 0, -28), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (-0.22, 0.44, 1.54), "blade_dir": (-0.52, 0.35, 0.78), "two_handed": True}}),
        (8, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_deflect_high_right", [
        (0, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (2, {"hips_pos": (0, -0.06, -0.10), "spine_rot": (-4, 0, -24), "chest_rot": (-4, 0, -20), "head_rot": (6, 0, 38), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.26, 0.44, 1.50), "blade_dir": (0.58, 0.30, 0.76), "two_handed": True}}),
        (8, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "saber_deflect_low", [
        (0, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (2, {"hips_pos": (0, -0.05, -0.15), "spine_rot": (16, 0, 6), "chest_rot": (12, 0, 8), "head_rot": (-22, 0, -12), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.10, 0.44, 1.00), "blade_dir": (-0.55, 0.40, -0.73), "two_handed": True}}),
        (8, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])
    keyframe_action(arm_obj, "blaster_idle_aim", [
        (0,  {"hips_pos": (0, 0, -0.04), "spine_rot": (4, 0, -16), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26), "hand_r_dir": (0, 1.0, 0.02), "hand_l_dir": (0.3, 0.9, 0.1), "weapon_dir": (0, 1, 0)}),
        (20, {"hips_pos": (0, 0, -0.025), "spine_rot": (3, 0, -15), "chest_rot": (3, 0, -13), "head_rot": (-5, 0, 26), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.18, 0.57, 1.34), "hand_l": (0.08, 0.49, 1.28), "hand_r_dir": (0, 1.0, 0.02), "hand_l_dir": (0.3, 0.9, 0.1), "weapon_dir": (0, 1, 0)}),
        (40, {"hips_pos": (0, 0, -0.04), "spine_rot": (4, 0, -16), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26), "hand_r_dir": (0, 1.0, 0.02), "hand_l_dir": (0.3, 0.9, 0.1), "weapon_dir": (0, 1, 0)}),
    ])
    keyframe_action(arm_obj, "blaster_fire_recoil", [
        (0, {"hips_pos": (0, 0, -0.04), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26), "hand_r_dir": (0, 1, 0.02), "weapon_dir": (0, 1, 0)}),
        (2, {"hips_pos": (0, -0.02, -0.04), "chest_rot": (-3, 0, -18), "head_rot": (2, 0, 32), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.18, 0.50, 1.40), "hand_l": (0.08, 0.44, 1.32), "hand_r_dir": (0, 0.92, 0.38), "weapon_dir": (0, 0.92, 0.38)}),
        (8, {"hips_pos": (0, 0, -0.04), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26), "hand_r_dir": (0, 1, 0.02), "weapon_dir": (0, 1, 0)}),
    ])
    keyframe_action(arm_obj, "force_push", [
        (0,  {"hips_pos": (0, -0.04, -0.05), "spine_rot": (4, 0, -18), "chest_rot": (2, 0, -24), "head_rot": (-4, 0, 38), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.28, 0.08, 1.06), "blade_dir": (0.52, -0.68, 0.52), "two_handed": False}, "hand_l": (-0.28, 0.08, 1.32), "hand_l_dir": (0, 0.85, 0.2)}),
        (4,  {"hips_pos": (0, 0.09, -0.09), "spine_rot": (16, 0, 18), "chest_rot": (14, 0, 22), "head_rot": (-22, 0, -34), "foot_r": (0.22, -0.26, 0.09), "foot_l": (-0.20, 0.34, 0.09), "saber": {"hilt_pos": (0.38, -0.10, 1.12), "blade_dir": (0.58, -0.74, 0.34), "two_handed": False}, "hand_l": (-0.06, 0.62, 1.34), "hand_l_dir": (0, 1.0, 0.08)}),
        (12, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])

    # =====================================================================
    # 6 NEW PROFESSIONAL CLIMBING & PARKOUR ANIMATIONS (Wall + Ledge FSM!)
    # =====================================================================
    keyframe_action(arm_obj, "climb_wall_idle", [
        (0,  {"hips_pos": (0, -0.04, -0.04), "spine_rot": (6, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-18, 0, 0),
              "foot_r": (0.14, 0.14, 0.24), "foot_l": (-0.14, 0.16, 0.32), "knee_r": (0.24, 0.55, 0.58), "knee_l": (-0.24, 0.55, 0.62),
              "hand_r": (0.22, 0.38, 1.72), "hand_l": (-0.22, 0.38, 1.66), "pole_r": (0.52, -0.12, 1.35), "pole_l": (-0.52, -0.12, 1.35),
              "hand_r_dir": (0, 0.4, 0.9), "hand_l_dir": (0, 0.4, 0.9)}),
        (20, {"hips_pos": (0, -0.04, -0.02), "spine_rot": (5, 0, 0), "chest_rot": (7, 0, 0), "head_rot": (-16, 0, 0),
              "foot_r": (0.14, 0.14, 0.24), "foot_l": (-0.14, 0.16, 0.32), "knee_r": (0.24, 0.55, 0.58), "knee_l": (-0.24, 0.55, 0.62),
              "hand_r": (0.22, 0.38, 1.72), "hand_l": (-0.22, 0.38, 1.66), "pole_r": (0.52, -0.12, 1.35), "pole_l": (-0.52, -0.12, 1.35),
              "hand_r_dir": (0, 0.4, 0.9), "hand_l_dir": (0, 0.4, 0.9)}),
        (40, {"hips_pos": (0, -0.04, -0.04), "spine_rot": (6, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-18, 0, 0),
              "foot_r": (0.14, 0.14, 0.24), "foot_l": (-0.14, 0.16, 0.32), "knee_r": (0.24, 0.55, 0.58), "knee_l": (-0.24, 0.55, 0.62),
              "hand_r": (0.22, 0.38, 1.72), "hand_l": (-0.22, 0.38, 1.66), "pole_r": (0.52, -0.12, 1.35), "pole_l": (-0.52, -0.12, 1.35),
              "hand_r_dir": (0, 0.4, 0.9), "hand_l_dir": (0, 0.4, 0.9)}),
    ])
    keyframe_action(arm_obj, "climb_wall_up", [
        (0,  {"hips_pos": (0, -0.05, -0.06), "spine_rot": (8, 0, -5), "chest_rot": (8, 0, -6), "head_rot": (-22, 0, 6),
              "foot_r": (0.15, 0.16, 0.44), "foot_l": (-0.15, 0.14, 0.14), "knee_r": (0.26, 0.62, 0.68), "knee_l": (-0.24, 0.52, 0.52),
              "hand_r": (0.22, 0.36, 1.88), "hand_l": (-0.22, 0.36, 1.44), "pole_r": (0.52, -0.10, 1.42), "pole_l": (-0.52, -0.14, 1.24),
              "hand_r_dir": (0, 0.35, 0.92), "hand_l_dir": (0, 0.45, 0.88)}),
        (8,  {"hips_pos": (0, -0.03, 0.04), "spine_rot": (5, 0, 0), "chest_rot": (6, 0, 0), "head_rot": (-18, 0, 0),
              "foot_r": (0.15, 0.16, 0.28), "foot_l": (-0.15, 0.16, 0.30), "knee_r": (0.26, 0.58, 0.60), "knee_l": (-0.26, 0.58, 0.60),
              "hand_r": (0.22, 0.36, 1.66), "hand_l": (-0.22, 0.36, 1.68), "pole_r": (0.52, -0.12, 1.32), "pole_l": (-0.52, -0.12, 1.32),
              "hand_r_dir": (0, 0.4, 0.9), "hand_l_dir": (0, 0.4, 0.9)}),
        (16, {"hips_pos": (0, -0.05, -0.06), "spine_rot": (8, 0, 5), "chest_rot": (8, 0, 6), "head_rot": (-22, 0, -6),
              "foot_r": (0.15, 0.14, 0.14), "foot_l": (-0.15, 0.16, 0.44), "knee_r": (0.24, 0.52, 0.52), "knee_l": (-0.26, 0.62, 0.68),
              "hand_r": (0.22, 0.36, 1.44), "hand_l": (-0.22, 0.36, 1.88), "pole_r": (0.52, -0.14, 1.24), "pole_l": (-0.52, -0.10, 1.42),
              "hand_r_dir": (0, 0.45, 0.88), "hand_l_dir": (0, 0.35, 0.92)}),
        (24, {"hips_pos": (0, -0.03, 0.04), "spine_rot": (5, 0, 0), "chest_rot": (6, 0, 0), "head_rot": (-18, 0, 0),
              "foot_r": (0.15, 0.16, 0.28), "foot_l": (-0.15, 0.16, 0.30), "knee_r": (0.26, 0.58, 0.60), "knee_l": (-0.26, 0.58, 0.60),
              "hand_r": (0.22, 0.36, 1.66), "hand_l": (-0.22, 0.36, 1.68), "pole_r": (0.52, -0.12, 1.32), "pole_l": (-0.52, -0.12, 1.32),
              "hand_r_dir": (0, 0.4, 0.9), "hand_l_dir": (0, 0.4, 0.9)}),
        (32, {"hips_pos": (0, -0.05, -0.06), "spine_rot": (8, 0, -5), "chest_rot": (8, 0, -6), "head_rot": (-22, 0, 6),
              "foot_r": (0.15, 0.16, 0.44), "foot_l": (-0.15, 0.14, 0.14), "knee_r": (0.26, 0.62, 0.68), "knee_l": (-0.24, 0.52, 0.52),
              "hand_r": (0.22, 0.36, 1.88), "hand_l": (-0.22, 0.36, 1.44), "pole_r": (0.52, -0.10, 1.42), "pole_l": (-0.52, -0.14, 1.24),
              "hand_r_dir": (0, 0.35, 0.92), "hand_l_dir": (0, 0.45, 0.88)}),
    ])
    keyframe_action(arm_obj, "climb_shimmy_left", [
        (0,  {"hips_pos": (0, -0.05, -0.02), "chest_rot": (6, 0, -8), "foot_r": (0.14, 0.16, 0.24), "foot_l": (-0.22, 0.16, 0.28), "hand_r": (0.18, 0.36, 1.72), "hand_l": (-0.36, 0.36, 1.72), "pole_r": (0.48, -0.12, 1.32), "pole_l": (-0.58, -0.12, 1.36)}),
        (10, {"hips_pos": (-0.06, -0.05, 0.02), "chest_rot": (6, 0, 6), "foot_r": (0.04, 0.16, 0.26), "foot_l": (-0.18, 0.16, 0.24), "hand_r": (0.08, 0.36, 1.74), "hand_l": (-0.24, 0.36, 1.74), "pole_r": (0.42, -0.12, 1.34), "pole_l": (-0.52, -0.12, 1.34)}),
        (20, {"hips_pos": (0, -0.05, -0.02), "chest_rot": (6, 0, -8), "foot_r": (0.14, 0.16, 0.24), "foot_l": (-0.22, 0.16, 0.28), "hand_r": (0.18, 0.36, 1.72), "hand_l": (-0.36, 0.36, 1.72), "pole_r": (0.48, -0.12, 1.32), "pole_l": (-0.58, -0.12, 1.36)}),
    ])
    keyframe_action(arm_obj, "climb_shimmy_right", [
        (0,  {"hips_pos": (0, -0.05, -0.02), "chest_rot": (6, 0, 8), "foot_r": (0.22, 0.16, 0.28), "foot_l": (-0.14, 0.16, 0.24), "hand_r": (0.36, 0.36, 1.72), "hand_l": (-0.18, 0.36, 1.72), "pole_r": (0.58, -0.12, 1.36), "pole_l": (-0.48, -0.12, 1.32)}),
        (10, {"hips_pos": (0.06, -0.05, 0.02), "chest_rot": (6, 0, -6), "foot_r": (0.18, 0.16, 0.24), "foot_l": (-0.04, 0.16, 0.26), "hand_r": (0.24, 0.36, 1.74), "hand_l": (-0.08, 0.36, 1.74), "pole_r": (0.52, -0.12, 1.34), "pole_l": (-0.42, -0.12, 1.34)}),
        (20, {"hips_pos": (0, -0.05, -0.02), "chest_rot": (6, 0, 8), "foot_r": (0.22, 0.16, 0.28), "foot_l": (-0.14, 0.16, 0.24), "hand_r": (0.36, 0.36, 1.72), "hand_l": (-0.18, 0.36, 1.72), "pole_r": (0.58, -0.12, 1.36), "pole_l": (-0.48, -0.12, 1.32)}),
    ])
    keyframe_action(arm_obj, "ledge_hang", [
        (0,  {"hips_pos": (0, -0.08, -0.06), "spine_rot": (4, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-24, 0, 0),
              "foot_r": (0.12, 0.06, 0.14), "foot_l": (-0.12, 0.08, 0.18), "knee_r": (0.18, 0.50, 0.50), "knee_l": (-0.18, 0.50, 0.50),
              "hand_r": (0.24, 0.30, 1.92), "hand_l": (-0.24, 0.30, 1.92), "pole_r": (0.52, -0.06, 1.54), "pole_l": (-0.52, -0.06, 1.54),
              "hand_r_dir": (0, 0.5, 0.86), "hand_l_dir": (0, 0.5, 0.86)}),
        (22, {"hips_pos": (0, -0.08, -0.03), "spine_rot": (3, 0, 0), "chest_rot": (6, 0, 0), "head_rot": (-22, 0, 0),
              "foot_r": (0.12, 0.04, 0.12), "foot_l": (-0.12, 0.10, 0.20), "knee_r": (0.18, 0.50, 0.50), "knee_l": (-0.18, 0.50, 0.50),
              "hand_r": (0.24, 0.30, 1.92), "hand_l": (-0.24, 0.30, 1.92), "pole_r": (0.52, -0.06, 1.54), "pole_l": (-0.52, -0.06, 1.54),
              "hand_r_dir": (0, 0.5, 0.86), "hand_l_dir": (0, 0.5, 0.86)}),
        (44, {"hips_pos": (0, -0.08, -0.06), "spine_rot": (4, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-24, 0, 0),
              "foot_r": (0.12, 0.06, 0.14), "foot_l": (-0.12, 0.08, 0.18), "knee_r": (0.18, 0.50, 0.50), "knee_l": (-0.18, 0.50, 0.50),
              "hand_r": (0.24, 0.30, 1.92), "hand_l": (-0.24, 0.30, 1.92), "pole_r": (0.52, -0.06, 1.54), "pole_l": (-0.52, -0.06, 1.54),
              "hand_r_dir": (0, 0.5, 0.86), "hand_l_dir": (0, 0.5, 0.86)}),
    ])
    keyframe_action(arm_obj, "ledge_mantle", [
        (0,  {"hips_pos": (0, -0.08, -0.10), "spine_rot": (12, 0, 0), "chest_rot": (14, 0, 0), "head_rot": (-24, 0, 0),
              "foot_r": (0.14, 0.08, 0.16), "foot_l": (-0.14, 0.10, 0.18), "hand_r": (0.24, 0.32, 1.90), "hand_l": (-0.24, 0.32, 1.90),
              "pole_r": (0.54, -0.10, 1.52), "pole_l": (-0.54, -0.10, 1.52)}),
        (7,  {"hips_pos": (0, 0.06, 0.02), "spine_rot": (24, 0, 0), "chest_rot": (18, 0, 0), "head_rot": (-26, 0, 0),
              "foot_r": (0.14, 0.24, 0.42), "foot_l": (-0.14, 0.10, 0.24), "knee_r": (0.22, 0.68, 0.68), "knee_l": (-0.22, 0.56, 0.56),
              "hand_r": (0.24, 0.38, 1.18), "hand_l": (-0.24, 0.38, 1.18), "pole_r": (0.54, -0.35, 1.38), "pole_l": (-0.54, -0.35, 1.38)}),
        (14, {"hips_pos": (0, 0.10, -0.02), "spine_rot": (6, 0, 0), "chest_rot": (4, 0, 0), "head_rot": (-6, 0, 0),
              "foot_r": (0.14, 0.12, 0.09), "foot_l": (-0.14, 0.12, 0.09), "hand_r": (0.28, 0.16, 0.96), "hand_l": (-0.28, 0.16, 0.96)}),
    ])


def main():
    ahl.clear_scene()
    bpy.context.scene.render.fps = 30
    arm = build_armature()
    mesh = build_hero_mesh(arm)
    build_all_animations(arm)

    ahl.verify_rig_sanity(arm, [
        ("idle_unarmed", 0, True),
        ("idle_unarmed", 27, True),
        ("run_unarmed", 6, False),
        ("sprint", 5, False),
        ("saber_idle_hold", 0, True),
        ("blaster_idle_aim", 0, True),
        ("climb_wall_idle", 0, True),
        ("climb_wall_up", 0, True),
        ("ledge_hang", 0, True),
    ], label="HeroExileV3")

    # Render 4 Blender studio previews (front rest, side rest confirming toes +Y, idle pose, climb pose!)
    for tr in arm.animation_data.nla_tracks:
        tr.mute = True
    bpy.context.scene.frame_set(0)
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()
    ahl.render_studio_preview("hero_aaa_front.png", (0.2, 2.75, 1.15), (0, 0, 0.96), lens=44.0)
    ahl.render_studio_preview("hero_aaa_side.png", (2.65, 0.25, 0.92), (0, 0.05, 0.88), lens=44.0)

    arm.animation_data.action = bpy.data.actions["idle_unarmed"]
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()
    ahl.render_studio_preview("hero_aaa_idle_pose.png", (1.65, 2.25, 1.05), (0, 0.05, 0.90), lens=44.0)

    arm.animation_data.action = bpy.data.actions["climb_wall_up"]
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()
    ahl.render_studio_preview("hero_aaa_climb_pose.png", (1.85, -1.95, 1.15), (0, 0.05, 0.98), lens=42.0)

    arm.animation_data.action = None
    for tr in arm.animation_data.nla_tracks:
        tr.mute = False
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    ahl.export_glb_webp(OUT_GLB, anims=True)
    print("HERO_EXILE_V3_AAA_OK")


if __name__ == "__main__":
    main()
