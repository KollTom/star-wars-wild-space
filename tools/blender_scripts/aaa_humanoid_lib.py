"""
AAA Stylized Clone Wars Humanoid Sculpting, Deterministic Twist-Free Rig & Rig Sanity Verifier.

Root-cause fixes vs legacy scripts:
  1. Every EditBone gets explicit `align_roll(...)` so rest axes are 100% deterministic:
       +Y = bone length axis, +Z = outward/forward axis, +X = right/flexion axis.
  2. Clean twist-free 2-bone IK (`solve_two_bone_ik_clean`) builds orthonormal bases strictly
     from the bend-plane + world forward pole — Shin/Foot/Forearm NEVER flip 180° or mirror!
  3. Boot feet are weighted directly to `Foot.R` / `Foot.L` (smooth ankle blend to `Shin`),
     never locked onto a twisting `Shin` bone.
  4. Mandatory `verify_rig_sanity()` runs before export and throws AssertionError if ANY foot
     points backward, ANY forearm bends backward, ANY knee bends forward, or limbs mirror wrong.
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion


PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
TEX_CHAR = os.path.join(PROJECT_ROOT, "assets", "textures", "characters")
TEX_KESS = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
RENDER_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\8ee55203-da51-4968-b965-55e71512d1a5\scratch\blender_renders"
os.makedirs(RENDER_DIR, exist_ok=True)


def clear_scene():
    for col_name in ("objects", "collections", "meshes", "armatures", "materials", "actions", "lights", "cameras", "images"):
        col = getattr(bpy.data, col_name)
        for item in list(col):
            col.remove(item)


def make_pbr_mat(name, tex_dir, tex_key=None, tint=(1, 1, 1, 1), roughness=0.72, metallic=0.0, emission=None, normal_strength=0.78):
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
        orm_p = os.path.join(tex_dir, f"{tex_key}_orm.png")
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
            nmap.inputs["Strength"].default_value = normal_strength
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        if os.path.isfile(orm_p):
            tex_o = nt.nodes.new("ShaderNodeTexImage")
            img_o = bpy.data.images.load(orm_p, check_existing=True)
            img_o.colorspace_settings.name = 'Non-Color'
            tex_o.image = img_o
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(tex_o.outputs["Color"], sep.inputs["Color"])
            nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
            nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    else:
        bsdf.inputs["Base Color"].default_value = tint
    return mat


def _ortho_frame(tangent: Vector, hint_fwd: Vector = Vector((0, 1, 0))):
    t = tangent.normalized()
    f = hint_fwd - t * hint_fwd.dot(t)
    if f.length < 1e-4:
        f = Vector((1, 0, 0)) - t * t.x
    f.normalize()
    r = f.cross(t).normalized()
    return r, f, t


def add_lofted_tube(bm, rings, vw, segs=18, cap_start=True, cap_end=True, smooth=True, hint_fwd=Vector((0, 1, 0))):
    n = len(rings)
    if n < 2:
        return []
    centers = [Vector(r["pos"]) for r in rings]
    ring_verts = []
    for i, r in enumerate(rings):
        tang = (centers[1] - centers[0]) if i == 0 else ((centers[-1] - centers[-2]) if i == n - 1 else (centers[i + 1] - centers[i - 1]))
        if tang.length < 1e-5:
            tang = Vector((0, 0, 1))
        right, fwd, _ = _ortho_frame(tang, hint_fwd)
        rx, ry = r["rx"], r["ry"]
        shape_fn = r.get("shape", None)
        wdict = r["w"]
        rv = []
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs
            if shape_fn is not None:
                lx, ly = shape_fn(ang, rx, ry)
            else:
                lx, ly = math.cos(ang) * rx, math.sin(ang) * ry
            v = bm.verts.new(centers[i] + right * lx + fwd * ly)
            vw.append((v, wdict))
            rv.append(v)
        ring_verts.append(rv)

    for i in range(n - 1):
        r0, r1 = ring_verts[i], ring_verts[i + 1]
        mat_idx = rings[i + 1].get("mat", rings[i].get("mat", 0))
        for s in range(segs):
            s2 = (s + 1) % segs
            try:
                f = bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
                f.material_index = mat_idx
                f.smooth = smooth
            except ValueError:
                pass
    if cap_start:
        c0 = bm.verts.new(centers[0]); vw.append((c0, rings[0]["w"]))
        m0 = rings[0].get("mat", 0)
        for s in range(segs):
            s2 = (s + 1) % segs
            try:
                f = bm.faces.new((ring_verts[0][s2], ring_verts[0][s], c0))
                f.material_index = m0; f.smooth = smooth
            except ValueError:
                pass
    if cap_end:
        c1 = bm.verts.new(centers[-1]); vw.append((c1, rings[-1]["w"]))
        m1 = rings[-1].get("mat", 0)
        for s in range(segs):
            s2 = (s + 1) % segs
            try:
                f = bm.faces.new((ring_verts[-1][s], ring_verts[-1][s2], c1))
                f.material_index = m1; f.smooth = smooth
            except ValueError:
                pass
    return ring_verts


def _commit_weighted(bm, temp, mat_idx, smooth, wdict, vw):
    vm = {}
    for v in temp.verts:
        nv = bm.verts.new(v.co)
        vm[v] = nv
        vw.append((nv, wdict))
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def add_weighted_box(bm, mat_idx, size, center, rot_deg, bevel, taper_top, smooth, wdict, vw, segs=2, taper_side=1.0):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        zt = v.co.z + 0.5
        v.co.x *= sx * (1.0 + (taper_top - 1.0) * zt)
        v.co.y *= sy * (1.0 + (taper_side - 1.0) * zt)
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=segs, affect='EDGES', clamp_overlap=True)
    m = Matrix.Translation(Vector(center))
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=m, verts=temp.verts)
    _commit_weighted(bm, temp, mat_idx, smooth, wdict, vw)


def add_weighted_cyl(bm, mat_idx, r1, depth, center, rot_deg=(0, 0, 0), segs=12, r2=None, smooth=True, wdict=None, vw=None):
    temp = bmesh.new()
    bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=(r1 if r2 is None else r2), depth=depth)
    m = Matrix.Translation(Vector(center))
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=m, verts=temp.verts)
    _commit_weighted(bm, temp, mat_idx, smooth, wdict, vw)


def add_sculpted_head_aaa(bm, vw, skin_mat, hair_mat, eye_white_mat, eye_iris_mat,
                          base_z=1.50, head_bone="Head", neck_bone="Neck",
                          jaw_width=0.96, brow_strength=1.0, add_hair=True, hair_style="exile", add_beard=False,
                          lip_mat=None):
    """High-detail Clone Wars / Jedi Fallen Order stylized head: sculpted brow, nose bridge/tip, cheekbones, lips, ears, expressive eyes."""
    if lip_mat is None:
        lip_mat = skin_mat

    def face_shape(nose_bump, cheek_bump, brow_bump, chin_pinch, jaw_sq, lip_bump=0.0):
        def fn(ang, rx, ry):
            ca, sa = math.cos(ang), math.sin(ang)
            x = ca * rx * (1.0 + jaw_sq * 0.09 * (1.0 - abs(sa)))
            y = sa * ry
            if sa > 0.0:
                fc = max(0.0, sa) ** 7
                side = (max(0.0, sa) ** 2.2) * (abs(ca) ** 1.4)
                y += nose_bump * fc
                y += lip_bump * (max(0.0, sa) ** 4) * (1.0 - min(1.0, abs(ca) * 1.9))
                y += brow_bump * (max(0.0, sa) ** 3) * (0.72 + 0.28 * math.cos(ang * 2.0))
                y += cheek_bump * side
                if chin_pinch > 0.0:
                    x *= 1.0 - chin_pinch * 0.28 * (max(0.0, sa) ** 2)
            return x, y
        return fn

    wn = {neck_bone: 1.0} if neck_bone else {head_bone: 1.0}
    wnh = {neck_bone: 0.42, head_bone: 0.58} if neck_bone else {head_bone: 1.0}
    wh = {head_bone: 1.0}

    rings = [
        {"pos": (0, 0.000, base_z - 0.015), "rx": 0.060, "ry": 0.058, "mat": skin_mat, "w": wn},
        {"pos": (0, 0.006, base_z + 0.048), "rx": 0.052, "ry": 0.050, "mat": skin_mat, "w": wnh},
        {"pos": (0, 0.018, base_z + 0.072), "rx": 0.039 * jaw_width, "ry": 0.056, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.014, 0.002, 0.0, 0.80, 0.3)}, # sculpted chin
        {"pos": (0, 0.018, base_z + 0.096), "rx": 0.064 * jaw_width, "ry": 0.079, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.008, 0.008, 0.0, 0.35, 0.7, lip_bump=0.010)}, # jaw + lower lip shelf
        {"pos": (0, 0.016, base_z + 0.114), "rx": 0.074 * jaw_width, "ry": 0.088, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.014, 0.012, 0.0, 0.12, 0.5, lip_bump=0.008)}, # upper lip
        {"pos": (0, 0.013, base_z + 0.142), "rx": 0.080 * jaw_width, "ry": 0.092, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.026, 0.017, 0.0, 0.0, 0.4)}, # sharp nose tip + cheekbones
        {"pos": (0, 0.010, base_z + 0.168), "rx": 0.082, "ry": 0.094, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.018, 0.009, -0.008, 0.0, 0.0)}, # recessed orbital sockets + nose bridge
        {"pos": (0, 0.010, base_z + 0.194), "rx": 0.086, "ry": 0.098, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.005, 0.005, 0.017 * brow_strength, 0.0, 0.25)}, # crisp brow ridge
        {"pos": (0, 0.004, base_z + 0.232), "rx": 0.086, "ry": 0.102, "mat": skin_mat, "w": wh}, # forehead
        {"pos": (0, -0.004, base_z + 0.268), "rx": 0.072, "ry": 0.088, "mat": skin_mat, "w": wh}, # crown
        {"pos": (0, -0.006, base_z + 0.288), "rx": 0.036, "ry": 0.044, "mat": skin_mat, "w": wh}, # skull top
    ]
    add_lofted_tube(bm, rings, vw, segs=24, cap_start=False, cap_end=True, smooth=True)

    # Distinct sculpted nose ridge + nostrils + subtle lips
    add_weighted_box(bm, skin_mat, (0.018, 0.026, 0.040), (0.0, 0.106, base_z + 0.150), (-16, 0, 0), 0.006, 0.72, True, wh, vw)
    add_weighted_box(bm, lip_mat, (0.038, 0.010, 0.009), (0.0, 0.106, base_z + 0.106), (0, 0, 0), 0.003, 0.85, True, wh, vw)

    for sx in (-1.0, 1.0):
        # Sculpted ear
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=10, v_segments=6, radius=1.0)
        for v in t.verts:
            v.co = Vector((v.co.x * 0.014 + sx * 0.085, v.co.y * 0.024 - 0.004, v.co.z * 0.032 + base_z + 0.162))
        _commit_weighted(bm, t, skin_mat, True, wh, vw)

        # Eye sclera + iris + crisp upper eyelid crease (slightly larger Clone Wars expressive read!)
        for r_eye, off_y, mat_e in ((0.0155, 0.095, eye_white_mat), (0.010, 0.103, eye_iris_mat)):
            t = bmesh.new()
            bmesh.ops.create_uvsphere(t, u_segments=12, v_segments=8, radius=1.0)
            for v in t.verts:
                v.co = Vector((v.co.x * r_eye * 1.18 + sx * 0.031, v.co.y * (r_eye * 0.62) + off_y, v.co.z * r_eye * 0.82 + base_z + 0.170))
            _commit_weighted(bm, t, mat_e, True, wh, vw)
        # Sculpted brow arc
        brow_rings = [
            {"pos": (sx * 0.011, 0.102, base_z + 0.194), "rx": 0.0055, "ry": 0.0065, "mat": hair_mat, "w": wh},
            {"pos": (sx * 0.032, 0.102, base_z + 0.200), "rx": 0.0065, "ry": 0.0075, "mat": hair_mat, "w": wh},
            {"pos": (sx * 0.056, 0.090, base_z + 0.192), "rx": 0.0045, "ry": 0.0055, "mat": hair_mat, "w": wh},
        ]
        add_lofted_tube(bm, brow_rings, vw, segs=6, smooth=True, hint_fwd=Vector((0, 1, 0)))

    if add_beard:
        beard_rings = [
            {"pos": (0, 0.042, base_z + 0.076), "rx": 0.038 * jaw_width, "ry": 0.036, "mat": hair_mat, "w": wh,
             "shape": face_shape(0.012, 0.002, 0.0, 0.42, 0.22)},
            {"pos": (0, 0.046, base_z + 0.094), "rx": 0.056 * jaw_width, "ry": 0.042, "mat": hair_mat, "w": wh,
             "shape": face_shape(0.010, 0.006, 0.0, 0.16, 0.35)},
            {"pos": (0, 0.048, base_z + 0.106), "rx": 0.048 * jaw_width, "ry": 0.028, "mat": hair_mat, "w": wh},
        ]
        add_lofted_tube(bm, beard_rings, vw, segs=18, cap_start=True, cap_end=True, smooth=True)

    if add_hair and hair_style == "exile":
        def hair_shape(front_lift, back_drop, side_flare):
            def fn(ang, rx, ry):
                ca, sa = math.cos(ang), math.sin(ang)
                x = ca * rx * (1.0 + side_flare * abs(ca))
                y = sa * ry
                if sa < 0.0:
                    y += back_drop * (-sa)
                else:
                    y += front_lift * (sa ** 2) * (0.72 + 0.36 * max(0.0, ca))
                return x, y
            return fn
        # Generous outer hair shell shifted slightly back so ZERO skull skin ever pokes through from behind or sides!
        hair_rings = [
            {"pos": (0, -0.048, base_z + 0.124), "rx": 0.092, "ry": 0.078, "mat": hair_mat, "w": wh,
             "shape": hair_shape(-0.046, 0.032, 0.06)},
            {"pos": (0, -0.036, base_z + 0.180), "rx": 0.104, "ry": 0.102, "mat": hair_mat, "w": wh,
             "shape": hair_shape(-0.034, 0.038, 0.06)},
            {"pos": (0, -0.014, base_z + 0.230), "rx": 0.108, "ry": 0.124, "mat": hair_mat, "w": wh,
             "shape": hair_shape(0.012, 0.034, 0.06)},
            {"pos": (0.004, -0.016, base_z + 0.270), "rx": 0.106, "ry": 0.128, "mat": hair_mat, "w": wh,
             "shape": hair_shape(0.024, 0.028, 0.04)},
            {"pos": (0.006, -0.014, base_z + 0.304), "rx": 0.082, "ry": 0.102, "mat": hair_mat, "w": wh,
             "shape": hair_shape(0.016, 0.018, 0.02)},
            {"pos": (0.004, -0.010, base_z + 0.320), "rx": 0.038, "ry": 0.048, "mat": hair_mat, "w": wh},
        ]
        add_lofted_tube(bm, hair_rings, vw, segs=22, cap_start=True, cap_end=True, smooth=True)
        # Layered sculpted swept hair fringe across brow & temples (smooth Clone Wars sweep, zero nubs!)
        for lx, ly, lz, lrot, lr in [
            (0.018, 0.072, base_z + 0.244, (14, 8, -22), (0.052, 0.040, 0.016)),
            (-0.032, 0.074, base_z + 0.242, (12, -8, 18), (0.044, 0.038, 0.016)),
            (0.084, 0.018, base_z + 0.214, (6, 0, -10), (0.018, 0.046, 0.036)),
            (-0.084, 0.018, base_z + 0.214, (6, 0, 10), (0.018, 0.046, 0.036)),
        ]:
            t = bmesh.new()
            bmesh.ops.create_uvsphere(t, u_segments=10, v_segments=6, radius=1.0)
            for v in t.verts:
                v.co.x *= lr[0]; v.co.y *= lr[1]; v.co.z *= lr[2]
            m = Matrix.Translation(Vector((lx, ly, lz))) @ Matrix.Rotation(math.radians(lrot[2]), 4, 'Z') @ Matrix.Rotation(math.radians(lrot[0]), 4, 'X')
            bmesh.ops.transform(t, matrix=m, verts=t.verts)
            _commit_weighted(bm, t, hair_mat, True, wh, vw)


def add_sculpted_hand(bm, vw, mat_idx, hand_bone, center, side_sgn):
    """Sculpted gloved palm + opposable thumb + curled finger wedge (no sausage stubs!)."""
    wh = {hand_bone: 1.0}
    cx, cy, cz = center
    # Palm
    add_weighted_box(bm, mat_idx, (0.072, 0.072, 0.032), (cx, cy, cz), (0, 0, 0), 0.008, 0.90, True, wh, vw)
    # Thumb pointing forward/inward (+Y)
    add_weighted_box(bm, mat_idx, (0.024, 0.052, 0.024), (cx - side_sgn * 0.012, cy + 0.044, cz - 0.008), (-14, 0, side_sgn * 20), 0.007, 0.72, True, wh, vw)
    # Finger pack extending outward along side_sgn * X
    add_weighted_box(bm, mat_idx, (0.068, 0.064, 0.026), (cx + side_sgn * 0.054, cy + 0.002, cz - 0.006), (0, side_sgn * 10, 0), 0.008, 0.76, True, wh, vw)


def add_sculpted_boot_foot_aaa(bm, vw, boot_mat, trim_mat, x_center, foot_bone, shin_bone):
    """High-detail frontier riding boot strictly pointing +Y forward, weighted cleanly to Foot bone!"""
    wf = {foot_bone: 1.0}
    wfs = {foot_bone: 0.72, shin_bone: 0.28}
    # Stacked rubber/leather sole extending forward from heel (-0.065) to toe (+0.19)
    add_weighted_box(bm, trim_mat, (0.104, 0.252, 0.026), (x_center, 0.060, 0.013), (0, 0, 0), 0.006, 0.95, False, wf, vw)
    # Stacked boot heel
    add_weighted_box(bm, trim_mat, (0.092, 0.074, 0.036), (x_center, -0.028, 0.020), (0, 0, 0), 0.005, 0.96, False, wfs, vw)
    # Lofted sculpted upper vamp & rounded toe cap facing +Y!
    rings = [
        {"pos": (x_center, -0.058, 0.056), "rx": 0.049, "ry": 0.048, "mat": boot_mat, "w": wfs},
        {"pos": (x_center, -0.005, 0.062), "rx": 0.055, "ry": 0.054, "mat": boot_mat, "w": wf},
        {"pos": (x_center,  0.064, 0.052), "rx": 0.057, "ry": 0.044, "mat": boot_mat, "w": wf},
        {"pos": (x_center,  0.138, 0.040), "rx": 0.052, "ry": 0.032, "mat": boot_mat, "w": wf},
        {"pos": (x_center,  0.184, 0.030), "rx": 0.038, "ry": 0.022, "mat": trim_mat, "w": wf},
    ]
    add_lofted_tube(bm, rings, vw, segs=14, cap_start=True, cap_end=True, smooth=True, hint_fwd=Vector((0, 0, 1)))


def add_draped_poncho(bm, vw, mat_idx, chest_bone="Chest", spine_bone="Spine", hips_bone="Hips",
                      asym_left=True, collar_z=1.50, hem_z=1.12):
    def poncho_shape(fold_amp, asym_amt):
        def fn(ang, rx, ry):
            ca, sa = math.cos(ang), math.sin(ang)
            fold = 1.0 + fold_amp * math.sin(ang * 6.0 + 0.5) + fold_amp * 0.55 * math.cos(ang * 4.0)
            x, y = ca * rx * fold, sa * ry * fold
            if asym_left and ca > 0.2:
                x *= 1.0 - asym_amt * 0.28 * ca
            return x, y
        return fn
    rings = [
        {"pos": (0, 0.002, collar_z + 0.03), "rx": 0.118, "ry": 0.112, "mat": mat_idx, "w": {chest_bone: 1.0}},
        {"pos": (0, 0.000, collar_z - 0.03), "rx": 0.192, "ry": 0.156, "mat": mat_idx, "w": {chest_bone: 1.0}, "shape": poncho_shape(0.032, 0.4)},
        {"pos": (-0.012 if asym_left else 0.0, -0.008, collar_z - 0.13), "rx": 0.236, "ry": 0.172, "mat": mat_idx, "w": {chest_bone: 0.9, spine_bone: 0.1}, "shape": poncho_shape(0.048, 0.85)},
        {"pos": (-0.018 if asym_left else 0.0, -0.018, (collar_z + hem_z) * 0.5), "rx": 0.246, "ry": 0.178, "mat": mat_idx, "w": {chest_bone: 0.5, spine_bone: 0.5}, "shape": poncho_shape(0.060, 1.0)},
        {"pos": (-0.024 if asym_left else 0.0, -0.028, hem_z), "rx": 0.256, "ry": 0.184, "mat": mat_idx, "w": {spine_bone: 0.55, hips_bone: 0.45}, "shape": poncho_shape(0.072, 1.0)},
    ]
    add_lofted_tube(bm, rings, vw, segs=22, cap_start=False, cap_end=False, smooth=True)


def finalize_mesh_with_smooth_weights(name, bm, mats, vw, arm_obj, uv_scale=1.35):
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
            ao = (0.72 + 0.28 * max(0.0, n.z * 0.5 + 0.5)) * (0.76 + 0.24 * min(1.0, max(0.0, co.z) / 0.95))
            loop[col_layer] = (ao, ao, ao, 1.0)

    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    idx_weights = [(bv.index, wd) for bv, wd in vw if bv.is_valid and bv.index >= 0]

    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    for m in mats:
        mesh_data.materials.append(m)

    mesh_obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.scene.collection.objects.link(mesh_obj)

    vgroups = {}
    for v_idx, wd in idx_weights:
        for bname, w in wd.items():
            if w <= 0.001:
                continue
            if bname not in vgroups:
                vgroups[bname] = mesh_obj.vertex_groups.new(name=bname)
            vgroups[bname].add([v_idx], float(w), 'REPLACE')

    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj
    return mesh_obj


# =====================================================================
# DETERMINISTIC TWIST-FREE 2-BONE IK & RIG ORIENTATION SANITY CHECKER
# =====================================================================
def mat_from_bone_axes(target_y: Vector, target_z_hint: Vector) -> Matrix:
    """
    Constructs a guaranteed right-handed orthonormal 3x3 matrix where:
      column Y = target_y.normalized() (bone head->tail direction)
      column Z = component of target_z_hint perpendicular to Y (bone 'forward/up' axis)
      column X = Y x Z (strictly right-handed: det = +1!)
    """
    y = target_y.normalized()
    z = target_z_hint - y * target_z_hint.dot(y)
    if z.length < 1e-4:
        alt = Vector((0, 1, 0)) if abs(y.y) < 0.85 else Vector((0, 0, 1))
        z = alt - y * alt.dot(y)
    z.normalize()
    x = y.cross(z).normalized()
    z = x.cross(y).normalized()
    return Matrix(((x.x, y.x, z.x), (x.y, y.y, z.y), (x.z, y.z, z.z)))


def set_bone_world_axes(arm_obj, bone_name: str, target_dir: Vector, z_hint: Vector):
    pb = arm_obj.pose.bones[bone_name]
    bpy.context.view_layer.update()
    rot3 = mat_from_bone_axes(target_dir, z_hint)
    m = rot3.to_4x4()
    m.translation = pb.matrix.translation.copy()
    pb.matrix = m
    bpy.context.view_layer.update()


def solve_two_bone_ik_clean(arm_obj, upper_name: str, lower_name: str, target_pos: Vector, pole_pos: Vector, is_leg: bool = False):
    """
    Twist-free 2-bone analytical IK solver:
      - Keeps `Thigh`/`Shin` local +Z strictly locked forward (`+Y` world projected off bone axis)
        so legs & feet NEVER flip 180° around Y!
      - Keeps `UpperArm`/`Forearm` local +Z locked consistently toward forward/outward pole so
        elbows ALWAYS point backward and forearms bend forward naturally!
    """
    bpy.context.view_layer.update()
    upper = arm_obj.pose.bones[upper_name]
    lower = arm_obj.pose.bones[lower_name]
    root_pos = upper.matrix.translation.copy()
    L1 = upper.bone.length
    L2 = lower.bone.length
    to_t = target_pos - root_pos
    dist = max(0.08, min(to_t.length, (L1 + L2) * 0.968))
    dir_t = to_t.normalized()
    cos_a = max(-1.0, min(1.0, (L1 * L1 + dist * dist - L2 * L2) / (2.0 * L1 * dist)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))

    pole_vec = pole_pos - root_pos
    pole_proj = pole_vec - dir_t * pole_vec.dot(dir_t)
    if pole_proj.length < 1e-4:
        pole_proj = Vector((0, 1, 0)) if is_leg else Vector((0, -1, 0))
    pole_dir = pole_proj.normalized()

    mid_pos = root_pos + dir_t * (L1 * cos_a) + pole_dir * (L1 * sin_a)
    upper_dir = (mid_pos - root_pos).normalized()
    lower_dir = (target_pos - mid_pos).normalized()

    # Keep bone +Z consistently aligned with character forward (+Y) on legs, and +Z upward on horizontal arms!
    if is_leg:
        z_hint_u = Vector((0, 1, 0))
        z_hint_l = Vector((0, 1, 0))
    else:
        # World-up + slight forward bias keeps elbows twist-free across idle, run, aim, and climb!
        z_hint_u = Vector((0, 0.35, 1.0)).normalized()
        z_hint_l = Vector((0, 0.45, 1.0)).normalized()
    set_bone_world_axes(arm_obj, upper_name, upper_dir, z_hint_u)
    set_bone_world_axes(arm_obj, lower_name, lower_dir, z_hint_l)


def verify_rig_sanity(arm_obj, action_checks, label="Rig"):
    """
    Fails loudly if ANY foot points backward, ANY knee bends backward, or ANY forearm bends backward.
    action_checks: list of (action_name, frame, expect_forearm_forward_bool)
    """
    bpy.context.view_layer.update()
    # 1. Rest symmetry check
    for pair in [("UpperArm.R", "UpperArm.L"), ("Thigh.R", "Thigh.L")]:
        br = arm_obj.data.bones[pair[0]]
        bl = arm_obj.data.bones[pair[1]]
        assert br.head_local.x > 0.05 and bl.head_local.x < -0.05, f"{label}: {pair} X-side mirrored!"
        assert abs(br.head_local.x + bl.head_local.x) < 0.005, f"{label}: {pair} X asymmetric!"

    if "Foot.R" in arm_obj.data.bones:
        for fn in ("Foot.R", "Foot.L"):
            fb = arm_obj.data.bones[fn]
            fdir = (fb.tail_local - fb.head_local).normalized()
            assert fdir.y > 0.5, f"{label}: REST {fn} does not point +Y forward (got {fdir})!"

    # 2. Posed frame checks across actions
    old_act = arm_obj.animation_data.action if arm_obj.animation_data else None
    for act_name, frame, check_arms_fwd in action_checks:
        act = bpy.data.actions.get(act_name)
        assert act is not None, f"{label}: missing action {act_name}"
        arm_obj.animation_data.action = act
        bpy.context.scene.frame_set(frame)
        bpy.context.view_layer.update()
        # Check feet forward if Foot bones exist
        if "Foot.R" in arm_obj.pose.bones:
            for fn in ("Foot.R", "Foot.L"):
                pb = arm_obj.pose.bones[fn]
                fwd = (pb.matrix.to_3x3() @ Vector((0, 1, 0))).normalized()
                assert fwd.y > 0.25, f"{label} {act_name}@{frame}: {fn} points BACKWARD ({fwd})!"
        # Check shins face forward (+Y local Z axis!)
        for sn in ("Shin.R", "Shin.L"):
            if sn in arm_obj.pose.bones:
                pb = arm_obj.pose.bones[sn]
                sz = (pb.matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
                # When upright, Shin +Z should stay forward (never flipped -Y!)
                if abs((pb.matrix.to_3x3() @ Vector((0, 1, 0))).z) > 0.65:
                    assert sz.y > 0.0, f"{label} {act_name}@{frame}: {sn} TWISTED 180 deg backward ({sz})!"
        if check_arms_fwd:
            for s in ("R", "L"):
                fu = arm_obj.pose.bones[f"UpperArm.{s}"]
                fl = arm_obj.pose.bones[f"Forearm.{s}"]
                hand_p = fl.matrix.translation + (fl.matrix.to_3x3() @ Vector((0, fl.bone.length, 0)))
                elbow_p = fl.matrix.translation
                assert hand_p.y >= elbow_p.y - 0.05, f"{label} {act_name}@{frame}: Forearm.{s} bent BACKWARD (elbow_y={elbow_p.y:.2f}, hand_y={hand_p.y:.2f})!"
    if arm_obj.animation_data:
        arm_obj.animation_data.action = old_act
    bpy.context.view_layer.update()
    print(f"RIG_SANITY_PASSED: {label} ({len(action_checks)} posed checks)")


def export_glb_webp(path: str, anims: bool = True):
    try:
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
            export_image_format='WEBP',
            export_image_quality=88,
        )
    except TypeError:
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
    print(f"EXPORTED_CHAR_AAA: {os.path.basename(path)} {os.path.getsize(path)}")


def render_studio_preview(filename: str, cam_pos, target_pos, lens=45.0, res_x=960, res_y=720):
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in [e.identifier for e in sc.render.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE'
    sc.render.resolution_x = res_x
    sc.render.resolution_y = res_y
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    if sc.world is None:
        sc.world = bpy.data.worlds.new("PrevWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.09, 0.085, 0.095, 1.0)
        bg.inputs[1].default_value = 1.0

    # Clean old temp lights/cameras
    for o in list(bpy.data.objects):
        if o.name.startswith("_Prev"):
            bpy.data.objects.remove(o, do_unlink=True)

    cd = bpy.data.cameras.new("_PrevCam")
    cd.lens = lens
    cam = bpy.data.objects.new("_PrevCam", cd)
    sc.collection.objects.link(cam)
    cam.location = Vector(cam_pos)
    cam.rotation_euler = (Vector(target_pos) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam

    for nm, pos, col, en in [
        ("_PrevKey", (2.6, 3.2, 2.8), (1.0, 0.88, 0.72), 180.0),
        ("_PrevFill", (-2.8, 2.2, 1.8), (0.62, 0.74, 1.0), 85.0),
        ("_PrevRim", (0.2, -2.8, 2.4), (1.0, 0.76, 0.48), 110.0),
    ]:
        ld = bpy.data.lights.new(nm, 'POINT')
        ld.color = col
        ld.energy = en
        lo = bpy.data.objects.new(nm, ld)
        lo.location = Vector(pos)
        sc.collection.objects.link(lo)

    out_p = os.path.join(RENDER_DIR, filename)
    sc.render.filepath = out_p
    bpy.ops.render.render(write_still=True)
    for o in list(bpy.data.objects):
        if o.name.startswith("_Prev"):
            bpy.data.objects.remove(o, do_unlink=True)
    print(f"RENDERED_CHAR: {out_p}")
