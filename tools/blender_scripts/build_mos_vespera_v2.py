"""
Blender 5.3 script: Build M6.1 Gold-Bar Mos Vespera v2 architecture & bazaar prop kit
matching concept_05 (3-tier terraced canyon-rim city, hammered bronze domes, stone archways,
cantilevered cliffside octagonal landing pad with lattice gantry crane, stratified red-ochre
canyon mesas, richly stocked market stalls, wrought-iron lanterns, and instanced micro-props).

Every mesh receives:
  - Clean box-projected world-scale UVs (matching 1024px painted PBR textures!)
  - Baked vertex cavity AO in vertex color attribute 'Color'
  - Principled BSDF materials wired directly to our painted albedo + normal + ORM maps
    so glTF export embeds crisp textures natively AND Godot stylized_pbr overrides work seamlessly!

NEVER calls read_factory_settings() (preserves Blender Lab MCP add-on).
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
TEX_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "worlds", "mos_vespera")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    for col_name in ("objects", "collections", "meshes", "armatures", "materials", "actions", "lights", "cameras", "images"):
        col = getattr(bpy.data, col_name)
        for item in list(col):
            col.remove(item)


def make_pbr_mat(name, tex_key=None, tint=(1.0, 1.0, 1.0, 1.0), roughness=0.82, metallic=0.0, emission=None):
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
        alb_p = os.path.join(TEX_DIR, f"{tex_key}_albedo.png")
        nrm_p = os.path.join(TEX_DIR, f"{tex_key}_normal.png")
        orm_p = os.path.join(TEX_DIR, f"{tex_key}_orm.png")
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
            nmap.inputs["Strength"].default_value = 0.85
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
            if metallic > 0.05:
                nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    else:
        bsdf.inputs["Base Color"].default_value = tint
    return mat


def add_box(bm, mat_idx, size, center=(0, 0, 0), rot_deg=(0, 0, 0), bevel=0.04, taper_top=1.0, smooth=False):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        zt = v.co.z + 0.5
        t = 1.0 + (taper_top - 1.0) * zt
        v.co.x *= sx * t
        v.co.y *= sy * t
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
    rot_m = Matrix.Identity(4)
    if rot_deg[0]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ rot_m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def add_cyl(bm, mat_idx, r1, depth, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=16, r2=None, smooth=False):
    temp = bmesh.new()
    if r2 is None:
        r2 = r1
    bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    rot_m = Matrix.Identity(4)
    if rot_deg[0]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ rot_m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def add_dome(bm, mat_idx, radius, height, center=(0, 0, 0), segs=20, rings=8, smooth=True):
    """Half-ellipsoid hammered copper dome with bottom skirt ring."""
    temp = bmesh.new()
    verts_rings = []
    for r in range(rings + 1):
        phi = (r / float(rings)) * (math.pi * 0.5)
        z = math.sin(phi) * height
        rad = math.cos(phi) * radius
        if r == rings:
            top_v = temp.verts.new((0, 0, height))
            verts_rings.append([top_v])
        else:
            ring = []
            for s in range(segs):
                ang = (s / float(segs)) * math.tau
                ring.append(temp.verts.new((math.cos(ang) * rad, math.sin(ang) * rad, z)))
            verts_rings.append(ring)
    for r in range(rings):
        r0 = verts_rings[r]
        r1 = verts_rings[r + 1]
        if len(r1) == 1:
            top_v = r1[0]
            for s in range(segs):
                temp.faces.new((r0[s], r0[(s + 1) % segs], top_v))
        else:
            for s in range(segs):
                s1 = (s + 1) % segs
                temp.faces.new((r0[s], r0[s1], r1[s1], r1[s]))
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)), verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def add_stone_arch(bm, mat_idx, span_w, arch_h, depth, thickness, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=9):
    """Segmented voussoir masonry archway (authentic carved stone blocks!)."""
    half_r = span_w * 0.5
    rot_m = Matrix.Identity(4)
    if rot_deg[0]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    base_m = Matrix.Translation(Vector(center)) @ rot_m
    for i in range(segs):
        t0 = i / float(segs)
        t1 = (i + 1) / float(segs)
        tm = (t0 + t1) * 0.5
        ang = math.pi * tm
        cx = math.cos(ang) * (half_r + thickness * 0.45)
        cz = math.sin(ang) * (arch_h + thickness * 0.35)
        arc_len = (math.pi * (half_r + thickness * 0.5)) / float(segs) * 1.12
        is_key = (i == segs // 2)
        h_blk = thickness * (1.28 if is_key else 1.0)
        d_blk = depth * (1.14 if is_key else 1.0)
        temp = bmesh.new()
        bmesh.ops.create_cube(temp, size=1.0)
        for v in temp.verts:
            v.co.x *= arc_len
            v.co.y *= d_blk
            v.co.z *= h_blk
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=0.035, segments=1, affect='EDGES', clamp_overlap=True)
        local_m = Matrix.Translation((cx, 0.0, cz)) @ Matrix.Rotation(-(ang - math.pi * 0.5), 4, 'Y')
        bmesh.ops.transform(temp, matrix=base_m @ local_m, verts=temp.verts)
        vm = {v: bm.verts.new(v.co) for v in temp.verts}
        for f in temp.faces:
            nf = bm.faces.new([vm[v] for v in f.verts])
            nf.material_index = mat_idx
            nf.smooth = False
        temp.free()


def add_draped_awning(bm, mat_idx, width, depth, drop_z, sag=0.18, center=(0, 0, 0), rot_deg=(0, 0, 0)):
    """Organic wind-sagged bazaar awning cloth with scalloped front valence."""
    temp = bmesh.new()
    nx, ny = 8, 6
    grid = []
    for iy in range(ny + 1):
        vy = iy / float(ny)
        row = []
        for ix in range(nx + 1):
            vx = ix / float(nx)
            x = (vx - 0.5) * width
            y = (vy - 0.5) * depth
            # Sloped downward toward +Y front with natural catenary cloth sag
            sag_v = math.sin(vx * math.pi) * math.sin(vy * math.pi) * sag
            ripple = math.sin(vx * math.pi * 4.0) * 0.035 * vy
            z = -vy * drop_z - sag_v + ripple
            row.append(temp.verts.new((x, y, z)))
        grid.append(row)
    for iy in range(ny):
        for ix in range(nx):
            temp.faces.new((grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]))
    # Front hanging scalloped flap
    flap = []
    for ix in range(nx + 1):
        vx = ix / float(nx)
        top_v = grid[ny][ix]
        scallop = 0.24 + 0.06 * abs(math.sin(vx * math.pi * 5.0))
        flap.append(temp.verts.new((top_v.co.x, top_v.co.y + 0.03, top_v.co.z - scallop)))
    for ix in range(nx):
        temp.faces.new((grid[ny][ix], grid[ny][ix + 1], flap[ix + 1], flap[ix]))
    # Solidify slightly so awning has real thickness from below too
    bmesh.ops.solidify(temp, geom=list(temp.faces), thickness=0.035)

    rot_m = Matrix.Identity(4)
    if rot_deg[0]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rot_m = rot_m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ rot_m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = True
    temp.free()


def finalize_uv_and_ao(bm, uv_scale=0.35, ao_floor_z=0.0):
    """Apply clean world-space triplanar/box UVs + analytic ground/crevice AO vertex colors."""
    uv_layer = bm.loops.layers.uv.verify()
    col_layer = bm.loops.layers.color.verify()
    bm.normal_update()
    # Compute bounding z for subtle height gradient AO (contact shadow near ground + underside)
    zs = [v.co.z for v in bm.verts]
    z_min = min(zs) if zs else 0.0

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

            # Cavity / ground-contact AO: darken near ground contact & downward-facing overhangs
            h_above = max(0.0, co.z - max(z_min, ao_floor_z))
            ground_ao = 0.62 + 0.38 * min(1.0, h_above / 1.4)
            down_ao = 0.72 + 0.28 * max(0.0, n.z * 0.5 + 0.5)
            # Crevice estimation from linked face normal spread
            vn = loop.vert.normal
            sharp = max(0.0, n.dot(vn))
            crevice_ao = 0.78 + 0.22 * sharp
            ao = max(0.35, min(1.0, ground_ao * down_ao * crevice_ao))
            loop[col_layer] = (ao, ao, ao, 1.0)


def finish_and_export(name, bm, mats, out_filename, uv_scale=0.32):
    finalize_uv_and_ao(bm, uv_scale=uv_scale)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    out_p = os.path.join(OUT_DIR, out_filename)
    bpy.ops.export_scene.gltf(
        filepath=out_p,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials='EXPORT',
        export_texcoords=True,
        export_normals=True,
        export_attributes=True,
    )
    return out_p


def get_common_mats():
    return {
        "adobe":    make_pbr_mat("AdobePlaster",   "adobe_plaster",    (1.0, 0.96, 0.90, 1.0), 0.88, 0.0),
        "adobe_dk": make_pbr_mat("AdobeTrim",      "adobe_plaster",    (0.84, 0.72, 0.58, 1.0), 0.90, 0.0),
        "bronze":   make_pbr_mat("OxidizedBronze", "oxidized_bronze",  (1.0, 0.94, 0.86, 1.0), 0.45, 0.72),
        "cobble":   make_pbr_mat("CobbleStone",    "cobble_flagstone", (1.0, 0.95, 0.88, 1.0), 0.86, 0.0),
        "strata":   make_pbr_mat("CanyonStrata",   "canyon_strata",    (1.0, 0.95, 0.90, 1.0), 0.92, 0.0),
        "wood":     make_pbr_mat("WeatheredWood",  "weathered_wood",   (1.0, 0.94, 0.88, 1.0), 0.82, 0.0),
        "steel":    make_pbr_mat("Durasteel",      "durasteel_panel",  (0.92, 0.93, 0.96, 1.0), 0.52, 0.74),
        "steel_dk": make_pbr_mat("DarkIron",       "durasteel_panel",  (0.32, 0.30, 0.32, 1.0), 0.56, 0.78),
        "crane_yl": make_pbr_mat("CraneOchre",     "durasteel_panel",  (0.95, 0.72, 0.30, 1.0), 0.58, 0.35),
        "canvas_a": make_pbr_mat("BazaarCanvas",   "bazaar_canvas",    (1.0, 0.96, 0.90, 1.0), 0.92, 0.0),
        "canvas_b": make_pbr_mat("CanvasCrimson",  "bazaar_canvas",    (0.92, 0.55, 0.44, 1.0), 0.92, 0.0),
        "win_dark": make_pbr_mat("WindowRecess",   None,               (0.08, 0.06, 0.09, 1.0), 0.95, 0.0),
        "amber":    make_pbr_mat("LanternAmber",   None,               (1.0, 0.76, 0.34, 1.0), 0.20, 0.0, ((1.0, 0.70, 0.24, 1.0), 4.2)),
        "cyan":     make_pbr_mat("HoloCyan",       None,               (0.28, 0.88, 1.0, 1.0), 0.20, 0.0, ((0.24, 0.85, 1.0, 1.0), 3.6)),
        "clay":     make_pbr_mat("TerracottaPot",  "adobe_plaster",    (0.76, 0.45, 0.28, 1.0), 0.80, 0.0),
        "fruit_r":  make_pbr_mat("FruitCrimson",   None,               (0.78, 0.24, 0.16, 1.0), 0.65, 0.0),
        "fruit_g":  make_pbr_mat("FruitOlive",     None,               (0.42, 0.58, 0.24, 1.0), 0.68, 0.0),
        "fruit_y":  make_pbr_mat("FruitSaffron",   None,               (0.90, 0.68, 0.20, 1.0), 0.65, 0.0),
    }


def build_mos_cantina_v2():
    """Enterable Twin-Dome Cantina & Archway Landmark (exact concept_05 left silhouette + full interior!)."""
    clear_scene()
    M = get_common_mats()
    mats = [M["adobe"], M["adobe_dk"], M["bronze"], M["wood"], M["steel_dk"], M["win_dark"], M["amber"], M["canvas_a"], M["cobble"], M["cyan"]]
    bm = bmesh.new()

    # Keep interior footprint compatible with mos_vespera.gd (-13.5, 0, 1.5, yaw -90 deg -> door faces +Y locally -> +X in world!)
    # Floor slab
    add_box(bm, 8, (12.6, 10.6, 0.28), (0, 0, 0.14), bevel=0.04)
    # Thick outer walls with wide front (+Y) arched entrance opening (x in -1.7..+1.7)
    add_box(bm, 0, (4.3, 0.85, 5.2), (-4.05, 4.9, 2.6), taper_top=0.95, bevel=0.08)
    add_box(bm, 0, (4.3, 0.85, 5.2), (4.05, 4.9, 2.6), taper_top=0.95, bevel=0.08)
    add_box(bm, 0, (4.2, 0.85, 1.7), (0.0, 4.9, 4.35), bevel=0.06)
    # Back, Left, Right walls
    add_box(bm, 0, (12.6, 0.85, 5.2), (0, -4.9, 2.6), taper_top=0.96, bevel=0.08)
    add_box(bm, 0, (0.85, 10.2, 5.2), (-5.9, 0, 2.6), taper_top=0.96, bevel=0.08)
    add_box(bm, 0, (0.85, 10.2, 5.2), (5.9, 0, 2.6), taper_top=0.96, bevel=0.08)
    # Roof ceiling deck & crenellated sandstone parapet wall
    add_box(bm, 1, (13.0, 11.0, 0.45), (0, 0, 5.35), bevel=0.08)
    add_box(bm, 0, (13.2, 0.45, 0.72), (0, 5.3, 5.88), bevel=0.05)
    add_box(bm, 0, (13.2, 0.45, 0.72), (0, -5.3, 5.88), bevel=0.05)
    add_box(bm, 0, (0.45, 10.8, 0.72), (-6.35, 0, 5.88), bevel=0.05)
    add_box(bm, 0, (0.45, 10.8, 0.72), (6.35, 0, 5.88), bevel=0.05)

    # Grand rounded cylindrical upper drum tower + hammered copper-bronze dome (iconic concept_05 dome!)
    add_cyl(bm, 0, 3.85, 2.6, (-2.6, -0.4, 6.6), segs=24, r2=3.55, smooth=True)
    add_cyl(bm, 1, 4.05, 0.38, (-2.6, -0.4, 7.85), segs=24, smooth=False)
    add_dome(bm, 2, 3.75, 2.55, (-2.6, -0.4, 7.95), segs=24, rings=9)
    # Dome ribs & communication spire antenna
    for k in range(8):
        ang = k * 45.0
        rad = math.radians(ang)
        add_box(bm, 4, (0.09, 3.7, 0.09), (-2.6 + math.cos(rad) * 1.65, -0.4 + math.sin(rad) * 1.65, 9.15), (0, 34, ang), bevel=0.01)
    add_cyl(bm, 4, 0.08, 2.4, (-2.6, -0.4, 11.4), segs=8, r2=0.025)
    add_cyl(bm, 4, 0.045, 1.5, (-1.1, 0.6, 10.2), segs=8, r2=0.015)

    # Secondary square-beveled lookout turret on east wing + smaller bronze dome
    add_box(bm, 0, (4.2, 4.2, 2.9), (3.8, 0.2, 6.8), taper_top=0.88, bevel=0.14)
    add_box(bm, 1, (4.45, 4.45, 0.32), (3.8, 0.2, 8.2), bevel=0.06)
    add_dome(bm, 2, 1.95, 1.45, (3.8, 0.2, 8.32), segs=18, rings=7)
    add_cyl(bm, 4, 0.05, 1.6, (3.8, 0.2, 10.4), segs=8, r2=0.018)

    # Arched stone doorway surround & glowing recessed windows along facade + tower
    add_stone_arch(bm, 1, 3.5, 1.75, 1.15, 0.42, (0.0, 5.05, 2.15), (0, 0, 0), segs=9)
    for wx in (-4.4, -2.9, 2.9, 4.4):
        add_box(bm, 5, (0.72, 0.28, 1.18), (wx, 5.26, 3.45), bevel=0.04)
        add_box(bm, 1, (0.94, 0.36, 0.16), (wx, 5.30, 4.10), bevel=0.03)
        add_box(bm, 1, (0.90, 0.36, 0.14), (wx, 5.30, 2.82), bevel=0.03)
    # Recessed dark slit windows on upper cylindrical drum
    for ang_d in (-55, -20, 15, 50, 85, 120):
        rad = math.radians(ang_d)
        add_box(bm, 5, (0.55, 0.30, 1.05), (-2.6 + math.cos(rad) * 3.65, -0.4 + math.sin(rad) * 3.65, 6.85), (0, 0, ang_d - 90), bevel=0.04)

    # Front draped striped bazaar awning over cantina terrace & exterior pipes
    add_draped_awning(bm, 7, 5.2, 2.5, 0.75, 0.16, (-3.6, 6.2, 3.55))
    add_draped_awning(bm, 7, 4.6, 2.3, 0.70, 0.15, (3.8, 6.1, 3.55))
    for px in (-6.0, -1.2, 1.6, 6.0):
        add_cyl(bm, 3, 0.10, 3.5, (px, 7.25, 1.75), segs=8)
    # Exterior starport wall pipes & warm wall sconces
    add_cyl(bm, 4, 0.11, 4.2, (5.75, 5.42, 2.7), segs=10)
    add_cyl(bm, 4, 0.08, 4.2, (5.45, 5.42, 2.7), segs=10)
    for sx in (-2.2, 2.2):
        add_box(bm, 4, (0.20, 0.32, 0.36), (sx, 5.46, 2.65), bevel=0.03)
        add_box(bm, 6, (0.16, 0.18, 0.26), (sx, 5.58, 2.62), bevel=0.02)

    # Interior furnishings (Rich Star Wars Cantina: Bar, Open Bottle Shelves, Hanging Lamps, Booths, Tables, Sconces!)
    for by in (-3.2, -1.0, 1.2, 3.4):
        add_box(bm, 3, (11.2, 0.28, 0.34), (0, by, 4.95), bevel=0.03)
    # Hanging hammered brass pendant lamps suspended from timber ceiling beams
    for lx, ly in ((-2.6, -1.0), (0.0, -1.0), (2.6, -1.0), (-2.6, 1.2), (2.6, 1.2)):
        add_cyl(bm, 4, 0.025, 1.25, (lx, ly, 4.30), segs=6)
        add_cyl(bm, 2, 0.36, 0.22, (lx, ly, 3.68), segs=12, r2=0.14)
        add_cyl(bm, 6, 0.16, 0.26, (lx, ly, 3.48), segs=10)
    # Curved bar counter on back wall (-Y) with brass foot rail, tap towers & drinks
    add_box(bm, 3, (6.8, 0.95, 1.12), (0.0, -2.85, 0.66), bevel=0.06)
    add_box(bm, 1, (7.0, 1.14, 0.13), (0.0, -2.85, 1.24), bevel=0.03)
    add_cyl(bm, 2, 0.04, 6.4, (0.0, -2.25, 0.36), (0, 90, 0), segs=8)
    # Pressurized brass drink dispenser towers & glowing drink mugs on bar top
    for tx in (-1.6, 1.6):
        add_cyl(bm, 2, 0.16, 0.68, (tx, -2.95, 1.62), segs=10)
        add_cyl(bm, 6, 0.11, 0.22, (tx, -2.95, 2.02), segs=10)
    for mx in (-2.4, -0.8, 0.5, 2.1):
        add_cyl(bm, 9 if mx > 0 else 6, 0.065, 0.16, (mx, -2.65, 1.38), segs=8)
    # Recessed back-bar wooden shelving unit with 3 open display tiers of glowing cantina bottles & kegs!
    add_box(bm, 3, (6.2, 0.16, 2.85), (0.0, -4.40, 1.65), bevel=0.03)
    for sx in (-3.05, -1.0, 1.0, 3.05):
        add_box(bm, 3, (0.14, 0.48, 2.85), (sx, -4.16, 1.65), bevel=0.02)
    for sz in (1.42, 2.08, 2.74):
        add_box(bm, 3, (6.2, 0.46, 0.08), (0.0, -4.16, sz), bevel=0.02)
        for bi in range(-5, 6):
            if abs(bi) == 2:
                continue
            bx = bi * 0.52
            bh = 0.28 + (abs(bi) % 3) * 0.06
            bmat = 6 if (bi + int(sz * 3)) % 3 == 0 else (9 if (bi + int(sz * 3)) % 3 == 1 else 2)
            add_cyl(bm, bmat, 0.065, bh, (bx, -4.06, sz + 0.04 + bh * 0.5), segs=8, r2=0.042)
    # Bar stools with brass pedestals & cushioned tops
    for sx in (-2.6, -1.3, 0.0, 1.3, 2.6):
        add_cyl(bm, 4, 0.065, 0.72, (sx, -1.85, 0.44), segs=8)
        add_cyl(bm, 2, 0.20, 0.05, (sx, -1.85, 0.16), segs=10)
        add_cyl(bm, 3, 0.25, 0.11, (sx, -1.85, 0.82), segs=12)
    # Cozy Cantina Booth Alcoves along West Wall (-X) with padded benches, tables & glowing table lanterns!
    for by in (-1.2, 1.8):
        add_box(bm, 1, (2.2, 0.26, 1.45), (-4.4, by - 1.15, 0.82), bevel=0.05)
        add_box(bm, 1, (2.2, 0.26, 1.45), (-4.4, by + 1.15, 0.82), bevel=0.05)
        add_box(bm, 3, (1.85, 0.55, 0.52), (-4.4, by - 0.82, 0.42), bevel=0.06)
        add_box(bm, 3, (1.85, 0.55, 0.52), (-4.4, by + 0.82, 0.42), bevel=0.06)
        add_box(bm, 3, (1.55, 0.78, 0.10), (-4.4, by, 0.86), bevel=0.03)
        add_cyl(bm, 4, 0.10, 0.70, (-4.4, by, 0.48), segs=8)
        add_cyl(bm, 6, 0.10, 0.22, (-4.75, by, 1.02), segs=8)
    # Decorative Wall Sconces, Arch Trim & Industrial Condenser Pipes along East Wall (+X)
    for wy in (-2.4, 0.0, 2.4):
        add_box(bm, 4, (0.24, 0.28, 0.36), (5.38, wy, 2.35), bevel=0.03)
        add_box(bm, 6, (0.16, 0.18, 0.28), (5.26, wy, 2.32), bevel=0.02)
        add_box(bm, 4, (0.24, 0.28, 0.36), (-5.38, wy, 2.35), bevel=0.03)
        add_box(bm, 6, (0.16, 0.18, 0.28), (-5.26, wy, 2.32), bevel=0.02)
    add_cyl(bm, 2, 0.11, 8.2, (5.35, 0.0, 3.65), (90, 0, 0), segs=10)
    add_cyl(bm, 4, 0.08, 8.2, (5.35, 0.0, 3.35), (90, 0, 0), segs=10)
    # Holo-Sabacc table & Bounty Guild kiosk plinth
    add_cyl(bm, 4, 0.95, 0.92, (3.6, 1.2, 0.56), segs=8)
    add_cyl(bm, 9, 0.65, 0.06, (3.6, 1.2, 1.05), segs=12)
    add_box(bm, 4, (1.1, 1.1, 1.12), (-4.2, 3.6, 0.66), bevel=0.06)
    add_box(bm, 6, (0.72, 0.72, 0.08), (-4.2, 3.6, 1.24), bevel=0.02)

    return finish_and_export("MosCantinaV2", bm, mats, "mos_cantina.glb", uv_scale=0.28)


def build_sandstone_dome_house_v2():
    """Terraced Adobe Bazaar Tower & Hammered Bronze Dome (concept_05 architecture)."""
    clear_scene()
    M = get_common_mats()
    mats = [M["adobe"], M["adobe_dk"], M["bronze"], M["wood"], M["steel_dk"], M["win_dark"], M["amber"], M["canvas_b"]]
    bm = bmesh.new()

    # Main battered plaster base + rounded corner tower
    add_box(bm, 0, (6.8, 6.2, 4.4), (0, 0, 2.2), taper_top=0.92, bevel=0.16)
    add_box(bm, 1, (7.1, 6.5, 0.36), (0, 0, 4.42), bevel=0.06)
    # Rooftop parapet & wooden railing
    add_box(bm, 0, (7.0, 0.36, 0.62), (0, 3.05, 4.82), bevel=0.04)
    add_box(bm, 0, (7.0, 0.36, 0.62), (0, -3.05, 4.82), bevel=0.04)
    add_box(bm, 0, (0.36, 6.3, 0.62), (-3.32, 0, 4.82), bevel=0.04)
    add_box(bm, 0, (0.36, 6.3, 0.62), (3.32, 0, 4.82), bevel=0.04)

    # Upper cylindrical dome drum + riveted hammered bronze dome + antenna spire
    add_cyl(bm, 0, 2.65, 1.65, (0.4, -0.3, 5.2), segs=20, r2=2.45, smooth=True)
    add_cyl(bm, 1, 2.75, 0.28, (0.4, -0.3, 6.08), segs=20)
    add_dome(bm, 2, 2.55, 1.95, (0.4, -0.3, 6.18), segs=20, rings=8)
    add_cyl(bm, 4, 0.06, 1.9, (0.4, -0.3, 8.85), segs=8, r2=0.02)
    add_cyl(bm, 4, 0.04, 1.1, (1.4, 0.5, 7.85), segs=8, r2=0.015)

    # Carved arched timber door + stone surround
    add_box(bm, 3, (1.45, 0.32, 2.35), (0, 3.02, 1.25), bevel=0.05)
    add_stone_arch(bm, 1, 1.65, 0.88, 0.52, 0.24, (0, 3.12, 2.15), (0, 0, 0), segs=7)
    # Recessed dark windows & lintels
    for wx in (-2.05, 2.05):
        add_box(bm, 5, (0.68, 0.24, 1.05), (wx, 3.04, 3.05), bevel=0.04)
        add_box(bm, 1, (0.88, 0.32, 0.14), (wx, 3.08, 3.62), bevel=0.03)
    # Draped crimson/ochre bazaar awning on facade + support posts + hanging lantern
    add_draped_awning(bm, 7, 3.8, 1.95, 0.62, 0.14, (0.0, 4.05, 3.08))
    add_cyl(bm, 3, 0.08, 2.55, (-1.8, 4.92, 1.28), segs=8)
    add_cyl(bm, 3, 0.08, 2.55, (1.8, 4.92, 1.28), segs=8)
    add_box(bm, 4, (0.16, 0.24, 0.28), (1.35, 3.30, 2.35), bevel=0.02)
    add_box(bm, 6, (0.13, 0.14, 0.22), (1.35, 3.36, 2.32), bevel=0.02)
    # Side exterior condenser pipes & rooftop water barrel
    add_cyl(bm, 4, 0.12, 3.6, (-3.45, 1.4, 2.1), segs=10)
    add_cyl(bm, 4, 0.55, 0.95, (-2.0, 1.6, 4.95), segs=12)

    return finish_and_export("SandstoneDomeHouseV2", bm, mats, "sandstone_dome_house.glb", uv_scale=0.32)


def build_terrace_arch_gate_v2():
    """Carved Masonry Terrace Archway with Hanging Amber Lantern (center landmark of concept_05)."""
    clear_scene()
    M = get_common_mats()
    mats = [M["adobe"], M["cobble"], M["steel_dk"], M["amber"], M["wood"]]
    bm = bmesh.new()

    # Flanking battered sandstone piers
    add_box(bm, 0, (1.15, 1.15, 3.4), (-2.35, 0, 1.7), taper_top=0.90, bevel=0.08)
    add_box(bm, 0, (1.15, 1.15, 3.4), (2.35, 0, 1.7), taper_top=0.90, bevel=0.08)
    add_box(bm, 1, (1.32, 1.32, 0.34), (-2.35, 0, 3.42), bevel=0.05)
    add_box(bm, 1, (1.32, 1.32, 0.34), (2.35, 0, 3.42), bevel=0.05)
    # Carved stone voussoir arch spanning 3.9m
    add_stone_arch(bm, 1, 3.9, 1.85, 0.95, 0.42, (0, 0, 3.10), (0, 0, 0), segs=11)
    # Wrought iron pendant chain & warm glowing lantern under keystone
    add_cyl(bm, 2, 0.03, 0.65, (0, 0, 4.65), segs=6)
    add_cyl(bm, 2, 0.24, 0.12, (0, 0, 4.35), segs=6, r2=0.10)
    add_cyl(bm, 3, 0.16, 0.34, (0, 0, 4.14), segs=6)
    add_cyl(bm, 2, 0.19, 0.08, (0, 0, 3.95), segs=6)
    # Side wall lanterns
    for sx in (-1.75, 1.75):
        add_box(bm, 2, (0.20, 0.24, 0.34), (sx, 0.56, 2.35), bevel=0.02)
        add_box(bm, 3, (0.14, 0.16, 0.24), (sx, 0.62, 2.32), bevel=0.02)

    return finish_and_export("TerraceArchGateV2", bm, mats, "terrace_arch_gate.glb", uv_scale=0.38)


def build_cantilever_pad_v2():
    """Cliffside Cantilevered Octagonal Landing Pad + Underside Truss + Yellow Lattice Crane (concept_05 right)."""
    clear_scene()
    M = get_common_mats()
    mats = [M["steel"], M["steel_dk"], M["crane_yl"], M["amber"], M["strata"], M["wood"]]
    bm = bmesh.new()

    # Main octagonal durasteel deck (top surface cleanly at Z = 0.0!)
    add_cyl(bm, 0, 10.9, 0.62, (0, 0, -0.31), segs=8, r2=10.6)
    # Painted yellow-ochre landing circle & octagonal edge bumpers aligned flush to flat sides!
    for k in range(8):
        ang = k * 45.0 + 22.5
        rad = math.radians(ang)
        add_box(bm, 2, (4.8, 0.26, 0.05), (math.cos(rad) * 7.2, math.sin(rad) * 7.2, 0.03), (0, 0, ang + 90), bevel=0.01)
        # Perimeter deck bumpers & warm amber landing beacons flush along flat octagon edges
        add_box(bm, 1, (4.4, 0.44, 0.34), (math.cos(rad) * 9.55, math.sin(rad) * 9.55, 0.14), (0, 0, ang + 90), bevel=0.04)
        add_box(bm, 3, (0.30, 0.26, 0.14), (math.cos(rad) * 9.25, math.sin(rad) * 9.25, 0.34), (0, 0, ang + 90), bevel=0.02)

    # Heavy cantilevered underside steel ring & 6 diagonal cliffside support girders!
    add_cyl(bm, 1, 9.6, 0.85, (0, 0, -1.05), segs=8, r2=8.8)
    for ang_d in (-150, -120, -60, -20, 25, 145):
        rad = math.radians(ang_d)
        cx, cy = math.cos(rad) * 5.8, math.sin(rad) * 5.8
        add_box(bm, 1, (0.58, 8.8, 0.62), (cx * 0.65, cy * 0.65, -4.2), (38, 0, ang_d - 90), bevel=0.05)
        add_box(bm, 1, (0.48, 0.48, 5.2), (cx * 0.88, cy * 0.88, -3.5), bevel=0.04)
    # Cliff bedrock outcrop pier gripping the underside trusses
    add_cyl(bm, 4, 7.6, 12.0, (-3.6, -1.2, -7.8), segs=9, r2=6.4)
    add_cyl(bm, 4, 5.2, 9.5, (2.2, -2.5, -8.2), segs=8, r2=3.8)

    # Iconic Yellow-Ochre Lattice Gantry Crane on northwest rim (-8.4, -5.2, 0)
    cx, cy = -8.2, -4.8
    add_box(bm, 1, (2.4, 2.4, 0.72), (cx, cy, 0.36), bevel=0.06)
    # 4 vertical lattice corner legs + diagonal X-bracing up to Z = 8.4m
    for lx in (-0.65, 0.65):
        for ly in (-0.65, 0.65):
            add_box(bm, 2, (0.18, 0.18, 8.2), (cx + lx, cy + ly, 4.6), bevel=0.02)
    for tier_z in (1.4, 3.0, 4.6, 6.2, 7.8):
        add_box(bm, 2, (1.45, 0.14, 0.14), (cx, cy + 0.65, tier_z), bevel=0.01)
        add_box(bm, 2, (1.45, 0.14, 0.14), (cx, cy - 0.65, tier_z), bevel=0.01)
        add_box(bm, 2, (0.14, 1.45, 0.14), (cx + 0.65, cy, tier_z), bevel=0.01)
        add_box(bm, 2, (0.14, 1.45, 0.14), (cx - 0.65, cy, tier_z), bevel=0.01)
        add_box(bm, 2, (1.85, 0.10, 0.10), (cx, cy + 0.65, tier_z - 0.75), (0, 42, 0), bevel=0.01)
        add_box(bm, 2, (1.85, 0.10, 0.10), (cx, cy - 0.65, tier_z - 0.75), (0, -42, 0), bevel=0.01)
    # Crane operator cab + angled lattice jib boom reaching over pad + hanging hook cable
    add_box(bm, 1, (1.85, 1.85, 1.15), (cx, cy, 8.85), bevel=0.06)
    add_box(bm, 2, (7.6, 0.72, 0.62), (cx + 2.9, cy + 1.6, 10.6), (0, -24, 28), bevel=0.04)
    add_cyl(bm, 1, 0.045, 4.2, (cx + 5.8, cy + 3.2, 9.8), segs=6)
    add_box(bm, 2, (0.48, 0.36, 0.56), (cx + 5.8, cy + 3.2, 7.6), bevel=0.04)

    # Secondary overhang service jib boom on far right edge (concept_05 detail!)
    add_box(bm, 1, (4.8, 0.48, 0.42), (11.2, 1.2, -0.15), (0, -8, 12), bevel=0.03)
    add_cyl(bm, 1, 0.035, 1.8, (13.3, 1.65, -0.85), segs=6)

    # Deck cargo crates along left perimeter
    for cr_p in [(-8.6, 1.8, 0.55), (-7.2, 2.6, 0.45), (-8.4, 3.2, 0.50)]:
        add_box(bm, 5, (1.1, 1.0, cr_p[2] * 2.0), cr_p, (0, 0, 18), bevel=0.04)

    return finish_and_export("CantileverPadV2", bm, mats, "cantilever_pad.glb", uv_scale=0.22)


def build_canyon_arch_and_mesas_v2():
    """Dramatic Stratified Red-Ochre Canyon Arch & Towering Mesa Cliffs (concept_05 backdrop!)."""
    clear_scene()
    M = get_common_mats()
    mats = [M["strata"], M["adobe_dk"], M["cobble"]]
    bm = bmesh.new()

    def add_faceted_mesa(r_bot, r_top, height, loc, segs=12, seed_offset=0):
        # Multi-tier stepped red-rock canyon mesa (layered sandstone ledges like Utah/Kessara!)
        tiers = [
            (0.00, 0.32, r_bot * 1.15, r_bot * 0.96),
            (0.32, 0.68, r_bot * 0.94, r_bot * 0.80),
            (0.68, 1.00, r_bot * 0.78, r_top),
        ]
        for ti, (z0f, z1f, rb, rt) in enumerate(tiers):
            th = height * (z1f - z0f)
            zc = loc[2] - height * 0.5 + height * (z0f + z1f) * 0.5
            temp = bmesh.new()
            bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=rb, radius2=rt, depth=th)
            for v in temp.verts:
                ang = math.atan2(v.co.y, v.co.x)
                jitter = 1.0 + 0.14 * math.sin(ang * 3.0 + seed_offset + ti) + 0.08 * math.cos(ang * 5.0 - seed_offset * 1.7)
                v.co.x *= jitter
                v.co.y *= jitter
            bmesh.ops.translate(temp, verts=temp.verts, vec=(loc[0], loc[1], zc))
            vmap = {v: bm.verts.new(v.co) for v in temp.verts}
            for f in temp.faces:
                nf = bm.faces.new([vmap[v] for v in f.verts])
                nf.material_index = 0
                nf.smooth = False
            temp.free()

    # Natural sandstone rock arch framing the northern skirmish canyon (local Y=0 -> Godot Z=-17.5)
    add_faceted_mesa(4.8, 3.3, 13.5, (-8.8, 0.0, 6.75), segs=10, seed_offset=1.1)
    add_faceted_mesa(5.0, 3.4, 14.5, (8.8, 0.0, 7.25), segs=10, seed_offset=2.7)
    add_box(bm, 0, (19.5, 5.6, 3.8), (0, 0, 12.8), (0, 3, 0), taper_top=0.84, bevel=0.45)
    # Stratified stepped sandstone ledges hugging both pillars
    add_box(bm, 0, (7.2, 6.2, 3.2), (-10.5, 1.8, 1.6), (0, 0, 18), taper_top=0.82, bevel=0.25)
    add_box(bm, 0, (6.5, 5.8, 3.6), (10.8, 1.6, 1.8), (0, 0, -22), taper_top=0.80, bevel=0.25)
    # Towering background monolithic canyon mesas & cathedral spires (+Y in Blender -> -Z NORTH in Godot, behind arch!)
    add_faceted_mesa(12.0, 7.6, 34.0, (-24.0, 22.0, 16.5), segs=12, seed_offset=3.4)
    add_faceted_mesa(9.2, 6.2, 24.0, (-15.5, 15.0, 11.5), segs=11, seed_offset=4.9)
    add_faceted_mesa(13.0, 8.2, 38.0, (26.0, 24.0, 18.5), segs=12, seed_offset=6.2)
    add_faceted_mesa(7.8, 4.0, 28.0, (14.0, 32.0, 13.5), segs=10, seed_offset=7.5)
    add_faceted_mesa(10.5, 7.0, 22.0, (0.0, 40.0, 10.5), segs=11, seed_offset=8.8)

    return finish_and_export("CanyonArchAndMesasV2", bm, mats, "canyon_arch_and_mesas.glb", uv_scale=0.11)


def build_market_stall_v2():
    """Richly Stocked Frontier Bazaar Stall (draped striped canvas + organic produce + amphorae + glowing lantern)."""
    clear_scene()
    M = get_common_mats()
    mats = [M["wood"], M["canvas_a"], M["clay"], M["fruit_r"], M["fruit_g"], M["fruit_y"], M["steel_dk"], M["amber"], M["adobe_dk"]]
    bm = bmesh.new()

    # 4 weathered timber corner posts + roof rafters
    for px in (-1.85, 1.85):
        add_cyl(bm, 0, 0.085, 2.85, (px, -0.95, 1.42), segs=8)
        add_cyl(bm, 0, 0.085, 2.45, (px, 0.95, 1.22), segs=8)
        add_box(bm, 0, (0.10, 2.2, 0.12), (px, 0.0, 2.61), (-12.5, 0, 0), bevel=0.015)
    add_box(bm, 0, (4.0, 0.12, 0.12), (0, -0.95, 2.82), bevel=0.015)
    add_box(bm, 0, (4.0, 0.12, 0.12), (0, 0.95, 2.40), bevel=0.015)

    # Draped striped canvas canopy (authentic bazaar warmth!)
    add_draped_awning(bm, 1, 4.15, 2.55, 0.52, 0.18, (0, 0.08, 2.84))

    # Main wooden display counter + tilted produce bins
    add_box(bm, 0, (3.45, 0.95, 0.96), (0, 0.35, 0.48), bevel=0.04)
    add_box(bm, 8, (3.60, 1.08, 0.10), (0, 0.35, 0.98), bevel=0.02)
    # 3 tilted wooden produce crates filled with rounded organic desert melons/fruit!
    for bi, (bx, fmat) in enumerate(((-1.05, 3), (0.0, 4), (1.05, 5))):
        add_box(bm, 0, (0.88, 0.70, 0.24), (bx, 0.38, 1.12), (14, 0, 0), bevel=0.02)
        for fi in range(8):
            fx = bx + ((fi % 3) - 1) * 0.22 + (0.06 if fi >= 6 else 0.0)
            fy = 0.24 + ((fi // 3) % 2) * 0.24 + (0.05 if fi >= 6 else 0.0)
            fz = 1.24 + (0.11 if fi >= 6 else 0.0)
            temp = bmesh.new()
            bmesh.ops.create_icosphere(temp, subdivisions=2, radius=0.105 if bi != 1 else 0.095)
            bmesh.ops.scale(temp, verts=temp.verts, vec=(1.08, 0.95, 0.88))
            bmesh.ops.translate(temp, verts=temp.verts, vec=(fx, fy, fz))
            vmap = {v: bm.verts.new(v.co) for v in temp.verts}
            for f in temp.faces:
                nf = bm.faces.new([vmap[v] for v in f.verts])
                nf.material_index = fmat
                nf.smooth = True
            temp.free()

    # Clay amphorae pots & barrels beside the stall
    for ax, ay, ah in ((-2.15, 0.65, 0.68), (-2.38, 0.20, 0.52), (2.18, 0.55, 0.64)):
        add_cyl(bm, 2, 0.16, ah * 0.55, (ax, ay, ah * 0.28), segs=10, r2=0.24, smooth=True)
        add_cyl(bm, 2, 0.24, ah * 0.35, (ax, ay, ah * 0.72), segs=10, r2=0.11, smooth=True)
        add_cyl(bm, 2, 0.13, ah * 0.15, (ax, ay, ah * 0.95), segs=10, r2=0.14, smooth=True)
    # Wooden barrel on right
    add_cyl(bm, 0, 0.30, 0.84, (2.25, -0.35, 0.42), segs=12, r2=0.28)
    add_cyl(bm, 6, 0.315, 0.06, (2.25, -0.35, 0.22), segs=12)
    add_cyl(bm, 6, 0.315, 0.06, (2.25, -0.35, 0.64), segs=12)

    # Warm wrought-iron hanging lantern at front-left corner
    add_cyl(bm, 6, 0.025, 0.36, (-1.65, 0.95, 2.22), segs=6)
    add_cyl(bm, 6, 0.16, 0.08, (-1.65, 0.95, 2.02), segs=6, r2=0.08)
    add_cyl(bm, 7, 0.11, 0.22, (-1.65, 0.95, 1.88), segs=6)
    add_cyl(bm, 6, 0.13, 0.06, (-1.65, 0.95, 1.75), segs=6)

    return finish_and_export("MarketStallV2", bm, mats, "market_stall.glb", uv_scale=0.55)


def build_street_lantern_v2():
    """Forged Wrought-Iron & Warm Amber Frontier Street Lantern (concept_05 foreground)."""
    clear_scene()
    M = get_common_mats()
    mats = [M["steel_dk"], M["cobble"], M["amber"], M["bronze"]]
    bm = bmesh.new()

    add_cyl(bm, 1, 0.34, 0.46, (0, 0, 0.23), segs=8, r2=0.26)
    add_cyl(bm, 0, 0.10, 3.25, (0, 0, 2.02), segs=8, r2=0.065)
    add_cyl(bm, 3, 0.13, 0.12, (0, 0, 1.25), segs=8)
    add_cyl(bm, 3, 0.11, 0.10, (0, 0, 2.85), segs=8)
    # Curved arm extending toward -Y (so lantern matches mos_vespera.gd OmniLight offset!)
    add_box(bm, 0, (0.09, 0.72, 0.09), (0, -0.30, 3.56), (0, 0, 0), bevel=0.015)
    add_box(bm, 0, (0.07, 0.52, 0.07), (0, -0.22, 3.30), (-36, 0, 0), bevel=0.01)
    # Hex lantern cage + glowing amber glass
    add_cyl(bm, 0, 0.25, 0.14, (0, -0.52, 3.42), segs=6, r2=0.08)
    add_cyl(bm, 2, 0.16, 0.34, (0, -0.52, 3.18), segs=6, r2=0.14)
    add_cyl(bm, 0, 0.18, 0.08, (0, -0.52, 2.98), segs=6, r2=0.10)

    return finish_and_export("StreetLanternV2", bm, mats, "street_lantern.glb", uv_scale=0.65)


def build_moisture_vaporator_v2():
    """Detailed GX-8 Used-Future Moisture Vaporator."""
    clear_scene()
    M = get_common_mats()
    mats = [M["steel"], M["steel_dk"], M["bronze"], M["amber"]]
    bm = bmesh.new()

    add_cyl(bm, 1, 0.82, 0.55, (0, 0, 0.28), segs=8, r2=0.68)
    add_cyl(bm, 0, 0.54, 2.4, (0, 0, 1.7), segs=12, r2=0.46)
    # Condenser rings & bronze pressure tanks
    for rz in (1.1, 1.75, 2.4):
        add_cyl(bm, 2, 0.62, 0.14, (0, 0, rz), segs=12)
    for k in range(3):
        ang = k * 120.0
        rad = math.radians(ang)
        add_cyl(bm, 1, 0.16, 1.4, (math.cos(rad) * 0.58, math.sin(rad) * 0.58, 1.5), segs=8)
    # Upper mast & 3 sensor vanes
    add_cyl(bm, 0, 0.18, 3.2, (0, 0, 4.4), segs=10, r2=0.10)
    for k in range(3):
        ang = k * 120.0 + 30.0
        rad = math.radians(ang)
        add_box(bm, 2, (0.08, 0.72, 1.15), (math.cos(rad) * 0.42, math.sin(rad) * 0.42, 4.65), (0, 0, ang + 90), bevel=0.015)
    add_cyl(bm, 3, 0.11, 0.14, (0, 0, 6.08), segs=8)

    return finish_and_export("MoistureVaporatorV2", bm, mats, "moisture_vaporator.glb", uv_scale=0.50)


def build_micro_props():
    """Export 5 lightweight micro-prop GLBs for Godot MultiMeshInstance3D terrace dressing."""
    paths = []
    # 1. Terracotta Amphora
    clear_scene()
    M = get_common_mats()
    bm = bmesh.new()
    add_cyl(bm, 0, 0.17, 0.40, (0, 0, 0.20), segs=10, r2=0.28, smooth=True)
    add_cyl(bm, 0, 0.28, 0.30, (0, 0, 0.55), segs=10, r2=0.12, smooth=True)
    add_cyl(bm, 0, 0.14, 0.14, (0, 0, 0.76), segs=10, r2=0.16, smooth=True)
    paths.append(finish_and_export("PropAmphora", bm, [M["clay"]], "prop_amphora.glb", 0.8))

    # 2. Iron-bound Wood Barrel
    clear_scene()
    M = get_common_mats()
    bm = bmesh.new()
    add_cyl(bm, 0, 0.32, 0.88, (0, 0, 0.44), segs=12, r2=0.30)
    add_cyl(bm, 1, 0.335, 0.07, (0, 0, 0.20), segs=12)
    add_cyl(bm, 1, 0.335, 0.07, (0, 0, 0.68), segs=12)
    paths.append(finish_and_export("PropBarrel", bm, [M["wood"], M["steel_dk"]], "prop_barrel.glb", 0.8))

    # 3. Starport Cargo Crate
    clear_scene()
    M = get_common_mats()
    bm = bmesh.new()
    add_box(bm, 0, (1.05, 0.82, 0.78), (0, 0, 0.39), bevel=0.05)
    add_box(bm, 1, (1.10, 0.16, 0.82), (0, -0.28, 0.41), bevel=0.02)
    add_box(bm, 1, (1.10, 0.16, 0.82), (0, 0.28, 0.41), bevel=0.02)
    add_box(bm, 2, (0.36, 0.04, 0.16), (0, 0.42, 0.46), bevel=0.01)
    paths.append(finish_and_export("PropCrate", bm, [M["steel"], M["steel_dk"], M["crane_yl"]], "prop_crate.glb", 0.7))

    # 4. Stratified Canyon Boulder
    clear_scene()
    M = get_common_mats()
    bm = bmesh.new()
    add_cyl(bm, 0, 1.35, 1.15, (0, 0, 0.48), (6, -8, 15), segs=7, r2=0.88)
    add_box(bm, 0, (1.6, 1.25, 0.72), (0.45, -0.25, 0.36), (4, 12, 32), taper_top=0.72, bevel=0.16)
    paths.append(finish_and_export("PropBoulder", bm, [M["strata"]], "prop_boulder.glb", 0.35))

    # 5. Standalone Wall Awning Canopy
    clear_scene()
    M = get_common_mats()
    bm = bmesh.new()
    add_draped_awning(bm, 0, 3.8, 2.0, 0.65, 0.16, (0, 0, 0))
    paths.append(finish_and_export("PropAwning", bm, [M["canvas_a"]], "prop_awning.glb", 0.45))

    return paths


def run_all():
    out = [
        build_mos_cantina_v2(),
        build_sandstone_dome_house_v2(),
        build_terrace_arch_gate_v2(),
        build_cantilever_pad_v2(),
        build_canyon_arch_and_mesas_v2(),
        build_market_stall_v2(),
        build_street_lantern_v2(),
        build_moisture_vaporator_v2(),
    ]
    out.extend(build_micro_props())
    return out


if __name__ == "__main__":
    res = run_all()
    print("MOS_VESPERA_V2_OK", len(res))
    result = {"exported": res}
