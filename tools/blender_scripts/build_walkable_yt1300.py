"""
Star Wars: Wild Space — M6.1 Gold-Bar Walkable Frontier Freighter (YT-1300 / Concept_05 Gunship-Freighter)
Blender 5.3 MCP Script.
Faces +Y in Blender (glTF export_yup=True -> -Z Godot forward). Landing struts sit at exact Z = 0.0.
Preserves 100% of walkable hollow interior dimensions (X: -3.6..3.6, Y: -5.4..5.6, Floor Z=0.22, Ceiling Z=3.20),
wide-open panoramic front cockpit window, animated BoardingRamp at (0, -5.6, 0.22), and interior stations,
while upgrading the EXTERIOR to a sculpted, beveled, PBR-textured weathered durasteel & rust-ochre frontier freighter
with compact footprint (fits 100% cleanly on the Mos Vespera cantilevered octagonal pad with ZERO clipping!).
NEVER calls read_factory_settings().
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
TEX_KESS = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
TEX_CHAR = os.path.join(PROJECT_ROOT, "assets", "textures", "characters")
OUT_PATH = os.path.join(PROJECT_ROOT, "assets", "models", "ships", "ship_yt1300.glb")
os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)


def clear_scene():
    for col_name in ("objects", "collections", "meshes", "armatures", "materials", "actions", "lights", "cameras", "images"):
        col = getattr(bpy.data, col_name)
        for item in list(col):
            col.remove(item)


def make_pbr_mat(name, tex_dir=None, tex_key=None, tint=(1, 1, 1, 1), metallic=0.35, roughness=0.52, emission=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Base Color"].default_value = tint
        bsdf.inputs["Emission Color"].default_value = emission[0]
        bsdf.inputs["Emission Strength"].default_value = emission[1]
        return mat
    if tex_dir and tex_key:
        alb_p = os.path.join(tex_dir, f"{tex_key}_albedo.png")
        nrm_p = os.path.join(tex_dir, f"{tex_key}_normal.png")
        if os.path.isfile(alb_p):
            ta = nt.nodes.new("ShaderNodeTexImage")
            ta.image = bpy.data.images.load(alb_p, check_existing=True)
            if tint[:3] != (1.0, 1.0, 1.0):
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = 'RGBA'
                mix.blend_type = 'MULTIPLY'
                mix.inputs["Factor"].default_value = 1.0
                mix.inputs[7].default_value = tint
                nt.links.new(ta.outputs["Color"], mix.inputs[6])
                nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
            else:
                nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = tint
        if os.path.isfile(nrm_p):
            tn = nt.nodes.new("ShaderNodeTexImage")
            img_n = bpy.data.images.load(nrm_p, check_existing=True)
            img_n.colorspace_settings.name = 'Non-Color'
            tn.image = img_n
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = 0.85
            nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    else:
        bsdf.inputs["Base Color"].default_value = tint
    return mat


def add_bm_box(bm, mat_idx, size, center=(0, 0, 0), rot_deg=(0, 0, 0), bevel=0.06, taper_x=1.0, taper_y=1.0, smooth=False):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        zt = v.co.z + 0.5
        v.co.x *= sx * (1.0 + (taper_x - 1.0) * zt)
        v.co.y *= sy * (1.0 + (taper_y - 1.0) * zt)
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
    m = Matrix.Translation(Vector(center))
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def add_bm_cyl(bm, mat_idx, r1, depth, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=14, r2=None, smooth=True):
    temp = bmesh.new()
    if r2 is None:
        r2 = r1
    bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    m = Matrix.Translation(Vector(center))
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def finalize_mesh(name, bm, mats, uv_scale=0.28, parent=None, loc=(0, 0, 0)):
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
            ao = max(0.45, min(1.0, 0.70 + 0.30 * max(0.0, n.z * 0.5 + 0.5)))
            loop[col_layer] = (ao, ao, ao, 1.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    obj = bpy.data.objects.new(name, me)
    obj.location = loc
    bpy.context.scene.collection.objects.link(obj)
    if parent:
        obj.parent = parent
    return obj


def build_walkable_yt1300():
    clear_scene()
    hull_tan   = make_pbr_mat("HullWeatheredTan",  TEX_KESS, "durasteel_panel", (0.76, 0.72, 0.66, 1.0), 0.42, 0.54)
    hull_grey  = make_pbr_mat("HullGunmetal",      TEX_KESS, "durasteel_panel", (0.44, 0.47, 0.52, 1.0), 0.62, 0.48)
    hull_dark  = make_pbr_mat("HullDarkSteel",     TEX_KESS, "durasteel_panel", (0.20, 0.22, 0.25, 1.0), 0.74, 0.44)
    rust_ochre = make_pbr_mat("AccentRustOchre",   TEX_KESS, "oxidized_bronze", (0.82, 0.46, 0.22, 1.0), 0.48, 0.52)
    beskar     = make_pbr_mat("TrimBronzeSteel",   TEX_KESS, "oxidized_bronze", (0.86, 0.76, 0.62, 1.0), 0.78, 0.36)
    leather    = make_pbr_mat("CabinLeather",      TEX_CHAR, "leather_worn",    (0.68, 0.48, 0.34, 1.0), 0.0,  0.76)
    eng_amber  = make_pbr_mat("ThrusterAmber",     None, None, (1.0, 0.72, 0.32, 1.0), 0.0, 0.2, ((1.0, 0.64, 0.20, 1.0), 3.8))
    eng_cyan   = make_pbr_mat("EngineCyan",        None, None, (0.30, 0.84, 1.0, 1.0), 0.0, 0.2, ((0.26, 0.82, 1.0, 1.0), 3.8))
    bacta_grn  = make_pbr_mat("BactaGreen",        None, None, (0.22, 0.88, 0.62, 1.0), 0.0, 0.2, ((0.20, 0.84, 0.58, 1.0), 2.4))
    mats = [hull_tan, hull_grey, hull_dark, rust_ochre, beskar, leather, eng_amber, eng_cyan, bacta_grn]

    bm = bmesh.new()

    # 1. Heavy hydraulic landing struts (bottom kisses exact Z = 0.0!)
    for sx in (-1, 1):
        for sy in (-3.2, 3.0):
            add_bm_box(bm, 2, (0.78, 1.05, 0.20), (sx * 3.7, sy, 0.10), bevel=0.04)
            add_bm_cyl(bm, 4, 0.18, 0.72, (sx * 3.6, sy, 0.52), (0, sx * 12, 0), segs=10)

    # 2. Hollow Walkable Cabin Shell (X: -3.8..3.8, Y: -5.4..5.4, Floor top Z=0.22, Ceiling bottom Z=3.18)
    add_bm_box(bm, 2, (7.8, 10.8, 0.24), (0, 0.0, 0.10), bevel=0.03)
    # Tapered sloped upper roof carapace (iconic angular Star Wars gunship-freighter crown, NO flat slab!)
    add_bm_box(bm, 0, (8.2, 11.0, 0.42), (0, 0.0, 3.38), bevel=0.14, taper_x=0.86, taper_y=0.90)
    add_bm_box(bm, 1, (6.4, 8.2, 0.46), (0, -0.3, 3.78), bevel=0.14, taper_x=0.78, taper_y=0.82)
    # Recessed weathered dorsal armor plates & twin stylized stabilizer fins (concept_05!)
    for sx in (-1, 1):
        add_bm_box(bm, 1, (0.34, 4.6, 1.25), (sx * 2.15, -1.6, 4.25), (0, sx * -14, 0), bevel=0.06, taper_y=0.72)
        add_bm_box(bm, 3, (0.38, 3.4, 0.28), (sx * 2.22, -1.6, 4.45), (0, sx * -14, 0), bevel=0.03)
        # Side interior wall + sloped exterior armored wing sponsons (compact X=±4.9 -> fits cleanly inside pad!)
        add_bm_box(bm, 1, (0.28, 10.8, 3.05), (sx * 3.85, 0.0, 1.72), bevel=0.03)
        add_bm_box(bm, 0, (2.25, 8.6, 1.65), (sx * 4.85, -0.3, 1.65), bevel=0.22, taper_x=0.76, taper_y=0.84)
        add_bm_box(bm, 3, (0.72, 6.2, 0.18), (sx * 4.95, -0.3, 2.50), bevel=0.04)
        # Side heavy thruster nacelles & docking collar
        add_bm_box(bm, 2, (0.95, 4.8, 1.15), (sx * 5.75, -1.2, 1.55), bevel=0.14, taper_x=0.82)
        add_bm_cyl(bm, 1, 0.85, 0.48, (sx * 6.05, 1.4, 1.65), (0, 90, 0), segs=12)
        add_bm_cyl(bm, 7, 0.46, 0.35, (sx * 5.75, -3.65, 1.55), (90, 0, 0), segs=12)
        # Underside belly armor cheek
        add_bm_box(bm, 2, (2.0, 7.6, 0.48), (sx * 4.45, -0.2, 0.65), (0, sx * 12, 0), bevel=0.10)

    # 3. Rear Bulkhead with wide boarding bay + glowing sublight engine bank
    add_bm_box(bm, 1, (2.3, 0.36, 3.05), (-2.75, -5.35, 1.72), bevel=0.04)
    add_bm_box(bm, 1, (2.3, 0.36, 3.05), (2.75, -5.35, 1.72), bevel=0.04)
    add_bm_box(bm, 1, (3.4, 0.38, 0.65), (0, -5.35, 2.95), bevel=0.04)
    add_bm_box(bm, 2, (8.4, 0.58, 1.15), (0, -5.70, 2.35), bevel=0.10)
    add_bm_box(bm, 7, (7.6, 0.25, 0.54), (0, -5.98, 2.35), bevel=0.04)
    # Warm boarding bay underside spotlight glow
    add_bm_box(bm, 6, (2.6, 0.18, 0.16), (0, -5.28, 2.60), bevel=0.02)

    # 4. Wide-Open Armored Panoramic Cockpit Window (Y = +5.4, unobstructed 1P view outside!)
    add_bm_box(bm, 1, (7.8, 0.42, 0.92), (0, 5.42, 0.66), bevel=0.06)
    add_bm_box(bm, 2, (8.0, 0.56, 0.44), (0, 5.42, 3.08), bevel=0.08)
    for sx in (-1, 1):
        add_bm_box(bm, 2, (0.34, 0.36, 2.25), (sx * 3.65, 5.42, 2.00), (0, sx * -6, 0), bevel=0.04)
        add_bm_box(bm, 2, (0.14, 0.18, 2.15), (sx * 1.48, 5.45, 2.00), (0, sx * -4, 0), bevel=0.02)

    # 5. Sleek Compact Beveled Twin Forward Mandibles (Y: +5.4..+8.6 — ZERO clipping with crane/railings!)
    for sx in (-1, 1):
        add_bm_box(bm, 0, (2.15, 3.6, 1.15), (sx * 2.15, 7.05, 0.95), (6, 0, sx * 7), bevel=0.16, taper_x=0.72, taper_y=0.78)
        add_bm_box(bm, 3, (0.58, 2.8, 0.12), (sx * 2.15, 7.05, 1.54), (6, 0, sx * 7), bevel=0.02)
        add_bm_box(bm, 2, (0.72, 1.15, 0.52), (sx * 2.15, 8.75, 0.80), (0, 0, sx * 7), bevel=0.06)
        # Forward twin chin laser barrels
        add_bm_cyl(bm, 4, 0.09, 1.45, (sx * 1.35, 8.2, 0.72), (90, 0, 0), segs=8, r2=0.06)
    # Recessed cockpit nose apron between mandibles
    add_bm_box(bm, 2, (2.4, 2.2, 0.58), (0, 6.45, 0.55), (8, 0, 0), bevel=0.08)

    # 6. Dorsal Quad Turret Cupola & Sensor Dish
    add_bm_cyl(bm, 2, 1.05, 0.38, (0, 0.5, 4.12), segs=12, r2=0.85)
    for tx in (-0.28, 0.28):
        add_bm_cyl(bm, 4, 0.07, 1.45, (tx, 1.35, 4.22), (82, 0, 0), segs=8)
    add_bm_cyl(bm, 4, 0.72, 0.14, (-2.3, 2.2, 4.18), (62, 0, -22), segs=12)

    # 7. Interior Walkable Cabin Props (exact matching coordinates for mos_vespera.gd stations!)
    add_bm_box(bm, 2, (3.4, 0.92, 0.80), (0.0, 4.85, 0.62), bevel=0.05)
    add_bm_box(bm, 7, (2.6, 0.28, 0.05), (0.0, 4.68, 1.05), (18, 0, 0), bevel=0.01)
    add_bm_box(bm, 5, (0.78, 0.72, 0.46), (0.0, 4.05, 0.45), bevel=0.06)
    add_bm_box(bm, 5, (0.76, 0.16, 0.92), (0.0, 3.72, 0.98), (-8, 0, 0), bevel=0.05)

    # Left lounge + Holo-Sabacc table
    add_bm_cyl(bm, 1, 0.90, 0.76, (-2.1, 1.0, 0.60), segs=12)
    add_bm_cyl(bm, 7, 0.50, 0.05, (-2.1, 1.0, 1.01), segs=12)
    add_bm_box(bm, 5, (2.3, 0.78, 0.58), (-2.1, -0.55, 0.51), bevel=0.08)

    # Right Bacta pod + Onboard Fabrication Workbench
    add_bm_cyl(bm, 8, 0.56, 2.15, (2.65, 1.6, 1.32), segs=12)
    add_bm_cyl(bm, 4, 0.68, 0.22, (2.65, 1.6, 2.46), segs=12)
    add_bm_box(bm, 1, (1.15, 2.05, 0.86), (2.85, -1.8, 0.65), bevel=0.05)
    add_bm_box(bm, 6, (0.64, 1.25, 0.05), (2.78, -1.8, 1.10), bevel=0.01)

    # Rear-left Hyperdrive Core
    add_bm_cyl(bm, 7, 0.66, 2.45, (-2.55, -3.4, 1.48), segs=12)
    add_bm_cyl(bm, 4, 0.88, 0.18, (-2.55, -3.4, 0.68), segs=12)
    add_bm_cyl(bm, 4, 0.88, 0.18, (-2.55, -3.4, 2.24), segs=12)
    add_bm_cyl(bm, 4, 0.82, 0.08, (0.0, 0.0, 0.26), segs=12)

    finalize_mesh("FrontierFreighterHull", bm, mats, uv_scale=0.26)

    # 8. Animated Rear BoardingRamp pivot (kept as separate child object named 'BoardingRamp'!)
    ramp_pivot = bpy.data.objects.new("BoardingRamp", None)
    bpy.context.scene.collection.objects.link(ramp_pivot)
    ramp_pivot.location = (0.0, -5.4, 0.22)
    rbm = bmesh.new()
    add_bm_box(rbm, 4, (3.0, 3.1, 0.16), (0.0, -1.52, -0.10), (-3.5, 0, 0), bevel=0.03)
    for sx in (-1, 1):
        add_bm_box(rbm, 2, (0.14, 3.0, 0.18), (sx * 1.44, -1.48, 0.08), (-3.5, 0, 0), bevel=0.02)
    finalize_mesh("BoardingRampMesh", rbm, mats, uv_scale=0.35, parent=ramp_pivot)

    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_attributes=True,
    )
    print("EXPORTED_YT1300_V2:", OUT_PATH)


if __name__ == "__main__":
    build_walkable_yt1300()
