"""
Blender 5.3 script: Build stylized Clone Wars / Ralph McQuarrie Mos Vespera assets
matching concept_05 (sun-baked sandstone domes, oxidized bronze roofs, saffron/terracotta
awnings, cantilevered octagonal landing pad + beveled light freighter, enterable Cantina,
canyon archway/mesas, hanging lanterns, moisture vaporator, training turret).
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJECT_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "worlds", "mos_vespera")
RENDER_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\6d4638be-82e4-4beb-acfb-835c01f63dfd\scratch\renders"
os.makedirs(OUT_DIR, exist_ok=True)
os.makedirs(RENDER_DIR, exist_ok=True)


def clear_scene():
    for col_name in ("objects", "collections", "meshes", "armatures", "materials", "actions", "lights", "cameras"):
        col = getattr(bpy.data, col_name)
        for item in list(col):
            col.remove(item)


def make_mat(name, rgba, roughness=0.80, metallic=0.0, emission=None):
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


def add_box(bm, mat_idx, size, center=(0, 0, 0), rot_deg=(0, 0, 0), bevel=0.04, taper_top=1.0):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        zt = v.co.z + 0.5
        s = 1.0 + (taper_top - 1.0) * zt
        v.co.x *= sx * s
        v.co.y *= sy * s
        v.co.z *= sz
    if bevel > 0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
    rm = Matrix.Identity(4)
    if rot_deg[0]: rm = rm @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rm = rm @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rm = rm @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ rm, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts]); nf.material_index = mat_idx; nf.smooth = False
    temp.free()


def add_cyl(bm, mat_idx, r1, depth, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=16, r2=None):
    temp = bmesh.new()
    if r2 is None: r2 = r1
    bmesh.ops.create_cone(temp, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    rm = Matrix.Identity(4)
    if rot_deg[0]: rm = rm @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: rm = rm @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: rm = rm @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)) @ rm, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts]); nf.material_index = mat_idx; nf.smooth = False
    temp.free()


def add_dome(bm, mat_idx, radius, height, center=(0, 0, 0), segs=16, rings=5):
    temp = bmesh.new()
    ring_verts = []
    for r in range(rings):
        t = (r / float(rings)) * (math.pi * 0.5)
        rad = radius * math.cos(t)
        z = height * math.sin(t)
        ring = []
        for s in range(segs):
            a = (s / float(segs)) * math.pi * 2.0
            ring.append(temp.verts.new((math.cos(a) * rad, math.sin(a) * rad, z)))
        ring_verts.append(ring)
    apex = temp.verts.new((0, 0, height))
    for r in range(rings - 1):
        for s in range(segs):
            sn = (s + 1) % segs
            temp.faces.new((ring_verts[r][s], ring_verts[r][sn], ring_verts[r + 1][sn], ring_verts[r + 1][s]))
    for s in range(segs):
        sn = (s + 1) % segs
        temp.faces.new((ring_verts[-1][s], ring_verts[-1][sn], apex))
    # Cap bottom
    temp.faces.new(list(reversed(ring_verts[0])))
    bmesh.ops.transform(temp, matrix=Matrix.Translation(Vector(center)), verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts]); nf.material_index = mat_idx; nf.smooth = False
    temp.free()


def export_bm(bm, mats, name, filename):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    out = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out, export_format='GLB', use_selection=True,
        export_yup=True, export_apply=True, export_materials='EXPORT',
    )
    return out


def build_sandstone_dome_house():
    clear_scene()
    m_wall = make_mat("SandstoneWall", (0.76, 0.59, 0.42, 1.0), 0.88)
    m_trim = make_mat("SandstoneTrim", (0.58, 0.40, 0.27, 1.0), 0.90)
    m_bronze = make_mat("OxidizedBronze", (0.50, 0.34, 0.21, 1.0), 0.48, 0.65)
    m_wood = make_mat("DoorWood", (0.28, 0.17, 0.10, 1.0), 0.82)
    m_win = make_mat("WarmWindow", (1.0, 0.66, 0.28, 1.0), 0.3, 0.0, ((1.0, 0.62, 0.22, 1.0), 2.8))
    bm = bmesh.new()
    # Ground plinth + tapered sandstone drum tower
    add_cyl(bm, 1, 3.8, 0.7, (0, 0, 0.35), segs=12, r2=3.6)
    add_cyl(bm, 0, 3.45, 5.2, (0, 0, 3.1), segs=14, r2=3.05)
    # Cornice ring + oxidized bronze dome + finial
    add_cyl(bm, 1, 3.25, 0.45, (0, 0, 5.85), segs=14, r2=3.35)
    add_dome(bm, 2, 3.15, 2.25, (0, 0, 6.02), segs=16, rings=5)
    add_cyl(bm, 2, 0.18, 0.85, (0, 0, 8.55), segs=8, r2=0.06)
    # Recessed wooden door facing +Y
    add_box(bm, 1, (1.85, 0.55, 2.65), (0, 3.25, 1.45), bevel=0.08)
    add_box(bm, 3, (1.30, 0.25, 2.25), (0, 3.42, 1.32), bevel=0.03)
    # Upper warm glowing lantern windows
    for ang in (0, 65, -65, 180):
        rad = math.radians(ang)
        wx = math.sin(rad) * 3.16
        wy = math.cos(rad) * 3.16
        add_box(bm, 1, (0.76, 0.25, 0.92), (wx, wy, 4.15), (0, 0, -ang), bevel=0.04)
        add_box(bm, 4, (0.50, 0.16, 0.66), (math.sin(rad) * 3.24, math.cos(rad) * 3.24, 4.15), (0, 0, -ang), bevel=0.02)
    # Side sandstone buttresses / pipes
    add_cyl(bm, 2, 0.18, 4.4, (3.15, 0.6, 2.6), segs=8)
    add_box(bm, 0, (1.6, 1.6, 2.8), (-3.1, -0.4, 1.4), bevel=0.10, taper_top=0.88)
    return export_bm(bm, [m_wall, m_trim, m_bronze, m_wood, m_win], "SandstoneDomeHouse", "sandstone_dome_house.glb")


def build_mos_cantina():
    clear_scene()
    m_wall = make_mat("CantinaWall", (0.74, 0.56, 0.39, 1.0), 0.88)
    m_dark = make_mat("CantinaTrim", (0.42, 0.29, 0.21, 1.0), 0.86)
    m_bronze = make_mat("CantinaBronze", (0.48, 0.31, 0.19, 1.0), 0.45, 0.68)
    m_floor = make_mat("CantinaFloor", (0.36, 0.28, 0.23, 1.0), 0.82)
    m_wood = make_mat("CantinaWood", (0.28, 0.16, 0.09, 1.0), 0.65)
    m_leather = make_mat("BoothLeather", (0.46, 0.19, 0.13, 1.0), 0.62)
    m_amber = make_mat("CantinaAmber", (1.0, 0.68, 0.26, 1.0), 0.2, 0.0, ((1.0, 0.65, 0.22, 1.0), 3.6))
    m_cyan = make_mat("HoloCyan", (0.22, 0.82, 0.96, 1.0), 0.2, 0.0, ((0.2, 0.80, 0.98, 1.0), 3.0))
    bm = bmesh.new()

    # Interior footprint: 14m wide (X: -7..7) x 11m deep (Y: -5.5..5.5), open arched entrance on +Y (front)
    # Thick floor slab
    add_box(bm, 3, (14.8, 11.8, 0.4), (0, 0, -0.2), bevel=0.05)
    # Back & Side walls (height 5.2m)
    add_box(bm, 0, (14.8, 0.8, 5.2), (0, -5.5, 2.6), bevel=0.08)
    add_box(bm, 0, (0.8, 11.8, 5.2), (-7.0, 0, 2.6), bevel=0.08)
    add_box(bm, 0, (0.8, 11.8, 5.2), (7.0, 0, 2.6), bevel=0.08)
    # Front wall flanking wide 4.2m entrance opening
    add_box(bm, 0, (5.2, 0.9, 5.2), (-4.8, 5.5, 2.6), bevel=0.08)
    add_box(bm, 0, (5.2, 0.9, 5.2), (4.8, 5.5, 2.6), bevel=0.08)
    # Entrance lintel & decorative arch frame
    add_box(bm, 0, (5.2, 1.1, 1.6), (0, 5.5, 4.4), bevel=0.10)
    add_box(bm, 1, (4.8, 1.25, 0.35), (0, 5.6, 3.65), bevel=0.05)
    # Warm glowing cantina sign panel above arch
    add_box(bm, 6, (3.2, 0.18, 0.55), (0, 6.12, 4.45), bevel=0.03)
    # Flat parapet roof + large central oxidized bronze dome
    add_box(bm, 1, (15.4, 12.4, 0.55), (0, 0, 5.45), bevel=0.08)
    add_dome(bm, 2, 4.6, 2.6, (0, -0.4, 5.65), segs=18, rings=5)
    # Side facade pilasters & awning over door
    add_box(bm, 1, (1.1, 1.3, 5.4), (-2.6, 5.7, 2.7), bevel=0.06)
    add_box(bm, 1, (1.1, 1.3, 5.4), (2.6, 5.7, 2.7), bevel=0.06)
    add_box(bm, 5, (5.6, 2.2, 0.16), (0, 6.9, 3.35), (14, 0, 0), bevel=0.04)

    # Interior Bar Counter along back wall
    add_box(bm, 4, (6.4, 1.1, 1.08), (0, -2.6, 0.54), bevel=0.04)
    add_box(bm, 1, (6.6, 1.28, 0.12), (0, -2.6, 1.12), bevel=0.02)
    # Backlit bottle shelf & glowing liquor tubes
    add_box(bm, 4, (5.4, 0.45, 2.4), (0, -4.85, 1.85), bevel=0.03)
    for bx in (-1.9, -1.2, -0.5, 0.2, 0.9, 1.6):
        add_cyl(bm, 6 if int(bx * 10) % 2 == 0 else 7, 0.11, 0.46, (bx, -4.55, 1.72), segs=8)
    # Bar stools
    for sx in (-2.2, -1.1, 0.0, 1.1, 2.2):
        add_cyl(bm, 2, 0.08, 0.72, (sx, -1.55, 0.36), segs=8)
        add_cyl(bm, 5, 0.24, 0.10, (sx, -1.55, 0.74), segs=10)

    # Corner Booths (left & right walls)
    for side in (-1.0, 1.0):
        bx = side * 5.2
        add_box(bm, 5, (1.1, 3.2, 0.95), (bx + side * 0.95, 1.2, 0.48), bevel=0.06)
        add_box(bm, 4, (1.1, 1.8, 0.78), (bx - side * 0.15, 1.2, 0.39), bevel=0.03)
        # Table glow lamp
        add_cyl(bm, 6, 0.10, 0.24, (bx - side * 0.15, 1.2, 0.90), segs=8)

    # Center Holo-Sabacc Table pedestal
    add_cyl(bm, 1, 1.15, 0.82, (-3.6, -1.2, 0.41), segs=8, r2=1.0)
    add_cyl(bm, 7, 0.88, 0.06, (-3.6, -1.2, 0.84), segs=8)

    # Bounty Guild Holo-Board Pedestal
    add_box(bm, 2, (1.1, 1.1, 1.05), (4.2, -2.8, 0.52), bevel=0.06)
    add_cyl(bm, 7, 0.36, 0.10, (4.2, -2.8, 1.10), segs=8)

    # Interior warm ceiling fixture ring
    add_cyl(bm, 6, 1.4, 0.14, (0, 0, 5.05), segs=12)

    return export_bm(bm, [m_wall, m_dark, m_bronze, m_floor, m_wood, m_leather, m_amber, m_cyan], "MosCantina", "mos_cantina.glb")


def build_market_stall():
    clear_scene()
    m_wood = make_mat("StallWood", (0.36, 0.22, 0.13, 1.0), 0.88)
    m_cloth1 = make_mat("AwningSaffron", (0.86, 0.56, 0.20, 1.0), 0.92)
    m_cloth2 = make_mat("AwningTerra", (0.72, 0.30, 0.18, 1.0), 0.92)
    m_crate = make_mat("CrateMetal", (0.44, 0.42, 0.40, 1.0), 0.65, 0.35)
    bm = bmesh.new()
    for px in (-1.55, 1.55):
        for py in (-0.85, 0.85):
            h = 2.55 if py < 0 else 2.15
            add_cyl(bm, 0, 0.075, h, (px, py, h * 0.5), segs=8)
    # Sloped striped sagging canvas awning
    add_box(bm, 1, (3.45, 2.25, 0.10), (0, 0.02, 2.38), (13, 0, 0), bevel=0.02)
    add_box(bm, 2, (0.95, 2.28, 0.12), (-0.85, 0.02, 2.39), (13, 0, 0), bevel=0.02)
    add_box(bm, 2, (0.95, 2.28, 0.12), (0.85, 0.02, 2.39), (13, 0, 0), bevel=0.02)
    # Counter & crates
    add_box(bm, 0, (3.0, 0.95, 0.90), (0, 0.35, 0.45), bevel=0.03)
    add_box(bm, 3, (0.68, 0.55, 0.50), (-0.85, 0.35, 1.15), (0, 0, 12), bevel=0.03)
    add_box(bm, 1, (0.58, 0.52, 0.40), (0.75, 0.30, 1.10), (0, 0, -8), bevel=0.03)
    add_box(bm, 3, (0.62, 0.62, 0.58), (1.95, 0.0, 0.29), (0, 0, 18), bevel=0.04)
    return export_bm(bm, [m_wood, m_cloth1, m_cloth2, m_crate], "MarketStall", "market_stall.glb")


def build_street_lantern():
    clear_scene()
    m_iron = make_mat("LanternIron", (0.20, 0.18, 0.17, 1.0), 0.52, 0.80)
    m_brass = make_mat("LanternBrass", (0.62, 0.43, 0.22, 1.0), 0.38, 0.85)
    m_glow = make_mat("LanternGlow", (1.0, 0.72, 0.30, 1.0), 0.1, 0.0, ((1.0, 0.68, 0.24, 1.0), 6.0))
    bm = bmesh.new()
    add_cyl(bm, 0, 0.18, 0.25, (0, 0, 0.125), segs=8, r2=0.11)
    add_cyl(bm, 0, 0.07, 3.6, (0, 0, 1.9), segs=8, r2=0.055)
    add_box(bm, 0, (0.08, 0.75, 0.08), (0, 0.34, 3.60), bevel=0.015)
    add_cyl(bm, 1, 0.19, 0.09, (0, 0.64, 3.44), segs=6, r2=0.06)
    add_cyl(bm, 2, 0.12, 0.28, (0, 0.64, 3.24), segs=6)
    add_cyl(bm, 1, 0.15, 0.06, (0, 0.64, 3.08), segs=6)
    return export_bm(bm, [m_iron, m_brass, m_glow], "StreetLantern", "street_lantern.glb")


def build_moisture_vaporator():
    clear_scene()
    m_hull = make_mat("VapHull", (0.66, 0.60, 0.52, 1.0), 0.68, 0.35)
    m_dark = make_mat("VapDark", (0.28, 0.26, 0.25, 1.0), 0.55, 0.70)
    m_brass = make_mat("VapBrass", (0.62, 0.44, 0.22, 1.0), 0.42, 0.80)
    bm = bmesh.new()
    add_box(bm, 1, (1.1, 1.1, 0.45), (0, 0, 0.225), bevel=0.05)
    add_cyl(bm, 0, 0.26, 2.8, (0, 0, 1.8), segs=10, r2=0.22)
    add_cyl(bm, 2, 0.32, 0.18, (0, 0, 2.4), segs=10)
    add_cyl(bm, 0, 0.14, 3.1, (0, 0, 4.6), segs=8, r2=0.07)
    for k in range(3):
        ang = k * 120.0
        r = math.radians(ang)
        add_box(bm, 1, (0.08, 0.55, 0.95), (math.sin(r) * 0.42, math.cos(r) * 0.42, 4.1), (0, 0, -ang), bevel=0.015)
    return export_bm(bm, [m_hull, m_dark, m_brass], "MoistureVaporator", "moisture_vaporator.glb")


def build_landing_pad_and_freighter():
    clear_scene()
    m_deck = make_mat("PadDurasteel", (0.36, 0.35, 0.34, 1.0), 0.68, 0.55)
    m_mark = make_mat("PadAmber", (0.86, 0.60, 0.22, 1.0), 0.72, 0.15)
    m_hull = make_mat("ShipIvory", (0.76, 0.72, 0.64, 1.0), 0.58, 0.25)
    m_stripe = make_mat("ShipOchre", (0.72, 0.38, 0.18, 1.0), 0.62, 0.15)
    m_dark = make_mat("ShipDark", (0.20, 0.21, 0.23, 1.0), 0.48, 0.72)
    m_glass = make_mat("ShipGlass", (0.14, 0.22, 0.28, 1.0), 0.12, 0.85)
    m_eng = make_mat("ShipEngine", (0.26, 0.78, 1.0, 1.0), 0.15, 0.0, ((0.22, 0.76, 1.0, 1.0), 6.0))
    bm = bmesh.new()

    # Octagonal Landing Pad platform (surface at z = 0)
    add_cyl(bm, 0, 9.2, 0.8, (0, 0, -0.4), segs=8)
    add_cyl(bm, 1, 6.2, 0.06, (0, 0, 0.01), segs=16)
    add_cyl(bm, 0, 5.65, 0.08, (0, 0, 0.02), segs=16)
    # Pad perimeter struts & beacon posts
    for k in range(8):
        a = math.radians(k * 45.0 + 22.5)
        add_box(bm, 0, (0.65, 0.65, 6.5), (math.sin(a) * 6.8, math.cos(a) * 6.8, -3.6), bevel=0.06)
        add_cyl(bm, 1, 0.14, 0.9, (math.sin(a) * 8.4, math.cos(a) * 8.4, 0.45), segs=6)

    # Parked Stylized Clone Wars Light Freighter (inspired by concept_05!)
    # Fuselage sitting on 3 landing gear skids
    for gx, gy in ((-2.4, 1.6), (2.4, 1.6), (0, -2.5)):
        add_box(bm, 4, (0.85, 1.35, 0.28), (gx, gy, 0.14), bevel=0.04)
        add_box(bm, 4, (0.36, 0.36, 1.25), (gx, gy, 0.78), bevel=0.04)
    # Main beveled armored hull
    add_box(bm, 2, (5.8, 7.6, 2.05), (0, -0.2, 2.25), bevel=0.35, taper_top=0.84)
    # Forward twin mandibles / cargo prongs
    add_box(bm, 2, (1.65, 3.6, 1.35), (-1.95, 4.4, 2.05), bevel=0.18, taper_top=0.86)
    add_box(bm, 2, (1.65, 3.6, 1.35), (1.95, 4.4, 2.05), bevel=0.18, taper_top=0.86)
    add_box(bm, 3, (1.72, 1.4, 0.28), (-1.95, 4.6, 2.75), bevel=0.04)
    add_box(bm, 3, (1.72, 1.4, 0.28), (1.95, 4.6, 2.75), bevel=0.04)
    # Side wing sponsons
    add_box(bm, 2, (2.4, 4.6, 1.25), (-3.8, -0.8, 2.10), (0, -8, 0), bevel=0.20)
    add_box(bm, 2, (2.4, 4.6, 1.25), (3.8, -0.8, 2.10), (0, 8, 0), bevel=0.20)
    # Raised armored cockpit bridge & dark viewport
    add_box(bm, 4, (2.6, 2.8, 1.15), (0, 1.9, 3.45), bevel=0.18, taper_top=0.78)
    add_box(bm, 5, (2.1, 0.75, 0.56), (0, 3.15, 3.45), (-22, 0, 0), bevel=0.05)
    # Lowered boarding ramp touching pad surface
    add_box(bm, 4, (1.8, 3.4, 0.22), (0, 3.3, 0.72), (24, 0, 0), bevel=0.03)
    # Glowing blue twin ion engines at stern (-Y)
    add_cyl(bm, 4, 0.78, 1.2, (-1.65, -4.1, 2.25), (90, 0, 0), segs=12)
    add_cyl(bm, 6, 0.58, 0.25, (-1.65, -4.72, 2.25), (90, 0, 0), segs=12)
    add_cyl(bm, 4, 0.78, 1.2, (1.65, -4.1, 2.25), (90, 0, 0), segs=12)
    add_cyl(bm, 6, 0.58, 0.25, (1.65, -4.72, 2.25), (90, 0, 0), segs=12)
    # Dorsal sensor dish & hull ochre stripes
    add_cyl(bm, 3, 2.2, 0.14, (0, -0.8, 3.32), segs=8)
    add_cyl(bm, 4, 0.65, 0.55, (1.5, -1.6, 3.65), segs=8)

    return export_bm(bm, [m_deck, m_mark, m_hull, m_stripe, m_dark, m_glass, m_eng], "LandingPadFreighter", "landing_pad_and_freighter.glb")


def build_canyon_arch_and_mesas():
    clear_scene()
    m_rock1 = make_mat("CanyonTerracotta", (0.68, 0.37, 0.24, 1.0), 0.94)
    m_rock2 = make_mat("CanyonOchre", (0.78, 0.48, 0.31, 1.0), 0.92)
    m_trim = make_mat("ArchSandstone", (0.72, 0.54, 0.38, 1.0), 0.90)
    bm = bmesh.new()
    # Sculpted frontier canyon archway framing passage from Plaza into Combat Courtyard
    add_box(bm, 2, (3.2, 3.0, 7.2), (-5.0, 0, 3.6), (0, 6, 0), bevel=0.35, taper_top=0.82)
    add_box(bm, 2, (3.2, 3.0, 7.2), (5.0, 0, 3.6), (0, -6, 0), bevel=0.35, taper_top=0.82)
    add_box(bm, 2, (13.6, 3.2, 2.4), (0, 0, 7.6), bevel=0.30, taper_top=0.90)
    # Flanking stratified desert mesas (for backdrop & horizon depth)
    add_box(bm, 0, (14.0, 9.0, 12.0), (-15.5, -2.0, 5.5), (0, 0, 12), bevel=1.1, taper_top=0.68)
    add_box(bm, 1, (10.0, 7.5, 16.5), (-18.0, -3.0, 8.2), (0, 0, -8), bevel=0.9, taper_top=0.62)
    add_box(bm, 0, (15.0, 10.0, 13.5), (16.5, -2.5, 6.2), (0, 0, -14), bevel=1.1, taper_top=0.66)
    add_box(bm, 1, (9.5, 8.0, 18.0), (19.0, -3.5, 9.0), (0, 0, 10), bevel=0.9, taper_top=0.60)
    return export_bm(bm, [m_rock1, m_rock2, m_trim], "CanyonArchMesas", "canyon_arch_and_mesas.glb")


def build_training_turret():
    clear_scene()
    m_base = make_mat("TurretBase", (0.30, 0.31, 0.34, 1.0), 0.48, 0.78)
    m_accent = make_mat("TurretImperial", (0.14, 0.14, 0.16, 1.0), 0.42, 0.85)
    m_eye = make_mat("TurretRedEye", (1.0, 0.22, 0.16, 1.0), 0.15, 0.0, ((1.0, 0.16, 0.10, 1.0), 6.0))
    bm = bmesh.new()
    # Heavy tripod pedestal + floating/swiveling blaster head
    add_cyl(bm, 0, 0.62, 0.28, (0, 0, 0.14), segs=6, r2=0.45)
    add_cyl(bm, 1, 0.14, 1.25, (0, 0, 0.88), segs=8)
    add_cyl(bm, 0, 0.38, 0.46, (0, 0, 1.62), segs=10, r2=0.30)
    add_box(bm, 1, (0.48, 0.56, 0.32), (0, 0.12, 1.62), bevel=0.04)
    # Blaster barrel + glowing crimson targeting eye
    add_cyl(bm, 1, 0.055, 0.52, (0, 0.56, 1.62), (90, 0, 0), segs=8)
    add_cyl(bm, 2, 0.095, 0.08, (0, 0.41, 1.72), (90, 0, 0), segs=8)
    return export_bm(bm, [m_base, m_accent, m_eye], "TrainingTurret", "training_turret.glb")


def render_preview_pad():
    # Render a quick thumbnail of landing pad + freighter to verify scale & silhouette
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world; world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg: bg.inputs["Color"].default_value = (0.48, 0.33, 0.26, 1.0)
    cam_d = bpy.data.cameras.new("C"); cam_o = bpy.data.objects.new("C", cam_d)
    scene.collection.objects.link(cam_o)
    cam_o.location = Vector((12.0, 13.0, 6.2))
    cam_o.rotation_euler = (Vector((0, 0.5, 2.0)) - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    scene.camera = cam_o
    sun_d = bpy.data.lights.new("S", type='SUN'); sun_d.energy = 4.0; sun_d.color = (1.0, 0.85, 0.65)
    sun_o = bpy.data.objects.new("S", sun_d); scene.collection.objects.link(sun_o)
    sun_o.rotation_euler = (math.radians(52), 0, math.radians(-35))
    out = os.path.join(RENDER_DIR, "mos_freighter_pad.png")
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    return out


outputs = {
    "dome_house": build_sandstone_dome_house(),
    "cantina": build_mos_cantina(),
    "market_stall": build_market_stall(),
    "street_lantern": build_street_lantern(),
    "vaporator": build_moisture_vaporator(),
    "canyon_arch": build_canyon_arch_and_mesas(),
    "training_turret": build_training_turret(),
    "landing_pad": build_landing_pad_and_freighter(),
}
outputs["preview_render"] = render_preview_pad()
print("MOS_VESPERA_ASSETS_OK", outputs)
result = outputs
