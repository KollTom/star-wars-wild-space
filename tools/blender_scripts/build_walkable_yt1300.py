"""
Star Wars: Wild Space — True Hollow Walkable YT-1300 Light Freighter (Blender 5.3 MCP).
Faces +Y in Blender (glTF export_yup=True -> -Z Godot forward). Landing skids sit at Z = 0.0.
Features:
  - Unified exterior beveled hull + twin crimson-striped mandibles + cyan hyperdrive vent + radar dish
  - Hollow walkable interior cabin (X: -3.8..3.8, Y: -5.6..5.8, Floor Z: 0.22, Ceiling Z: 3.22)
  - Wide-open REAL panoramic cockpit window at Y=+5.8 (no opaque wall/glass blocking outside view!)
  - Animated child pivot BoardingRamp at rear bay (0, -5.6, 0.22) extending to (0, -8.8, 0.0)
  - Interior props: Pilot Chair, Console, Lounge Sofa, Holo-Sabacc Table, Bacta Pod, Workbench, Hyperdrive Core, Turret Hatch
NEVER calls read_factory_settings().
"""
import math
import os
import bpy
from mathutils import Vector

OUT_PATH = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space\assets\models\ships\ship_yt1300.glb"
THUMB_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\6d4638be-82e4-4beb-acfb-835c01f63dfd\scratch\renders"
os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
os.makedirs(THUMB_DIR, exist_ok=True)


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh, do_unlink=True)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat, do_unlink=True)
    for cam in list(bpy.data.cameras):
        bpy.data.cameras.remove(cam, do_unlink=True)
    for lgt in list(bpy.data.lights):
        bpy.data.lights.remove(lgt, do_unlink=True)


def make_mat(name, color, metallic=0.2, roughness=0.55, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emission is not None and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, bevel=0.0, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_cyl(name, radius, depth, segs=12, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_empty(name, loc=(0, 0, 0)):
    emp = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(emp)
    emp.location = loc
    return emp


def render_thumb(filename, cam_loc, target_loc):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 360
    scene.render.image_settings.file_format = "PNG"
    if not scene.world:
        scene.world = bpy.data.worlds.new("ThumbWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.06, 0.08, 0.14, 1.0)
        bg.inputs["Strength"].default_value = 0.9

    bpy.ops.object.light_add(type="SUN", location=(12, -10, 14))
    key = bpy.context.active_object
    key.data.energy = 3.2
    key.data.color = (1.0, 0.90, 0.76)
    key.rotation_euler = (math.radians(52), 0, math.radians(-38))

    bpy.ops.object.light_add(type="SUN", location=(-10, 12, 8))
    rim = bpy.context.active_object
    rim.data.energy = 1.6
    rim.data.color = (0.48, 0.74, 1.0)
    rim.rotation_euler = (math.radians(118), 0, math.radians(135))

    cam_data = bpy.data.cameras.new("ThumbCam")
    cam_obj = bpy.data.objects.new("ThumbCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = Vector(cam_loc)
    direction = Vector(target_loc) - Vector(cam_loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj
    out_path = os.path.join(THUMB_DIR, filename)
    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam_obj, do_unlink=True)
    bpy.data.objects.remove(key, do_unlink=True)
    bpy.data.objects.remove(rim, do_unlink=True)
    print("RENDERED:", out_path)


def build_walkable_yt1300():
    clear_scene()
    hull_ivory = make_mat("HullIvory", (0.78, 0.74, 0.68), 0.16, 0.56)
    hull_grey = make_mat("HullGrey", (0.40, 0.43, 0.47), 0.35, 0.52)
    hull_dark = make_mat("HullDark", (0.16, 0.18, 0.21), 0.55, 0.46)
    crimson = make_mat("RebelCrimson", (0.68, 0.18, 0.14), 0.18, 0.54)
    beskar = make_mat("BeskarTrim", (0.60, 0.63, 0.68), 0.85, 0.30)
    leather = make_mat("LoungeLeather", (0.36, 0.21, 0.12), 0.0, 0.78)
    eng_cyan = make_mat("EngineCyan", (0.30, 0.84, 1.0), 0.0, 0.2, (0.30, 0.86, 1.0), 4.2)
    holo_cyan = make_mat("HoloCyan", (0.20, 0.85, 1.0), 0.0, 0.2, (0.20, 0.85, 1.0), 3.4)
    bacta_grn = make_mat("BactaGreen", (0.22, 0.90, 0.64), 0.0, 0.18, (0.22, 0.90, 0.64), 3.0)
    amber_glow = make_mat("AmberGlow", (1.0, 0.68, 0.24), 0.0, 0.2, (1.0, 0.66, 0.20), 3.2)

    # Landing skids (bottom touches exact Z = 0.0!)
    for sx in (-1, 1):
        for sy in (-3.8, 3.8):
            add_box(f"LandingSkid_{sx}_{sy}", (0.72, 1.15, 0.22), (sx * 4.2, sy, 0.11), (0, 0, 0), hull_dark)

    # HOLLOW CABIN FLOOR & CEILING (X: -3.8..3.8, Y: -5.6..5.8, Floor top Z=0.22, Ceiling bottom Z=3.22)
    add_box("CabinFloor", (8.0, 11.4, 0.24), (0, 0.1, 0.10), (0, 0, 0), hull_dark)
    add_box("CabinCeilingRoof", (8.4, 11.6, 0.30), (0, 0.1, 3.37), (0, 0, 0), hull_ivory, 0.08)

    # Solid Left & Right Cabin Walls + Exterior Beveled Saucer Fairings
    for sx in (-1, 1):
        add_box(f"CabinWall_{sx}", (0.28, 11.4, 3.10), (sx * 3.94, 0.1, 1.72), (0, 0, 0), hull_ivory)
        # Exterior saucer side cheek wings
        add_box(f"OuterWingBase_{sx}", (3.0, 8.8, 1.75), (sx * 5.55, -0.2, 1.65), (0, 0, 0), hull_ivory, 0.24)
        add_box(f"OuterWingStripe_{sx}", (1.2, 7.2, 0.12), (sx * 5.55, -0.2, 2.55), (0, 0, 0), hull_grey)
        # Docking ring on outer rim
        add_cyl(f"DockRing_{sx}", 1.15, 0.55, 12, (sx * 7.15, -0.2, 1.65), (0, math.radians(90), 0), hull_grey)

    # Rear Bulkhead Wall with wide central open boarding bay (X: -1.65..+1.65 open!)
    add_box("RearWall_L", (2.4, 0.30, 3.10), (-2.85, -5.55, 1.72), (0, 0, 0), hull_grey)
    add_box("RearWall_R", (2.4, 0.30, 3.10), (2.85, -5.55, 1.72), (0, 0, 0), hull_grey)
    add_box("RearWall_Header", (3.5, 0.30, 0.65), (0, -5.55, 2.95), (0, 0, 0), hull_grey)

    # Wide glowing rear hyperdrive thruster vent across the aft hull
    add_box("HyperVent", (9.2, 0.48, 0.72), (0, -5.95, 1.85), (0, 0, 0), eng_cyan, 0.06)

    # ANIMATED REAR BOARDING RAMP pivoted right at threshold (0, -5.6, 0.22)!
    ramp_pivot = add_empty("BoardingRamp", (0.0, -5.6, 0.22))
    # Ramp extends from local Y=0 down to Y=-3.2 (Z=-0.20 at tail so outer lip kisses pad ground Z=0!)
    add_box("RampDeck", (3.1, 3.3, 0.18), (0.0, -1.62, -0.10), (math.radians(-3.5), 0, 0), beskar, 0.03, parent=ramp_pivot)
    for sx in (-1, 1):
        add_box(f"RampRail_{sx}", (0.14, 3.1, 0.18), (sx * 1.48, -1.55, 0.08), (math.radians(-3.5), 0, 0), hull_dark, 0.0, parent=ramp_pivot)

    # WIDE-OPEN REAL PANORAMIC COCKPIT WINDOW (Y = +5.8, X: -3.6..+3.6, Z: 1.02..2.98 completely OPEN!)
    add_box("FrontLowerBulkhead", (8.0, 0.32, 0.84), (0, 5.75, 0.64), (0, 0, 0), hull_grey)
    add_box("FrontTopBrow", (8.2, 0.44, 0.36), (0, 5.75, 3.10), (0, 0, 0), hull_dark)
    for sx in (-1, 1):
        add_box(f"CanopyStrut_{sx}", (0.22, 0.24, 2.25), (sx * 3.62, 5.75, 2.02), (0, 0, 0), hull_dark)
        add_box(f"CanopyMullion_{sx}", (0.12, 0.14, 2.15), (sx * 1.48, 5.75, 2.02), (0, 0, 0), hull_dark)

    # Iconic TWIN FORWARD MANDIBLES visible directly OUTSIDE the panoramic cockpit window!
    for sx in (-1, 1):
        add_box(f"Mandible_{sx}", (2.45, 6.4, 0.86), (sx * 2.55, 8.8, 0.56), (0, 0, math.radians(sx * 5)), hull_ivory, 0.14)
        add_box(f"MandibleStripe_{sx}", (0.72, 4.9, 0.10), (sx * 2.55, 8.7, 1.02), (0, 0, math.radians(sx * 5)), crimson)

    # Roof Dorsal Turret Ring & Dish
    add_cyl("TurretBase", 1.15, 0.32, 12, (0, 0.4, 3.62), (0, 0, 0), hull_dark)
    add_cyl("RadarDish", 0.90, 0.16, 12, (-2.6, 2.1, 3.92), (math.radians(65), 0, math.radians(-20)), hull_grey)

    # Interior Props inside hollow cabin
    add_box("CockpitConsole", (3.6, 0.95, 0.82), (0.0, 5.15, 0.63), (0, 0, 0), hull_dark, 0.05)
    add_box("ConsoleGlow", (2.8, 0.30, 0.06), (0.0, 4.98, 1.06), (math.radians(18), 0, 0), holo_cyan)
    add_box("PilotSeatBase", (0.78, 0.72, 0.46), (0.0, 4.25, 0.45), (0, 0, 0), leather, 0.05)
    add_box("PilotSeatBack", (0.76, 0.16, 0.92), (0.0, 3.92, 0.98), (math.radians(-8), 0, 0), leather, 0.05)

    # Left lounge + Holo-Sabacc table
    add_cyl("SabaccTable", 0.92, 0.76, 12, (-2.1, 1.0, 0.60), (0, 0, 0), hull_grey)
    add_cyl("SabaccHolo", 0.52, 0.06, 12, (-2.1, 1.0, 1.02), (0, 0, 0), holo_cyan)
    add_box("LoungeSofa", (2.4, 0.80, 0.58), (-2.1, -0.55, 0.51), (0, 0, 0), leather, 0.08)

    # Right Bacta pod + Onboard Fabrication Workbench
    add_cyl("BactaPod", 0.62, 2.25, 12, (2.75, 1.6, 1.35), (0, 0, 0), bacta_grn)
    add_cyl("BactaCap", 0.74, 0.24, 12, (2.75, 1.6, 2.52), (0, 0, 0), beskar)
    add_box("Workbench", (1.20, 2.15, 0.88), (2.95, -1.8, 0.66), (0, 0, 0), hull_grey, 0.05)
    add_box("WorkbenchGlow", (0.68, 1.30, 0.06), (2.88, -1.8, 1.12), (0, 0, 0), amber_glow)

    # Rear-left Cyan Hyperdrive Core
    add_cyl("HyperdriveCore", 0.72, 2.55, 12, (-2.55, -3.4, 1.50), (0, 0, 0), eng_cyan)
    add_cyl("HyperdriveRing1", 0.94, 0.18, 12, (-2.55, -3.4, 0.68), (0, 0, 0), beskar)
    add_cyl("HyperdriveRing2", 0.94, 0.18, 12, (-2.55, -3.4, 2.28), (0, 0, 0), beskar)

    # Center floor turret access hatch ring
    add_cyl("TurretHatchRing", 0.85, 0.08, 12, (0.0, 0.0, 0.26), (0, 0, 0), beskar)

    render_thumb("yt1300_walkable_ext.png", (16.5, 15.5, 7.6), (0.0, 1.5, 1.2))
    render_thumb("yt1300_walkable_window.png", (0.0, 1.2, 1.75), (0.0, 12.0, 1.35))

    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print("EXPORTED_WALKABLE_YT1300:", OUT_PATH)


if __name__ == "__main__":
    build_walkable_yt1300()
