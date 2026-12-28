"""
Blender 5.3 script: Build M6.1 Gold-Bar Stylized Clone Wars Hero Exile v2 rig + 24 keyframed
NLA animations with:
  - Organic sculpted Clone Wars proportions (tapered torso/limbs, layered poncho & tabards,
    sculpted brow/cheekbones/hair locks, leather utility belt, armored vambraces, cuffed boots)
  - Embedded painted PBR textures (cloth_tunic, leather_worn, raider_armor, oxidized_bronze)
    with clean box UVs + baked vertex cavity AO
  - 8-keyframe biomechanical locomotion cycles (run_unarmed, sprint, saber_run_hold, crouch_walk)
    with explicit backward elbow poles & strict quaternion hemisphere continuity across every
    bone and keyframe -> ZERO random arm wiggle!

NEVER calls read_factory_settings() (preserves Blender Lab MCP add-on).
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
TEX_CHAR = os.path.join(PROJECT_ROOT, "assets", "textures", "characters")
TEX_KESS = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
OUT_GLB = os.path.join(PROJECT_ROOT, "assets", "models", "characters", "hero_exile.glb")
os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)


def clear_scene():
    for col_name in ("objects", "collections", "meshes", "armatures", "materials", "actions", "lights", "cameras", "images"):
        col = getattr(bpy.data, col_name)
        for item in list(col):
            col.remove(item)


def make_pbr_mat(name, tex_dir, tex_key=None, tint=(1, 1, 1, 1), roughness=0.72, metallic=0.0, emission=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Base Color"].default_value = tint
        bsdf.inputs["Emission Color"].default_value = emission[0]
        bsdf.inputs["Emission Strength"].default_value = emission[1]
        return mat

    if tex_key is not None:
        alb_p = os.path.join(tex_dir, f"{tex_key}_albedo.png")
        nrm_p = os.path.join(tex_dir, f"{tex_key}_normal.png")
        if os.path.isfile(alb_p):
            tex_a = nt.nodes.new("ShaderNodeTexImage")
            tex_a.image = bpy.data.images.load(alb_p, check_existing=True)
            if tint[:3] != (1.0, 1.0, 1.0):
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = 'RGBA'
                mix.blend_type = 'MULTIPLY'
                mix.inputs["Factor"].default_value = 1.0
                mix.inputs[7].default_value = tint
                nt.links.new(tex_a.outputs["Color"], mix.inputs[6])
                nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
            else:
                nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = tint
        if os.path.isfile(nrm_p):
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            img_n = bpy.data.images.load(nrm_p, check_existing=True)
            img_n.colorspace_settings.name = 'Non-Color'
            tex_n.image = img_n
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.72
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    else:
        bsdf.inputs["Base Color"].default_value = tint
    return mat


def _commit_temp(bm, temp, mat_index, smooth, group_name, vgroup_map):
    vm = {}
    new_verts = []
    for v in temp.verts:
        nv = bm.verts.new(v.co)
        vm[v] = nv
        new_verts.append(nv)
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_index
        nf.smooth = smooth
    temp.free()
    if group_name is not None and vgroup_map is not None:
        vgroup_map.append((group_name, new_verts))


def _rot_mat(rot_deg):
    m = Matrix.Identity(4)
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    return m


def add_sculpt_box(bm, mat_index, size, center=(0, 0, 0), rot_deg=(0, 0, 0),
                   taper_top=1.0, taper_side=1.0, bevel=0.016, segs=2, smooth=True, group_name=None, vgroup_map=None):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        z_t = v.co.z + 0.5
        v.co.x *= sx * (1.0 + (taper_top - 1.0) * z_t)
        v.co.y *= sy * (1.0 + (taper_side - 1.0) * z_t)
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=segs, profile=0.55, affect='EDGES', clamp_overlap=True)
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ _rot_mat(rot_deg), verts=temp.verts)
    _commit_temp(bm, temp, mat_index, smooth, group_name, vgroup_map)


def add_sculpt_limb(bm, mat_index, r_bot, r_top, depth, center=(0, 0, 0), rot_deg=(0, 0, 0),
                    scale_xy=(1.0, 1.0), segs=12, smooth=True, group_name=None, vgroup_map=None):
    """Organic tapered anatomical cylinder/ellipsoid limb with rounded end caps."""
    temp = bmesh.new()
    bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=depth)
    for v in temp.verts:
        v.co.x *= scale_xy[0]
        v.co.y *= scale_xy[1]
    bmesh.ops.bevel(temp, geom=[e for e in temp.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 0.001],
                    offset=min(r_bot, r_top) * 0.28, segments=2, affect='EDGES', clamp_overlap=True)
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ _rot_mat(rot_deg), verts=temp.verts)
    _commit_temp(bm, temp, mat_index, smooth, group_name, vgroup_map)


def add_sculpt_ellipsoid(bm, mat_index, radii, center=(0, 0, 0), rot_deg=(0, 0, 0),
                         segs=14, rings=10, smooth=True, group_name=None, vgroup_map=None):
    temp = bmesh.new()
    bmesh.ops.create_uvsphere(temp, u_segments=segs, v_segments=rings, radius=1.0)
    rx, ry, rz = radii
    for v in temp.verts:
        v.co.x *= rx
        v.co.y *= ry
        v.co.z *= rz
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ _rot_mat(rot_deg), verts=temp.verts)
    _commit_temp(bm, temp, mat_index, smooth, group_name, vgroup_map)


def build_armature():
    arm_data = bpy.data.armatures.new("HeroArmature")
    arm_obj = bpy.data.objects.new("HeroArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent=None, connect=False, roll=0.0):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = roll
        if parent is not None:
            b.parent = eb[parent]
            b.use_connect = connect
        return b

    add_bone("Root", (0, 0, 0), (0, 0.25, 0))
    add_bone("Hips", (0, 0, 0.96), (0, 0, 1.09), "Root")
    add_bone("Spine", (0, 0, 1.09), (0, 0, 1.24), "Hips", True)
    add_bone("Chest", (0, 0, 1.24), (0, 0, 1.48), "Spine", True)
    add_bone("Neck", (0, 0, 1.48), (0, 0, 1.56), "Chest", True)
    add_bone("Head", (0, 0, 1.56), (0, 0, 1.80), "Neck", True)

    add_bone("Shoulder.R", (0.06, 0, 1.43), (0.19, 0, 1.43), "Chest")
    add_bone("UpperArm.R", (0.19, 0, 1.43), (0.47, 0, 1.38), "Shoulder.R", True)
    add_bone("Forearm.R", (0.47, 0, 1.38), (0.72, 0, 1.34), "UpperArm.R", True)
    add_bone("Hand.R", (0.72, 0, 1.34), (0.81, 0, 1.32), "Forearm.R", True)
    add_bone("WeaponSocket.R", (0.77, 0.03, 1.32), (0.77, 0.21, 1.32), "Hand.R")

    add_bone("Shoulder.L", (-0.06, 0, 1.43), (-0.19, 0, 1.43), "Chest")
    add_bone("UpperArm.L", (-0.19, 0, 1.43), (-0.47, 0, 1.38), "Shoulder.L", True)
    add_bone("Forearm.L", (-0.47, 0, 1.38), (-0.72, 0, 1.34), "UpperArm.L", True)
    add_bone("Hand.L", (-0.72, 0, 1.34), (-0.81, 0, 1.32), "Forearm.L", True)

    add_bone("Thigh.R", (0.11, 0, 0.94), (0.11, 0.01, 0.50), "Hips")
    add_bone("Shin.R", (0.11, 0.01, 0.50), (0.11, -0.02, 0.09), "Thigh.R", True)
    add_bone("Foot.R", (0.11, -0.02, 0.09), (0.11, 0.16, 0.03), "Shin.R", True)

    add_bone("Thigh.L", (-0.11, 0, 0.94), (-0.11, 0.01, 0.50), "Hips")
    add_bone("Shin.L", (-0.11, 0.01, 0.50), (-0.11, -0.02, 0.09), "Thigh.L", True)
    add_bone("Foot.L", (-0.11, -0.02, 0.09), (-0.11, 0.16, 0.03), "Shin.L", True)

    bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj


def build_hero_mesh(arm_obj):
    import sys
    scripts_dir = os.path.dirname(os.path.abspath(__file__))
    if scripts_dir not in sys.path:
        sys.path.insert(0, scripts_dir)
    import importlib
    import sculpt_humanoid_lib as shl
    importlib.reload(shl)

    mat_tunic   = make_pbr_mat("TunicSand",      TEX_CHAR, "cloth_tunic",     (0.95, 0.88, 0.78, 1.0), 0.86)
    mat_poncho  = make_pbr_mat("PonchoOchre",    TEX_CHAR, "cloth_tunic",     (0.68, 0.36, 0.20, 1.0), 0.90)
    mat_leather = make_pbr_mat("LeatherDark",    TEX_CHAR, "leather_worn",    (0.72, 0.60, 0.52, 1.0), 0.58)
    mat_armor   = make_pbr_mat("ArmorDurasteel", TEX_CHAR, "raider_armor",    (0.76, 0.78, 0.82, 1.0), 0.42, 0.68)
    mat_brass   = make_pbr_mat("TrimBrass",      TEX_KESS, "oxidized_bronze", (1.0, 0.92, 0.74, 1.0), 0.36, 0.78)
    mat_skin    = make_pbr_mat("SkinWarm",       TEX_CHAR, None,              (0.78, 0.57, 0.44, 1.0), 0.64)
    mat_hair    = make_pbr_mat("HairUmber",      TEX_CHAR, None,              (0.18, 0.11, 0.08, 1.0), 0.72)
    mat_glow    = make_pbr_mat("JetpackGlow",    TEX_CHAR, None,              (0.30, 0.75, 1.0, 1.0),  0.18, 0.0, ((0.25, 0.72, 1.0, 1.0), 3.4))
    mat_ewhite  = make_pbr_mat("EyeWhite",       TEX_CHAR, None,              (0.92, 0.90, 0.88, 1.0), 0.25)
    mat_eiris   = make_pbr_mat("EyeIris",        TEX_CHAR, None,              (0.18, 0.38, 0.52, 1.0), 0.18)
    mats = [mat_tunic, mat_poncho, mat_leather, mat_armor, mat_brass, mat_skin, mat_hair, mat_glow, mat_ewhite, mat_eiris]

    bm = bmesh.new()
    vw = []

    # 1. CONTINUOUS ANATOMICAL TORSO (Pelvis -> Waist -> Ribcage -> Shoulders -> Collar, ZERO seams!)
    torso_rings = [
        {"pos": (0, 0.000, 0.87), "rx": 0.145, "ry": 0.105, "mat": 0, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 0.96), "rx": 0.165, "ry": 0.122, "mat": 0, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 1.04), "rx": 0.158, "ry": 0.118, "mat": 2, "w": {"Hips": 0.75, "Spine": 0.25}},
        {"pos": (0, 0.003, 1.12), "rx": 0.146, "ry": 0.108, "mat": 0, "w": {"Hips": 0.25, "Spine": 0.75}},
        {"pos": (0, 0.004, 1.22), "rx": 0.166, "ry": 0.118, "mat": 0, "w": {"Spine": 0.50, "Chest": 0.50}},
        {"pos": (0, 0.006, 1.34), "rx": 0.198, "ry": 0.132, "mat": 0, "w": {"Chest": 1.0}},
        {"pos": (0, 0.004, 1.44), "rx": 0.212, "ry": 0.124, "mat": 0, "w": {"Chest": 1.0}},
        {"pos": (0, 0.002, 1.49), "rx": 0.118, "ry": 0.095, "mat": 1, "w": {"Chest": 0.75, "Neck": 0.25}},
    ]
    shl.add_lofted_tube(bm, torso_rings, vw, segs=20, cap_start=True, cap_end=True, smooth=True)

    # Belted leather cummerbund + brass buckle + utility pouches + flowing Jedi tabards
    belt_rings = [
        {"pos": (0, 0.002, 1.005), "rx": 0.172, "ry": 0.130, "mat": 2, "w": {"Hips": 0.85, "Spine": 0.15}},
        {"pos": (0, 0.002, 1.078), "rx": 0.168, "ry": 0.126, "mat": 2, "w": {"Hips": 0.65, "Spine": 0.35}},
    ]
    shl.add_lofted_tube(bm, belt_rings, vw, segs=20, cap_start=True, cap_end=True, smooth=True)
    shl.add_weighted_box(bm, 4, (0.080, 0.030, 0.056), (0, 0.132, 1.042), (0, 0, 0), 0.007, 1.0, False, {"Hips": 0.8, "Spine": 0.2}, vw)
    for sx in (-1.0, 1.0):
        shl.add_weighted_box(bm, 2, (0.064, 0.052, 0.088), (sx * 0.162, 0.045, 1.015), (0, 0, sx * -15), 0.010, 1.0, True, {"Hips": 1.0}, vw)
        shl.add_weighted_box(bm, 4, (0.052, 0.018, 0.016), (sx * 0.165, 0.072, 1.038), (0, 0, sx * -15), 0.003, 1.0, False, {"Hips": 1.0}, vw)

    # Flowing split Clone Wars Jedi tunic skirts (blended gently onto Hips + Thighs so they drape over strides!)
    shl.add_weighted_box(bm, 1, (0.16, 0.024, 0.38), (0, 0.124, 0.82), (-8, 0, 0), 0.009, 0.74, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)
    shl.add_weighted_box(bm, 1, (0.26, 0.026, 0.44), (0, -0.126, 0.79), (11, 0, 0), 0.010, 0.72, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)

    # Asymmetric Jedi Exile Desert Poncho / Cowl draped cleanly over shoulders + armored chest guard ON TOP + thruster pack!
    shl.add_draped_poncho(bm, vw, mat_idx=1, chest_bone="Chest", spine_bone="Spine", hips_bone="Hips", asym_left=True, collar_z=1.50, hem_z=1.18)
    shl.add_weighted_box(bm, 3, (0.22, 0.046, 0.165), (0, 0.162, 1.365), (-6, 0, 0), 0.014, 1.16, False, {"Chest": 1.0}, vw)
    shl.add_weighted_box(bm, 3, (0.22, 0.088, 0.24), (0, -0.175, 1.350), (0, 0, 0), 0.018, 0.88, False, {"Chest": 1.0}, vw)
    for sx in (-1.0, 1.0):
        shl.add_weighted_box(bm, 4, (0.056, 0.056, 0.19), (sx * 0.082, -0.205, 1.335), (0, 0, 0), 0.018, 0.92, True, {"Chest": 1.0}, vw)
        shl.add_weighted_box(bm, 7, (0.036, 0.036, 0.024), (sx * 0.082, -0.205, 1.225), (0, 0, 0), 0.008, 0.90, True, {"Chest": 1.0}, vw)

    # 2. SCULPTED ANATOMICAL CLONE WARS HEAD + REAL EYES + SWEPT HAIR
    shl.add_sculpted_head(bm, vw, skin_mat=5, hair_mat=6, eye_white_mat=8, eye_iris_mat=9,
                          base_z=1.49, head_bone="Head", neck_bone="Neck",
                          jaw_width=0.95, brow_strength=1.0, add_hair=True, hair_style="exile", add_beard=True)

    # 3. CONTINUOUS SEAMLESS LOFTED ARMS (Chest/Shoulder -> UpperArm -> Elbow -> Armored Bracer -> Gloved Hand!)
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        u = f"UpperArm.{side}"
        f = f"Forearm.{side}"
        h = f"Hand.{side}"
        sh = f"Shoulder.{side}"
        arm_rings = [
            {"pos": (sgn * 0.155, 0.0, 1.430), "rx": 0.072, "ry": 0.074, "mat": 0, "w": {"Chest": 0.45, sh: 0.55}},
            {"pos": (sgn * 0.220, 0.0, 1.432), "rx": 0.068, "ry": 0.068, "mat": 3 if side == "L" else 1, "w": {sh: 0.30, u: 0.70}},
            {"pos": (sgn * 0.300, 0.0, 1.412), "rx": 0.058, "ry": 0.056, "mat": 0, "w": {u: 1.0}},
            {"pos": (sgn * 0.405, 0.0, 1.392), "rx": 0.051, "ry": 0.050, "mat": 0, "w": {u: 0.85, f: 0.15}},
            {"pos": (sgn * 0.470, 0.0, 1.380), "rx": 0.048, "ry": 0.048, "mat": 2, "w": {u: 0.50, f: 0.50}},  # Seamless elbow!
            {"pos": (sgn * 0.530, 0.0, 1.370), "rx": 0.052, "ry": 0.050, "mat": 3, "w": {u: 0.15, f: 0.85}},  # Bracer cuff
            {"pos": (sgn * 0.640, 0.0, 1.352), "rx": 0.045, "ry": 0.044, "mat": 3, "w": {f: 1.0}},             # Vambrace
            {"pos": (sgn * 0.715, 0.0, 1.340), "rx": 0.036, "ry": 0.034, "mat": 2, "w": {f: 0.50, h: 0.50}},   # Wrist
            {"pos": (sgn * 0.768, 0.0, 1.332), "rx": 0.042, "ry": 0.032, "mat": 2, "w": {h: 1.0}},             # Palm
            {"pos": (sgn * 0.822, 0.0, 1.324), "rx": 0.030, "ry": 0.022, "mat": 2, "w": {h: 1.0}},             # Fingers
        ]
        shl.add_lofted_tube(bm, arm_rings, vw, segs=14, cap_start=True, cap_end=True, smooth=True, hint_fwd=Vector((0, 1, 0)))

    # 4. CONTINUOUS SEAMLESS LOFTED LEGS (Hip -> Thigh -> Knee Guard -> Tall Leather Boot -> Curved Foot!)
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        t = f"Thigh.{side}"
        s = f"Shin.{side}"
        ft = f"Foot.{side}"
        x = sgn * 0.112
        leg_rings = [
            {"pos": (x * 0.92, 0.000, 0.96), "rx": 0.095, "ry": 0.098, "mat": 0, "w": {"Hips": 0.55, t: 0.45}},
            {"pos": (x,        0.004, 0.82), "rx": 0.088, "ry": 0.094, "mat": 0, "w": {t: 1.0}},
            {"pos": (x,        0.008, 0.62), "rx": 0.072, "ry": 0.076, "mat": 0, "w": {t: 0.90, s: 0.10}},
            {"pos": (x,        0.012, 0.50), "rx": 0.068, "ry": 0.074, "mat": 3, "w": {t: 0.50, s: 0.50}},     # Seamless knee!
            {"pos": (x,        0.002, 0.43), "rx": 0.072, "ry": 0.074, "mat": 4, "w": {t: 0.12, s: 0.88}},     # Boot brass cuff
            {"pos": (x,       -0.006, 0.34), "rx": 0.068, "ry": 0.072, "mat": 2, "w": {s: 1.0}},               # Calf
            {"pos": (x,       -0.012, 0.18), "rx": 0.056, "ry": 0.058, "mat": 2, "w": {s: 1.0}},               # Shin
            {"pos": (x,       -0.010, 0.09), "rx": 0.054, "ry": 0.056, "mat": 2, "w": {s: 0.88, ft: 0.12}},    # Solid Ankle (no twist pinch!)
            {"pos": (x,       -0.006, 0.04), "rx": 0.052, "ry": 0.054, "mat": 2, "w": {s: 0.65, ft: 0.35}},
        ]
        shl.add_lofted_tube(bm, leg_rings, vw, segs=16, cap_start=True, cap_end=True, smooth=True)
        shl.add_sculpted_boot_foot(bm, vw, boot_mat=2, trim_mat=4, x_center=x, foot_bone=s, shin_bone=s)

    return shl.finalize_mesh_with_smooth_weights("HeroExileMesh", bm, mats, vw, arm_obj, uv_scale=1.4)


def quat_from_y_to(target_dir, up_hint=Vector((0, 0, 1))):
    y = target_dir.normalized()
    if abs(y.dot(up_hint.normalized())) > 0.98:
        up_hint = Vector((0, 1, 0)) if abs(y.z) > 0.9 else Vector((0, 0, 1))
    x = y.cross(up_hint).normalized()
    z = x.cross(y).normalized()
    m = Matrix(((x.x, y.x, z.x), (x.y, y.y, z.y), (x.z, y.z, z.z)))
    return m.to_quaternion()


def set_bone_world_dir(arm_obj, bone_name, target_dir, up_hint=Vector((0, 0, 1))):
    pb = arm_obj.pose.bones[bone_name]
    bpy.context.view_layer.update()
    target_q = quat_from_y_to(target_dir, up_hint)
    target_m = target_q.to_matrix().to_4x4()
    target_m.translation = pb.matrix.translation.copy()
    pb.matrix = target_m
    bpy.context.view_layer.update()


def solve_two_bone_ik(arm_obj, upper_name, lower_name, target_pos, pole_pos):
    bpy.context.view_layer.update()
    upper = arm_obj.pose.bones[upper_name]
    lower = arm_obj.pose.bones[lower_name]
    root_pos = upper.matrix.translation.copy()
    L1 = upper.bone.length
    L2 = lower.bone.length
    to_t = target_pos - root_pos
    # Clamp slightly under full extension so bend plane never degenerates or flips!
    dist = max(0.08, min(to_t.length, (L1 + L2) * 0.965))
    dir_t = to_t.normalized()
    cos_a = max(-1.0, min(1.0, (L1 * L1 + dist * dist - L2 * L2) / (2.0 * L1 * dist)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    pole_vec = pole_pos - root_pos
    pole_proj = pole_vec - dir_t * pole_vec.dot(dir_t)
    if pole_proj.length < 1e-4:
        pole_proj = Vector((0, -1, 0))
    pole_dir = pole_proj.normalized()
    mid_pos = root_pos + dir_t * (L1 * cos_a) + pole_dir * (L1 * sin_a)
    upper_dir = (mid_pos - root_pos).normalized()
    lower_dir = (target_pos - mid_pos).normalized()
    # Deterministic bend-plane normal derived from pole_dir x dir_t (never flips sign!)
    plane_normal = pole_dir.cross(dir_t)
    if plane_normal.length < 1e-4:
        plane_normal = upper_dir.cross(lower_dir)
    plane_normal.normalize()
    up_u = plane_normal.cross(upper_dir).normalized()
    up_l = plane_normal.cross(lower_dir).normalized()
    set_bone_world_dir(arm_obj, upper_name, upper_dir, up_u)
    set_bone_world_dir(arm_obj, lower_name, lower_dir, up_l)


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
    knee_r = Vector(spec.get("knee_r", (0.15, 0.60, 0.52)))
    knee_l = Vector(spec.get("knee_l", (-0.15, 0.60, 0.52)))
    solve_two_bone_ik(arm_obj, "Thigh.R", "Shin.R", foot_r, knee_r)
    solve_two_bone_ik(arm_obj, "Thigh.L", "Shin.L", foot_l, knee_l)
    set_bone_world_dir(arm_obj, "Foot.R", Vector(spec.get("foot_r_dir", (0, 1.0, -0.3))), Vector((0, 0, 1)))
    set_bone_world_dir(arm_obj, "Foot.L", Vector(spec.get("foot_l_dir", (0, 1.0, -0.3))), Vector((0, 0, 1)))

    if "saber" in spec:
        saber = spec["saber"]
        hilt_pos = Vector(saber["hilt_pos"])
        blade_dir = Vector(saber["blade_dir"]).normalized()
        two_handed = saber.get("two_handed", True)
        pole_r = Vector(saber.get("pole_r", (0.65, -0.30, 1.10)))
        pole_l = Vector(saber.get("pole_l", (-0.65, -0.30, 1.10)))
        solve_two_bone_ik(arm_obj, "UpperArm.R", "Forearm.R", hilt_pos + blade_dir * 0.055, pole_r)
        set_bone_world_dir(arm_obj, "Hand.R", blade_dir, Vector((0, 0, 1)))
        ws = arm_obj.pose.bones["WeaponSocket.R"]
        bpy.context.view_layer.update()
        ws_m = quat_from_y_to(blade_dir, Vector((0, 0, 1))).to_matrix().to_4x4()
        ws_m.translation = hilt_pos
        ws.matrix = ws_m
        bpy.context.view_layer.update()
        if two_handed:
            solve_two_bone_ik(arm_obj, "UpperArm.L", "Forearm.L", hilt_pos - blade_dir * 0.115, pole_l)
            set_bone_world_dir(arm_obj, "Hand.L", blade_dir, Vector((0, 0, 1)))
        else:
            l_target = Vector(spec.get("hand_l", (-0.34, 0.10, 1.05)))
            solve_two_bone_ik(arm_obj, "UpperArm.L", "Forearm.L", l_target, pole_l)
            set_bone_world_dir(arm_obj, "Hand.L", Vector(spec.get("hand_l_dir", (-0.15, 0.9, -0.25))), Vector((0, 0, 1)))
    else:
        hand_r = Vector(spec.get("hand_r", (0.28, 0.05, 0.94)))
        hand_l = Vector(spec.get("hand_l", (-0.28, 0.05, 0.94)))
        pole_r = Vector(spec.get("pole_r", (0.58, -0.45, 1.18)))
        pole_l = Vector(spec.get("pole_l", (-0.58, -0.45, 1.18)))
        solve_two_bone_ik(arm_obj, "UpperArm.R", "Forearm.R", hand_r, pole_r)
        solve_two_bone_ik(arm_obj, "UpperArm.L", "Forearm.L", hand_l, pole_l)
        r_dir = Vector(spec.get("hand_r_dir", (0.0, 0.6, -0.8)))
        l_dir = Vector(spec.get("hand_l_dir", (0.0, 0.6, -0.8)))
        set_bone_world_dir(arm_obj, "Hand.R", r_dir, Vector((0, 0, 1)))
        set_bone_world_dir(arm_obj, "Hand.L", l_dir, Vector((0, 0, 1)))
        ws = arm_obj.pose.bones["WeaponSocket.R"]
        bpy.context.view_layer.update()
        ws_m = quat_from_y_to(Vector(spec.get("weapon_dir", (0, 1, 0))), Vector((0, 0, 1))).to_matrix().to_4x4()
        ws_m.translation = hand_r + r_dir.normalized() * 0.03
        ws.matrix = ws_m
        bpy.context.view_layer.update()


def keyframe_action(arm_obj, name, keyframes, smooth=True):
    """Creates an Action with strict quaternion hemisphere continuity on EVERY bone (zero flips!)."""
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
    """Smooth 8-keyframe biomechanical running/crouch-walking cycle (contact/down/passing/up x2)."""
    keys = []
    steps = 8
    for i in range(steps + 1):
        f = int(round((i / float(steps)) * total_frames))
        phase = (i / float(steps)) * math.tau
        s = math.sin(phase)
        c = math.cos(phase)
        bounce = -abs(math.sin(phase)) * 0.045 - 0.02 + crouch_z
        # Right & Left feet 180 deg out of phase
        ry = math.sin(phase) * stride_y
        ly = -math.sin(phase) * stride_y
        rz = 0.09 + max(0.0, math.cos(phase)) * lift_z
        lz = 0.09 + max(0.0, -math.cos(phase)) * lift_z
        twist = s * 10.0
        # Counter-swinging arms with bent athletic elbows & smooth arc
        arm_ry = -s * arm_swing
        arm_ly = s * arm_swing
        arm_rz = 1.08 + max(0.0, arm_ry) * 0.25 + crouch_z * 0.85
        arm_lz = 1.08 + max(0.0, arm_ly) * 0.25 + crouch_z * 0.85
        pose = {
            "hips_pos": (0.0, 0.02, bounce),
            "spine_rot": (lean_x, 0.0, twist),
            "chest_rot": (lean_x * 0.85, 0.0, twist * 0.85),
            "head_rot": (-lean_x * 1.4, 0.0, -twist * 1.5),
            "foot_r": (0.125, ry, rz),
            "foot_l": (-0.125, ly, lz),
            "knee_r": (0.135, max(0.18, ry + 0.42), 0.50 + crouch_z * 0.4),
            "knee_l": (-0.135, max(0.18, ly + 0.42), 0.50 + crouch_z * 0.4),
            "pole_r": (0.56, -0.52, 1.15 + crouch_z * 0.5),
            "pole_l": (-0.56, -0.52, 1.15 + crouch_z * 0.5),
        }
        if saber_trail:
            pose["saber"] = {
                "hilt_pos": (0.34, -0.10 - s * 0.04, 1.07 + abs(c) * 0.02),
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
    cb_r = (0.20, -0.24, 0.09)
    cb_l = (-0.18, 0.24, 0.09)

    keyframe_action(arm_obj, "idle_unarmed", [
        (0,  {"hips_pos": (0, 0, -0.01), "chest_rot": (2, 0, -5), "head_rot": (-1, 0, 5), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.29, 0.06, 0.94), "hand_l": (-0.29, 0.06, 0.94)}),
        (27, {"hips_pos": (0, 0, 0.015), "chest_rot": (-1, 0, -4), "head_rot": (2, 0, 4), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.30, 0.08, 0.97), "hand_l": (-0.30, 0.08, 0.97)}),
        (54, {"hips_pos": (0, 0, -0.01), "chest_rot": (2, 0, -5), "head_rot": (-1, 0, 5), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.29, 0.06, 0.94), "hand_l": (-0.29, 0.06, 0.94)}),
    ])

    # 8-keyframe smooth biomechanical locomotion cycles (ZERO arm wiggle!)
    keyframe_action(arm_obj, "run_unarmed",    make_run_cycle_keys(24, 0.40, 0.16, 9.0,  0.26, 0.0,   False))
    keyframe_action(arm_obj, "sprint",         make_run_cycle_keys(18, 0.50, 0.24, 14.0, 0.34, -0.02, False))
    keyframe_action(arm_obj, "crouch_walk",    make_run_cycle_keys(24, 0.28, 0.10, 14.0, 0.14, -0.28, False))
    keyframe_action(arm_obj, "saber_run_hold", make_run_cycle_keys(24, 0.40, 0.16, 11.0, 0.24, -0.01, True))

    keyframe_action(arm_obj, "crouch_idle", [
        (0,  {"hips_pos": (0, -0.06, -0.30), "spine_rot": (14, 0, -6), "chest_rot": (12, 0, -6), "head_rot": (-22, 0, 10),
              "foot_r": (0.18, -0.15, 0.09), "foot_l": (-0.18, 0.20, 0.09), "knee_r": (0.22, 0.55, 0.42), "knee_l": (-0.22, 0.65, 0.45),
              "hand_r": (0.25, 0.25, 0.80), "hand_l": (-0.25, 0.28, 0.78)}),
        (24, {"hips_pos": (0, -0.06, -0.28), "spine_rot": (12, 0, -6), "chest_rot": (10, 0, -6), "head_rot": (-19, 0, 10),
              "foot_r": (0.18, -0.15, 0.09), "foot_l": (-0.18, 0.20, 0.09), "knee_r": (0.22, 0.55, 0.42), "knee_l": (-0.22, 0.65, 0.45),
              "hand_r": (0.25, 0.25, 0.82), "hand_l": (-0.25, 0.28, 0.80)}),
        (48, {"hips_pos": (0, -0.06, -0.30), "spine_rot": (14, 0, -6), "chest_rot": (12, 0, -6), "head_rot": (-22, 0, 10),
              "foot_r": (0.18, -0.15, 0.09), "foot_l": (-0.18, 0.20, 0.09), "knee_r": (0.22, 0.55, 0.42), "knee_l": (-0.22, 0.65, 0.45),
              "hand_r": (0.25, 0.25, 0.80), "hand_l": (-0.25, 0.28, 0.78)}),
    ])

    keyframe_action(arm_obj, "jump_start", [
        (0,  {"hips_pos": (0, 0, -0.18), "spine_rot": (14, 0, 0), "foot_r": (0.14, 0.05, 0.09), "foot_l": (-0.14, 0.05, 0.09), "hand_r": (0.30, -0.15, 0.90), "hand_l": (-0.30, -0.15, 0.90)}),
        (6,  {"hips_pos": (0, 0.04, 0.08), "spine_rot": (-6, 0, 0), "foot_r": (0.14, -0.10, 0.08), "foot_l": (-0.14, 0.24, 0.32), "hand_r": (0.36, 0.28, 1.56), "hand_l": (-0.36, 0.20, 1.48)}),
        (12, {"hips_pos": (0, 0.02, 0.04), "spine_rot": (-4, 0, 0), "foot_r": (0.14, -0.16, 0.16), "foot_l": (-0.14, 0.22, 0.38), "hand_r": (0.38, 0.20, 1.44), "hand_l": (-0.38, 0.16, 1.40)}),
    ])

    fall_keys = [
        (0,  {"hips_pos": (0, 0, 0.0), "spine_rot": (6, 0, 0), "foot_r": (0.15, -0.14, 0.18), "foot_l": (-0.15, 0.20, 0.34), "hand_r": (0.48, 0.16, 1.48), "hand_l": (-0.48, 0.12, 1.44)}),
        (15, {"hips_pos": (0, 0, 0.02), "spine_rot": (8, 0, 0), "foot_r": (0.16, -0.18, 0.22), "foot_l": (-0.16, 0.24, 0.38), "hand_r": (0.52, 0.18, 1.52), "hand_l": (-0.52, 0.14, 1.48)}),
        (30, {"hips_pos": (0, 0, 0.0), "spine_rot": (6, 0, 0), "foot_r": (0.15, -0.14, 0.18), "foot_l": (-0.15, 0.20, 0.34), "hand_r": (0.48, 0.16, 1.48), "hand_l": (-0.48, 0.12, 1.44)}),
    ]
    keyframe_action(arm_obj, "fall", fall_keys)

    keyframe_action(arm_obj, "double_jump_flip", [
        (0,  {"hips_pos": (0, 0, 0.0), "hips_rot": (0, 0, 0), "foot_r": (0.14, 0.20, 0.42), "foot_l": (-0.14, 0.24, 0.46), "hand_r": (0.28, 0.30, 1.15), "hand_l": (-0.28, 0.30, 1.15)}),
        (5,  {"hips_pos": (0, 0, 0.06), "hips_rot": (120, 0, 0), "foot_r": (0.14, 0.25, 0.50), "foot_l": (-0.14, 0.25, 0.50), "hand_r": (0.24, 0.24, 1.02), "hand_l": (-0.24, 0.24, 1.02)}),
        (10, {"hips_pos": (0, 0, 0.08), "hips_rot": (240, 0, 0), "foot_r": (0.14, 0.20, 0.44), "foot_l": (-0.14, 0.22, 0.48), "hand_r": (0.28, 0.28, 1.12), "hand_l": (-0.28, 0.28, 1.12)}),
        (15, {"hips_pos": (0, 0, 0.0), "hips_rot": (358, 0, 0), "foot_r": (0.14, -0.10, 0.18), "foot_l": (-0.14, 0.22, 0.34), "hand_r": (0.42, 0.20, 1.38), "hand_l": (-0.42, 0.18, 1.38)}),
    ])

    keyframe_action(arm_obj, "dodge_roll", [
        (0,  {"hips_pos": (0, 0.05, -0.25), "hips_rot": (35, 0, 0), "spine_rot": (22, 0, 0), "foot_r": (0.14, 0.12, 0.12), "foot_l": (-0.14, 0.18, 0.18), "hand_r": (0.22, 0.38, 0.85), "hand_l": (-0.22, 0.38, 0.85)}),
        (5,  {"hips_pos": (0, 0.0, -0.35), "hips_rot": (165, 0, 0), "spine_rot": (25, 0, 0), "foot_r": (0.14, 0.18, 0.40), "foot_l": (-0.14, 0.18, 0.40), "hand_r": (0.20, 0.22, 1.00), "hand_l": (-0.20, 0.22, 1.00)}),
        (10, {"hips_pos": (0, 0.0, -0.32), "hips_rot": (290, 0, 0), "spine_rot": (20, 0, 0), "foot_r": (0.16, 0.22, 0.28), "foot_l": (-0.16, 0.22, 0.28), "hand_r": (0.24, 0.30, 0.96), "hand_l": (-0.24, 0.30, 0.96)}),
        (14, {"hips_pos": (0, 0.0, -0.05), "hips_rot": (358, 0, 0), "spine_rot": (4, 0, 0), "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.28, 0.18, 1.08), "hand_l": (-0.26, 0.18, 1.06)}),
    ])

    keyframe_action(arm_obj, "jetpack_hover", [
        (0,  {"hips_pos": (0, -0.03, 0.0), "spine_rot": (14, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-20, 0, 0), "foot_r": (0.14, -0.18, 0.16), "foot_l": (-0.14, 0.02, 0.26), "hand_r": (0.36, 0.18, 1.24), "hand_l": (-0.36, 0.18, 1.24)}),
        (15, {"hips_pos": (0, -0.03, 0.02), "spine_rot": (16, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-22, 0, 0), "foot_r": (0.14, -0.22, 0.20), "foot_l": (-0.14, 0.06, 0.30), "hand_r": (0.38, 0.20, 1.26), "hand_l": (-0.38, 0.20, 1.26)}),
        (30, {"hips_pos": (0, -0.03, 0.0), "spine_rot": (14, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-20, 0, 0), "foot_r": (0.14, -0.18, 0.16), "foot_l": (-0.14, 0.02, 0.26), "hand_r": (0.36, 0.18, 1.24), "hand_l": (-0.36, 0.18, 1.24)}),
    ])

    # Lightsaber combat set (two-handed Clone Wars swordsmanship)
    keyframe_action(arm_obj, "saber_ignite", [
        (0,  {"hips_pos": (0, 0, -0.04), "chest_rot": (4, 0, -18), "head_rot": (-2, 0, 18), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.28, 0.06, 0.94), "blade_dir": (0.32, 0.85, 0.42), "two_handed": False}}),
        (5,  {"hips_pos": (0, 0, -0.06), "chest_rot": (8, 0, -28), "head_rot": (-4, 0, 26), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.22, 0.32, 1.12), "blade_dir": (-0.35, 0.72, 0.58), "two_handed": True}}),
        (12, {"hips_pos": (0, 0, -0.05), "chest_rot": (6, 0, -32), "head_rot": (-4, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])

    keyframe_action(arm_obj, "saber_idle_hold", [
        (0,  {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
        (24, {"hips_pos": (0, 0, -0.025), "spine_rot": (4, 0, -16), "chest_rot": (4, 0, -13), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.15, 0.38, 1.19), "blade_dir": (-0.40, 0.57, 0.72), "two_handed": True}}),
        (48, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])

    keyframe_action(arm_obj, "saber_swing_1", [
        (0,  {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
        (4,  {"hips_pos": (0, -0.06, -0.06), "spine_rot": (-6, 0, -34), "chest_rot": (-10, 0, -28), "head_rot": (10, 0, 56), "foot_r": (0.24, -0.28, 0.09), "foot_l": (-0.18, 0.26, 0.09), "saber": {"hilt_pos": (0.36, -0.02, 1.56), "blade_dir": (0.55, -0.22, 0.80), "two_handed": True}}),
        (8,  {"hips_pos": (0, 0.08, -0.09), "spine_rot": (14, 0, 8), "chest_rot": (12, 0, 12), "head_rot": (-20, 0, -18), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.22, 0.36, 0.09), "saber": {"hilt_pos": (0.04, 0.48, 1.24), "blade_dir": (-0.22, 0.94, 0.14), "two_handed": True}}),
        (11, {"hips_pos": (0, 0.10, -0.11), "spine_rot": (18, 0, 28), "chest_rot": (14, 0, 28), "head_rot": (-24, 0, -52), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.38, 0.09), "saber": {"hilt_pos": (-0.30, 0.26, 0.98), "blade_dir": (-0.72, 0.45, -0.52), "two_handed": True}}),
        (15, {"hips_pos": (0, 0.06, -0.09), "spine_rot": (12, 0, 22), "chest_rot": (10, 0, 22), "head_rot": (-16, 0, -40), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.36, 0.09), "saber": {"hilt_pos": (-0.26, 0.28, 1.00), "blade_dir": (-0.68, 0.50, -0.44), "two_handed": True}}),
    ])

    keyframe_action(arm_obj, "saber_swing_2", [
        (0,  {"hips_pos": (0, 0.06, -0.09), "spine_rot": (12, 0, 22), "chest_rot": (10, 0, 22), "head_rot": (-16, 0, -40), "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.36, 0.09), "saber": {"hilt_pos": (-0.26, 0.28, 1.00), "blade_dir": (-0.68, 0.50, -0.44), "two_handed": True}}),
        (4,  {"hips_pos": (0, -0.02, -0.12), "spine_rot": (16, 0, 34), "chest_rot": (14, 0, 32), "head_rot": (-20, 0, -60), "foot_r": (0.22, -0.22, 0.09), "foot_l": (-0.24, 0.34, 0.09), "saber": {"hilt_pos": (-0.38, 0.06, 0.90), "blade_dir": (-0.82, -0.15, -0.55), "two_handed": True}}),
        (8,  {"hips_pos": (0, 0.10, -0.05), "spine_rot": (4, 0, -8), "chest_rot": (2, 0, -10), "head_rot": (-4, 0, 18), "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09), "saber": {"hilt_pos": (0.08, 0.48, 1.28), "blade_dir": (0.48, 0.80, 0.36), "two_handed": True}}),
        (11, {"hips_pos": (0, 0.12, -0.02), "spine_rot": (-8, 0, -32), "chest_rot": (-8, 0, -28), "head_rot": (12, 0, 56), "foot_r": (0.22, 0.28, 0.09), "foot_l": (-0.20, -0.18, 0.09), "saber": {"hilt_pos": (0.34, 0.22, 1.54), "blade_dir": (0.64, 0.30, 0.70), "two_handed": True}}),
        (15, {"hips_pos": (0, 0.08, -0.04), "spine_rot": (-4, 0, -24), "chest_rot": (-4, 0, -20), "head_rot": (8, 0, 40), "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09), "saber": {"hilt_pos": (0.30, 0.24, 1.48), "blade_dir": (0.58, 0.38, 0.70), "two_handed": True}}),
    ])

    keyframe_action(arm_obj, "saber_swing_3", [
        (0,  {"hips_pos": (0, 0.04, -0.04), "spine_rot": (-4, 0, -22), "chest_rot": (-4, 0, -18), "head_rot": (8, 0, 38), "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09), "saber": {"hilt_pos": (0.30, 0.24, 1.48), "blade_dir": (0.58, 0.38, 0.70), "two_handed": True}}),
        (6,  {"hips_pos": (0, -0.08, 0.02), "spine_rot": (-18, 0, 0), "chest_rot": (-18, 0, 0), "head_rot": (24, 0, 0), "foot_r": (0.20, -0.22, 0.09), "foot_l": (-0.20, 0.22, 0.09), "saber": {"hilt_pos": (0.0, 0.04, 1.88), "blade_dir": (0.0, -0.68, 0.73), "two_handed": True}}),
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
        (0,  {"hips_pos": (0, -0.04, -0.05), "spine_rot": (4, 0, -18), "chest_rot": (2, 0, -24), "head_rot": (-4, 0, 38), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.28, 0.04, 1.06), "blade_dir": (0.52, -0.68, 0.52), "two_handed": False}, "hand_l": (-0.28, 0.06, 1.32), "hand_l_dir": (0, 0.8, 0.2)}),
        (4,  {"hips_pos": (0, 0.09, -0.09), "spine_rot": (16, 0, 18), "chest_rot": (14, 0, 22), "head_rot": (-22, 0, -34), "foot_r": (0.22, -0.26, 0.09), "foot_l": (-0.20, 0.34, 0.09), "saber": {"hilt_pos": (0.38, -0.14, 1.12), "blade_dir": (0.58, -0.74, 0.34), "two_handed": False}, "hand_l": (-0.06, 0.62, 1.34), "hand_l_dir": (0, 1.0, 0.08)}),
        (10, {"hips_pos": (0, 0.06, -0.08), "spine_rot": (12, 0, 14), "chest_rot": (10, 0, 18), "head_rot": (-18, 0, -28), "foot_r": (0.22, -0.24, 0.09), "foot_l": (-0.20, 0.30, 0.09), "saber": {"hilt_pos": (0.34, -0.10, 1.10), "blade_dir": (0.52, -0.72, 0.45), "two_handed": False}, "hand_l": (-0.08, 0.56, 1.32), "hand_l_dir": (0, 1.0, 0.05)}),
        (15, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30), "foot_r": cb_r, "foot_l": cb_l, "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])


def run_all():
    clear_scene()
    bpy.context.scene.render.fps = 30
    arm_obj = build_armature()
    mesh_obj = build_hero_mesh(arm_obj)
    build_all_animations(arm_obj)

    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_animations=True,
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="merged",
        export_animation_mode='NLA_TRACKS',
        export_bake_animation=True,
        export_anim_single_armature=True,
        export_apply=False,
        export_materials='EXPORT',
        export_texcoords=True,
        export_normals=True,
        export_attributes=True,
    )
    return {"glb": OUT_GLB, "actions": len(bpy.data.actions)}


if __name__ == "__main__":
    result = run_all()
    print("HERO_V2_OK", result)
