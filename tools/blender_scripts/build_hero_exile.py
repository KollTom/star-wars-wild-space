"""
Blender 5.3 script: Build stylized Clone Wars Jedi Exile hero rig + 23 keyframed
NLA animations with extra focus on two-handed lightsaber holding, ignition,
3-hit swinging combo, defensive block, and directional blaster-bolt deflections.

Coordinate convention:
  Blender: +Y = forward, +X = right, +Z = up
  Export glTF (export_yup=True): Godot -Z = forward, +X = right, +Y = up

NEVER calls read_factory_settings() (preserves Blender Lab MCP add-on).
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
OUT_GLB = os.path.join(PROJECT_ROOT, "assets", "models", "characters", "hero_exile.glb")
RENDER_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\6d4638be-82e4-4beb-acfb-835c01f63dfd\scratch\renders"
os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh, do_unlink=True)
    for arm in list(bpy.data.armatures):
        bpy.data.armatures.remove(arm, do_unlink=True)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat, do_unlink=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)
    for light in list(bpy.data.lights):
        bpy.data.lights.remove(light, do_unlink=True)
    for cam in list(bpy.data.cameras):
        bpy.data.cameras.remove(cam, do_unlink=True)


def make_mat(name, rgba, roughness=0.72, metallic=0.0, emission=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission is not None and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission[0]
            bsdf.inputs["Emission Strength"].default_value = emission[1]
    return mat


def add_beveled_part(bm, mat_index, size, center=(0, 0, 0), rot_deg=(0, 0, 0),
                     taper_top=1.0, taper_side=1.0, bevel=0.012, segs=1, group_name=None, vgroup_map=None):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        z_t = (v.co.z + 0.5)  # 0 bottom .. 1 top
        t_x = 1.0 + (taper_top - 1.0) * z_t
        t_y = 1.0 + (taper_side - 1.0) * z_t
        v.co.x *= sx * t_x
        v.co.y *= sy * t_y
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(
            temp,
            geom=list(temp.edges),
            offset=bevel,
            segments=segs,
            profile=0.55,
            affect='EDGES',
            clamp_overlap=True,
        )
    rot_m = Matrix.Identity(4)
    rx, ry, rz = rot_deg
    if rx:
        rot_m = rot_m @ Matrix.Rotation(math.radians(rx), 4, 'X')
    if ry:
        rot_m = rot_m @ Matrix.Rotation(math.radians(ry), 4, 'Y')
    if rz:
        rot_m = rot_m @ Matrix.Rotation(math.radians(rz), 4, 'Z')
    xform = Matrix.Translation(Vector(center)) @ rot_m
    bmesh.ops.transform(temp, matrix=xform, verts=temp.verts)

    vert_map = {}
    new_verts = []
    for v in temp.verts:
        nv = bm.verts.new(v.co)
        vert_map[v] = nv
        new_verts.append(nv)
    for f in temp.faces:
        nf = bm.faces.new([vert_map[v] for v in f.verts])
        nf.material_index = mat_index
        nf.smooth = False  # crisp Clone Wars angular shading!
    temp.free()
    if group_name is not None and vgroup_map is not None:
        vgroup_map.append((group_name, new_verts))
    return new_verts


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

    # Ground at z = 0, facing +Y, +X right, -X left
    add_bone("Root", (0, 0, 0), (0, 0.25, 0))
    add_bone("Hips", (0, 0, 0.96), (0, 0, 1.09), "Root")
    add_bone("Spine", (0, 0, 1.09), (0, 0, 1.24), "Hips", True)
    add_bone("Chest", (0, 0, 1.24), (0, 0, 1.48), "Spine", True)
    add_bone("Neck", (0, 0, 1.48), (0, 0, 1.56), "Chest", True)
    add_bone("Head", (0, 0, 1.56), (0, 0, 1.80), "Neck", True)

    # Arms (T-pose slight A-drop in rest for clean deformations)
    add_bone("Shoulder.R", (0.06, 0, 1.43), (0.19, 0, 1.43), "Chest")
    add_bone("UpperArm.R", (0.19, 0, 1.43), (0.47, 0, 1.38), "Shoulder.R", True)
    add_bone("Forearm.R", (0.47, 0, 1.38), (0.72, 0, 1.34), "UpperArm.R", True)
    add_bone("Hand.R", (0.72, 0, 1.34), (0.81, 0, 1.32), "Forearm.R", True)
    # WeaponSocket.R: positioned in palm, pointing along +Y (forward in local grip)
    add_bone("WeaponSocket.R", (0.77, 0.03, 1.32), (0.77, 0.21, 1.32), "Hand.R")

    add_bone("Shoulder.L", (-0.06, 0, 1.43), (-0.19, 0, 1.43), "Chest")
    add_bone("UpperArm.L", (-0.19, 0, 1.43), (-0.47, 0, 1.38), "Shoulder.L", True)
    add_bone("Forearm.L", (-0.47, 0, 1.38), (-0.72, 0, 1.34), "UpperArm.L", True)
    add_bone("Hand.L", (-0.72, 0, 1.34), (-0.81, 0, 1.32), "Forearm.L", True)

    # Legs
    add_bone("Thigh.R", (0.11, 0, 0.94), (0.11, 0.01, 0.50), "Hips")
    add_bone("Shin.R", (0.11, 0.01, 0.50), (0.11, -0.02, 0.09), "Thigh.R", True)
    add_bone("Foot.R", (0.11, -0.02, 0.09), (0.11, 0.16, 0.03), "Shin.R", True)

    add_bone("Thigh.L", (-0.11, 0, 0.94), (-0.11, 0.01, 0.50), "Hips")
    add_bone("Shin.L", (-0.11, 0.01, 0.50), (-0.11, -0.02, 0.09), "Thigh.L", True)
    add_bone("Foot.L", (-0.11, -0.02, 0.09), (-0.11, 0.16, 0.03), "Shin.L", True)

    bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj


def build_hero_mesh(arm_obj):
    # Stylized Clone Wars Frontier Jedi Exile palette
    mat_tunic = make_mat("TunicSand", (0.64, 0.55, 0.43, 1.0), 0.86)
    mat_poncho = make_mat("PonchoOchre", (0.46, 0.28, 0.19, 1.0), 0.88)
    mat_leather = make_mat("LeatherDark", (0.16, 0.11, 0.08, 1.0), 0.65)
    mat_armor = make_mat("ArmorDurasteel", (0.42, 0.43, 0.46, 1.0), 0.42, 0.65)
    mat_brass = make_mat("TrimBrass", (0.68, 0.49, 0.24, 1.0), 0.36, 0.80)
    mat_skin = make_mat("SkinWarm", (0.68, 0.49, 0.38, 1.0), 0.70)
    mat_hair = make_mat("HairUmber", (0.14, 0.09, 0.07, 1.0), 0.78)
    mat_glow = make_mat("JetpackGlow", (0.30, 0.75, 1.0, 1.0), 0.2, 0.0, ((0.25, 0.72, 1.0, 1.0), 3.0))
    mats = [mat_tunic, mat_poncho, mat_leather, mat_armor, mat_brass, mat_skin, mat_hair, mat_glow]

    bm = bmesh.new()
    vgroups = []

    # Pelvis & belted tabard
    add_beveled_part(bm, 0, (0.32, 0.22, 0.17), (0, 0, 0.99), taper_top=0.92, taper_side=0.92, bevel=0.02, group_name="Hips", vgroup_map=vgroups)
    add_beveled_part(bm, 2, (0.345, 0.245, 0.065), (0, 0, 1.04), bevel=0.008, group_name="Hips", vgroup_map=vgroups)
    # Utility belt pouches + brass buckle
    add_beveled_part(bm, 4, (0.075, 0.03, 0.055), (0, 0.125, 1.04), bevel=0.006, group_name="Hips", vgroup_map=vgroups)
    add_beveled_part(bm, 2, (0.065, 0.055, 0.085), (0.15, 0.05, 1.02), bevel=0.008, group_name="Hips", vgroup_map=vgroups)
    add_beveled_part(bm, 2, (0.065, 0.055, 0.085), (-0.15, 0.05, 1.02), bevel=0.008, group_name="Hips", vgroup_map=vgroups)
    # Hanging front/back Jedi tunic tabards
    add_beveled_part(bm, 1, (0.16, 0.03, 0.34), (0, 0.115, 0.84), taper_top=0.82, rot_deg=(-8, 0, 0), bevel=0.008, group_name="Hips", vgroup_map=vgroups)
    add_beveled_part(bm, 1, (0.24, 0.03, 0.38), (0, -0.115, 0.82), taper_top=0.78, rot_deg=(10, 0, 0), bevel=0.008, group_name="Hips", vgroup_map=vgroups)

    # Spine & Chest
    add_beveled_part(bm, 0, (0.29, 0.20, 0.19), (0, 0, 1.16), taper_top=1.08, bevel=0.02, group_name="Spine", vgroup_map=vgroups)
    add_beveled_part(bm, 0, (0.37, 0.23, 0.28), (0, 0, 1.36), taper_top=1.12, taper_side=0.95, bevel=0.022, group_name="Chest", vgroup_map=vgroups)
    # Jedi cross-sash & chest armor plate
    add_beveled_part(bm, 1, (0.40, 0.255, 0.10), (-0.02, 0.0, 1.44), rot_deg=(0, 6, 0), bevel=0.018, group_name="Chest", vgroup_map=vgroups)
    add_beveled_part(bm, 3, (0.22, 0.045, 0.18), (0, 0.112, 1.38), taper_top=1.15, bevel=0.01, group_name="Chest", vgroup_map=vgroups)
    # Compact Clone-Wars thruster pack on back
    add_beveled_part(bm, 3, (0.23, 0.10, 0.24), (0, -0.155, 1.36), taper_top=0.9, bevel=0.015, group_name="Chest", vgroup_map=vgroups)
    add_beveled_part(bm, 4, (0.06, 0.06, 0.18), (0.085, -0.185, 1.33), bevel=0.01, group_name="Chest", vgroup_map=vgroups)
    add_beveled_part(bm, 4, (0.06, 0.06, 0.18), (-0.085, -0.185, 1.33), bevel=0.01, group_name="Chest", vgroup_map=vgroups)
    add_beveled_part(bm, 7, (0.04, 0.04, 0.02), (0.085, -0.185, 1.235), bevel=0.004, group_name="Chest", vgroup_map=vgroups)
    add_beveled_part(bm, 7, (0.04, 0.04, 0.02), (-0.085, -0.185, 1.235), bevel=0.004, group_name="Chest", vgroup_map=vgroups)

    # Neck & Stylized Angular Head (Clone Wars Season 7 hero features!)
    add_beveled_part(bm, 5, (0.095, 0.095, 0.10), (0, 0.01, 1.52), bevel=0.015, group_name="Neck", vgroup_map=vgroups)
    add_beveled_part(bm, 5, (0.175, 0.20, 0.23), (0, 0.015, 1.67), taper_top=1.08, bevel=0.032, segs=2, group_name="Head", vgroup_map=vgroups)
    # Sculpted angular brow ridge, dark expressive eyes, nose bridge & beard/chin trim
    add_beveled_part(bm, 6, (0.044, 0.014, 0.014), (0.042, 0.114, 1.698), rot_deg=(0, 8, 0), bevel=0.003, group_name="Head", vgroup_map=vgroups)
    add_beveled_part(bm, 6, (0.044, 0.014, 0.014), (-0.042, 0.114, 1.698), rot_deg=(0, -8, 0), bevel=0.003, group_name="Head", vgroup_map=vgroups)
    add_beveled_part(bm, 6, (0.026, 0.012, 0.018), (0.042, 0.116, 1.676), bevel=0.003, group_name="Head", vgroup_map=vgroups)
    add_beveled_part(bm, 6, (0.026, 0.012, 0.018), (-0.042, 0.116, 1.676), bevel=0.003, group_name="Head", vgroup_map=vgroups)
    add_beveled_part(bm, 5, (0.032, 0.048, 0.062), (0, 0.122, 1.655), taper_top=0.45, bevel=0.006, group_name="Head", vgroup_map=vgroups)
    # Clean heroic jawline beard trim (wraps under chin, not floating like a mouth!)
    add_beveled_part(bm, 6, (0.172, 0.145, 0.040), (0, 0.048, 1.578), taper_top=1.04, bevel=0.012, group_name="Head", vgroup_map=vgroups)
    add_beveled_part(bm, 6, (0.176, 0.06, 0.09), (0, 0.02, 1.615), bevel=0.012, group_name="Head", vgroup_map=vgroups)
    # Swept sculpted hair crest & back hair
    add_beveled_part(bm, 6, (0.198, 0.232, 0.088), (0, -0.006, 1.762), rot_deg=(-10, 0, 0), bevel=0.022, group_name="Head", vgroup_map=vgroups)
    add_beveled_part(bm, 6, (0.12, 0.14, 0.055), (0.03, 0.065, 1.792), rot_deg=(-18, -12, 0), bevel=0.016, group_name="Head", vgroup_map=vgroups)
    add_beveled_part(bm, 6, (0.188, 0.115, 0.155), (0, -0.068, 1.665), bevel=0.02, group_name="Head", vgroup_map=vgroups)
    # High desert scarf collar
    add_beveled_part(bm, 1, (0.215, 0.215, 0.068), (0, 0, 1.522), bevel=0.016, group_name="Chest", vgroup_map=vgroups)

    # Arms (matching rest bone positions!)
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        # Pauldron attached snugly to UpperArm so it follows swings naturally without floating!
        add_beveled_part(bm, 3 if side == "L" else 1, (0.145, 0.145, 0.10), (sgn * 0.245, 0, 1.435), rot_deg=(0, sgn * 18, 0), bevel=0.018, group_name=f"UpperArm.{side}", vgroup_map=vgroups)
        # Upper Arm
        add_beveled_part(bm, 0, (0.28, 0.105, 0.105), (sgn * 0.33, 0, 1.405), rot_deg=(0, sgn * 10, 0), bevel=0.018, group_name=f"UpperArm.{side}", vgroup_map=vgroups)
        # Armored Vambrace Forearm
        add_beveled_part(bm, 3, (0.26, 0.095, 0.095), (sgn * 0.595, 0, 1.36), rot_deg=(0, sgn * 9, 0), bevel=0.015, group_name=f"Forearm.{side}", vgroup_map=vgroups)
        add_beveled_part(bm, 2, (0.06, 0.102, 0.102), (sgn * 0.53, 0, 1.37), rot_deg=(0, sgn * 9, 0), bevel=0.008, group_name=f"Forearm.{side}", vgroup_map=vgroups)
        # Gloved Hand (compact stylized fist/grip)
        add_beveled_part(bm, 2, (0.10, 0.08, 0.075), (sgn * 0.765, 0.0, 1.33), bevel=0.016, group_name=f"Hand.{side}", vgroup_map=vgroups)

    # Legs
    for side, sgn in (("R", 1.0), ("L", -1.0)):
        add_beveled_part(bm, 0, (0.15, 0.16, 0.44), (sgn * 0.11, 0.005, 0.72), taper_top=1.12, bevel=0.022, group_name=f"Thigh.{side}", vgroup_map=vgroups)
        add_beveled_part(bm, 3, (0.135, 0.14, 0.10), (sgn * 0.11, 0.05, 0.50), bevel=0.015, group_name=f"Shin.{side}", vgroup_map=vgroups)
        add_beveled_part(bm, 2, (0.125, 0.135, 0.41), (sgn * 0.11, -0.005, 0.295), taper_top=1.14, bevel=0.018, group_name=f"Shin.{side}", vgroup_map=vgroups)
        # Stylized armored boot
        add_beveled_part(bm, 2, (0.115, 0.25, 0.10), (sgn * 0.11, 0.065, 0.05), taper_top=0.88, bevel=0.016, group_name=f"Foot.{side}", vgroup_map=vgroups)
        add_beveled_part(bm, 4, (0.122, 0.06, 0.03), (sgn * 0.11, 0.155, 0.03), bevel=0.006, group_name=f"Foot.{side}", vgroup_map=vgroups)

    mesh_data = bpy.data.meshes.new("HeroExileMesh")
    bm.to_mesh(mesh_data)
    bm.free()
    for m in mats:
        mesh_data.materials.append(m)

    mesh_obj = bpy.data.objects.new("HeroExileMesh", mesh_data)
    bpy.context.scene.collection.objects.link(mesh_obj)

    # Create vertex groups and assign rigid weights by bone part
    created_groups = {}
    for gname, _ in vgroups:
        if gname not in created_groups:
            created_groups[gname] = mesh_obj.vertex_groups.new(name=gname)
    # Re-match by index safely: bmesh verts became mesh verts in insertion order
    idx = 0
    for gname, verts in vgroups:
        count = len(verts)
        created_groups[gname].add(list(range(idx, idx + count)), 1.0, 'REPLACE')
        idx += count

    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj
    return mesh_obj


# =====================================================================
# Analytic Pose & 2-Bone IK Solver (in Armature Object Space)
# =====================================================================
def quat_from_y_to(target_dir, up_hint=Vector((0, 0, 1))):
    """Returns rotation matrix whose local +Y points along target_dir and +Z aligns near up_hint."""
    y = target_dir.normalized()
    if abs(y.dot(up_hint.normalized())) > 0.98:
        up_hint = Vector((0, 1, 0)) if abs(y.z) > 0.9 else Vector((0, 0, 1))
    x = y.cross(up_hint).normalized()
    z = x.cross(y).normalized()
    m = Matrix((
        (x.x, y.x, z.x),
        (x.y, y.y, z.y),
        (x.z, y.z, z.z),
    ))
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
    """Exact 2-bone IK solver writing directly to pose bone matrices."""
    bpy.context.view_layer.update()
    upper = arm_obj.pose.bones[upper_name]
    lower = arm_obj.pose.bones[lower_name]
    root_pos = upper.matrix.translation.copy()
    L1 = upper.bone.length
    L2 = lower.bone.length

    to_t = target_pos - root_pos
    dist = max(0.05, min(to_t.length, (L1 + L2) * 0.996))
    dir_t = to_t.normalized()

    # Law of cosines for angle at shoulder/hip
    cos_a = max(-1.0, min(1.0, (L1 * L1 + dist * dist - L2 * L2) / (2.0 * L1 * dist)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))

    # Plane normal from target dir and pole hint
    pole_vec = pole_pos - root_pos
    pole_proj = pole_vec - dir_t * pole_vec.dot(dir_t)
    if pole_proj.length < 1e-4:
        pole_proj = Vector((0, -1, 0))
    pole_dir = pole_proj.normalized()

    mid_pos = root_pos + dir_t * (L1 * cos_a) + pole_dir * (L1 * sin_a)
    upper_dir = (mid_pos - root_pos).normalized()
    lower_dir = (target_pos - mid_pos).normalized()
    plane_normal = upper_dir.cross(lower_dir)
    if plane_normal.length < 1e-4:
        plane_normal = pole_dir.cross(dir_t)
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
    """
    Applies a full-body pose dictionary in Blender object space (+Y fwd, +X right, +Z up).
    Supports optional two-handed saber grip via 'saber': (hilt_pos, blade_dir, two_handed, pole_r, pole_l).
    """
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))

    hips_offset = Vector(spec.get("hips_pos", (0, 0, 0)))
    hips_rot = spec.get("hips_rot", (0, 0, 0))
    arm_obj.pose.bones["Hips"].location = hips_offset
    arm_obj.pose.bones["Hips"].rotation_quaternion = euler_quat(*hips_rot)
    # Note: bone local axes may be Y-up; apply world-aligned deltas via matrix for spine/chest/head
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

    arm_obj.pose.bones["Hips"].rotation_quaternion = Quaternion((1, 0, 0, 0))
    arm_obj.pose.bones["Hips"].location = Vector((0, 0, 0))
    bpy.context.view_layer.update()
    hp = arm_obj.pose.bones["Hips"]
    hm = hp.matrix.copy()
    base_t = hm.translation.copy()
    hm.translation = Vector((0, 0, 0))
    hm = euler_quat(*hips_rot).to_matrix().to_4x4() @ hm
    hm.translation = base_t + hips_offset
    hp.matrix = hm
    bpy.context.view_layer.update()

    if "spine_rot" in spec:
        rot_local_world("Spine", spec["spine_rot"])
    if "chest_rot" in spec:
        rot_local_world("Chest", spec["chest_rot"])
    if "neck_rot" in spec:
        rot_local_world("Neck", spec["neck_rot"])
    if "head_rot" in spec:
        rot_local_world("Head", spec["head_rot"])

    # Legs IK
    foot_r = Vector(spec.get("foot_r", (0.12, 0.0, 0.09)))
    foot_l = Vector(spec.get("foot_l", (-0.12, 0.0, 0.09)))
    knee_r = Vector(spec.get("knee_r", (0.15, 0.55, 0.52)))
    knee_l = Vector(spec.get("knee_l", (-0.15, 0.55, 0.52)))
    solve_two_bone_ik(arm_obj, "Thigh.R", "Shin.R", foot_r, knee_r)
    solve_two_bone_ik(arm_obj, "Thigh.L", "Shin.L", foot_l, knee_l)

    foot_r_dir = Vector(spec.get("foot_r_dir", (0, 1.0, -0.3)))
    foot_l_dir = Vector(spec.get("foot_l_dir", (0, 1.0, -0.3)))
    set_bone_world_dir(arm_obj, "Foot.R", foot_r_dir, Vector((0, 0, 1)))
    set_bone_world_dir(arm_obj, "Foot.L", foot_l_dir, Vector((0, 0, 1)))

    # Arms + Lightsaber grip solver!
    if "saber" in spec:
        saber = spec["saber"]
        hilt_pos = Vector(saber["hilt_pos"])
        blade_dir = Vector(saber["blade_dir"]).normalized()
        two_handed = saber.get("two_handed", True)
        pole_r = Vector(saber.get("pole_r", (0.65, -0.15, 1.10)))
        pole_l = Vector(saber.get("pole_l", (-0.62, 0.0, 1.08)))
        # Right hand holds upper hilt near emitter
        r_target = hilt_pos + blade_dir * 0.055
        solve_two_bone_ik(arm_obj, "UpperArm.R", "Forearm.R", r_target, pole_r)
        set_bone_world_dir(arm_obj, "Hand.R", blade_dir, Vector((0, 0, 1)))
        # WeaponSocket.R locked precisely along blade_dir from hilt center!
        ws = arm_obj.pose.bones["WeaponSocket.R"]
        bpy.context.view_layer.update()
        ws_q = quat_from_y_to(blade_dir, Vector((0, 0, 1)))
        ws_m = ws_q.to_matrix().to_4x4()
        ws_m.translation = hilt_pos
        ws.matrix = ws_m
        bpy.context.view_layer.update()

        if two_handed:
            l_target = hilt_pos - blade_dir * 0.115
            solve_two_bone_ik(arm_obj, "UpperArm.L", "Forearm.L", l_target, pole_l)
            set_bone_world_dir(arm_obj, "Hand.L", blade_dir, Vector((0, 0, 1)))
        else:
            l_target = Vector(spec.get("hand_l", (-0.34, 0.10, 1.05)))
            solve_two_bone_ik(arm_obj, "UpperArm.L", "Forearm.L", l_target, pole_l)
            hand_l_dir = Vector(spec.get("hand_l_dir", (-0.2, 0.9, -0.2)))
            set_bone_world_dir(arm_obj, "Hand.L", hand_l_dir, Vector((0, 0, 1)))
    else:
        hand_r = Vector(spec.get("hand_r", (0.28, 0.05, 0.94)))
        hand_l = Vector(spec.get("hand_l", (-0.28, 0.05, 0.94)))
        pole_r = Vector(spec.get("pole_r", (0.58, -0.25, 1.15)))
        pole_l = Vector(spec.get("pole_l", (-0.58, -0.25, 1.15)))
        solve_two_bone_ik(arm_obj, "UpperArm.R", "Forearm.R", hand_r, pole_r)
        solve_two_bone_ik(arm_obj, "UpperArm.L", "Forearm.L", hand_l, pole_l)
        r_dir = Vector(spec.get("hand_r_dir", (0.0, 0.6, -0.8)))
        l_dir = Vector(spec.get("hand_l_dir", (0.0, 0.6, -0.8)))
        set_bone_world_dir(arm_obj, "Hand.R", r_dir, Vector((0, 0, 1)))
        set_bone_world_dir(arm_obj, "Hand.L", l_dir, Vector((0, 0, 1)))
        ws = arm_obj.pose.bones["WeaponSocket.R"]
        bpy.context.view_layer.update()
        ws_dir = Vector(spec.get("weapon_dir", (0, 1, 0)))
        ws_m = quat_from_y_to(ws_dir, Vector((0, 0, 1))).to_matrix().to_4x4()
        ws_m.translation = hand_r + r_dir.normalized() * 0.03
        ws.matrix = ws_m
        bpy.context.view_layer.update()


def keyframe_action(arm_obj, name, keyframes, fps=30, smooth=True):
    """Creates an Action + pushes it onto its own muted NLA track so glTF exports every clip cleanly."""
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    if not arm_obj.animation_data:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    for frame, pose_spec in keyframes:
        bpy.context.scene.frame_set(frame)
        apply_pose(arm_obj, pose_spec)
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="location", frame=frame, group=pb.name)
            pb.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=pb.name)

    # Set interpolation in Blender 5.3 (supports both legacy fcurves and layered actions)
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
    end_frame = keyframes[-1][0]
    strip = track.strips.new(name, int(keyframes[0][0]), act)
    strip.action_frame_start = keyframes[0][0]
    strip.action_frame_end = end_frame
    arm_obj.animation_data.action = None
    return act


def build_all_animations(arm_obj):
    # Base stance coordinates (hero facing +Y, +X right, -X left)
    st_r_idle = (0.14, 0.04, 0.09)
    st_l_idle = (-0.14, 0.06, 0.09)

    # Combat fencing stance (left foot forward, right back, angled torso)
    cb_r = (0.20, -0.24, 0.09)
    cb_l = (-0.18, 0.24, 0.09)

    # 1. idle_unarmed (1.8s loop)
    keyframe_action(arm_obj, "idle_unarmed", [
        (0,  {"hips_pos": (0, 0, -0.01), "chest_rot": (2, 0, -6), "head_rot": (-1, 0, 6), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.29, 0.05, 0.93), "hand_l": (-0.29, 0.06, 0.93)}),
        (27, {"hips_pos": (0, 0, 0.015), "chest_rot": (-1, 0, -5), "head_rot": (2, 0, 5), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.31, 0.07, 0.96), "hand_l": (-0.31, 0.08, 0.96)}),
        (54, {"hips_pos": (0, 0, -0.01), "chest_rot": (2, 0, -6), "head_rot": (-1, 0, 6), "foot_r": st_r_idle, "foot_l": st_l_idle, "hand_r": (0.29, 0.05, 0.93), "hand_l": (-0.29, 0.06, 0.93)}),
    ])

    # 2. run_unarmed (0.64s loop)
    keyframe_action(arm_obj, "run_unarmed", [
        (0,  {"hips_pos": (0, 0, -0.03), "spine_rot": (8, 0, 12), "chest_rot": (8, 0, 12), "head_rot": (-10, 0, -18),
              "foot_r": (0.12, 0.42, 0.16), "foot_l": (-0.12, -0.38, 0.24), "knee_r": (0.13, 0.72, 0.56), "knee_l": (-0.13, 0.12, 0.45),
              "hand_r": (0.27, -0.22, 1.08), "hand_l": (-0.27, 0.34, 1.20), "hand_r_dir": (0, 0.7, -0.7), "hand_l_dir": (0, 0.8, 0.5)}),
        (10, {"hips_pos": (0, 0, -0.02), "spine_rot": (8, 0, -12), "chest_rot": (8, 0, -12), "head_rot": (-10, 0, 18),
              "foot_r": (0.12, -0.38, 0.24), "foot_l": (-0.12, 0.42, 0.16), "knee_r": (0.13, 0.12, 0.45), "knee_l": (-0.13, 0.72, 0.56),
              "hand_r": (0.27, 0.34, 1.20), "hand_l": (-0.27, -0.22, 1.08), "hand_r_dir": (0, 0.8, 0.5), "hand_l_dir": (0, 0.7, -0.7)}),
        (20, {"hips_pos": (0, 0, -0.03), "spine_rot": (8, 0, 12), "chest_rot": (8, 0, 12), "head_rot": (-10, 0, -18),
              "foot_r": (0.12, 0.42, 0.16), "foot_l": (-0.12, -0.38, 0.24), "knee_r": (0.13, 0.72, 0.56), "knee_l": (-0.13, 0.12, 0.45),
              "hand_r": (0.27, -0.22, 1.08), "hand_l": (-0.27, 0.34, 1.20), "hand_r_dir": (0, 0.7, -0.7), "hand_l_dir": (0, 0.8, 0.5)}),
    ])

    # 3. sprint (0.52s loop)
    keyframe_action(arm_obj, "sprint", [
        (0,  {"hips_pos": (0, 0.04, -0.05), "spine_rot": (14, 0, 15), "chest_rot": (14, 0, 15), "head_rot": (-22, 0, -24),
              "foot_r": (0.12, 0.52, 0.18), "foot_l": (-0.12, -0.48, 0.32),
              "hand_r": (0.28, -0.32, 1.12), "hand_l": (-0.28, 0.42, 1.25)}),
        (8,  {"hips_pos": (0, 0.04, -0.04), "spine_rot": (14, 0, -15), "chest_rot": (14, 0, -15), "head_rot": (-22, 0, 24),
              "foot_r": (0.12, -0.48, 0.32), "foot_l": (-0.12, 0.52, 0.18),
              "hand_r": (0.28, 0.42, 1.25), "hand_l": (-0.28, -0.32, 1.12)}),
        (16, {"hips_pos": (0, 0.04, -0.05), "spine_rot": (14, 0, 15), "chest_rot": (14, 0, 15), "head_rot": (-22, 0, -24),
              "foot_r": (0.12, 0.52, 0.18), "foot_l": (-0.12, -0.48, 0.32),
              "hand_r": (0.28, -0.32, 1.12), "hand_l": (-0.28, 0.42, 1.25)}),
    ])

    # 4. crouch_idle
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

    # 5. crouch_walk
    keyframe_action(arm_obj, "crouch_walk", [
        (0,  {"hips_pos": (0, -0.04, -0.30), "spine_rot": (16, 0, 8), "chest_rot": (12, 0, 8), "head_rot": (-24, 0, -14),
              "foot_r": (0.16, 0.30, 0.12), "foot_l": (-0.16, -0.25, 0.15), "knee_r": (0.18, 0.68, 0.44), "knee_l": (-0.18, 0.30, 0.40),
              "hand_r": (0.26, 0.18, 0.82), "hand_l": (-0.26, 0.34, 0.86)}),
        (12, {"hips_pos": (0, -0.04, -0.28), "spine_rot": (16, 0, -8), "chest_rot": (12, 0, -8), "head_rot": (-24, 0, 14),
              "foot_r": (0.16, -0.25, 0.15), "foot_l": (-0.16, 0.30, 0.12), "knee_r": (0.18, 0.30, 0.40), "knee_l": (-0.18, 0.68, 0.44),
              "hand_r": (0.26, 0.34, 0.86), "hand_l": (-0.26, 0.18, 0.82)}),
        (24, {"hips_pos": (0, -0.04, -0.30), "spine_rot": (16, 0, 8), "chest_rot": (12, 0, 8), "head_rot": (-24, 0, -14),
              "foot_r": (0.16, 0.30, 0.12), "foot_l": (-0.16, -0.25, 0.15), "knee_r": (0.18, 0.68, 0.44), "knee_l": (-0.18, 0.30, 0.40),
              "hand_r": (0.26, 0.18, 0.82), "hand_l": (-0.26, 0.34, 0.86)}),
    ])

    # 6. jump_start
    keyframe_action(arm_obj, "jump_start", [
        (0,  {"hips_pos": (0, 0, -0.18), "spine_rot": (14, 0, 0), "foot_r": (0.14, 0.05, 0.09), "foot_l": (-0.14, 0.05, 0.09),
              "hand_r": (0.30, -0.15, 0.90), "hand_l": (-0.30, -0.15, 0.90)}),
        (6,  {"hips_pos": (0, 0.04, 0.08), "spine_rot": (-6, 0, 0), "foot_r": (0.14, -0.10, 0.08), "foot_l": (-0.14, 0.24, 0.32),
              "hand_r": (0.36, 0.28, 1.56), "hand_l": (-0.36, 0.20, 1.48)}),
        (12, {"hips_pos": (0, 0.02, 0.04), "spine_rot": (-4, 0, 0), "foot_r": (0.14, -0.16, 0.16), "foot_l": (-0.14, 0.22, 0.38),
              "hand_r": (0.38, 0.20, 1.44), "hand_l": (-0.38, 0.16, 1.40)}),
    ])

    # 7. fall_loop
    keyframe_action(arm_obj, "fall_loop", [
        (0,  {"hips_pos": (0, 0, 0.0), "spine_rot": (6, 0, 0), "foot_r": (0.15, -0.14, 0.18), "foot_l": (-0.15, 0.20, 0.34),
              "hand_r": (0.48, 0.16, 1.48), "hand_l": (-0.48, 0.12, 1.44)}),
        (15, {"hips_pos": (0, 0, 0.02), "spine_rot": (8, 0, 0), "foot_r": (0.16, -0.18, 0.22), "foot_l": (-0.16, 0.24, 0.38),
              "hand_r": (0.52, 0.18, 1.52), "hand_l": (-0.52, 0.14, 1.48)}),
        (30, {"hips_pos": (0, 0, 0.0), "spine_rot": (6, 0, 0), "foot_r": (0.15, -0.14, 0.18), "foot_l": (-0.15, 0.20, 0.34),
              "hand_r": (0.48, 0.16, 1.48), "hand_l": (-0.48, 0.12, 1.44)}),
    ])

    # 8. double_jump_flip (stylized Jedi Force tucked aerial flip!)
    keyframe_action(arm_obj, "double_jump_flip", [
        (0,  {"hips_pos": (0, 0, 0.0), "hips_rot": (0, 0, 0), "foot_r": (0.14, 0.20, 0.42), "foot_l": (-0.14, 0.24, 0.46),
              "hand_r": (0.28, 0.30, 1.15), "hand_l": (-0.28, 0.30, 1.15)}),
        (5,  {"hips_pos": (0, 0, 0.06), "hips_rot": (120, 0, 0), "foot_r": (0.14, 0.25, 0.50), "foot_l": (-0.14, 0.25, 0.50),
              "hand_r": (0.24, 0.24, 1.02), "hand_l": (-0.24, 0.24, 1.02)}),
        (10, {"hips_pos": (0, 0, 0.08), "hips_rot": (240, 0, 0), "foot_r": (0.14, 0.20, 0.44), "foot_l": (-0.14, 0.22, 0.48),
              "hand_r": (0.28, 0.28, 1.12), "hand_l": (-0.28, 0.28, 1.12)}),
        (15, {"hips_pos": (0, 0, 0.0), "hips_rot": (358, 0, 0), "foot_r": (0.14, -0.10, 0.18), "foot_l": (-0.14, 0.22, 0.34),
              "hand_r": (0.42, 0.20, 1.38), "hand_l": (-0.42, 0.18, 1.38)}),
    ])

    # 9. dodge_roll (tucked forward combat roll)
    keyframe_action(arm_obj, "dodge_roll", [
        (0,  {"hips_pos": (0, 0.05, -0.25), "hips_rot": (35, 0, 0), "spine_rot": (22, 0, 0),
              "foot_r": (0.14, 0.12, 0.12), "foot_l": (-0.14, 0.18, 0.18), "hand_r": (0.22, 0.38, 0.85), "hand_l": (-0.22, 0.38, 0.85)}),
        (5,  {"hips_pos": (0, 0.0, -0.35), "hips_rot": (165, 0, 0), "spine_rot": (25, 0, 0),
              "foot_r": (0.14, 0.18, 0.40), "foot_l": (-0.14, 0.18, 0.40), "hand_r": (0.20, 0.22, 1.00), "hand_l": (-0.20, 0.22, 1.00)}),
        (10, {"hips_pos": (0, 0.0, -0.32), "hips_rot": (290, 0, 0), "spine_rot": (20, 0, 0),
              "foot_r": (0.16, 0.22, 0.28), "foot_l": (-0.16, 0.22, 0.28), "hand_r": (0.24, 0.30, 0.96), "hand_l": (-0.24, 0.30, 0.96)}),
        (14, {"hips_pos": (0, 0.0, -0.05), "hips_rot": (358, 0, 0), "spine_rot": (4, 0, 0),
              "foot_r": cb_r, "foot_l": cb_l, "hand_r": (0.28, 0.18, 1.08), "hand_l": (-0.26, 0.18, 1.06)}),
    ])

    # 10. jetpack_hover
    keyframe_action(arm_obj, "jetpack_hover", [
        (0,  {"hips_pos": (0, -0.03, 0.0), "spine_rot": (14, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-20, 0, 0),
              "foot_r": (0.14, -0.18, 0.16), "foot_l": (-0.14, 0.02, 0.26), "hand_r": (0.36, 0.18, 1.24), "hand_l": (-0.36, 0.18, 1.24)}),
        (15, {"hips_pos": (0, -0.03, 0.02), "spine_rot": (16, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-22, 0, 0),
              "foot_r": (0.14, -0.22, 0.20), "foot_l": (-0.14, 0.06, 0.30), "hand_r": (0.38, 0.20, 1.26), "hand_l": (-0.38, 0.20, 1.26)}),
        (30, {"hips_pos": (0, -0.03, 0.0), "spine_rot": (14, 0, 0), "chest_rot": (8, 0, 0), "head_rot": (-20, 0, 0),
              "foot_r": (0.14, -0.18, 0.16), "foot_l": (-0.14, 0.02, 0.26), "hand_r": (0.36, 0.18, 1.24), "hand_l": (-0.36, 0.18, 1.24)}),
    ])

    # =========================================================================
    # FLAGSHIP LIGHTSABER ANIMATIONS (Extra Two-Handed Craft!)
    # =========================================================================
    # 11. saber_ignite (0.40s — draw hilt from right hip up into proud guard!)
    keyframe_action(arm_obj, "saber_ignite", [
        (0,  {"hips_pos": (0, 0, -0.04), "chest_rot": (4, 0, -18), "head_rot": (-2, 0, 18), "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.28, 0.06, 0.94), "blade_dir": (0.32, 0.85, 0.42), "two_handed": False}}),
        (5,  {"hips_pos": (0, 0, -0.06), "chest_rot": (8, 0, -28), "head_rot": (-4, 0, 26), "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.22, 0.32, 1.12), "blade_dir": (-0.35, 0.72, 0.58), "two_handed": True}}),
        (12, {"hips_pos": (0, 0, -0.05), "chest_rot": (6, 0, -32), "head_rot": (-4, 0, 30), "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])

    # 12. saber_idle_hold (1.60s loop — iconic Clone Wars Soresu/Djem So two-handed guard!)
    keyframe_action(arm_obj, "saber_idle_hold", [
        (0,  {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30),
              "foot_r": cb_r, "foot_l": cb_l, "knee_r": (0.22, 0.30, 0.48), "knee_l": (-0.18, 0.72, 0.48),
              "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
        (24, {"hips_pos": (0, 0, -0.025), "spine_rot": (4, 0, -16), "chest_rot": (4, 0, -13), "head_rot": (-6, 0, 28),
              "foot_r": cb_r, "foot_l": cb_l, "knee_r": (0.22, 0.30, 0.49), "knee_l": (-0.18, 0.72, 0.49),
              "saber": {"hilt_pos": (0.15, 0.38, 1.19), "blade_dir": (-0.40, 0.57, 0.72), "two_handed": True}}),
        (48, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30),
              "foot_r": cb_r, "foot_l": cb_l, "knee_r": (0.22, 0.30, 0.48), "knee_l": (-0.18, 0.72, 0.48),
              "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])

    # 13. saber_run_hold (0.64s loop — dramatic Clone Wars swept-back trailing saber run!)
    keyframe_action(arm_obj, "saber_run_hold", [
        (0,  {"hips_pos": (0, 0, -0.04), "spine_rot": (12, 0, 14), "chest_rot": (12, 0, 10), "head_rot": (-18, 0, -22),
              "foot_r": (0.12, 0.42, 0.16), "foot_l": (-0.12, -0.38, 0.24),
              "saber": {"hilt_pos": (0.34, -0.10, 1.06), "blade_dir": (0.48, -0.78, 0.38), "two_handed": False},
              "hand_l": (-0.30, 0.32, 1.18)}),
        (10, {"hips_pos": (0, 0, -0.02), "spine_rot": (12, 0, 6), "chest_rot": (12, 0, 4), "head_rot": (-18, 0, -10),
              "foot_r": (0.12, -0.38, 0.24), "foot_l": (-0.12, 0.42, 0.16),
              "saber": {"hilt_pos": (0.36, -0.14, 1.09), "blade_dir": (0.50, -0.75, 0.42), "two_handed": False},
              "hand_l": (-0.30, -0.16, 1.08)}),
        (20, {"hips_pos": (0, 0, -0.04), "spine_rot": (12, 0, 14), "chest_rot": (12, 0, 10), "head_rot": (-18, 0, -22),
              "foot_r": (0.12, 0.42, 0.16), "foot_l": (-0.12, -0.38, 0.24),
              "saber": {"hilt_pos": (0.34, -0.10, 1.06), "blade_dir": (0.48, -0.78, 0.38), "two_handed": False},
              "hand_l": (-0.30, 0.32, 1.18)}),
    ])

    # 14. saber_swing_1 (0.50s — Forehand Right-High -> Left-Low diagonal slash!)
    keyframe_action(arm_obj, "saber_swing_1", [
        # Start guard
        (0,  {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30),
              "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
        # Coil back right-high (anticipation!)
        (4,  {"hips_pos": (0, -0.06, -0.06), "spine_rot": (-6, 0, -34), "chest_rot": (-10, 0, -28), "head_rot": (10, 0, 56),
              "foot_r": (0.24, -0.28, 0.09), "foot_l": (-0.18, 0.26, 0.09),
              "saber": {"hilt_pos": (0.36, -0.02, 1.56), "blade_dir": (0.55, -0.22, 0.80), "two_handed": True}}),
        # Explosive mid-slash straight across front!
        (8,  {"hips_pos": (0, 0.08, -0.09), "spine_rot": (14, 0, 8), "chest_rot": (12, 0, 12), "head_rot": (-20, 0, -18),
              "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.22, 0.36, 0.09),
              "saber": {"hilt_pos": (0.04, 0.48, 1.24), "blade_dir": (-0.22, 0.94, 0.14), "two_handed": True}}),
        # Crisp left-low follow-through (feeds cleanly into saber_swing_2!)
        (11, {"hips_pos": (0, 0.10, -0.11), "spine_rot": (18, 0, 28), "chest_rot": (14, 0, 28), "head_rot": (-24, 0, -52),
              "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.38, 0.09),
              "saber": {"hilt_pos": (-0.30, 0.26, 0.98), "blade_dir": (-0.72, 0.45, -0.52), "two_handed": True}}),
        # Settle slightly
        (15, {"hips_pos": (0, 0.06, -0.09), "spine_rot": (12, 0, 22), "chest_rot": (10, 0, 22), "head_rot": (-16, 0, -40),
              "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.36, 0.09),
              "saber": {"hilt_pos": (-0.26, 0.28, 1.00), "blade_dir": (-0.68, 0.50, -0.44), "two_handed": True}}),
    ])

    # 15. saber_swing_2 (0.50s — Backhand Left-Low -> Right-High rising slash!)
    keyframe_action(arm_obj, "saber_swing_2", [
        # Start from swing_1 follow-through
        (0,  {"hips_pos": (0, 0.06, -0.09), "spine_rot": (12, 0, 22), "chest_rot": (10, 0, 22), "head_rot": (-16, 0, -40),
              "foot_r": (0.22, -0.18, 0.09), "foot_l": (-0.24, 0.36, 0.09),
              "saber": {"hilt_pos": (-0.26, 0.28, 1.00), "blade_dir": (-0.68, 0.50, -0.44), "two_handed": True}}),
        # Deep left coil
        (4,  {"hips_pos": (0, -0.02, -0.12), "spine_rot": (16, 0, 34), "chest_rot": (14, 0, 32), "head_rot": (-20, 0, -60),
              "foot_r": (0.22, -0.22, 0.09), "foot_l": (-0.24, 0.34, 0.09),
              "saber": {"hilt_pos": (-0.38, 0.06, 0.90), "blade_dir": (-0.82, -0.15, -0.55), "two_handed": True}}),
        # Rising whip arc across body
        (8,  {"hips_pos": (0, 0.10, -0.05), "spine_rot": (4, 0, -8), "chest_rot": (2, 0, -10), "head_rot": (-4, 0, 18),
              "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09),
              "saber": {"hilt_pos": (0.08, 0.48, 1.28), "blade_dir": (0.48, 0.80, 0.36), "two_handed": True}}),
        # Right-high follow-through
        (11, {"hips_pos": (0, 0.12, -0.02), "spine_rot": (-8, 0, -32), "chest_rot": (-8, 0, -28), "head_rot": (12, 0, 56),
              "foot_r": (0.22, 0.28, 0.09), "foot_l": (-0.20, -0.18, 0.09),
              "saber": {"hilt_pos": (0.34, 0.22, 1.54), "blade_dir": (0.64, 0.30, 0.70), "two_handed": True}}),
        (15, {"hips_pos": (0, 0.08, -0.04), "spine_rot": (-4, 0, -24), "chest_rot": (-4, 0, -20), "head_rot": (8, 0, 40),
              "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09),
              "saber": {"hilt_pos": (0.30, 0.24, 1.48), "blade_dir": (0.58, 0.38, 0.70), "two_handed": True}}),
    ])

    # 16. saber_swing_3 (0.68s — Heavy overhead power cleave finisher!)
    keyframe_action(arm_obj, "saber_swing_3", [
        (0,  {"hips_pos": (0, 0.04, -0.04), "spine_rot": (-4, 0, -22), "chest_rot": (-4, 0, -18), "head_rot": (8, 0, 38),
              "foot_r": (0.22, 0.24, 0.09), "foot_l": (-0.20, -0.16, 0.09),
              "saber": {"hilt_pos": (0.30, 0.24, 1.48), "blade_dir": (0.58, 0.38, 0.70), "two_handed": True}}),
        # High overhead chamber behind crown
        (6,  {"hips_pos": (0, -0.08, 0.02), "spine_rot": (-18, 0, 0), "chest_rot": (-18, 0, 0), "head_rot": (24, 0, 0),
              "foot_r": (0.20, -0.22, 0.09), "foot_l": (-0.20, 0.22, 0.09),
              "saber": {"hilt_pos": (0.0, 0.04, 1.88), "blade_dir": (0.0, -0.68, 0.73), "two_handed": True}}),
        # Heavy downward cleave impact!
        (11, {"hips_pos": (0, 0.14, -0.16), "spine_rot": (28, 0, 8), "chest_rot": (20, 0, 8), "head_rot": (-38, 0, -14),
              "foot_r": (0.22, -0.26, 0.09), "foot_l": (-0.22, 0.42, 0.09),
              "saber": {"hilt_pos": (0.02, 0.50, 0.96), "blade_dir": (-0.12, 0.92, -0.36), "two_handed": True}}),
        # Grounded low finish hold
        (15, {"hips_pos": (0, 0.14, -0.18), "spine_rot": (30, 0, 12), "chest_rot": (20, 0, 12), "head_rot": (-40, 0, -20),
              "foot_r": (0.22, -0.26, 0.09), "foot_l": (-0.22, 0.42, 0.09),
              "saber": {"hilt_pos": (-0.06, 0.46, 0.82), "blade_dir": (-0.24, 0.72, -0.65), "two_handed": True}}),
        # Recover back to two-handed guard
        (21, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30),
              "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])

    # 17. saber_block_idle (1.0s loop — tight defensive guard across upper chest!)
    keyframe_action(arm_obj, "saber_block_idle", [
        (0,  {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
              "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (15, {"hips_pos": (0, -0.02, -0.075), "spine_rot": (8, 0, -9), "chest_rot": (7, 0, -8), "head_rot": (-12, 0, 17),
              "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.16, 0.40, 1.30), "blade_dir": (-0.68, 0.26, 0.68), "two_handed": True}}),
        (30, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
              "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])

    # 18. saber_deflect_high_left (0.28s — snappy upper-left blaster parry!)
    keyframe_action(arm_obj, "saber_deflect_high_left", [
        (0, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (2, {"hips_pos": (0, -0.06, -0.10), "spine_rot": (-2, 0, 18), "chest_rot": (-4, 0, 16), "head_rot": (4, 0, -28),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (-0.22, 0.44, 1.54), "blade_dir": (-0.52, 0.35, 0.78), "two_handed": True}}),
        (8, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])

    # 19. saber_deflect_high_right (0.28s — snappy upper-right blaster parry!)
    keyframe_action(arm_obj, "saber_deflect_high_right", [
        (0, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (2, {"hips_pos": (0, -0.06, -0.10), "spine_rot": (-4, 0, -24), "chest_rot": (-4, 0, -20), "head_rot": (6, 0, 38),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.26, 0.44, 1.50), "blade_dir": (0.58, 0.30, 0.76), "two_handed": True}}),
        (8, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])

    # 20. saber_deflect_low (0.28s — low sweeping deflection snap!)
    keyframe_action(arm_obj, "saber_deflect_low", [
        (0, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
        (2, {"hips_pos": (0, -0.05, -0.15), "spine_rot": (16, 0, 6), "chest_rot": (12, 0, 8), "head_rot": (-22, 0, -12),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.10, 0.44, 1.00), "blade_dir": (-0.55, 0.40, -0.73), "two_handed": True}}),
        (8, {"hips_pos": (0, -0.02, -0.09), "spine_rot": (10, 0, -10), "chest_rot": (8, 0, -8), "head_rot": (-14, 0, 18),
             "foot_r": cb_r, "foot_l": cb_l,
             "saber": {"hilt_pos": (0.16, 0.38, 1.28), "blade_dir": (-0.70, 0.25, 0.67), "two_handed": True}}),
    ])

    # =========================================================================
    # BLASTER & FORCE POWERS
    # =========================================================================
    # 21. blaster_idle_aim
    keyframe_action(arm_obj, "blaster_idle_aim", [
        (0,  {"hips_pos": (0, 0, -0.04), "spine_rot": (4, 0, -16), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28),
              "foot_r": cb_r, "foot_l": cb_l,
              "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26),
              "hand_r_dir": (0, 1.0, 0.02), "hand_l_dir": (0.3, 0.9, 0.1), "weapon_dir": (0, 1, 0)}),
        (20, {"hips_pos": (0, 0, -0.025), "spine_rot": (3, 0, -15), "chest_rot": (3, 0, -13), "head_rot": (-5, 0, 26),
              "foot_r": cb_r, "foot_l": cb_l,
              "hand_r": (0.18, 0.57, 1.34), "hand_l": (0.08, 0.49, 1.28),
              "hand_r_dir": (0, 1.0, 0.02), "hand_l_dir": (0.3, 0.9, 0.1), "weapon_dir": (0, 1, 0)}),
        (40, {"hips_pos": (0, 0, -0.04), "spine_rot": (4, 0, -16), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28),
              "foot_r": cb_r, "foot_l": cb_l,
              "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26),
              "hand_r_dir": (0, 1.0, 0.02), "hand_l_dir": (0.3, 0.9, 0.1), "weapon_dir": (0, 1, 0)}),
    ])

    # 22. blaster_fire_recoil
    keyframe_action(arm_obj, "blaster_fire_recoil", [
        (0, {"hips_pos": (0, 0, -0.04), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l,
             "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26), "hand_r_dir": (0, 1, 0.02), "weapon_dir": (0, 1, 0)}),
        (2, {"hips_pos": (0, -0.02, -0.04), "chest_rot": (-3, 0, -18), "head_rot": (2, 0, 32), "foot_r": cb_r, "foot_l": cb_l,
             "hand_r": (0.18, 0.50, 1.40), "hand_l": (0.08, 0.44, 1.32), "hand_r_dir": (0, 0.92, 0.38), "weapon_dir": (0, 0.92, 0.38)}),
        (8, {"hips_pos": (0, 0, -0.04), "chest_rot": (4, 0, -14), "head_rot": (-6, 0, 28), "foot_r": cb_r, "foot_l": cb_l,
             "hand_r": (0.18, 0.56, 1.32), "hand_l": (0.08, 0.48, 1.26), "hand_r_dir": (0, 1, 0.02), "weapon_dir": (0, 1, 0)}),
    ])

    # 23. force_push (0.50s — heroic open-palm left thrust while right sweeps saber back!)
    keyframe_action(arm_obj, "force_push", [
        (0,  {"hips_pos": (0, -0.04, -0.05), "spine_rot": (4, 0, -18), "chest_rot": (2, 0, -24), "head_rot": (-4, 0, 38),
              "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.28, 0.04, 1.06), "blade_dir": (0.52, -0.68, 0.52), "two_handed": False},
              "hand_l": (-0.28, 0.06, 1.32), "hand_l_dir": (0, 0.8, 0.2)}),
        (4,  {"hips_pos": (0, 0.09, -0.09), "spine_rot": (16, 0, 18), "chest_rot": (14, 0, 22), "head_rot": (-22, 0, -34),
              "foot_r": (0.22, -0.26, 0.09), "foot_l": (-0.20, 0.34, 0.09),
              "saber": {"hilt_pos": (0.38, -0.14, 1.12), "blade_dir": (0.58, -0.74, 0.34), "two_handed": False},
              "hand_l": (-0.06, 0.62, 1.34), "hand_l_dir": (0, 1.0, 0.08)}),
        (10, {"hips_pos": (0, 0.06, -0.08), "spine_rot": (12, 0, 14), "chest_rot": (10, 0, 18), "head_rot": (-18, 0, -28),
              "foot_r": (0.22, -0.24, 0.09), "foot_l": (-0.20, 0.30, 0.09),
              "saber": {"hilt_pos": (0.34, -0.10, 1.10), "blade_dir": (0.52, -0.72, 0.45), "two_handed": False},
              "hand_l": (-0.08, 0.56, 1.32), "hand_l_dir": (0, 1.0, 0.05)}),
        (15, {"hips_pos": (0, 0, -0.05), "spine_rot": (6, 0, -18), "chest_rot": (6, 0, -14), "head_rot": (-8, 0, 30),
              "foot_r": cb_r, "foot_l": cb_l,
              "saber": {"hilt_pos": (0.14, 0.36, 1.15), "blade_dir": (-0.42, 0.58, 0.69), "two_handed": True}}),
    ])


def render_pose_check(arm_obj, pose_name, frame, out_name):
    # Create temporary studio lighting & proxy lightsaber blade to visually verify grip!
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 960
    scene.render.resolution_y = 640
    scene.render.image_settings.file_format = 'PNG'

    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.36, 0.25, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 1.2

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector((1.75, 3.15, 1.32))
    direction = Vector((0.0, 0.08, 0.96)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam_obj

    sun_data = bpy.data.lights.new("Sun", type='SUN')
    sun_data.energy = 3.5
    sun_data.color = (1.0, 0.86, 0.68)
    sun_obj = bpy.data.objects.new("Sun", sun_data)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(52), 0, math.radians(-35))

    # Ground disc for silhouette contrast
    bpy.ops.mesh.primitive_cylinder_add(radius=2.2, depth=0.04, location=(0, 0, -0.02))
    floor = bpy.context.active_object
    floor.data.materials.append(make_mat("Floor", (0.58, 0.43, 0.30, 1.0), 0.9))

    # Proxy hilt + glowing blade attached to WeaponSocket.R
    bpy.ops.mesh.primitive_cylinder_add(radius=0.018, depth=0.28, location=(0, 0, 0))
    hilt = bpy.context.active_object
    hilt.name = "_PreviewHilt"
    hilt.data.materials.append(make_mat("HiltMetal", (0.7, 0.72, 0.76, 1.0), 0.3, 0.9))

    bpy.ops.mesh.primitive_cylinder_add(radius=0.014, depth=0.96, location=(0, 0, 0.62))
    blade = bpy.context.active_object
    blade.name = "_PreviewBlade"
    blade.data.materials.append(make_mat("BladeBlue", (0.75, 0.95, 1.0, 1.0), 0.1, 0.0, ((0.2, 0.72, 1.0, 1.0), 8.0)))

    # Set active action temporarily for pose render
    act = bpy.data.actions.get(pose_name)
    arm_obj.animation_data.action = act
    scene.frame_set(frame)
    bpy.context.view_layer.update()

    ws = arm_obj.pose.bones["WeaponSocket.R"]
    ws_m = arm_obj.matrix_world @ ws.matrix
    # Cylinder local +Z should align to bone +Y!
    hilt_m = ws_m @ Matrix.Rotation(math.radians(-90), 4, 'X')
    hilt.matrix_world = hilt_m
    blade.matrix_world = hilt_m @ Matrix.Translation(Vector((0, 0, 0.62)))

    out_path = os.path.join(RENDER_DIR, out_name)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)

    # Clean up preview objects & clear active action before export
    arm_obj.animation_data.action = None
    for o in (cam_obj, sun_obj, floor, hilt, blade):
        bpy.data.objects.remove(o, do_unlink=True)
    return out_path


def main():
    clear_scene()
    bpy.context.scene.render.fps = 30
    arm_obj = build_armature()
    mesh_obj = build_hero_mesh(arm_obj)
    build_all_animations(arm_obj)

    # Select only hero armature & mesh for glTF export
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
    )

    p1 = render_pose_check(arm_obj, "saber_idle_hold", 0, "hero_saber_idle.png")
    p2 = render_pose_check(arm_obj, "saber_swing_1", 8, "hero_saber_swing1.png")
    p3 = render_pose_check(arm_obj, "saber_deflect_high_left", 2, "hero_saber_deflect.png")

    result = {
        "glb": OUT_GLB,
        "size_bytes": os.path.getsize(OUT_GLB),
        "actions": [a.name for a in bpy.data.actions],
        "renders": [p1, p2, p3],
    }
    print("HERO_EXPORT_OK", result)
    return result


result = main()
