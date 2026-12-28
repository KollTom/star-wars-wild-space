"""
Shared AAA Stylized Clone Wars / Ralph McQuarrie Seamless Humanoid Mesh Sculpting Library.
Builds continuous multi-ring lofted anatomical bodies, limbs, sculpted heads, draped ponchos/cloaks,
and curved boots with smooth dual-bone vertex weights (ZERO disconnected doll joints or gaps!).
"""
import math
import bmesh
from mathutils import Vector, Matrix


def _ortho_frame(tangent: Vector, hint_fwd: Vector = Vector((0, 1, 0))):
    t = tangent.normalized()
    f = hint_fwd - t * hint_fwd.dot(t)
    if f.length < 1e-4:
        f = Vector((1, 0, 0)) - t * t.x
    f.normalize()
    r = f.cross(t).normalized()
    return r, f, t


def add_lofted_tube(bm, rings, vert_weights_out, segs=16, cap_start=True, cap_end=True, smooth=True, hint_fwd=Vector((0, 1, 0))):
    """
    rings: list of dicts:
      {
        "pos": (x, y, z),
        "rx": float,        # half-width along right axis
        "ry": float,        # half-depth along forward axis
        "mat": int,         # material index for strip ending at this ring
        "w": {bone: weight},# smooth vertex weights
        "shape": callable(ang, rx, ry) -> (dx, dy) optional custom cross-section!
      }
    """
    n = len(rings)
    if n < 2:
        return []
    centers = [Vector(r["pos"]) for r in rings]
    ring_verts = []

    for i, r in enumerate(rings):
        if i == 0:
            tang = centers[1] - centers[0]
        elif i == n - 1:
            tang = centers[-1] - centers[-2]
        else:
            tang = centers[i + 1] - centers[i - 1]
        if tang.length < 1e-5:
            tang = Vector((0, 0, 1))
        right, fwd, _ = _ortho_frame(tang, hint_fwd)
        rx = r["rx"]
        ry = r["ry"]
        shape_fn = r.get("shape", None)
        wdict = r["w"]
        rv = []
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs
            if shape_fn is not None:
                lx, ly = shape_fn(ang, rx, ry)
            else:
                lx = math.cos(ang) * rx
                ly = math.sin(ang) * ry
            co = centers[i] + right * lx + fwd * ly
            v = bm.verts.new(co)
            vert_weights_out.append((v, wdict))
            rv.append(v)
        ring_verts.append(rv)

    for i in range(n - 1):
        r0 = ring_verts[i]
        r1 = ring_verts[i + 1]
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
        c0 = bm.verts.new(centers[0])
        vert_weights_out.append((c0, rings[0]["w"]))
        m0 = rings[0].get("mat", 0)
        for s in range(segs):
            s2 = (s + 1) % segs
            try:
                f = bm.faces.new((ring_verts[0][s2], ring_verts[0][s], c0))
                f.material_index = m0
                f.smooth = smooth
            except ValueError:
                pass
    if cap_end:
        c1 = bm.verts.new(centers[-1])
        vert_weights_out.append((c1, rings[-1]["w"]))
        m1 = rings[-1].get("mat", 0)
        for s in range(segs):
            s2 = (s + 1) % segs
            try:
                f = bm.faces.new((ring_verts[-1][s], ring_verts[-1][s2], c1))
                f.material_index = m1
                f.smooth = smooth
            except ValueError:
                pass
    return ring_verts


def add_sculpted_head(bm, vert_weights_out, skin_mat, hair_mat, eye_white_mat, eye_iris_mat,
                      base_z=1.50, head_bone="Head", neck_bone="Neck",
                      jaw_width=0.96, brow_strength=1.0, add_hair=True, hair_style="exile", add_beard=False):
    """Continuous anatomical Clone Wars stylized head + integrated nose/jaw/brow + real eyes + conforming hair."""

    def face_shape(nose_bump, cheek_bump, brow_bump, chin_pinch, jaw_sq):
        def fn(ang, rx, ry):
            ca = math.cos(ang)
            sa = math.sin(ang)
            # Subtle squareness along jawline for Clone Wars angularity
            x = ca * rx * (1.0 + jaw_sq * 0.08 * (1.0 - abs(sa)))
            y = sa * ry
            # Front of face is +Y (sa > 0)
            if sa > 0.0:
                front_center = max(0.0, sa) ** 6
                cheek_side = (max(0.0, sa) ** 2) * (abs(ca) ** 1.5)
                y += nose_bump * front_center
                y += brow_bump * (max(0.0, sa) ** 3) * (0.65 + 0.35 * math.cos(ang * 2.0))
                y += cheek_bump * cheek_side
                if chin_pinch > 0.0:
                    x *= 1.0 - chin_pinch * 0.25 * (max(0.0, sa) ** 2)
            return x, y
        return fn

    wn = {neck_bone: 1.0} if neck_bone else {head_bone: 1.0}
    wnh = {neck_bone: 0.45, head_bone: 0.55} if neck_bone else {head_bone: 1.0}
    wh = {head_bone: 1.0}

    rings = [
        {"pos": (0, 0.002, base_z - 0.01), "rx": 0.058, "ry": 0.056, "mat": skin_mat, "w": wn},
        {"pos": (0, 0.006, base_z + 0.055), "rx": 0.050, "ry": 0.049, "mat": skin_mat, "w": wnh},
        {"pos": (0, 0.016, base_z + 0.078), "rx": 0.042 * jaw_width, "ry": 0.054, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.016, 0.004, 0.0, 0.75, 0.3)},  # Chin tip
        {"pos": (0, 0.016, base_z + 0.108), "rx": 0.068 * jaw_width, "ry": 0.082, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.012, 0.008, 0.0, 0.25, 0.8)},  # Jawline / mouth
        {"pos": (0, 0.012, base_z + 0.142), "rx": 0.079 * jaw_width, "ry": 0.092, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.022, 0.014, 0.0, 0.0, 0.4)},   # Nose tip & cheekbones
        {"pos": (0, 0.009, base_z + 0.168), "rx": 0.082, "ry": 0.094, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.012, 0.006, -0.006, 0.0, 0.0)}, # Eye sockets (subtle recess!)
        {"pos": (0, 0.009, base_z + 0.194), "rx": 0.085, "ry": 0.098, "mat": skin_mat, "w": wh,
         "shape": face_shape(0.004, 0.004, 0.014 * brow_strength, 0.0, 0.2)}, # Brow ridge
        {"pos": (0, 0.004, base_z + 0.232), "rx": 0.086, "ry": 0.102, "mat": skin_mat, "w": wh}, # Forehead
        {"pos": (0, -0.004, base_z + 0.268), "rx": 0.072, "ry": 0.088, "mat": skin_mat, "w": wh}, # Crown
        {"pos": (0, -0.006, base_z + 0.286), "rx": 0.036, "ry": 0.044, "mat": skin_mat, "w": wh}, # Skull top
    ]
    add_lofted_tube(bm, rings, vert_weights_out, segs=20, cap_start=False, cap_end=True, smooth=True)

    # Subtle sculpted ears + stylized expressive eyes + eyebrows
    for sx in (-1.0, 1.0):
        # Ear
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=8, v_segments=6, radius=1.0)
        for v in t.verts:
            v.co = Vector((v.co.x * 0.013 + sx * 0.084, v.co.y * 0.022 - 0.002, v.co.z * 0.028 + base_z + 0.164))
        _commit_weighted(bm, t, skin_mat, True, wh, vert_weights_out)

        # Eye sclera + iris inset cleanly in socket
        for r_eye, off_y, mat_e in ((0.013, 0.094, eye_white_mat), (0.0085, 0.101, eye_iris_mat)):
            t = bmesh.new()
            bmesh.ops.create_uvsphere(t, u_segments=10, v_segments=6, radius=1.0)
            for v in t.verts:
                v.co = Vector((v.co.x * r_eye * 1.15 + sx * 0.031, v.co.y * (r_eye * 0.65) + off_y, v.co.z * r_eye * 0.85 + base_z + 0.170))
            _commit_weighted(bm, t, mat_e, True, wh, vert_weights_out)

        # Clean sculpted brow arch
        brow_rings = [
            {"pos": (sx * 0.012, 0.100, base_z + 0.193), "rx": 0.005, "ry": 0.006, "mat": hair_mat, "w": wh},
            {"pos": (sx * 0.033, 0.099, base_z + 0.197), "rx": 0.006, "ry": 0.007, "mat": hair_mat, "w": wh},
            {"pos": (sx * 0.054, 0.088, base_z + 0.191), "rx": 0.004, "ry": 0.005, "mat": hair_mat, "w": wh},
        ]
        add_lofted_tube(bm, brow_rings, vert_weights_out, segs=6, smooth=True, hint_fwd=Vector((0, 1, 0)))

    # Optional groomed short Clone Wars beard conforming strictly to front chin/jaw (NO back-of-neck ring!)
    if add_beard:
        beard_rings = [
            {"pos": (0, 0.044, base_z + 0.072), "rx": 0.040 * jaw_width, "ry": 0.036, "mat": hair_mat, "w": wh,
             "shape": face_shape(0.012, 0.002, 0.0, 0.45, 0.2)},
            {"pos": (0, 0.048, base_z + 0.098), "rx": 0.056 * jaw_width, "ry": 0.042, "mat": hair_mat, "w": wh,
             "shape": face_shape(0.010, 0.006, 0.0, 0.18, 0.4)},
            {"pos": (0, 0.050, base_z + 0.114), "rx": 0.048 * jaw_width, "ry": 0.030, "mat": hair_mat, "w": wh},
        ]
        add_lofted_tube(bm, beard_rings, vert_weights_out, segs=16, cap_start=True, cap_end=True, smooth=True)

    # Conforming sculpted Clone Wars swept hair volume (wraps skull organically!)
    if add_hair and hair_style == "exile":
        def hair_shape(front_lift, back_drop, side_flare):
            def fn(ang, rx, ry):
                ca, sa = math.cos(ang), math.sin(ang)
                x = ca * rx * (1.0 + side_flare * abs(ca))
                y = sa * ry
                if sa < 0.0:
                    y += back_drop * (-sa)
                else:
                    # Slight swept wave peak on right-front (Obi-Wan / Cal Kestis style)
                    y += front_lift * (sa ** 2) * (0.7 + 0.4 * max(0.0, ca))
                return x, y
            return fn
        hair_rings = [
            {"pos": (0, -0.042, base_z + 0.130), "rx": 0.076, "ry": 0.058, "mat": hair_mat, "w": wh,
             "shape": hair_shape(-0.045, 0.020, 0.04)},
            {"pos": (0, -0.030, base_z + 0.180), "rx": 0.088, "ry": 0.078, "mat": hair_mat, "w": wh,
             "shape": hair_shape(-0.032, 0.024, 0.05)},
            {"pos": (0, -0.008, base_z + 0.228), "rx": 0.094, "ry": 0.104, "mat": hair_mat, "w": wh,
             "shape": hair_shape(0.010, 0.022, 0.06)},
            {"pos": (0.008, -0.002, base_z + 0.268), "rx": 0.092, "ry": 0.108, "mat": hair_mat, "w": wh,
             "shape": hair_shape(0.024, 0.016, 0.04)},
            {"pos": (0.012, -0.006, base_z + 0.298), "rx": 0.066, "ry": 0.084, "mat": hair_mat, "w": wh,
             "shape": hair_shape(0.014, 0.008, 0.02)},
            {"pos": (0.005, -0.008, base_z + 0.312), "rx": 0.026, "ry": 0.034, "mat": hair_mat, "w": wh},
        ]
        add_lofted_tube(bm, hair_rings, vert_weights_out, segs=18, cap_start=True, cap_end=True, smooth=True)


def add_draped_poncho(bm, vert_weights_out, mat_idx, chest_bone="Chest", spine_bone="Spine", hips_bone="Hips",
                      asym_left=True, collar_z=1.50, hem_z=0.92):
    """Continuous sculpted Jedi/Frontier half-poncho & draped shoulder mantle with organic folds."""
    def poncho_shape(fold_amp, asym_amt):
        def fn(ang, rx, ry):
            ca, sa = math.cos(ang), math.sin(ang)
            fold = 1.0 + fold_amp * math.sin(ang * 5.0 + 0.6) + fold_amp * 0.6 * math.cos(ang * 3.0)
            x = ca * rx * fold
            y = sa * ry * fold
            if asym_left and ca > 0.2:
                # Shorter over right sword-arm so weapon swings cleanly without clipping!
                x *= 1.0 - asym_amt * 0.28 * ca
            return x, y
        return fn

    rings = [
        {"pos": (0, 0.002, collar_z + 0.03), "rx": 0.114, "ry": 0.108, "mat": mat_idx, "w": {chest_bone: 1.0}},
        {"pos": (0, 0.000, collar_z - 0.03), "rx": 0.172, "ry": 0.138, "mat": mat_idx, "w": {chest_bone: 1.0},
         "shape": poncho_shape(0.03, 0.4)},
        {"pos": (-0.012 if asym_left else 0.0, -0.010, collar_z - 0.13), "rx": 0.218, "ry": 0.156, "mat": mat_idx, "w": {chest_bone: 0.9, spine_bone: 0.1},
         "shape": poncho_shape(0.045, 0.85)},
        {"pos": (-0.018 if asym_left else 0.0, -0.022, (collar_z + hem_z) * 0.5), "rx": 0.228, "ry": 0.165, "mat": mat_idx, "w": {chest_bone: 0.5, spine_bone: 0.5},
         "shape": poncho_shape(0.055, 1.0)},
        {"pos": (-0.024 if asym_left else 0.0, -0.034, hem_z), "rx": 0.240, "ry": 0.174, "mat": mat_idx, "w": {spine_bone: 0.55, hips_bone: 0.45},
         "shape": poncho_shape(0.065, 1.0)},
        {"pos": (-0.024 if asym_left else 0.0, -0.032, hem_z + 0.015), "rx": 0.222, "ry": 0.158, "mat": mat_idx, "w": {spine_bone: 0.55, hips_bone: 0.45},
         "shape": poncho_shape(0.060, 1.0)},
    ]
    add_lofted_tube(bm, rings, vert_weights_out, segs=20, cap_start=False, cap_end=False, smooth=True)


def add_sculpted_boot_foot(bm, vert_weights_out, boot_mat, trim_mat, x_center, foot_bone, shin_bone):
    """Sleek curved frontier boot toe, instep, and armored heel (NO boxy bricks!)."""
    wf = {foot_bone: 1.0}
    wfs = {foot_bone: 0.65, shin_bone: 0.35}
    # Loft forward from heel (-0.05) to rounded boot toe (+0.18) along +Y!
    rings = [
        {"pos": (x_center, -0.058, 0.048), "rx": 0.048, "ry": 0.046, "mat": boot_mat, "w": wfs},
        {"pos": (x_center, -0.010, 0.054), "rx": 0.053, "ry": 0.052, "mat": boot_mat, "w": wf},
        {"pos": (x_center,  0.055, 0.044), "rx": 0.055, "ry": 0.043, "mat": boot_mat, "w": wf},
        {"pos": (x_center,  0.125, 0.036), "rx": 0.052, "ry": 0.034, "mat": trim_mat, "w": wf},
        {"pos": (x_center,  0.172, 0.028), "rx": 0.038, "ry": 0.024, "mat": trim_mat, "w": wf},
    ]
    add_lofted_tube(bm, rings, vert_weights_out, segs=12, cap_start=True, cap_end=True, smooth=True, hint_fwd=Vector((0, 0, 1)))


def _commit_weighted(bm, temp, mat_idx, smooth, wdict, vert_weights_out):
    vm = {}
    for v in temp.verts:
        nv = bm.verts.new(v.co)
        vm[v] = nv
        vert_weights_out.append((nv, wdict))
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def add_weighted_box(bm, mat_idx, size, center, rot_deg, bevel, taper_top, smooth, wdict, vert_weights_out):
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
    m = Matrix.Translation(Vector(center))
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=m, verts=temp.verts)
    _commit_weighted(bm, temp, mat_idx, smooth, wdict, vert_weights_out)


def finalize_mesh_with_smooth_weights(name, bm, mats, vert_weights_out, arm_obj, uv_scale=1.35):
    import bpy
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
    # Map bmesh vertex index -> weight dict BEFORE freeing bm
    idx_weights = []
    for bv, wdict in vert_weights_out:
        if bv.is_valid and bv.index >= 0:
            idx_weights.append((bv.index, wdict))

    mesh_data = bpy.data.meshes.new(name)
    bm.to_mesh(mesh_data)
    bm.free()
    for m in mats:
        mesh_data.materials.append(m)

    mesh_obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.scene.collection.objects.link(mesh_obj)

    vgroups = {}
    for v_idx, wdict in idx_weights:
        for bname, w in wdict.items():
            if w <= 0.001:
                continue
            if bname not in vgroups:
                vgroups[bname] = mesh_obj.vertex_groups.new(name=bname)
            vgroups[bname].add([v_idx], float(w), 'REPLACE')

    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new(name="Armature", type='ARMATURE')
    mod.object = arm_obj
    return mesh_obj
