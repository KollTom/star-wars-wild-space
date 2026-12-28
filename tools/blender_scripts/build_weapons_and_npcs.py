"""
Blender 5.3 script: Build stylized Clone Wars / Used Future weapons & NPCs:
  - assets/models/weapons/lightsaber_hilt.glb (origin at palm grip, emitter along +Y)
  - assets/models/weapons/blaster_frontier.glb (origin at grip, barrel along +Y)
  - assets/models/characters/npc_frontier.glb (rigged citizen/raider, 7 NLA actions)
  - assets/models/characters/droid_gonk.glb (rigged utility droid, idle + walk)
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
WEAP_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
CHAR_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
os.makedirs(WEAP_DIR, exist_ok=True)
os.makedirs(CHAR_DIR, exist_ok=True)


def clear_scene():
    for col_name in ("objects", "collections", "meshes", "armatures", "materials", "actions", "lights", "cameras"):
        col = getattr(bpy.data, col_name)
        for item in list(col):
            col.remove(item)


def make_mat(name, rgba, roughness=0.55, metallic=0.0, emission=None):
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


def add_cyl(bm, mat_idx, radius, depth, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=12, r2=None, group_name=None, vgroups=None):
    temp = bmesh.new()
    if r2 is None:
        r2 = radius
    bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=r2, depth=depth)
    rot_m = Matrix.Identity(4)
    if rot_deg[0]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ rot_m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    new_verts = list(vm.values())
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    temp.free()
    if group_name and vgroups is not None:
        vgroups.append((group_name, new_verts))


def add_box(bm, mat_idx, size, center=(0, 0, 0), rot_deg=(0, 0, 0), bevel=0.008, taper_top=1.0, group_name=None, vgroups=None):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        zt = v.co.z + 0.5
        v.co.x *= sx * (1.0 + (taper_top - 1.0) * zt)
        v.co.y *= sy
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
    rot_m = Matrix.Identity(4)
    if rot_deg[0]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ rot_m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    new_verts = list(vm.values())
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    temp.free()
    if group_name and vgroups is not None:
        vgroups.append((group_name, new_verts))


def export_selected(path, anims=False):
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_animations=anims,
        export_nla_strips=anims,
        export_animation_mode='NLA_TRACKS' if anims else 'ACTIONS',
        export_bake_animation=anims,
        export_anim_single_armature=anims,
        export_apply=not anims,
        export_materials='EXPORT',
    )


def build_lightsaber_hilt():
    clear_scene()
    m_beskar = make_mat("BeskarSteel", (0.58, 0.60, 0.64, 1.0), 0.28, 0.92)
    m_dark = make_mat("AnodizedGrip", (0.11, 0.11, 0.12, 1.0), 0.58, 0.35)
    m_brass = make_mat("OxidizedBrass", (0.72, 0.52, 0.24, 1.0), 0.32, 0.85)
    m_leather = make_mat("WrappedLeather", (0.24, 0.14, 0.08, 1.0), 0.78, 0.0)
    m_kyber = make_mat("KyberVent", (0.22, 0.78, 1.0, 1.0), 0.1, 0.0, ((0.2, 0.78, 1.0, 1.0), 4.5))
    mats = [m_beskar, m_dark, m_brass, m_leather, m_kyber]

    bm = bmesh.new()
    # Oriented along +Y (emitter at +0.16, pommel at -0.16)
    add_cyl(bm, 0, 0.019, 0.29, (0, 0, 0), (90, 0, 0), segs=12)
    # Leather-wrapped ribbed lower grip
    add_cyl(bm, 3, 0.0215, 0.11, (0, -0.055, 0), (90, 0, 0), segs=12)
    for k in range(6):
        ang = k * 60.0
        rad = math.radians(ang)
        add_box(bm, 1, (0.006, 0.105, 0.007), (math.sin(rad) * 0.022, -0.055, math.cos(rad) * 0.022), (0, ang, 0), bevel=0.001)
    # Heavy pommel cap & D-ring bracket
    add_cyl(bm, 2, 0.0235, 0.028, (0, -0.145, 0), (90, 0, 0), segs=8)
    add_cyl(bm, 0, 0.016, 0.018, (0, -0.162, 0), (90, 0, 0), segs=8)
    # Brass thin-neck choke & emitter shroud (classic Luke/Obi-Wan silhouette!)
    add_cyl(bm, 2, 0.0145, 0.042, (0, 0.095, 0), (90, 0, 0), segs=12)
    add_cyl(bm, 0, 0.028, 0.032, (0, 0.135, 0), (90, 0, 0), segs=12, r2=0.032)
    add_cyl(bm, 1, 0.023, 0.020, (0, 0.152, 0), (90, 0, 0), segs=12)
    # Diagonal emitter shroud fins
    add_box(bm, 0, (0.056, 0.046, 0.012), (0, 0.148, 0.024), (16, 0, 0), bevel=0.002)
    # Control activation box + kyber glow indicator
    add_box(bm, 2, (0.018, 0.068, 0.020), (0, 0.028, 0.024), (0, 0, 0), bevel=0.002)
    add_box(bm, 4, (0.008, 0.026, 0.005), (0, 0.036, 0.035), (0, 0, 0), bevel=0.001)
    # Subtle side brass emitter collar rings
    for y_pos in (0.065, 0.002, -0.118):
        add_cyl(bm, 2, 0.023, 0.010, (0, y_pos, 0), (90, 0, 0), segs=12)

    me = bpy.data.meshes.new("LightsaberHilt")
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    obj = bpy.data.objects.new("LightsaberHilt", me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    out = os.path.join(WEAP_DIR, "lightsaber_hilt.glb")
    export_selected(out, False)
    return out


def build_blaster_frontier():
    clear_scene()
    m_gunmetal = make_mat("GunmetalDark", (0.20, 0.21, 0.23, 1.0), 0.36, 0.85)
    m_steel = make_mat("BrushedSteel", (0.50, 0.52, 0.56, 1.0), 0.34, 0.88)
    m_wood = make_mat("WornWood", (0.34, 0.19, 0.10, 1.0), 0.72, 0.0)
    m_brass = make_mat("BrassClip", (0.68, 0.50, 0.25, 1.0), 0.38, 0.80)
    m_lens = make_mat("ScopeLens", (0.24, 0.74, 0.96, 1.0), 0.15, 0.0, ((0.2, 0.7, 0.95, 1.0), 2.0))
    mats = [m_gunmetal, m_steel, m_wood, m_brass, m_lens]

    bm = bmesh.new()
    # DL-44 inspired heavy frontier blaster, grip at origin, muzzle at +Y=0.33
    add_box(bm, 2, (0.036, 0.055, 0.125), (0, -0.015, -0.045), (18, 0, 0), bevel=0.006)
    add_box(bm, 0, (0.044, 0.165, 0.068), (0, 0.055, 0.025), (0, 0, 0), bevel=0.006)
    # Ribbed heavy barrel + flash cone
    add_cyl(bm, 0, 0.017, 0.19, (0, 0.205, 0.034), (90, 0, 0), segs=10)
    add_cyl(bm, 1, 0.022, 0.048, (0, 0.305, 0.034), (90, 0, 0), segs=10, r2=0.032)
    # Side cooling fins & brass magazine pack
    add_box(bm, 1, (0.056, 0.045, 0.040), (0, 0.115, 0.012), (0, 0, 0), bevel=0.004)
    add_box(bm, 3, (0.018, 0.062, 0.028), (0.028, 0.055, 0.026), (0, 0, 0), bevel=0.003)
    # Offset vintage optic scope
    add_cyl(bm, 0, 0.016, 0.145, (-0.032, 0.088, 0.078), (90, 0, 0), segs=10)
    add_cyl(bm, 4, 0.012, 0.010, (-0.032, 0.160, 0.078), (90, 0, 0), segs=10)
    add_box(bm, 1, (0.026, 0.016, 0.034), (-0.022, 0.085, 0.056), (0, 0, 0), bevel=0.002)

    me = bpy.data.meshes.new("BlasterFrontier")
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    obj = bpy.data.objects.new("BlasterFrontier", me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    out = os.path.join(WEAP_DIR, "blaster_frontier.glb")
    export_selected(out, False)
    return out


def euler_q(rx=0, ry=0, rz=0):
    return (
        Matrix.Rotation(math.radians(rz), 3, 'Z')
        @ Matrix.Rotation(math.radians(ry), 3, 'Y')
        @ Matrix.Rotation(math.radians(rx), 3, 'X')
    ).to_quaternion()


def add_nla_action(arm_obj, name, keys):
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    if not arm_obj.animation_data:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act
    for frame, bone_map in keys:
        bpy.context.scene.frame_set(frame)
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
            pb.location = Vector((0, 0, 0))
        for bname, vals in bone_map.items():
            pb = arm_obj.pose.bones[bname]
            if "loc" in vals:
                pb.location = Vector(vals["loc"])
            if "rot" in vals:
                pb.rotation_quaternion = euler_q(*vals["rot"])
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert("location", frame=frame, group=pb.name)
            pb.keyframe_insert("rotation_quaternion", frame=frame, group=pb.name)
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(keys[0][0]), act)
    strip.action_frame_start = keys[0][0]
    strip.action_frame_end = keys[-1][0]
    arm_obj.animation_data.action = None


def build_npc_frontier():
    clear_scene()
    arm_data = bpy.data.armatures.new("NpcArmature")
    arm_obj = bpy.data.objects.new("NpcArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    def ab(n, h, t, p=None):
        b = eb.new(n); b.head = Vector(h); b.tail = Vector(t)
        if p: b.parent = eb[p]

    ab("Root", (0, 0, 0), (0, 0.2, 0))
    ab("Hips", (0, 0, 0.94), (0, 0, 1.10), "Root")
    ab("Chest", (0, 0, 1.10), (0, 0, 1.48), "Hips")
    ab("Head", (0, 0, 1.48), (0, 0, 1.78), "Chest")
    ab("Arm.R", (0.22, 0, 1.40), (0.30, 0, 0.94), "Chest")
    ab("Arm.L", (-0.22, 0, 1.40), (-0.30, 0, 0.94), "Chest")
    ab("Leg.R", (0.11, 0, 0.94), (0.11, 0, 0.08), "Hips")
    ab("Leg.L", (-0.11, 0, 0.94), (-0.11, 0, 0.08), "Hips")
    bpy.ops.object.mode_set(mode='OBJECT')

    m_coat = make_mat("NpcCoat", (0.48, 0.36, 0.26, 1.0), 0.85)
    m_vest = make_mat("NpcVest", (0.30, 0.20, 0.16, 1.0), 0.78)
    m_dark = make_mat("NpcDark", (0.16, 0.14, 0.14, 1.0), 0.72)
    m_skin = make_mat("NpcSkin", (0.58, 0.44, 0.34, 1.0), 0.70)
    m_visor = make_mat("NpcVisor", (0.95, 0.38, 0.18, 1.0), 0.25, 0.0, ((0.95, 0.30, 0.12, 1.0), 2.5))
    mats = [m_coat, m_vest, m_dark, m_skin, m_visor]

    bm = bmesh.new(); vg = []
    add_box(bm, 0, (0.32, 0.22, 0.20), (0, 0, 0.98), bevel=0.02, group_name="Hips", vgroups=vg)
    add_box(bm, 2, (0.34, 0.24, 0.06), (0, 0, 1.04), bevel=0.008, group_name="Hips", vgroups=vg)
    add_box(bm, 0, (0.36, 0.23, 0.38), (0, 0, 1.29), bevel=0.025, taper_top=1.08, group_name="Chest", vgroups=vg)
    add_box(bm, 1, (0.38, 0.25, 0.22), (0, 0, 1.34), bevel=0.018, group_name="Chest", vgroups=vg)
    add_box(bm, 3, (0.18, 0.19, 0.22), (0, 0.01, 1.63), bevel=0.03, group_name="Head", vgroups=vg)
    # Desert scarf / bounty helmet brim + orange visor strip
    add_box(bm, 1, (0.23, 0.24, 0.09), (0, 0, 1.72), bevel=0.02, group_name="Head", vgroups=vg)
    add_box(bm, 4, (0.15, 0.03, 0.045), (0, 0.105, 1.65), bevel=0.006, group_name="Head", vgroups=vg)
    add_box(bm, 0, (0.105, 0.105, 0.46), (0.25, 0, 1.18), bevel=0.018, group_name="Arm.R", vgroups=vg)
    add_box(bm, 2, (0.09, 0.10, 0.09), (0.29, 0, 0.92), bevel=0.015, group_name="Arm.R", vgroups=vg)
    add_box(bm, 0, (0.105, 0.105, 0.46), (-0.25, 0, 1.18), bevel=0.018, group_name="Arm.L", vgroups=vg)
    add_box(bm, 2, (0.09, 0.10, 0.09), (-0.29, 0, 0.92), bevel=0.015, group_name="Arm.L", vgroups=vg)
    add_box(bm, 1, (0.145, 0.15, 0.80), (0.11, 0, 0.52), bevel=0.02, group_name="Leg.R", vgroups=vg)
    add_box(bm, 2, (0.125, 0.24, 0.10), (0.11, 0.05, 0.05), bevel=0.014, group_name="Leg.R", vgroups=vg)
    add_box(bm, 1, (0.145, 0.15, 0.80), (-0.11, 0, 0.52), bevel=0.02, group_name="Leg.L", vgroups=vg)
    add_box(bm, 2, (0.125, 0.24, 0.10), (-0.11, 0.05, 0.05), bevel=0.014, group_name="Leg.L", vgroups=vg)

    me = bpy.data.meshes.new("NpcFrontierMesh")
    bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    mo = bpy.data.objects.new("NpcFrontierMesh", me)
    bpy.context.scene.collection.objects.link(mo)
    groups = {}
    for gname, _ in vg:
        if gname not in groups: groups[gname] = mo.vertex_groups.new(name=gname)
    idx = 0
    for gname, vs in vg:
        groups[gname].add(list(range(idx, idx + len(vs))), 1.0, 'REPLACE')
        idx += len(vs)
    mo.parent = arm_obj
    mod = mo.modifiers.new("Armature", 'ARMATURE'); mod.object = arm_obj

    bpy.context.scene.render.fps = 30
    add_nla_action(arm_obj, "idle", [
        (0,  {"Chest": {"rot": (0, 0, 0)}, "Head": {"rot": (0, 0, -6)}}),
        (24, {"Chest": {"rot": (3, 0, 0)}, "Head": {"rot": (-2, 0, 6)}}),
        (48, {"Chest": {"rot": (0, 0, 0)}, "Head": {"rot": (0, 0, -6)}}),
    ])
    add_nla_action(arm_obj, "walk", [
        (0,  {"Leg.R": {"rot": (24, 0, 0)}, "Leg.L": {"rot": (-24, 0, 0)}, "Arm.R": {"rot": (-20, 0, 0)}, "Arm.L": {"rot": (20, 0, 0)}}),
        (14, {"Leg.R": {"rot": (-24, 0, 0)}, "Leg.L": {"rot": (24, 0, 0)}, "Arm.R": {"rot": (20, 0, 0)}, "Arm.L": {"rot": (-20, 0, 0)}}),
        (28, {"Leg.R": {"rot": (24, 0, 0)}, "Leg.L": {"rot": (-24, 0, 0)}, "Arm.R": {"rot": (-20, 0, 0)}, "Arm.L": {"rot": (20, 0, 0)}}),
    ])
    add_nla_action(arm_obj, "talk", [
        (0,  {"Arm.R": {"rot": (-35, 0, 0)}, "Head": {"rot": (6, 0, 8)}}),
        (12, {"Arm.R": {"rot": (-58, 0, 14)}, "Arm.L": {"rot": (-32, 0, -10)}, "Head": {"rot": (-4, 0, -10)}}),
        (24, {"Arm.R": {"rot": (-35, 0, 0)}, "Head": {"rot": (6, 0, 8)}}),
    ])
    add_nla_action(arm_obj, "aim_blaster", [
        (0,  {"Chest": {"rot": (6, 0, -10)}, "Arm.R": {"rot": (-82, 0, 0)}, "Arm.L": {"rot": (-54, 0, 26)}}),
        (20, {"Chest": {"rot": (7, 0, -10)}, "Arm.R": {"rot": (-84, 0, 0)}, "Arm.L": {"rot": (-56, 0, 26)}}),
        (40, {"Chest": {"rot": (6, 0, -10)}, "Arm.R": {"rot": (-82, 0, 0)}, "Arm.L": {"rot": (-54, 0, 26)}}),
    ])
    add_nla_action(arm_obj, "shoot_recoil", [
        (0, {"Chest": {"rot": (6, 0, -10)}, "Arm.R": {"rot": (-82, 0, 0)}}),
        (3, {"Chest": {"rot": (-4, 0, -10)}, "Arm.R": {"rot": (-98, 0, 0)}}),
        (10, {"Chest": {"rot": (6, 0, -10)}, "Arm.R": {"rot": (-82, 0, 0)}}),
    ])
    add_nla_action(arm_obj, "hit_stagger", [
        (0,  {"Chest": {"rot": (0, 0, 0)}}),
        (3,  {"Chest": {"rot": (-28, 0, 18)}, "Head": {"rot": (-18, 0, 12)}, "Arm.R": {"rot": (-30, 0, 25)}, "Arm.L": {"rot": (-30, 0, -25)}}),
        (12, {"Chest": {"rot": (0, 0, 0)}}),
    ])
    add_nla_action(arm_obj, "defeated", [
        (0,  {"Hips": {"rot": (0, 0, 0), "loc": (0, 0, 0)}}),
        (12, {"Hips": {"rot": (-88, 0, 0), "loc": (0, -0.78, 0)}, "Arm.R": {"rot": (0, 0, 35)}, "Arm.L": {"rot": (0, 0, -40)}}),
        (24, {"Hips": {"rot": (-88, 0, 0), "loc": (0, -0.78, 0)}, "Arm.R": {"rot": (0, 0, 35)}, "Arm.L": {"rot": (0, 0, -40)}}),
    ])

    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True); mo.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    out = os.path.join(CHAR_DIR, "npc_frontier.glb")
    export_selected(out, True)
    return out


def build_droid_gonk():
    clear_scene()
    arm_data = bpy.data.armatures.new("GonkArmature")
    arm_obj = bpy.data.objects.new("GonkArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones
    b0 = eb.new("Root"); b0.head = Vector((0, 0, 0)); b0.tail = Vector((0, 0.2, 0))
    b1 = eb.new("Body"); b1.head = Vector((0, 0, 0.42)); b1.tail = Vector((0, 0, 1.05)); b1.parent = b0
    b2 = eb.new("Leg.R"); b2.head = Vector((0.20, 0, 0.42)); b2.tail = Vector((0.20, 0, 0.04)); b2.parent = b0
    b3 = eb.new("Leg.L"); b3.head = Vector((-0.20, 0, 0.42)); b3.tail = Vector((-0.20, 0, 0.04)); b3.parent = b0
    bpy.ops.object.mode_set(mode='OBJECT')

    m_hull = make_mat("GonkHull", (0.50, 0.49, 0.46, 1.0), 0.62, 0.35)
    m_stripe = make_mat("GonkAmber", (0.72, 0.44, 0.18, 1.0), 0.68, 0.15)
    m_dark = make_mat("GonkDark", (0.16, 0.16, 0.18, 1.0), 0.55, 0.65)
    m_lamp = make_mat("GonkLamp", (0.95, 0.72, 0.28, 1.0), 0.2, 0.0, ((1.0, 0.68, 0.22, 1.0), 3.0))
    mats = [m_hull, m_stripe, m_dark, m_lamp]

    bm = bmesh.new(); vg = []
    add_box(bm, 0, (0.62, 0.48, 0.68), (0, 0, 0.76), bevel=0.04, group_name="Body", vgroups=vg)
    add_box(bm, 1, (0.64, 0.50, 0.12), (0, 0, 0.74), bevel=0.02, group_name="Body", vgroups=vg)
    add_box(bm, 2, (0.26, 0.10, 0.22), (0, 0.24, 0.90), bevel=0.015, group_name="Body", vgroups=vg)
    add_box(bm, 3, (0.08, 0.04, 0.06), (0.08, 0.285, 0.92), bevel=0.008, group_name="Body", vgroups=vg)
    add_box(bm, 2, (0.18, 0.26, 0.38), (0.20, 0, 0.22), bevel=0.02, group_name="Leg.R", vgroups=vg)
    add_box(bm, 2, (0.22, 0.34, 0.09), (0.20, 0.03, 0.045), bevel=0.012, group_name="Leg.R", vgroups=vg)
    add_box(bm, 2, (0.18, 0.26, 0.38), (-0.20, 0, 0.22), bevel=0.02, group_name="Leg.L", vgroups=vg)
    add_box(bm, 2, (0.22, 0.34, 0.09), (-0.20, 0.03, 0.045), bevel=0.012, group_name="Leg.L", vgroups=vg)

    me = bpy.data.meshes.new("DroidGonkMesh")
    bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    mo = bpy.data.objects.new("DroidGonkMesh", me)
    bpy.context.scene.collection.objects.link(mo)
    groups = {}
    for gname, _ in vg:
        if gname not in groups: groups[gname] = mo.vertex_groups.new(name=gname)
    idx = 0
    for gname, vs in vg:
        groups[gname].add(list(range(idx, idx + len(vs))), 1.0, 'REPLACE')
        idx += len(vs)
    mo.parent = arm_obj
    mod = mo.modifiers.new("Armature", 'ARMATURE'); mod.object = arm_obj

    bpy.context.scene.render.fps = 30
    add_nla_action(arm_obj, "idle", [
        (0,  {"Body": {"rot": (0, 0, 0)}}),
        (20, {"Body": {"rot": (2, 0, 2)}}),
        (40, {"Body": {"rot": (0, 0, 0)}}),
    ])
    add_nla_action(arm_obj, "walk", [
        (0,  {"Body": {"rot": (0, 6, 0)}, "Leg.R": {"rot": (20, 0, 0)}, "Leg.L": {"rot": (-20, 0, 0)}}),
        (16, {"Body": {"rot": (0, -6, 0)}, "Leg.R": {"rot": (-20, 0, 0)}, "Leg.L": {"rot": (20, 0, 0)}}),
        (32, {"Body": {"rot": (0, 6, 0)}, "Leg.R": {"rot": (20, 0, 0)}, "Leg.L": {"rot": (-20, 0, 0)}}),
    ])

    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True); mo.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    out = os.path.join(CHAR_DIR, "droid_gonk.glb")
    export_selected(out, True)
    return out


result = {
    "hilt": build_lightsaber_hilt(),
    "blaster": build_blaster_frontier(),
    "npc": build_npc_frontier(),
    "gonk": build_droid_gonk(),
}
print("WEAPONS_NPCS_OK", result)
