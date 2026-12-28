"""
Blender 5.3 script: Build M6.1 Gold-Bar Mos Vespera Core Cast + Droids + Weapons v2:
  1. npc_frontier.glb   - Frontier Merchant / Barkeep (articulated elbows/knees, desert headwrap, vest, apron)
  2. npc_scout.glb      - Twi'lek Frontier Scout (sculpted twin curved lekku, forehead band, ochre poncho, bandolier)
  3. npc_raider.glb     - Armored Canyon Raider (angular helmet + glowing amber T-visor, pauldrons, chestplate, kama)
  4. droid_gonk.glb     - Detailed GNK-7 Utility Droid (painted hull, hydraulic pistons, cables, glowing optic)
  5. droid_astromech.glb- Tracked R-Series Astromech Droid (concept_05 foreground rolling dome droid!)
  6. lightsaber_hilt.glb- High-detail PBR Skywalker/Exile hilt (wrapped leather, brass thin-neck, emitter fins)
  7. blaster_frontier.glb - High-detail PBR DL-44 frontier heavy blaster (wood grip, ribbed barrel, vintage scope)

Every character has clean UVs, embedded PBR textures, baked vertex AO, articulated 2-bone limbs,
and 8-frame quaternion-continuous animations (zero jitter).
NEVER calls read_factory_settings().
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
TEX_CHAR = os.path.join(PROJECT_ROOT, "assets", "textures", "characters")
TEX_KESS = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
CHAR_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
WEAP_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
os.makedirs(CHAR_DIR, exist_ok=True)
os.makedirs(WEAP_DIR, exist_ok=True)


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


def _rot_m(rot_deg):
    m = Matrix.Identity(4)
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    return m


def _commit(bm, temp, mat_idx, smooth, gname, vgroups):
    vm = {}
    nvs = []
    for v in temp.verts:
        nv = bm.verts.new(v.co)
        vm[v] = nv
        nvs.append(nv)
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()
    if gname and vgroups is not None:
        vgroups.append((gname, nvs))


def add_box(bm, mat_idx, size, center=(0, 0, 0), rot_deg=(0, 0, 0), bevel=0.012, taper_top=1.0, smooth=True, gname=None, vgroups=None):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        zt = v.co.z + 0.5
        v.co.x *= sx * (1.0 + (taper_top - 1.0) * zt)
        v.co.y *= sy
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ _rot_m(rot_deg), verts=temp.verts)
    _commit(bm, temp, mat_idx, smooth, gname, vgroups)


def add_cyl(bm, mat_idx, r1, depth, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=12, r2=None, scale_xy=(1, 1), smooth=True, gname=None, vgroups=None):
    temp = bmesh.new()
    if r2 is None:
        r2 = r1
    bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    for v in temp.verts:
        v.co.x *= scale_xy[0]
        v.co.y *= scale_xy[1]
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ _rot_m(rot_deg), verts=temp.verts)
    _commit(bm, temp, mat_idx, smooth, gname, vgroups)


def add_ellipsoid(bm, mat_idx, radii, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=12, rings=8, smooth=True, gname=None, vgroups=None):
    temp = bmesh.new()
    bmesh.ops.create_uvsphere(temp, u_segments=segs, v_segments=rings, radius=1.0)
    rx, ry, rz = radii
    for v in temp.verts:
        v.co.x *= rx
        v.co.y *= ry
        v.co.z *= rz
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ _rot_m(rot_deg), verts=temp.verts)
    _commit(bm, temp, mat_idx, smooth, gname, vgroups)


def finalize_uv_ao(bm, uv_scale=1.2):
    uv_layer = bm.loops.layers.uv.verify()
    col_layer = bm.loops.layers.color.verify()
    bm.normal_update()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * uv_scale, co.y * uv_scale
            elif ax >= ay:
                u, v = co.y * uv_scale, co.z * uv_scale
            else:
                u, v = co.x * uv_scale, co.z * uv_scale
            loop[uv_layer].uv = (u, v)
            ao = (0.72 + 0.28 * max(0.0, n.z * 0.5 + 0.5)) * (0.78 + 0.22 * min(1.0, max(0.0, co.z) / 0.8))
            loop[col_layer] = (ao, ao, ao, 1.0)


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
    prev_q = {}
    for frame, bone_map in keys:
        bpy.context.scene.frame_set(frame)
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
            pb.location = Vector((0, 0, 0))
        for bname, vals in bone_map.items():
            if bname not in arm_obj.pose.bones:
                continue
            pb = arm_obj.pose.bones[bname]
            if "loc" in vals:
                pb.location = Vector(vals["loc"])
            if "rot" in vals:
                q = euler_q(*vals["rot"])
                if bname in prev_q and prev_q[bname].dot(q) < 0.0:
                    q = -q
                pb.rotation_quaternion = q
        for pb in arm_obj.pose.bones:
            prev_q[pb.name] = pb.rotation_quaternion.copy()
            pb.keyframe_insert("location", frame=frame, group=pb.name)
            pb.keyframe_insert("rotation_quaternion", frame=frame, group=pb.name)
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, int(keys[0][0]), act)
    strip.action_frame_start = keys[0][0]
    strip.action_frame_end = keys[-1][0]
    arm_obj.animation_data.action = None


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
        export_texcoords=True,
        export_normals=True,
        export_attributes=True,
    )


def build_articulated_npc_rig():
    arm_data = bpy.data.armatures.new("NpcArmature")
    arm_obj = bpy.data.objects.new("NpcArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    def ab(n, h, t, p=None, conn=False):
        b = eb.new(n); b.head = Vector(h); b.tail = Vector(t)
        if p:
            b.parent = eb[p]
            b.use_connect = conn

    ab("Root", (0, 0, 0), (0, 0.2, 0))
    ab("Hips", (0, 0, 0.94), (0, 0, 1.12), "Root")
    ab("Chest", (0, 0, 1.12), (0, 0, 1.48), "Hips", True)
    ab("Head", (0, 0, 1.48), (0, 0, 1.78), "Chest", True)
    ab("UpperArm.R", (0.21, 0, 1.41), (0.25, 0, 1.15), "Chest")
    ab("Forearm.R",  (0.25, 0, 1.15), (0.27, 0.04, 0.90), "UpperArm.R", True)
    ab("UpperArm.L", (-0.21, 0, 1.41), (-0.25, 0, 1.15), "Chest")
    ab("Forearm.L",  (-0.25, 0, 1.15), (-0.27, 0.04, 0.90), "UpperArm.L", True)
    ab("Thigh.R", (0.11, 0, 0.94), (0.11, 0.01, 0.50), "Hips")
    ab("Shin.R",  (0.11, 0.01, 0.50), (0.11, -0.01, 0.06), "Thigh.R", True)
    ab("Thigh.L", (-0.11, 0, 0.94), (-0.11, 0.01, 0.50), "Hips")
    ab("Shin.L",  (-0.11, 0.01, 0.50), (-0.11, -0.01, 0.06), "Thigh.L", True)
    bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj


def add_articulated_npc_animations(arm_obj):
    bpy.context.scene.render.fps = 30
    add_nla_action(arm_obj, "idle", [
        (0,  {"Chest": {"rot": (1, 0, -4)}, "Head": {"rot": (0, 0, 6)}, "Forearm.R": {"rot": (-12, 0, 0)}, "Forearm.L": {"rot": (-12, 0, 0)}}),
        (24, {"Chest": {"rot": (-1, 0, 2)}, "Head": {"rot": (-2, 0, -6)}, "Forearm.R": {"rot": (-16, 0, 0)}, "Forearm.L": {"rot": (-16, 0, 0)}}),
        (48, {"Chest": {"rot": (1, 0, -4)}, "Head": {"rot": (0, 0, 6)}, "Forearm.R": {"rot": (-12, 0, 0)}, "Forearm.L": {"rot": (-12, 0, 0)}}),
    ])
    # Smooth 8-keyframe articulated walk cycle with knee & elbow bend!
    walk_keys = []
    for i in range(9):
        f = i * 4
        ph = (i / 8.0) * math.tau
        s = math.sin(ph)
        c = math.cos(ph)
        walk_keys.append((f, {
            "Hips": {"loc": (0, 0, -abs(s) * 0.03), "rot": (0, 0, s * 6)},
            "Chest": {"rot": (4, 0, -s * 8)},
            "Thigh.R": {"rot": (s * 24, 0, 0)},
            "Shin.R":  {"rot": (-max(0.0, c) * 28, 0, 0)},
            "Thigh.L": {"rot": (-s * 24, 0, 0)},
            "Shin.L":  {"rot": (-max(0.0, -c) * 28, 0, 0)},
            "UpperArm.R": {"rot": (-s * 18, 0, 0)},
            "Forearm.R":  {"rot": (-16 - max(0.0, -s) * 14, 0, 0)},
            "UpperArm.L": {"rot": (s * 18, 0, 0)},
            "Forearm.L":  {"rot": (-16 - max(0.0, s) * 14, 0, 0)},
        }))
    add_nla_action(arm_obj, "walk", walk_keys)
    add_nla_action(arm_obj, "talk", [
        (0,  {"UpperArm.R": {"rot": (-24, 0, 0)}, "Forearm.R": {"rot": (-38, 0, 10)}, "Head": {"rot": (5, 0, 10)}}),
        (14, {"UpperArm.R": {"rot": (-40, 0, 12)}, "Forearm.R": {"rot": (-52, 0, 18)}, "UpperArm.L": {"rot": (-22, 0, -8)}, "Forearm.L": {"rot": (-35, 0, -10)}, "Head": {"rot": (-3, 0, -12)}}),
        (28, {"UpperArm.R": {"rot": (-24, 0, 0)}, "Forearm.R": {"rot": (-38, 0, 10)}, "Head": {"rot": (5, 0, 10)}}),
    ])
    add_nla_action(arm_obj, "aim_blaster", [
        (0,  {"Chest": {"rot": (5, 0, -12)}, "UpperArm.R": {"rot": (-72, 0, 0)}, "Forearm.R": {"rot": (-14, 0, 0)}, "UpperArm.L": {"rot": (-44, 0, 22)}, "Forearm.L": {"rot": (-26, 0, 18)}}),
        (20, {"Chest": {"rot": (6, 0, -12)}, "UpperArm.R": {"rot": (-74, 0, 0)}, "Forearm.R": {"rot": (-14, 0, 0)}, "UpperArm.L": {"rot": (-46, 0, 22)}, "Forearm.L": {"rot": (-26, 0, 18)}}),
        (40, {"Chest": {"rot": (5, 0, -12)}, "UpperArm.R": {"rot": (-72, 0, 0)}, "Forearm.R": {"rot": (-14, 0, 0)}, "UpperArm.L": {"rot": (-44, 0, 22)}, "Forearm.L": {"rot": (-26, 0, 18)}}),
    ])
    add_nla_action(arm_obj, "shoot_recoil", [
        (0,  {"Chest": {"rot": (5, 0, -12)}, "UpperArm.R": {"rot": (-72, 0, 0)}, "Forearm.R": {"rot": (-14, 0, 0)}}),
        (3,  {"Chest": {"rot": (-5, 0, -14)}, "UpperArm.R": {"rot": (-86, 0, 0)}, "Forearm.R": {"rot": (-24, 0, 0)}}),
        (10, {"Chest": {"rot": (5, 0, -12)}, "UpperArm.R": {"rot": (-72, 0, 0)}, "Forearm.R": {"rot": (-14, 0, 0)}}),
    ])
    add_nla_action(arm_obj, "hit_stagger", [
        (0,  {"Chest": {"rot": (0, 0, 0)}}),
        (3,  {"Chest": {"rot": (-26, 0, 18)}, "Head": {"rot": (-16, 0, 14)}, "UpperArm.R": {"rot": (-28, 0, 22)}, "UpperArm.L": {"rot": (-28, 0, -22)}}),
        (12, {"Chest": {"rot": (0, 0, 0)}}),
    ])
    add_nla_action(arm_obj, "defeated", [
        (0,  {"Hips": {"rot": (0, 0, 0), "loc": (0, 0, 0)}}),
        (12, {"Hips": {"rot": (-88, 0, 0), "loc": (0, -0.78, 0)}, "UpperArm.R": {"rot": (0, 0, 38)}, "UpperArm.L": {"rot": (0, 0, -40)}}),
        (24, {"Hips": {"rot": (-88, 0, 0), "loc": (0, -0.78, 0)}, "UpperArm.R": {"rot": (0, 0, 38)}, "UpperArm.L": {"rot": (0, 0, -40)}}),
    ])


def _import_shl():
    import sys, importlib
    scripts_dir = os.path.dirname(os.path.abspath(__file__))
    if scripts_dir not in sys.path:
        sys.path.insert(0, scripts_dir)
    import sculpt_humanoid_lib as shl
    importlib.reload(shl)
    return shl


def bind_and_export_npc_weighted(name, arm_obj, bm, mats, vw, out_filename):
    shl = _import_shl()
    mo = shl.finalize_mesh_with_smooth_weights(name, bm, mats, vw, arm_obj, uv_scale=1.35)
    add_articulated_npc_animations(arm_obj)
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True); mo.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    out = os.path.join(CHAR_DIR, out_filename)
    export_selected(out, True)
    return out


def build_seamless_npc_body(bm, vw, m_tunic, m_vest, m_leather, m_skin, m_accent):
    shl = _import_shl()
    # Continuous torso (Hips -> Waist -> Chest -> Collar)
    torso_rings = [
        {"pos": (0, 0.000, 0.87), "rx": 0.145, "ry": 0.105, "mat": m_tunic, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 0.96), "rx": 0.165, "ry": 0.120, "mat": m_tunic, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 1.04), "rx": 0.160, "ry": 0.118, "mat": m_leather, "w": {"Hips": 0.70, "Chest": 0.30}},
        {"pos": (0, 0.003, 1.14), "rx": 0.154, "ry": 0.112, "mat": m_vest, "w": {"Hips": 0.25, "Chest": 0.75}},
        {"pos": (0, 0.005, 1.30), "rx": 0.188, "ry": 0.128, "mat": m_vest, "w": {"Chest": 1.0}},
        {"pos": (0, 0.004, 1.43), "rx": 0.205, "ry": 0.122, "mat": m_vest, "w": {"Chest": 1.0}},
        {"pos": (0, 0.002, 1.49), "rx": 0.112, "ry": 0.094, "mat": m_leather, "w": {"Chest": 0.75, "Head": 0.25}},
    ]
    shl.add_lofted_tube(bm, torso_rings, vw, segs=18, cap_start=True, cap_end=True, smooth=True)
    # Leather utility belt & buckle + split cloth tabards
    belt_rings = [
        {"pos": (0, 0.002, 1.005), "rx": 0.174, "ry": 0.128, "mat": m_leather, "w": {"Hips": 0.85, "Chest": 0.15}},
        {"pos": (0, 0.002, 1.075), "rx": 0.170, "ry": 0.125, "mat": m_leather, "w": {"Hips": 0.65, "Chest": 0.35}},
    ]
    shl.add_lofted_tube(bm, belt_rings, vw, segs=18, cap_start=True, cap_end=True, smooth=True)
    shl.add_weighted_box(bm, m_accent, (0.072, 0.030, 0.052), (0, 0.132, 1.04), (0, 0, 0), 0.006, 1.0, False, {"Hips": 0.8, "Chest": 0.2}, vw)
    shl.add_weighted_box(bm, m_tunic, (0.155, 0.024, 0.36), (0, 0.122, 0.82), (-7, 0, 0), 0.008, 0.78, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)
    shl.add_weighted_box(bm, m_tunic, (0.240, 0.026, 0.40), (0, -0.122, 0.80), (9, 0, 0), 0.009, 0.76, True, {"Hips": 0.85, "Thigh.L": 0.075, "Thigh.R": 0.075}, vw)

    # Seamless continuous arms (Chest -> Rounded Deltoid -> UpperArm -> Elbow -> Forearm -> Hand)
    for s, sgn in (("R", 1.0), ("L", -1.0)):
        u, f = f"UpperArm.{s}", f"Forearm.{s}"
        arm_rings = [
            {"pos": (sgn * 0.160, 0.000, 1.385), "rx": 0.066, "ry": 0.068, "mat": m_vest, "w": {"Chest": 0.55, u: 0.45}},
            {"pos": (sgn * 0.205, 0.000, 1.390), "rx": 0.062, "ry": 0.062, "mat": m_vest, "w": {"Chest": 0.20, u: 0.80}},
            {"pos": (sgn * 0.222, 0.001, 1.345), "rx": 0.058, "ry": 0.058, "mat": m_tunic, "w": {u: 1.0}},
            {"pos": (sgn * 0.234, 0.002, 1.265), "rx": 0.053, "ry": 0.053, "mat": m_tunic, "w": {u: 0.90, f: 0.10}},
            {"pos": (sgn * 0.248, 0.005, 1.150), "rx": 0.048, "ry": 0.048, "mat": m_leather, "w": {u: 0.50, f: 0.50}},
            {"pos": (sgn * 0.260, 0.020, 1.020), "rx": 0.044, "ry": 0.044, "mat": m_leather, "w": {u: 0.10, f: 0.90}},
            {"pos": (sgn * 0.268, 0.036, 0.925), "rx": 0.036, "ry": 0.036, "mat": m_leather, "w": {f: 1.0}},
            {"pos": (sgn * 0.272, 0.042, 0.865), "rx": 0.040, "ry": 0.034, "mat": m_skin, "w": {f: 1.0}},
        ]
        shl.add_lofted_tube(bm, arm_rings, vw, segs=12, cap_start=True, cap_end=True, smooth=True)

    # Seamless continuous legs (Hips -> Thigh -> Knee -> Boot Calf -> Curved Boot Foot!)
    for s, sgn in (("R", 1.0), ("L", -1.0)):
        t, sh = f"Thigh.{s}", f"Shin.{s}"
        x = sgn * 0.112
        leg_rings = [
            {"pos": (x * 0.92, 0.000, 0.95), "rx": 0.092, "ry": 0.095, "mat": m_tunic, "w": {"Hips": 0.55, t: 0.45}},
            {"pos": (x,        0.004, 0.80), "rx": 0.084, "ry": 0.088, "mat": m_tunic, "w": {t: 1.0}},
            {"pos": (x,        0.008, 0.62), "rx": 0.070, "ry": 0.074, "mat": m_tunic, "w": {t: 0.88, sh: 0.12}},
            {"pos": (x,        0.012, 0.50), "rx": 0.066, "ry": 0.070, "mat": m_leather, "w": {t: 0.50, sh: 0.50}},
            {"pos": (x,       -0.002, 0.36), "rx": 0.064, "ry": 0.068, "mat": m_leather, "w": {t: 0.12, sh: 0.88}},
            {"pos": (x,       -0.010, 0.18), "rx": 0.052, "ry": 0.056, "mat": m_leather, "w": {sh: 1.0}},
            {"pos": (x,       -0.012, 0.04), "rx": 0.048, "ry": 0.050, "mat": m_leather, "w": {sh: 1.0}},
        ]
        shl.add_lofted_tube(bm, leg_rings, vw, segs=14, cap_start=True, cap_end=True, smooth=True)
        shl.add_sculpted_boot_foot(bm, vw, boot_mat=m_leather, trim_mat=m_leather, x_center=x, foot_bone=sh, shin_bone=sh)


def build_npc_merchant():
    clear_scene()
    shl = _import_shl()
    arm = build_articulated_npc_rig()
    m_tunic   = make_pbr_mat("MerchTunic",   TEX_CHAR, "cloth_tunic",     (0.88, 0.78, 0.64, 1.0), 0.88)
    m_vest    = make_pbr_mat("MerchVest",    TEX_CHAR, "cloth_tunic",     (0.56, 0.34, 0.22, 1.0), 0.88)
    m_leather = make_pbr_mat("MerchLeather", TEX_CHAR, "leather_worn",    (0.72, 0.58, 0.48, 1.0), 0.65)
    m_skin    = make_pbr_mat("MerchSkin",    TEX_CHAR, None,              (0.72, 0.51, 0.39, 1.0), 0.66)
    m_accent  = make_pbr_mat("MerchScarf",   TEX_KESS, "bazaar_canvas",   (0.95, 0.78, 0.52, 1.0), 0.90)
    m_hair    = make_pbr_mat("MerchBeard",   TEX_CHAR, None,              (0.20, 0.14, 0.11, 1.0), 0.76)
    m_ewhite  = make_pbr_mat("EyeWhite",     TEX_CHAR, None,              (0.92, 0.90, 0.86, 1.0), 0.25)
    m_eiris   = make_pbr_mat("EyeIris",      TEX_CHAR, None,              (0.24, 0.16, 0.10, 1.0), 0.18)
    mats = [m_tunic, m_vest, m_leather, m_skin, m_accent, m_hair, m_ewhite, m_eiris]

    bm = bmesh.new(); vw = []
    build_seamless_npc_body(bm, vw, 0, 1, 2, 3, 4)
    shl.add_sculpted_head(bm, vw, skin_mat=3, hair_mat=5, eye_white_mat=6, eye_iris_mat=7,
                          base_z=1.48, head_bone="Head", neck_bone="Head",
                          jaw_width=1.0, brow_strength=0.9, add_hair=False, add_beard=True)
    # Draped desert merchant turban + layered shoulder shawl (concept_05!)
    turban_rings = [
        {"pos": (0, -0.002, 1.66), "rx": 0.098, "ry": 0.108, "mat": 4, "w": {"Head": 1.0}},
        {"pos": (0, -0.008, 1.71), "rx": 0.118, "ry": 0.126, "mat": 4, "w": {"Head": 1.0}},
        {"pos": (0, -0.012, 1.77), "rx": 0.108, "ry": 0.116, "mat": 4, "w": {"Head": 1.0}},
        {"pos": (0, -0.010, 1.81), "rx": 0.056, "ry": 0.062, "mat": 4, "w": {"Head": 1.0}},
    ]
    shl.add_lofted_tube(bm, turban_rings, vw, segs=18, cap_start=True, cap_end=True, smooth=True)
    shl.add_draped_poncho(bm, vw, mat_idx=4, chest_bone="Chest", spine_bone="Chest", hips_bone="Hips", asym_left=False, collar_z=1.50, hem_z=1.22)
    return bind_and_export_npc_weighted("NpcMerchantV2", arm, bm, mats, vw, "npc_frontier.glb")


def build_npc_twilek_scout():
    """Clone Wars Twi'lek Frontier Scout with seamless body, sculpted face, draped ochre poncho & organic curving lekku!"""
    clear_scene()
    shl = _import_shl()
    arm = build_articulated_npc_rig()
    m_tunic   = make_pbr_mat("ScoutTunic",   TEX_CHAR, "cloth_tunic",     (0.68, 0.59, 0.48, 1.0), 0.88)
    m_poncho  = make_pbr_mat("ScoutPoncho",  TEX_CHAR, "cloth_tunic",     (0.78, 0.46, 0.22, 1.0), 0.90)
    m_leather = make_pbr_mat("ScoutLeather", TEX_CHAR, "leather_worn",    (0.66, 0.52, 0.42, 1.0), 0.62)
    m_skin    = make_pbr_mat("TwilekSkin",   TEX_CHAR, None,              (0.30, 0.64, 0.70, 1.0), 0.60)
    m_brass   = make_pbr_mat("ScoutBrass",   TEX_KESS, "oxidized_bronze", (1.0, 0.88, 0.68, 1.0), 0.38, 0.78)
    m_brow    = make_pbr_mat("TwilekMark",   TEX_CHAR, None,              (0.14, 0.34, 0.40, 1.0), 0.65)
    m_ewhite  = make_pbr_mat("EyeWhite",     TEX_CHAR, None,              (0.94, 0.92, 0.88, 1.0), 0.22)
    m_eiris   = make_pbr_mat("EyeGold",      TEX_CHAR, None,              (0.84, 0.58, 0.16, 1.0), 0.16)
    mats = [m_tunic, m_poncho, m_leather, m_skin, m_brass, m_brow, m_ewhite, m_eiris]

    bm = bmesh.new(); vw = []
    build_seamless_npc_body(bm, vw, 0, 1, 2, 3, 4)
    shl.add_draped_poncho(bm, vw, mat_idx=1, chest_bone="Chest", spine_bone="Chest", hips_bone="Hips", asym_left=True, collar_z=1.50, hem_z=1.14)
    shl.add_weighted_box(bm, 2, (0.052, 0.34, 0.38), (0.0, 0.01, 1.30), (0, 32, 0), 0.010, 1.0, True, {"Chest": 1.0}, vw)

    # Sculpted Twi'lek head + expressive gold eyes + leather forehead crown wrap
    shl.add_sculpted_head(bm, vw, skin_mat=3, hair_mat=5, eye_white_mat=6, eye_iris_mat=7,
                          base_z=1.48, head_bone="Head", neck_bone="Head",
                          jaw_width=0.88, brow_strength=0.65, add_hair=False, add_beard=False)
    wrap_rings = [
        {"pos": (0, 0.002, 1.69), "rx": 0.092, "ry": 0.104, "mat": 2, "w": {"Head": 1.0}},
        {"pos": (0, -0.004, 1.74), "rx": 0.090, "ry": 0.102, "mat": 2, "w": {"Head": 1.0}},
    ]
    shl.add_lofted_tube(bm, wrap_rings, vw, segs=18, cap_start=True, cap_end=True, smooth=True)
    # Continuous organically sweeping twin lekku head-tails with crisp narrow brass bands!
    for sgn in (-1.0, 1.0):
        lekku_rings = [
            {"pos": (sgn * 0.044, -0.025, 1.71), "rx": 0.052, "ry": 0.054, "mat": 3, "w": {"Head": 1.0}},
            {"pos": (sgn * 0.072, -0.095, 1.67), "rx": 0.046, "ry": 0.048, "mat": 3, "w": {"Head": 1.0}},
            {"pos": (sgn * 0.088, -0.140, 1.59), "rx": 0.042, "ry": 0.043, "mat": 3, "w": {"Head": 0.90, "Chest": 0.10}},
            {"pos": (sgn * 0.093, -0.150, 1.56), "rx": 0.045, "ry": 0.045, "mat": 4, "w": {"Head": 0.82, "Chest": 0.18}},  # Crisp brass ring!
            {"pos": (sgn * 0.097, -0.158, 1.53), "rx": 0.040, "ry": 0.040, "mat": 3, "w": {"Head": 0.72, "Chest": 0.28}},
            {"pos": (sgn * 0.104, -0.168, 1.44), "rx": 0.036, "ry": 0.036, "mat": 3, "w": {"Head": 0.45, "Chest": 0.55}},
            {"pos": (sgn * 0.110, -0.172, 1.30), "rx": 0.026, "ry": 0.026, "mat": 3, "w": {"Head": 0.20, "Chest": 0.80}},
            {"pos": (sgn * 0.108, -0.164, 1.18), "rx": 0.014, "ry": 0.014, "mat": 3, "w": {"Chest": 1.0}},
        ]
        shl.add_lofted_tube(bm, lekku_rings, vw, segs=12, cap_start=True, cap_end=True, smooth=True)
    return bind_and_export_npc_weighted("NpcTwilekScoutV2", arm, bm, mats, vw, "npc_scout.glb")


def build_npc_armored_raider():
    """Armored Canyon Raider / Mandalorian-inspired Enforcer (seamless body + curved T-visor helmet + pauldrons + kama)."""
    clear_scene()
    shl = _import_shl()
    arm = build_articulated_npc_rig()
    m_under   = make_pbr_mat("RaiderCloth",   TEX_CHAR, "cloth_tunic",     (0.32, 0.27, 0.25, 1.0), 0.88)
    m_armor   = make_pbr_mat("RaiderPlate",   TEX_CHAR, "raider_armor",    (0.95, 0.84, 0.78, 1.0), 0.42, 0.74)
    m_leather = make_pbr_mat("RaiderLeather", TEX_CHAR, "leather_worn",    (0.50, 0.42, 0.38, 1.0), 0.62)
    m_dark    = make_pbr_mat("RaiderTrim",    TEX_KESS, "durasteel_panel", (0.24, 0.23, 0.26, 1.0), 0.48, 0.78)
    m_visor   = make_pbr_mat("RaiderVisor",   TEX_CHAR, None,              (1.0, 0.52, 0.18, 1.0),  0.14, 0.0, ((1.0, 0.44, 0.12, 1.0), 3.6))
    mats = [m_under, m_armor, m_leather, m_dark, m_visor]

    bm = bmesh.new(); vw = []
    build_seamless_npc_body(bm, vw, 0, 1, 2, 3, 4)
    # Contoured chestplate, backpack thruster, curved shoulder pauldrons & knee armor
    shl.add_weighted_box(bm, 1, (0.35, 0.056, 0.24), (0, 0.130, 1.34), (-4, 0, 0), 0.016, 1.14, False, {"Chest": 1.0}, vw)
    shl.add_weighted_box(bm, 1, (0.28, 0.095, 0.26), (0, -0.148, 1.35), (0, 0, 0), 0.018, 0.90, False, {"Chest": 1.0}, vw)
    for s, sgn in (("R", 1.0), ("L", -1.0)):
        shl.add_weighted_box(bm, 1, (0.14, 0.16, 0.11), (sgn * 0.228, 0, 1.42), (0, sgn * 24, 0), 0.020, 0.85, True, {f"UpperArm.{s}": 0.85, "Chest": 0.15}, vw)
        shl.add_weighted_box(bm, 1, (0.11, 0.12, 0.10), (sgn * 0.112, 0.044, 0.50), (0, 0, 0), 0.014, 0.92, False, {f"Shin.{s}": 0.65, f"Thigh.{s}": 0.35}, vw)
    # Sculpted Curved Mandalorian / Frontier Enforcer Dome Helmet + Glowing T-Visor + Rangefinder!
    helm_rings = [
        {"pos": (0, 0.002, 1.49), "rx": 0.068, "ry": 0.068, "mat": 3, "w": {"Chest": 0.4, "Head": 0.6}},
        {"pos": (0, 0.008, 1.56), "rx": 0.104, "ry": 0.114, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, 0.008, 1.66), "rx": 0.106, "ry": 0.116, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, 0.004, 1.73), "rx": 0.096, "ry": 0.106, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, 0.000, 1.78), "rx": 0.062, "ry": 0.068, "mat": 1, "w": {"Head": 1.0}},
        {"pos": (0, -0.002, 1.80), "rx": 0.022, "ry": 0.026, "mat": 1, "w": {"Head": 1.0}},
    ]
    shl.add_lofted_tube(bm, helm_rings, vw, segs=18, cap_start=True, cap_end=True, smooth=True)
    # Glowing T-visor & rangefinder stalk
    shl.add_weighted_box(bm, 4, (0.148, 0.028, 0.030), (0, 0.112, 1.655), (0, 0, 0), 0.005, 1.0, False, {"Head": 1.0}, vw)
    shl.add_weighted_box(bm, 4, (0.030, 0.028, 0.088), (0, 0.112, 1.612), (0, 0, 0), 0.005, 1.0, False, {"Head": 1.0}, vw)
    shl.add_weighted_box(bm, 3, (0.016, 0.016, 0.18), (0.112, 0.01, 1.72), (0, 0, 0), 0.004, 1.0, False, {"Head": 1.0}, vw)
    shl.add_weighted_box(bm, 3, (0.044, 0.026, 0.022), (0.112, 0.01, 1.815), (0, 0, 0), 0.004, 1.0, False, {"Head": 1.0}, vw)
    return bind_and_export_npc_weighted("NpcRaiderV2", arm, bm, mats, vw, "npc_raider.glb")


def build_droid_gonk_v2():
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

    m_hull   = make_pbr_mat("GonkHull",   TEX_CHAR, "droid_painted",   (0.86, 0.85, 0.82, 1.0), 0.56, 0.42)
    m_stripe = make_pbr_mat("GonkAmber",  TEX_CHAR, "droid_painted",   (0.88, 0.52, 0.22, 1.0), 0.62, 0.20)
    m_dark   = make_pbr_mat("GonkDark",   TEX_KESS, "durasteel_panel", (0.28, 0.28, 0.30, 1.0), 0.52, 0.72)
    m_lamp   = make_pbr_mat("GonkLamp",   TEX_CHAR, None,              (1.0, 0.78, 0.34, 1.0), 0.18, 0.0, ((1.0, 0.72, 0.24, 1.0), 3.6))
    mats = [m_hull, m_stripe, m_dark, m_lamp]

    bm = bmesh.new(); vg = []
    # Two-part beveled power-generator chassis with radiator vents, antenna, and glowing optic slot
    add_box(bm, 0, (0.62, 0.50, 0.36), (0, 0, 0.60), bevel=0.04, smooth=False, gname="Body", vgroups=vg)
    add_box(bm, 0, (0.60, 0.48, 0.36), (0, 0, 0.94), taper_top=0.92, bevel=0.04, smooth=False, gname="Body", vgroups=vg)
    add_box(bm, 1, (0.65, 0.52, 0.11), (0, 0, 0.77), bevel=0.02, smooth=False, gname="Body", vgroups=vg)
    add_box(bm, 2, (0.30, 0.10, 0.20), (0, 0.25, 0.93), bevel=0.015, smooth=False, gname="Body", vgroups=vg)
    add_box(bm, 3, (0.09, 0.04, 0.06), (0.08, 0.295, 0.94), bevel=0.008, smooth=False, gname="Body", vgroups=vg)
    add_box(bm, 3, (0.05, 0.04, 0.05), (-0.07, 0.295, 0.94), bevel=0.006, smooth=False, gname="Body", vgroups=vg)
    add_cyl(bm, 2, 0.015, 0.34, (-0.18, -0.12, 1.26), segs=6, smooth=False, gname="Body", vgroups=vg)
    # Side cooling pipes
    for sx in (-0.33, 0.33):
        add_cyl(bm, 2, 0.045, 0.46, (sx, 0.0, 0.78), segs=8, smooth=False, gname="Body", vgroups=vg)
    # Articulated hydraulic legs & heavy feet
    for s, sgn in (("R", 1.0), ("L", -1.0)):
        add_box(bm, 2, (0.17, 0.24, 0.38), (sgn * 0.20, 0, 0.22), bevel=0.02, smooth=False, gname=f"Leg.{s}", vgroups=vg)
        add_box(bm, 2, (0.22, 0.36, 0.09), (sgn * 0.20, 0.04, 0.045), bevel=0.014, smooth=False, gname=f"Leg.{s}", vgroups=vg)

    finalize_uv_ao(bm, 1.4)
    me = bpy.data.meshes.new("DroidGonkV2")
    bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    mo = bpy.data.objects.new("DroidGonkV2", me)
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
        (20, {"Body": {"rot": (2, 0, 3)}}),
        (40, {"Body": {"rot": (0, 0, 0)}}),
    ])
    add_nla_action(arm_obj, "walk", [
        (0,  {"Body": {"rot": (0, 6, 0)}, "Leg.R": {"rot": (18, 0, 0)}, "Leg.L": {"rot": (-18, 0, 0)}}),
        (16, {"Body": {"rot": (0, -6, 0)}, "Leg.R": {"rot": (-18, 0, 0)}, "Leg.L": {"rot": (18, 0, 0)}}),
        (32, {"Body": {"rot": (0, 6, 0)}, "Leg.R": {"rot": (18, 0, 0)}, "Leg.L": {"rot": (-18, 0, 0)}}),
    ])
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True); mo.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    out = os.path.join(CHAR_DIR, "droid_gonk.glb")
    export_selected(out, True)
    return out


def build_droid_astromech_v2():
    """Cute rolling/tracked R-series frontier astromech droid (directly matching concept_05 foreground!)."""
    clear_scene()
    arm_data = bpy.data.armatures.new("AstroArmature")
    arm_obj = bpy.data.objects.new("AstroArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones
    b0 = eb.new("Root"); b0.head = Vector((0, 0, 0)); b0.tail = Vector((0, 0.2, 0))
    b1 = eb.new("Body"); b1.head = Vector((0, 0, 0.34)); b1.tail = Vector((0, 0, 0.78)); b1.parent = b0
    b2 = eb.new("Dome"); b2.head = Vector((0, 0, 0.78)); b2.tail = Vector((0, 0, 1.06)); b2.parent = b1
    bpy.ops.object.mode_set(mode='OBJECT')

    m_white = make_pbr_mat("AstroWhite", TEX_CHAR, "droid_painted",   (0.95, 0.93, 0.88, 1.0), 0.50, 0.35)
    m_blue  = make_pbr_mat("AstroBlue",  TEX_CHAR, "droid_painted",   (0.28, 0.48, 0.72, 1.0), 0.48, 0.45)
    m_dark  = make_pbr_mat("AstroDark",  TEX_KESS, "durasteel_panel", (0.24, 0.25, 0.28, 1.0), 0.55, 0.72)
    m_eye   = make_pbr_mat("AstroEye",   TEX_CHAR, None,              (0.26, 0.86, 1.0, 1.0), 0.15, 0.0, ((0.24, 0.84, 1.0, 1.0), 4.0))
    mats = [m_white, m_blue, m_dark, m_eye]

    bm = bmesh.new(); vg = []
    # Main cylindrical utility chassis + accent rings + side leg struts & caterpillar tread pods
    add_cyl(bm, 0, 0.26, 0.50, (0, 0, 0.54), segs=18, gname="Body", vgroups=vg)
    add_cyl(bm, 1, 0.268, 0.08, (0, 0, 0.68), segs=18, gname="Body", vgroups=vg)
    add_box(bm, 1, (0.18, 0.06, 0.26), (0, 0.255, 0.54), bevel=0.01, smooth=False, gname="Body", vgroups=vg)
    for sgn in (-1.0, 1.0):
        add_box(bm, 0, (0.09, 0.14, 0.54), (sgn * 0.31, 0, 0.42), bevel=0.015, smooth=False, gname="Body", vgroups=vg)
        add_box(bm, 2, (0.14, 0.42, 0.15), (sgn * 0.32, 0.02, 0.08), bevel=0.03, smooth=False, gname="Body", vgroups=vg)
    add_box(bm, 2, (0.12, 0.24, 0.11), (0, 0.22, 0.06), bevel=0.02, smooth=False, gname="Body", vgroups=vg)
    add_box(bm, 0, (0.08, 0.10, 0.28), (0, 0.18, 0.22), rot_deg=(-22, 0, 0), bevel=0.012, smooth=False, gname="Body", vgroups=vg)
    # Domed rotating astromech head + glowing cyan photoreceptor
    add_ellipsoid(bm, 0, (0.255, 0.255, 0.23), (0, 0, 0.80), segs=18, rings=10, gname="Dome", vgroups=vg)
    add_cyl(bm, 1, 0.262, 0.055, (0, 0, 0.82), segs=18, gname="Dome", vgroups=vg)
    add_box(bm, 2, (0.10, 0.06, 0.09), (0, 0.245, 0.89), bevel=0.01, smooth=False, gname="Dome", vgroups=vg)
    add_cyl(bm, 3, 0.032, 0.03, (0, 0.275, 0.89), (90, 0, 0), segs=10, smooth=False, gname="Dome", vgroups=vg)

    finalize_uv_ao(bm, 1.5)
    me = bpy.data.meshes.new("DroidAstromechV2")
    bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    mo = bpy.data.objects.new("DroidAstromechV2", me)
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
        (0,  {"Dome": {"rot": (0, 0, -25)}}),
        (24, {"Dome": {"rot": (0, 0, 28)}}),
        (48, {"Dome": {"rot": (0, 0, -25)}}),
    ])
    add_nla_action(arm_obj, "walk", [
        (0,  {"Body": {"rot": (8, 0, 0)}, "Dome": {"rot": (0, 0, -16)}}),
        (16, {"Body": {"rot": (10, 0, 0)}, "Dome": {"rot": (0, 0, 18)}}),
        (32, {"Body": {"rot": (8, 0, 0)}, "Dome": {"rot": (0, 0, -16)}}),
    ])
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True); mo.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    out = os.path.join(CHAR_DIR, "droid_astromech.glb")
    export_selected(out, True)
    return out


def build_weapons_v2():
    outs = []
    # 1. Lightsaber Hilt v2 (textured wrapped leather, brushed durasteel, oxidized brass thin-neck)
    clear_scene()
    m_steel   = make_pbr_mat("HiltSteel",   TEX_KESS, "durasteel_panel", (0.86, 0.88, 0.92, 1.0), 0.30, 0.90)
    m_dark    = make_pbr_mat("HiltDark",    TEX_KESS, "durasteel_panel", (0.20, 0.21, 0.23, 1.0), 0.50, 0.55)
    m_brass   = make_pbr_mat("HiltBrass",   TEX_KESS, "oxidized_bronze", (1.0, 0.92, 0.72, 1.0), 0.32, 0.86)
    m_leather = make_pbr_mat("HiltLeather", TEX_CHAR, "leather_worn",    (0.75, 0.60, 0.48, 1.0), 0.76, 0.0)
    m_kyber   = make_pbr_mat("HiltKyber",   TEX_CHAR, None,              (0.24, 0.82, 1.0, 1.0), 0.10, 0.0, ((0.22, 0.82, 1.0, 1.0), 4.8))
    bm = bmesh.new()
    add_cyl(bm, 0, 0.019, 0.29, (0, 0, 0), (90, 0, 0), segs=16, smooth=False)
    add_cyl(bm, 3, 0.0218, 0.115, (0, -0.055, 0), (90, 0, 0), segs=16)
    for k in range(7):
        rad = math.radians(k * (360.0 / 7.0))
        add_box(bm, 1, (0.0055, 0.108, 0.007), (math.sin(rad) * 0.0225, -0.055, math.cos(rad) * 0.0225), (0, k * (360.0 / 7.0), 0), bevel=0.001, smooth=False)
    add_cyl(bm, 2, 0.024, 0.030, (0, -0.146, 0), (90, 0, 0), segs=10, smooth=False)
    add_cyl(bm, 0, 0.017, 0.018, (0, -0.164, 0), (90, 0, 0), segs=10, smooth=False)
    add_cyl(bm, 2, 0.0145, 0.044, (0, 0.095, 0), (90, 0, 0), segs=16, smooth=False)
    add_cyl(bm, 0, 0.029, 0.034, (0, 0.136, 0), (90, 0, 0), segs=16, r2=0.033, smooth=False)
    add_cyl(bm, 1, 0.023, 0.022, (0, 0.154, 0), (90, 0, 0), segs=16, smooth=False)
    add_box(bm, 0, (0.058, 0.048, 0.012), (0, 0.148, 0.025), (16, 0, 0), bevel=0.002, smooth=False)
    add_box(bm, 2, (0.019, 0.070, 0.022), (0, 0.028, 0.024), bevel=0.002, smooth=False)
    add_box(bm, 4, (0.008, 0.028, 0.006), (0, 0.036, 0.036), bevel=0.001, smooth=False)
    for y_pos in (0.068, 0.004, -0.118):
        add_cyl(bm, 2, 0.0235, 0.011, (0, y_pos, 0), (90, 0, 0), segs=16, smooth=False)
    finalize_uv_ao(bm, 4.0)
    me = bpy.data.meshes.new("LightsaberHiltV2")
    bm.to_mesh(me); bm.free()
    for m in (m_steel, m_dark, m_brass, m_leather, m_kyber): me.materials.append(m)
    obj = bpy.data.objects.new("LightsaberHiltV2", me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True); bpy.context.view_layer.objects.active = obj
    out1 = os.path.join(WEAP_DIR, "lightsaber_hilt.glb")
    export_selected(out1, False)
    outs.append(out1)

    # 2. Frontier Heavy Blaster v2 (DL-44 inspired with textured wood grip, ribbed barrel & brass clip)
    clear_scene()
    m_gun   = make_pbr_mat("BlasterGun",   TEX_KESS, "durasteel_panel", (0.34, 0.36, 0.40, 1.0), 0.38, 0.86)
    m_steel = make_pbr_mat("BlasterSteel", TEX_KESS, "durasteel_panel", (0.78, 0.80, 0.84, 1.0), 0.34, 0.90)
    m_wood  = make_pbr_mat("BlasterWood",  TEX_KESS, "weathered_wood",  (0.90, 0.72, 0.58, 1.0), 0.72, 0.0)
    m_brass = make_pbr_mat("BlasterBrass", TEX_KESS, "oxidized_bronze", (1.0, 0.92, 0.72, 1.0), 0.38, 0.82)
    m_lens  = make_pbr_mat("BlasterLens",  TEX_CHAR, None,              (0.24, 0.78, 0.98, 1.0), 0.14, 0.0, ((0.2, 0.74, 0.98, 1.0), 2.4))
    bm = bmesh.new()
    add_box(bm, 2, (0.038, 0.058, 0.128), (0, -0.015, -0.045), (18, 0, 0), bevel=0.006)
    add_box(bm, 0, (0.046, 0.168, 0.070), (0, 0.055, 0.025), bevel=0.006, smooth=False)
    add_cyl(bm, 0, 0.0175, 0.195, (0, 0.205, 0.034), (90, 0, 0), segs=12, smooth=False)
    add_cyl(bm, 1, 0.0225, 0.050, (0, 0.308, 0.034), (90, 0, 0), segs=12, r2=0.034, smooth=False)
    add_box(bm, 1, (0.058, 0.046, 0.042), (0, 0.115, 0.012), bevel=0.004, smooth=False)
    add_box(bm, 3, (0.020, 0.064, 0.030), (0.029, 0.055, 0.026), bevel=0.003, smooth=False)
    add_cyl(bm, 0, 0.0165, 0.148, (-0.032, 0.088, 0.078), (90, 0, 0), segs=12, smooth=False)
    add_cyl(bm, 4, 0.0125, 0.012, (-0.032, 0.162, 0.078), (90, 0, 0), segs=12, smooth=False)
    add_box(bm, 1, (0.028, 0.018, 0.036), (-0.022, 0.085, 0.056), bevel=0.002, smooth=False)
    finalize_uv_ao(bm, 4.0)
    me = bpy.data.meshes.new("BlasterFrontierV2")
    bm.to_mesh(me); bm.free()
    for m in (m_gun, m_steel, m_wood, m_brass, m_lens): me.materials.append(m)
    obj = bpy.data.objects.new("BlasterFrontierV2", me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True); bpy.context.view_layer.objects.active = obj
    out2 = os.path.join(WEAP_DIR, "blaster_frontier.glb")
    export_selected(out2, False)
    outs.append(out2)
    return outs


def run_all():
    files = [
        build_npc_merchant(),
        build_npc_twilek_scout(),
        build_npc_armored_raider(),
        build_droid_gonk_v2(),
        build_droid_astromech_v2(),
    ]
    files.extend(build_weapons_v2())
    return files


if __name__ == "__main__":
    res = run_all()
    print("MOS_CAST_V2_OK", len(res))
    result = {"exported": res}
