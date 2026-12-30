"""
Star Wars: Wild Space — M6.2 AAA Core Fleet Builder (7 iconic Star Wars ships!).
All face +Y in Blender (-> -Z Godot forward) with landing skids/bottom at Z = 0.0.
Exports WebP-compressed PBR GLBs to assets/models/ships/.
"""
import math
import os
import sys
import bpy
import bmesh

SCRIPT_DIR = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space\tools\blender_scripts"
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import (
    PROJECT_ROOT, clear_scene, make_pbr_mat,
    add_box, add_cyl, add_sphere, add_torus, add_wedge, add_curved_arch_rib,
    finalize_mesh, export_glb, render_preview,
)

OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "ships")


def _fleet_mats():
    return [
        make_pbr_mat("HullIvory",    "hull_plated_ivory",    metallic=0.22, roughness=0.56), # 0
        make_pbr_mat("HullSlate",    "hull_imperial_slate",  metallic=0.54, roughness=0.44), # 1
        make_pbr_mat("HullGunmetal", "hull_gunmetal_ribbed", metallic=0.74, roughness=0.40), # 2
        make_pbr_mat("HullCrimson",  "hull_painted_crimson", metallic=0.20, roughness=0.52), # 3
        make_pbr_mat("HullCobalt",   "hull_painted_cobalt",  metallic=0.22, roughness=0.50), # 4
        make_pbr_mat("HullOlive",    "hull_painted_olive",   metallic=0.28, roughness=0.56), # 5
        make_pbr_mat("SolarHex",     "solar_hex_grid",       metallic=0.72, roughness=0.24), # 6
        make_pbr_mat("CanopyGlass",  None, tint=(0.08, 0.14, 0.20, 1.0), metallic=0.90, roughness=0.08), # 7
        make_pbr_mat("GlowRed",      None, tint=(1.0, 0.36, 0.24, 1.0), emission=((1.0, 0.26, 0.14, 1.0), 6.0)), # 8
        make_pbr_mat("GlowCyan",     None, tint=(0.30, 0.88, 1.0, 1.0), emission=((0.24, 0.84, 1.0, 1.0), 6.0)), # 9
        make_pbr_mat("GlowAmber",    None, tint=(1.0, 0.72, 0.26, 1.0), emission=((1.0, 0.62, 0.18, 1.0), 5.6)), # 10
        make_pbr_mat("TrimBrass",    None, tint=(0.76, 0.58, 0.30, 1.0), metallic=0.84, roughness=0.30), # 11
    ]


def _add_beam(bm, mat_idx, p0, p1, width, height, up_hint=None):
    """Adds a beveled box beam running exactly from 3D point p0 to p1."""
    from mathutils import Vector, Matrix
    a = Vector(p0)
    b = Vector(p1)
    d = b - a
    length = d.length
    if length < 1e-4:
        return
    fwd = d / length
    up = Vector(up_hint) if up_hint is not None else Vector((1, 0, 0))
    if abs(fwd.dot(up)) > 0.98:
        up = Vector((0, 0, 1)) if abs(fwd.z) < 0.9 else Vector((0, 1, 0))
    side = fwd.cross(up).normalized()
    up_o = side.cross(fwd).normalized()
    mid = (a + b) * 0.5
    rot = Matrix((
        (up_o.x, fwd.x, side.x, 0.0),
        (up_o.y, fwd.y, side.y, 0.0),
        (up_o.z, fwd.z, side.z, 0.0),
        (0.0, 0.0, 0.0, 1.0),
    ))
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    for v in temp.verts:
        v.co.x *= width
        v.co.y *= length
        v.co.z *= height
    bmesh.ops.bevel(temp, geom=list(temp.edges), offset=min(width, height) * 0.14, segments=1, affect='EDGES', clamp_overlap=True)
    m = Matrix.Translation(mid) @ rot
    bmesh.ops.transform(temp, matrix=m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    temp.free()


def _add_prism_plate(bm, mat_idx, pts_yz, x_center, thickness):
    """Builds a closed flat plate prism in the YZ plane centered at x_center."""
    hx = thickness * 0.5
    temp = bmesh.new()
    v_in = [temp.verts.new((x_center - hx, y, z)) for (y, z) in pts_yz]
    v_out = [temp.verts.new((x_center + hx, y, z)) for (y, z) in pts_yz]
    temp.faces.new(list(reversed(v_in)))
    temp.faces.new(v_out)
    n = len(pts_yz)
    for i in range(n):
        j = (i + 1) % n
        temp.faces.new((v_in[i], v_in[j], v_out[j], v_out[i]))
    bmesh.ops.recalc_face_normals(temp, faces=temp.faces)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    temp.free()


def _add_prism_3d(bm, mat_idx, pts_3d, normal_dir, thickness):
    """Builds a closed planar plate prism from arbitrary coplanar 3D corner points."""
    from mathutils import Vector
    nrm = Vector(normal_dir).normalized() * (thickness * 0.5)
    temp = bmesh.new()
    v_a = [temp.verts.new(Vector(p) - nrm) for p in pts_3d]
    v_b = [temp.verts.new(Vector(p) + nrm) for p in pts_3d]
    temp.faces.new(list(reversed(v_a)))
    temp.faces.new(v_b)
    n = len(pts_3d)
    for i in range(n):
        j = (i + 1) % n
        temp.faces.new((v_a[i], v_a[j], v_b[j], v_b[i]))
    bmesh.ops.recalc_face_normals(temp, faces=temp.faces)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = False
    temp.free()


def _add_tie_viewport(bm, cbm, y_front, cz, outer_r=0.72, glass_r=0.66):
    """Aligned 8-sided Imperial cockpit viewport sitting cleanly proud of the hull sphere."""
    # Dark viewport glass disc (facing +Y)
    pts_g = [(glass_r * math.cos(math.radians(k * 45 + 22.5)), cz + glass_r * math.sin(math.radians(k * 45 + 22.5))) for k in range(8)]
    temp = bmesh.new()
    v_b = [temp.verts.new((x, y_front - 0.14, z)) for (x, z) in pts_g]
    v_f = [temp.verts.new((x, y_front + 0.04, z)) for (x, z) in pts_g]
    temp.faces.new(list(reversed(v_b)))
    temp.faces.new(v_f)
    for i in range(8):
        j = (i + 1) % 8
        temp.faces.new((v_b[i], v_b[j], v_f[j], v_f[i]))
    bmesh.ops.recalc_face_normals(temp, faces=temp.faces)
    vm = {v: cbm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = cbm.faces.new([vm[v] for v in f.verts])
        nf.material_index = 7
        nf.smooth = False
    temp.free()

    # Exact matching 8-sided outer rim frame + spider spokes
    pts_3d = [(outer_r * math.cos(math.radians(k * 45 + 22.5)), y_front + 0.03, cz + outer_r * math.sin(math.radians(k * 45 + 22.5))) for k in range(8)]
    for i in range(8):
        _add_beam(bm, 2, pts_3d[i], pts_3d[(i + 1) % 8], 0.12, 0.12, up_hint=(0, 1, 0))
    # Iconic center ring + 8 radial spider struts
    inner_r = 0.20
    pts_in = [(inner_r * math.cos(math.radians(k * 45 + 22.5)), y_front + 0.05, cz + inner_r * math.sin(math.radians(k * 45 + 22.5))) for k in range(8)]
    for i in range(8):
        _add_beam(bm, 2, pts_in[i], pts_in[(i + 1) % 8], 0.045, 0.05, up_hint=(0, 1, 0))
        _add_beam(bm, 2, pts_in[i], pts_3d[i], 0.04, 0.045, up_hint=(0, 1, 0))


def build_xwing():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    # Raised +0.30m (z_off=1.15) so lower S-foil nacelles clear ground cleanly when landed!
    z0 = 1.15
    # Sculpted tapered Incom T-65 fuselage + chisel nose + torpedo vents + cockpit + R2 dome
    add_box(bm, 0, (1.88, 4.4, 1.44), (0, -1.35, z0), bevel=0.14, taper_y=0.94)
    add_wedge(bm, 0, 1.72, 0.76, 5.4, 1.24, 0.52, (0, 3.45, z0 - 0.09), bevel=0.08)
    add_box(bm, 2, (0.72, 1.15, 0.48), (0, 6.45, z0 - 0.19), bevel=0.08, taper_x=0.72)
    # Red Five crimson nose stripes (flush angled along wedge sides!) + recessed torpedo tubes
    add_box(bm, 3, (0.44, 4.4, 0.05), (0, 3.05, z0 + 0.30), (-7.5, 0, 0), bevel=0.01)
    for sx in (-1, 1):
        add_box(bm, 3, (0.10, 4.2, 0.20), (sx * 0.62, 3.00, z0 - 0.07), (0, 0, sx * 5.0), bevel=0.01)
        add_cyl(bm, 2, 0.11, 0.55, (sx * 0.42, 4.95, z0 - 0.27), (90, 0, 0), segs=10)
        # Articulated landing skids flush at Z = 0.0
        add_box(bm, 2, (0.30, 0.62, 0.10), (sx * 0.84, -1.6, 0.05), bevel=0.02)
        add_cyl(bm, 11, 0.07, 0.68, (sx * 0.82, -1.6, 0.39), (0, 0, 0), segs=8)
    add_box(bm, 2, (0.36, 0.66, 0.10), (0.0, 4.35, 0.05), bevel=0.02)
    add_cyl(bm, 11, 0.07, 0.62, (0.0, 4.35, 0.36), (0, 0, 0), segs=8)
    # Aft reactor vent plate + thruster details
    add_box(bm, 2, (1.56, 0.38, 1.18), (0, -3.62, z0), bevel=0.06)
    # Wing-root hinge fairing / actuator bar along aft fuselage flanks
    for sx in (-1, 1):
        add_box(bm, 2, (0.20, 2.35, 0.96), (sx * 0.94, -1.75, z0), bevel=0.03)
    # R2 Astromech Dome in dorsal socket
    add_sphere(bm, 4, 0.38, (0, -1.72, z0 + 0.71), (1, 1, 0.92), segs=14, rings=10)
    add_box(bm, 11, (0.18, 0.08, 0.10), (0, -1.36, z0 + 0.81), bevel=0.01)
    finalize_mesh("XWingFuselage", bm, mats, uv_scale=0.36)

    # Canopy kept named Canopy so 1P fighter cam hides exterior glass cleanly!
    cbm = bmesh.new()
    add_wedge(cbm, 7, 1.04, 0.68, 2.25, 0.66, 0.28, (0, 0.28, z0 + 0.83), bevel=0.06)
    finalize_mesh("Canopy", cbm, mats, uv_scale=0.5)

    # 4 Articulated Hinged S-Foil Wings (exact names SFoil_TL / TR / BL / BR!)
    for label, sx, sz in [("SFoil_TL", -1, 1), ("SFoil_TR", 1, 1), ("SFoil_BL", -1, -1), ("SFoil_BR", 1, -1)]:
        hinge = bpy.data.objects.new(label, None)
        bpy.context.scene.collection.objects.link(hinge)
        hinge.location = (sx * 0.96, -1.65, z0 + sz * 0.26)
        wbm = bmesh.new()
        # Structural hinge knuckle cylinder flush inside the fuselage collar
        add_cyl(wbm, 2, 0.17, 1.75, (sx * 0.04, -0.15, 0), (90, 0, 0), segs=12)
        # Main swept wing slab (starts cleanly inside hinge knuckle at x = 0)
        add_box(wbm, 0, (4.35, 2.25, 0.15), (sx * 2.15, -0.15, 0), bevel=0.03, taper_y=0.78)
        add_box(wbm, 3, (3.65, 0.42, 0.175), (sx * 2.05, -0.22, 0), bevel=0.01)
        add_box(wbm, 2, (0.72, 1.32, 0.165), (sx * 3.15, -0.05, 0), bevel=0.02)
        # Incom 4L4 turbine nacelle w/ recessed dark intake cowl & blazing pink-red exhaust
        add_cyl(wbm, 1, 0.45, 2.85, (sx * 0.82, -0.25, sz * 0.24), (90, 0, 0), segs=16)
        add_torus(wbm, 2, 0.45, 0.065, (sx * 0.82, 1.15, sz * 0.24), (90, 0, 0), maj_segs=16, min_segs=6)
        add_cyl(wbm, 2, 0.38, 0.10, (sx * 0.82, 1.16, sz * 0.24), (90, 0, 0), segs=16)
        add_torus(wbm, 2, 0.43, 0.06, (sx * 0.82, -1.68, sz * 0.24), (90, 0, 0), maj_segs=16, min_segs=6)
        add_cyl(wbm, 8, 0.34, 0.18, (sx * 0.82, -1.72, sz * 0.24), (90, 0, 0), segs=16)
        # KX9 wingtip laser cannon w/ cooling shroud & flash suppressor
        add_box(wbm, 2, (0.28, 1.55, 0.28), (sx * 4.30, -0.15, 0), bevel=0.03)
        add_cyl(wbm, 2, 0.075, 3.65, (sx * 4.30, 1.85, 0), (90, 0, 0), segs=10)
        add_cyl(wbm, 11, 0.10, 0.42, (sx * 4.30, 3.65, 0), (90, 0, 0), segs=10)
        add_box(wbm, 11, (0.22, 0.44, 0.04), (sx * 4.30, 3.75, 0), bevel=0.008)
        finalize_mesh(f"{label}_Mesh", wbm, mats, uv_scale=0.45, parent=hinge)

    render_preview("fleet_xwing_aaa.png", (9.6, 8.8, 5.2), (0, 0.6, 1.2), lens=32.0)
    export_glb(os.path.join(OUT_DIR, "ship_xwing.glb"))


def build_tie_ln():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    cbm = bmesh.new()
    # Flat-top regular hexagon dimensions (bottom outer edge rests EXACTLY at Z = 0.0!)
    r_plate = 2.84
    r_frame = 2.86
    apothem = r_frame * math.sqrt(3.0) * 0.5  # 2.4768
    frame_half = 0.12
    cz = apothem + frame_half  # 2.5968 -> resting flush on floor!

    # Cockpit ball + dorsal hatch + rear twin ion glow + aligned front viewport
    add_sphere(bm, 1, 1.18, (0, 0, cz), (1, 1, 1), segs=20, rings=14)
    add_cyl(bm, 2, 0.50, 0.18, (0, 0, cz + 1.17), segs=8)
    add_cyl(bm, 8, 0.40, 0.24, (0, -1.08, cz), (90, 0, 0), segs=14)
    _add_tie_viewport(bm, cbm, y_front=1.18, cz=cz, outer_r=0.72, glass_r=0.66)

    # Exact flat-top hexagon vertices in YZ plane (0°, 60°, 120°, 180°, 240°, 300°)
    pts_plate = [(r_plate * math.cos(math.radians(k * 60)), cz + r_plate * math.sin(math.radians(k * 60))) for k in range(6)]
    pts_frame = [(r_frame * math.cos(math.radians(k * 60)), cz + r_frame * math.sin(math.radians(k * 60))) for k in range(6)]

    for sx in (-1, 1):
        wx = sx * 2.66
        # Wing pylon strut & cockpit root collar
        add_cyl(bm, 1, 0.28, 2.05, (sx * 1.66, 0, cz), (0, 90, 0), segs=12)
        add_torus(bm, 2, 0.38, 0.06, (sx * 1.24, 0, cz), (0, 90, 0), maj_segs=12, min_segs=6)
        # Solar panel flat-top hexagonal plate
        _add_prism_plate(bm, 6, pts_plate, wx, 0.10)
        # Outer durasteel frame beams built from the EXACT same 6 flat-top corners!
        for k in range(6):
            y0, z0 = pts_frame[k]
            y1, z1 = pts_frame[(k + 1) % 6]
            _add_beam(bm, 1, (wx, y0, z0), (wx, y1, z1), 0.24, 0.24, up_hint=(1, 0, 0))
            # Corner cap bolt housing
            add_cyl(bm, 2, 0.15, 0.26, (wx, y0, z0), (0, 90, 0), segs=6)
            # Exact radial rib from center hub to each hex corner!
            _add_beam(bm, 1, (wx, 0.0, cz), (wx, y0, z0), 0.19, 0.16, up_hint=(1, 0, 0))
        # Center octagonal mounting hub on wing face
        add_cyl(bm, 2, 0.56, 0.28, (wx, 0.0, cz), (0, 90, 0), segs=8)
        add_cyl(bm, 1, 0.34, 0.34, (wx, 0.0, cz), (0, 90, 0), segs=8)
        # Twin chin laser cannons
        add_cyl(bm, 2, 0.065, 0.52, (sx * 0.34, 1.12, cz - 0.53), (90, 0, 0), segs=8)

    finalize_mesh("TieLnHull", bm, mats, uv_scale=0.38)
    finalize_mesh("Viewport", cbm, mats, uv_scale=0.6)
    export_glb(os.path.join(OUT_DIR, "ship_tie_ln.glb"))


def build_tie_in():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    cbm = bmesh.new()

    # Exact bent-wing TIE/IN Interceptor resting flush at Z = 0.0!
    cz = 2.40
    add_sphere(bm, 1, 1.14, (0, 0, cz), (1, 1, 1), segs=20, rings=14)
    add_cyl(bm, 2, 0.48, 0.18, (0, 0, cz + 1.13), segs=8)
    add_cyl(bm, 8, 0.42, 0.24, (0, -1.06, cz), (90, 0, 0), segs=14)
    _add_tie_viewport(bm, cbm, y_front=1.14, cz=cz, outer_r=0.70, glass_r=0.64)

    for sx in (-1, 1):
        # Pylon strut & collars
        add_cyl(bm, 1, 0.26, 2.05, (sx * 1.66, 0, cz), (0, 90, 0), segs=12)
        add_torus(bm, 2, 0.36, 0.06, (sx * 1.22, 0, cz), (0, 90, 0), maj_segs=12, min_segs=6)
        add_cyl(bm, 2, 0.48, 0.28, (sx * 2.66, 0, cz), (0, 90, 0), segs=8)
        # Chin laser cannons
        add_cyl(bm, 2, 0.06, 0.52, (sx * 0.34, 1.10, cz - 0.51), (90, 0, 0), segs=8)

        # Horizontal central wing spine & cutout bridge
        spine_rear = (sx * 2.66, -1.95, cz)
        spine_mid = (sx * 2.66, 0.65, cz)
        _add_beam(bm, 1, spine_rear, spine_mid, 0.26, 0.30, up_hint=(1, 0, 0))

        # Upper & lower bent dagger wing panels with 100% attached perimeter durasteel frames!
        for sz in (-1, 1):
            # 4 corners: root_rear, root_front, tip_front (swept forward sharp dagger!), tip_rear
            # Outer tips tilt inward toward cockpit centerline (classic TIE/IN silhouette!)
            p_rr = (sx * 2.66, -1.95, cz + sz * 0.10)
            p_rf = (sx * 2.66,  0.65, cz + sz * 0.10)
            p_of = (sx * 2.05,  3.15, cz + sz * 2.28)  # Forward dagger tip
            p_om = (sx * 2.05,  0.75, cz + sz * 2.28)
            p_or = (sx * 2.05, -2.05, cz + sz * 2.28)  # Rear outer edge
            # Compute outward normal of panel plane
            from mathutils import Vector
            v1 = Vector(p_rf) - Vector(p_rr)
            v2 = Vector(p_om) - Vector(p_rr)
            nrm = v1.cross(v2).normalized()

            # Build dagger polygon (5-sided bent arrow profile with sharp swept nose & clean rear cut!)
            p_nose_notch = (sx * 2.38, 1.55, cz + sz * 1.10)
            pts_panel = [p_rr, p_rf, p_nose_notch, p_of, p_or]
            _add_prism_3d(bm, 6, pts_panel, nrm, 0.09)

            # Exact attached outer durasteel frame along ALL 5 edges!
            for i in range(len(pts_panel)):
                _add_beam(bm, 1, pts_panel[i], pts_panel[(i + 1) % len(pts_panel)], 0.18, 0.18, up_hint=nrm)
            # Subtle inner radial structural ribs aligned cleanly inside the wing plane
            _add_beam(bm, 1, (sx * 2.66, -0.45, cz + sz * 0.10), p_om, 0.14, 0.14, up_hint=nrm)
            _add_beam(bm, 1, (sx * 2.66, -0.45, cz + sz * 0.10), p_of, 0.12, 0.14, up_hint=nrm)
            _add_beam(bm, 1, (sx * 2.66, -0.45, cz + sz * 0.10), p_or, 0.12, 0.14, up_hint=nrm)
            # Wingtip laser cannon mounted flush at exact forward dagger tip!
            tip_y, tip_z = p_of[1], p_of[2]
            add_cyl(bm, 2, 0.11, 0.45, (p_of[0], tip_y - 0.12, tip_z), (90, 0, 0), segs=8)
            add_cyl(bm, 2, 0.06, 1.25, (p_of[0], tip_y + 0.52, tip_z), (90, 0, 0), segs=8)

    finalize_mesh("TieInHull", bm, mats, uv_scale=0.38)
    finalize_mesh("Viewport", cbm, mats, uv_scale=0.6)
    render_preview("fleet_tie_in_aaa.png", (8.2, 7.6, 4.6), (0, 0.4, 2.2), lens=32.0)
    export_glb(os.path.join(OUT_DIR, "ship_tie_in.glb"))


def build_delta7():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    add_wedge(bm, 0, 1.25, 0.48, 7.6, 0.72, 0.24, (0, 0.5, 0.62), bevel=0.06)
    for sx in (-1, 1):
        add_box(bm, 3, (2.65, 6.2, 0.24), (sx * 1.48, -0.55, 0.52), (0, 0, sx * 22), bevel=0.05, taper_y=0.45)
        add_box(bm, 0, (0.55, 5.2, 0.16), (sx * 1.05, -0.55, 0.68), (0, 0, sx * 18), bevel=0.02)
        add_cyl(bm, 9, 0.28, 0.28, (sx * 0.72, -3.28, 0.56), (90, 0, 0), segs=12)
        add_torus(bm, 2, 0.30, 0.05, (sx * 0.72, -3.22, 0.56), (90, 0, 0), maj_segs=12, min_segs=6)
        add_cyl(bm, 2, 0.055, 1.25, (sx * 0.95, 1.85, 0.38), (90, 0, 0), segs=8)
        # Landing skids flush Z=0.0
        add_cyl(bm, 2, 0.06, 0.46, (sx * 1.15, -1.6, 0.23), segs=8)
    add_cyl(bm, 2, 0.06, 0.44, (0.0, 2.8, 0.22), segs=8)
    add_sphere(bm, 11, 0.28, (-0.82, 0.58, 0.86), (1, 1, 0.85), segs=12, rings=8)
    finalize_mesh("Delta7Hull", bm, mats, uv_scale=0.42)
    cbm = bmesh.new()
    add_wedge(cbm, 7, 0.78, 0.48, 1.75, 0.48, 0.18, (0, -1.35, 1.06), bevel=0.05)
    finalize_mesh("Canopy", cbm, mats, uv_scale=0.5)
    export_glb(os.path.join(OUT_DIR, "ship_delta7.glb"))


def _make_boarding_ramp(mats, width, length, hinge_loc, deck_mat_idx=6, trim_mat_idx=2, glow_mat_idx=10):
    """Creates a rear BoardingRamp object hinged at hinge_loc (open flat/down when rot.x = 0)."""
    hinge = bpy.data.objects.new("BoardingRamp", None)
    bpy.context.scene.collection.objects.link(hinge)
    hinge.location = hinge_loc
    rbm = bmesh.new()
    # Slight downward slope toward -Y (Godot +Z) from deck height ~0.24 down to ground ~0.0
    slope_deg = math.degrees(math.atan2(hinge_loc[2], max(length, 0.5)))
    add_box(rbm, deck_mat_idx, (width, length, 0.10), (0, -length * 0.5, -hinge_loc[2] * 0.5), (slope_deg, 0, 0), bevel=0.02)
    for sx in (-1, 1):
        add_box(rbm, trim_mat_idx, (0.14, length, 0.22), (sx * (width * 0.5 + 0.05), -length * 0.5, -hinge_loc[2] * 0.5 + 0.08), (slope_deg, 0, 0), bevel=0.02)
        add_box(rbm, glow_mat_idx, (0.08, length * 0.72, 0.04), (sx * (width * 0.5 - 0.16), -length * 0.5, -hinge_loc[2] * 0.5 + 0.06), (slope_deg, 0, 0), bevel=0.01)
    finalize_mesh("BoardingRampMesh", rbm, mats, uv_scale=0.5, parent=hinge)
    return hinge


def _walkable_mats():
    mats = _fleet_mats()
    mats.extend([
        make_pbr_mat("DeckGrating",    "cabin_grated_floor",    metallic=0.74, roughness=0.46), # 12
        make_pbr_mat("PaddedBulkhead", "cabin_padded_wall",     metallic=0.0,  roughness=0.88), # 13
        make_pbr_mat("TuftedLeather",  "cabin_tufted_leather",  metallic=0.0,  roughness=0.52), # 14
        make_pbr_mat("ConsolePanel",   "cockpit_console_panel", metallic=0.56, roughness=0.38, use_emission_map=True, em_strength=2.2), # 15
    ])
    return mats


def build_firespray():
    """Enlarged AAA Walkable Firespray Patrol Craft (~11.0m wide x 10.6m long x 8.4m tall, hollow bounty bay!)."""
    clear_scene()
    mats = _walkable_mats()
    bm = bmesh.new()

    # Articulated landing skids (flush at Z = 0.0)
    for sx in (-1, 1):
        for sy in (-2.4, 2.2):
            add_box(bm, 2, (0.68, 1.05, 0.16), (sx * 2.95, sy, 0.08), bevel=0.03)
            add_cyl(bm, 11, 0.11, 0.54, (sx * 2.88, sy, 0.34), segs=10)

    # 1. Hollow Lower Bounty-Hunter Bay Floor (X: -2.6..+2.6, Y: -3.2..+2.8, top Z=0.24)
    add_box(bm, 12, (5.4, 6.4, 0.24), (0, -0.2, 0.12), bevel=0.02)
    add_box(bm, 5,  (6.2, 6.8, 0.22), (0, -0.2, 3.04), bevel=0.06)  # Ceiling deck slab

    # Outer Armored Skirt Walls (strictly OUTSIDE |X| <= 2.6 so cabin stays open!)
    for sx in (-1, 1):
        add_box(bm, 5,  (1.15, 6.8, 2.88), (sx * 3.15, -0.2, 1.60), bevel=0.24, taper_x=0.84, taper_y=0.92)
        add_box(bm, 3,  (0.18, 6.0, 0.44), (sx * 3.74, -0.1, 1.48), bevel=0.03)  # Crimson stripe
        add_box(bm, 13, (0.14, 5.8, 2.40), (sx * 2.58, -0.2, 1.56), bevel=0.02)  # Padded inner bulkhead
        # Swept heavy side stabilizing wings (outside hull!)
        add_box(bm, 11, (2.25, 1.85, 5.65), (sx * 4.55, -0.2, 3.85), (0, sx * -6, 0), bevel=0.14, taper_y=0.72)
        add_box(bm, 2,  (0.45, 1.25, 2.15), (sx * 3.85, -0.2, 2.55), bevel=0.05)
        # Twin chin laser cannons
        add_cyl(bm, 2, 0.14, 3.2, (sx * 1.15, 4.35, 0.85), (90, 0, 0), segs=10)
        add_cyl(bm, 11, 0.17, 0.42, (sx * 1.15, 5.85, 0.85), (90, 0, 0), segs=10)
        # Interior caged amber sconces
        for sy in (-1.9, 1.1):
            add_box(bm, 2, (0.16, 0.24, 0.28), (sx * 2.44, sy, 2.35), bevel=0.02)
            add_box(bm, 10, (0.12, 0.16, 0.20), (sx * 2.36, sy, 2.35), bevel=0.01)

    # Front nose bulkhead + pilot helm console (Y = +2.6)
    add_box(bm, 5, (6.8, 1.35, 2.95), (0, 3.45, 1.60), bevel=0.22, taper_x=0.82)
    add_box(bm, 15, (2.4, 0.72, 0.96), (0, 2.45, 0.88), (-18, 0, 0), bevel=0.04)
    add_box(bm, 1, (0.72, 0.68, 0.92), (0, 1.55, 0.70), bevel=0.05)  # Pilot seat

    # Rear doorway frame (wide 2.6m opening at X=-1.3..+1.3, Y=-3.3!)
    for sx in (-1, 1):
        add_box(bm, 5, (2.15, 0.56, 2.95), (sx * 2.38, -3.38, 1.60), bevel=0.08)
    add_box(bm, 5, (2.8, 0.58, 0.58), (0, -3.38, 2.86), bevel=0.05)

    # Starboard interior: 2 Carbonite prisoner containment slabs!
    for cy in (-1.4, 0.65):
        add_box(bm, 2, (0.36, 0.98, 2.08), (2.28, cy, 1.28), (0, -8, 0), bevel=0.04)
        add_box(bm, 1, (0.24, 0.76, 1.82), (2.18, cy, 1.28), (0, -8, 0), bevel=0.03)
        add_box(bm, 9, (0.08, 0.14, 0.22), (2.10, cy + 0.44, 1.48), bevel=0.01)

    # Port interior: Bounty workbench & weapon rack
    add_box(bm, 1, (0.88, 2.4, 0.10), (-2.05, -0.5, 1.02), bevel=0.02)
    add_box(bm, 2, (0.72, 0.14, 0.78), (-2.05, -1.55, 0.62), bevel=0.02)
    add_box(bm, 2, (0.72, 0.14, 0.78), (-2.05,  0.55, 0.62), bevel=0.02)
    add_box(bm, 15, (0.14, 1.25, 0.65), (-2.42, -0.5, 1.62), bevel=0.02)

    # Dorsal Upper Spine Tower (classic Firespray vertical tail!) + Dual Sublight Drives
    add_box(bm, 1, (4.2, 4.1, 5.4), (0, 0.65, 5.65), (-10, 0, 0), bevel=0.34, taper_x=0.76)
    add_box(bm, 3, (4.3, 0.9, 0.65), (0, 0.70, 6.25), bevel=0.06)
    for ex in (-2.55, 2.55):
        add_cyl(bm, 10, 0.76, 0.42, (ex, -3.58, 1.95), (90, 0, 0), segs=16)
        add_torus(bm, 2, 0.82, 0.12, (ex, -3.50, 1.95), (90, 0, 0), maj_segs=16, min_segs=6)
    # Dorsal aft turret mount ring (top of spine)
    add_cyl(bm, 2, 0.95, 0.36, (0, 0.4, 8.28), segs=14)
    for tx in (-0.24, 0.24):
        add_cyl(bm, 11, 0.065, 1.9, (tx, -0.65, 8.42), (82, 0, 0), segs=8)

    finalize_mesh("FiresprayHull", bm, mats, uv_scale=0.28)
    cbm = bmesh.new()
    add_box(cbm, 7, (3.25, 1.95, 2.55), (0, 2.25, 5.45), (-16, 0, 0), bevel=0.22)
    finalize_mesh("CockpitDome", cbm, mats, uv_scale=0.4)
    _make_boarding_ramp(mats, 2.45, 3.0, (0, -3.40, 0.24))
    render_preview("fleet_firespray_aaa.png", (13.5, -13.0, 6.2), (0, -0.4, 2.6), lens=30.0)
    export_glb(os.path.join(OUT_DIR, "ship_firespray.glb"))


def build_uwing():
    """Enlarged AAA Walkable UT-60D U-Wing Dropship (~14.8m wingspan x 15.6m long, hollow troop bay!)."""
    clear_scene()
    mats = _walkable_mats()
    bm = bmesh.new()

    for sx in (-1, 1):
        for sy in (-2.8, 2.6):
            add_box(bm, 2, (0.52, 0.85, 0.14), (sx * 1.95, sy, 0.07), bevel=0.02)
            add_cyl(bm, 11, 0.09, 0.32, (sx * 1.92, sy, 0.22), segs=8)

    # 1. Hollow Troop Bay Deck Floor (X: -2.0..+2.0, Y: -3.5..+3.3, top Z=0.24)
    add_box(bm, 12, (4.4, 7.2, 0.24), (0, -0.1, 0.12), bevel=0.02)
    add_box(bm, 0,  (4.6, 7.2, 0.26), (0, -0.1, 2.92), bevel=0.04)
    add_box(bm, 4,  (1.6, 6.8, 0.12), (0, -0.1, 3.10), bevel=0.02)  # Blue Rebel stripe
    for ry in (-2.8, -0.9, 1.0, 2.8):
        add_curved_arch_rib(bm, 2, 4.15, 2.48, 0.22, 0.18, ry, z_base=0.24, segs=10)

    # Side walls with wide armored troop bench rails + open rear entry
    for sx in (-1, 1):
        add_box(bm, 0,  (0.32, 7.0, 2.68), (sx * 2.18, -0.1, 1.56), bevel=0.04)
        add_box(bm, 13, (0.12, 6.4, 2.25), (sx * 1.98, -0.1, 1.50), bevel=0.02)
        # Troop jump-seat benches along both walls!
        add_box(bm, 14, (0.58, 4.6, 0.18), (sx * 1.62, -0.3, 0.68), bevel=0.04)
        add_box(bm, 14, (0.16, 4.6, 0.56), (sx * 1.88, -0.3, 1.06), bevel=0.03)
        # Forward extended U-Wing armored striker mandibles!
        add_box(bm, 0, (1.18, 8.8, 0.56), (sx * 2.15, 6.8, 1.58), (0, 0, sx * 3), bevel=0.08, taper_x=0.68)
        # Swept aft Rebel wing sails!
        add_box(bm, 4, (7.6, 2.55, 0.28), (sx * 5.2, -3.4, 1.95), (0, 0, sx * 16), bevel=0.05)
        # Twin quad-stacked Rebel ion drives
        for sz in (-0.54, 0.54):
            add_cyl(bm, 1, 0.56, 4.2, (sx * 3.15, -3.1, 1.56 + sz), (90, 0, 0), segs=14)
            add_cyl(bm, 10, 0.42, 0.28, (sx * 3.15, -5.24, 1.56 + sz), (90, 0, 0), segs=14)
        # Rear flanking doorway pillars
        add_box(bm, 0, (0.95, 0.48, 2.72), (sx * 1.68, -3.65, 1.58), bevel=0.04)

    add_box(bm, 0, (2.6, 0.50, 0.52), (0, -3.65, 2.72), bevel=0.04)
    # Forward cockpit bulkhead + helm console
    add_box(bm, 0, (4.3, 0.95, 2.68), (0, 3.65, 1.56), bevel=0.08)
    add_box(bm, 15, (2.2, 0.65, 0.88), (0, 2.95, 0.86), (-18, 0, 0), bevel=0.04)
    add_box(bm, 1, (0.68, 0.62, 0.88), (0, 2.15, 0.68), bevel=0.05)
    # Dorsal turret collar
    add_cyl(bm, 2, 0.78, 0.30, (0, 0.2, 3.24), segs=12)

    finalize_mesh("UWingHull", bm, mats, uv_scale=0.28)
    cbm = bmesh.new()
    add_wedge(cbm, 7, 3.2, 1.9, 4.6, 1.25, 0.58, (0, 5.45, 1.88), bevel=0.10)
    finalize_mesh("ForwardDeck", cbm, mats, uv_scale=0.45)
    _make_boarding_ramp(mats, 2.35, 3.1, (0, -3.65, 0.24))
    render_preview("fleet_uwing_aaa.png", (14.5, -13.0, 5.8), (0, 0.0, 1.6), lens=30.0)
    export_glb(os.path.join(OUT_DIR, "ship_uwing.glb"))


def build_wildspace_custom():
    """Enlarged AAA Walkable Wild Space Outrigger Corvette (~11.8m wide x 14.2m long, hollow cabin!)."""
    clear_scene()
    mats = _walkable_mats()
    bm = bmesh.new()

    for sx in (-1, 1):
        for sy in (-2.6, 2.4):
            add_box(bm, 2, (0.56, 0.88, 0.14), (sx * 2.15, sy, 0.07), bevel=0.02)
            add_cyl(bm, 11, 0.09, 0.34, (sx * 2.10, sy, 0.22), segs=8)

    # 1. Hollow Corvette Cabin Deck (X: -2.2..+2.2, Y: -3.3..+3.2, top Z=0.24)
    add_box(bm, 12, (4.8, 6.9, 0.24), (0, -0.05, 0.12), bevel=0.02)
    add_box(bm, 5,  (5.2, 7.0, 0.28), (0, -0.05, 2.98), bevel=0.06)
    add_box(bm, 3,  (1.4, 6.6, 0.14), (0, -0.05, 3.16), bevel=0.02)
    for ry in (-2.6, -0.6, 1.4, 2.9):
        add_curved_arch_rib(bm, 2, 4.55, 2.52, 0.24, 0.20, ry, z_base=0.24, segs=10)

    # Outer Armored Side Fairings + Swept Outrigger Engine Wings
    for sx in (-1, 1):
        add_box(bm, 5,  (0.40, 6.9, 2.74), (sx * 2.42, -0.05, 1.58), bevel=0.06)
        add_box(bm, 13, (0.14, 6.2, 2.30), (sx * 2.18, -0.05, 1.52), bevel=0.02)
        add_box(bm, 1,  (3.6, 5.2, 0.64), (sx * 4.25, -0.6, 1.55), (0, 0, sx * -10), bevel=0.10)
        add_cyl(bm, 2,  0.98, 4.2, (sx * 4.85, -2.2, 1.55), (90, 0, 0), segs=16)
        add_cyl(bm, 9,  0.74, 0.30, (sx * 4.85, -4.34, 1.55), (90, 0, 0), segs=16)
        add_box(bm, 5,  (1.05, 0.50, 2.74), (sx * 1.82, -3.45, 1.58), bevel=0.05)

    # Forward Beveled Corvette Prow + Helm Console
    add_wedge(bm, 1, 4.4, 2.2, 4.8, 2.45, 1.15, (0, 5.65, 1.48), bevel=0.16)
    add_box(bm, 15, (2.3, 0.68, 0.90), (0, 2.85, 0.88), (-18, 0, 0), bevel=0.04)
    add_box(bm, 1, (0.70, 0.64, 0.88), (0, 2.02, 0.70), bevel=0.05)
    # Interior crew bunk & supply workbench
    add_box(bm, 14, (0.95, 2.2, 0.42), (-1.70, -0.8, 0.56), bevel=0.06)
    add_box(bm, 1,  (0.88, 2.2, 0.12), ( 1.72, -0.8, 1.02), bevel=0.02)
    add_box(bm, 15, (0.14, 1.35, 0.68), (2.12, -0.8, 1.62), bevel=0.02)
    # Rear doorway lintel & dorsal turret ring
    add_box(bm, 5, (2.8, 0.52, 0.54), (0, -3.45, 2.72), bevel=0.04)
    add_cyl(bm, 2, 0.84, 0.32, (0, -0.4, 3.30), segs=12)

    finalize_mesh("OutriggerHull", bm, mats, uv_scale=0.28)
    cbm = bmesh.new()
    add_box(cbm, 7, (2.4, 2.8, 1.18), (0, 3.1, 3.08), (-14, 0, 0), bevel=0.14)
    finalize_mesh("Canopy", cbm, mats, uv_scale=0.45)
    _make_boarding_ramp(mats, 2.45, 3.0, (0, -3.45, 0.24))
    render_preview("fleet_wildspace_aaa.png", (13.0, -13.0, 5.8), (0, 0.0, 1.6), lens=30.0)
    export_glb(os.path.join(OUT_DIR, "ship_wildspace_custom.glb"))


def main():
    build_xwing()
    build_tie_ln()
    build_tie_in()
    build_delta7()
    # firespray, uwing and wildspace_custom now come from build_medium_ships.py
    print("AAA_FLEET_SHIPS_DONE")


if __name__ == "__main__":
    main()
