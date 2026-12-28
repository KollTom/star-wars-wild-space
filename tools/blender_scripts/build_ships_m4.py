"""
Star Wars: Wild Space — Milestone 4 Blender 5.3 Ship & Walkable Interior Builder.
Builds 8 iconic Stylized Clone Wars / "Used Future" starships + 1 walkable freighter interior.
All ships face +Y in Blender so glTF export_yup=True faces -Z (Godot forward).
NEVER calls read_factory_settings() — clears scene safely via bpy.data removal.
"""
import json
import math
import os
import bpy
from mathutils import Vector

REPO_ROOT = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space"
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "ships")
MANIFEST_PATH = os.path.join(REPO_ROOT, "assets", "art_manifest.json")
THUMB_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\6d4638be-82e4-4beb-acfb-835c01f63dfd\scratch\renders"

os.makedirs(OUT_DIR, exist_ok=True)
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


def add_cyl(name, radius, depth, segs=12, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, r2=None, parent=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=radius, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=radius, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_sphere(name, radius, segs=14, rings=10, loc=(0, 0, 0), scale=(1, 1, 1), mat=None, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def add_empty(name, loc=(0, 0, 0), parent=None):
    emp = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(emp)
    emp.location = loc
    if parent:
        emp.parent = parent
    return emp


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print("EXPORTED:", filename)
    return f"assets/models/ships/{filename}"


def render_thumb(filename, cam_loc, target_loc, ortho=False):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 360
    scene.render.image_settings.file_format = "PNG"
    scene.world = bpy.data.worlds.new("ThumbWorld") if not scene.world else scene.world
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.04, 0.05, 0.08, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    bpy.ops.object.light_add(type="SUN", location=(12, -10, 14))
    key = bpy.context.active_object
    key.data.energy = 3.2
    key.data.color = (1.0, 0.90, 0.76)
    key.rotation_euler = (math.radians(52), 0, math.radians(-38))

    bpy.ops.object.light_add(type="SUN", location=(-10, 12, 6))
    rim = bpy.context.active_object
    rim.data.energy = 1.6
    rim.data.color = (0.48, 0.72, 1.0)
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


def shared_mats():
    return {
        "hull_ivory": make_mat("HullIvory", (0.78, 0.74, 0.68), 0.16, 0.56),
        "hull_grey": make_mat("HullGrey", (0.42, 0.45, 0.49), 0.35, 0.52),
        "hull_dark": make_mat("HullDark", (0.16, 0.18, 0.21), 0.55, 0.44),
        "solar": make_mat("SolarBlack", (0.05, 0.06, 0.08), 0.62, 0.28),
        "crimson": make_mat("RebelCrimson", (0.68, 0.18, 0.14), 0.18, 0.54),
        "cobalt": make_mat("CobaltStripe", (0.18, 0.42, 0.68), 0.20, 0.52),
        "ochre": make_mat("OchreStripe", (0.76, 0.48, 0.20), 0.18, 0.56),
        "olive": make_mat("FiresprayOlive", (0.31, 0.38, 0.28), 0.32, 0.58),
        "beskar": make_mat("BeskarTrim", (0.60, 0.63, 0.68), 0.85, 0.30),
        "glass": make_mat("CanopyGlass", (0.10, 0.16, 0.22), 0.88, 0.10),
        "eng_cyan": make_mat("EngineCyan", (0.32, 0.82, 1.0), 0.0, 0.2, (0.32, 0.84, 1.0), 6.0),
        "eng_red": make_mat("EngineRed", (1.0, 0.34, 0.22), 0.0, 0.2, (1.0, 0.32, 0.18), 5.5),
        "eng_amber": make_mat("EngineAmber", (1.0, 0.66, 0.24), 0.0, 0.2, (1.0, 0.64, 0.20), 5.0),
        "leather": make_mat("LoungeLeather", (0.34, 0.20, 0.12), 0.0, 0.78),
        "holo": make_mat("HoloCyan", (0.20, 0.85, 1.0), 0.0, 0.2, (0.20, 0.85, 1.0), 4.0),
        "bacta": make_mat("BactaGreen", (0.22, 0.90, 0.64), 0.0, 0.15, (0.22, 0.90, 0.64), 3.6),
    }


def build_tie_ln():
    clear_scene()
    m = shared_mats()
    # Iconic sphere cockpit + octagonal canopy + side pylons + hexagonal solar panels
    add_sphere("CockpitPod", 1.15, 14, 10, (0, 0, 0), (1, 1, 1), m["hull_grey"])
    add_cyl("Viewport", 0.72, 0.22, 8, (0, 1.02, 0.05), (math.radians(90), 0, 0), m["glass"])
    add_cyl("TwinIonRear", 0.44, 0.22, 10, (0, -1.04, 0), (math.radians(90), 0, 0), m["eng_red"])
    for sx in (-1, 1):
        add_cyl(f"Pylon_{sx}", 0.28, 1.9, 8, (sx * 1.65, 0, 0), (0, math.radians(90), 0), m["hull_grey"])
        # Hex wing panel
        add_cyl(f"WingPanel_{sx}", 2.7, 0.10, 6, (sx * 2.55, 0, 0), (0, math.radians(90), 0), m["solar"])
        add_cyl(f"WingFrame_{sx}", 2.82, 0.07, 6, (sx * 2.55, 0, 0), (0, math.radians(90), 0), m["hull_grey"])
        # Laser chin nubs
        add_cyl(f"ChinLaser_{sx}", 0.06, 0.45, 6, (sx * 0.34, 1.12, -0.55), (math.radians(90), 0, 0), m["hull_dark"])
    return export_glb("ship_tie_ln.glb")


def build_tie_in():
    clear_scene()
    m = shared_mats()
    add_sphere("CockpitPod", 1.12, 14, 10, (0, 0, 0), (1, 1, 1), m["hull_grey"])
    add_cyl("Viewport", 0.72, 0.22, 8, (0, 1.00, 0.05), (math.radians(90), 0, 0), m["glass"])
    add_cyl("TwinIonRear", 0.46, 0.24, 10, (0, -1.02, 0), (math.radians(90), 0, 0), m["eng_red"])
    for sx in (-1, 1):
        add_cyl(f"Pylon_{sx}", 0.26, 2.0, 8, (sx * 1.65, 0, 0), (0, math.radians(90), 0), m["hull_grey"])
        # Dagger-angled upper & lower panels
        for sz in (-1, 1):
            add_box(f"Dagger_{sx}_{sz}", (0.12, 4.4, 2.25), (sx * 2.75, 0.55, sz * 1.05), (math.radians(sz * 10), math.radians(sx * sz * -24), 0), m["solar"], 0.03)
            add_box(f"TipRim_{sx}_{sz}", (0.16, 4.5, 0.20), (sx * 2.95, 0.58, sz * 1.98), (math.radians(sz * 10), math.radians(sx * sz * -24), 0), m["hull_grey"])
            add_cyl(f"WingCannon_{sx}_{sz}", 0.06, 1.25, 6, (sx * 2.88, 2.72, sz * 1.50), (math.radians(90), 0, 0), m["hull_dark"])
    return export_glb("ship_tie_in.glb")


def build_xwing():
    clear_scene()
    m = shared_mats()
    # Sleek tapered fuselage (+Y forward)
    add_box("FuselageAft", (1.85, 4.6, 1.45), (0, -1.2, 0), (0, 0, 0), m["hull_ivory"], 0.14)
    add_box("FuselageNose", (1.05, 5.4, 0.92), (0, 3.2, -0.10), (math.radians(-2), 0, 0), m["hull_ivory"], 0.12)
    add_box("NoseCone", (0.72, 1.25, 0.65), (0, 6.2, -0.18), (0, 0, 0), m["hull_dark"], 0.10)
    add_box("StripeTop", (0.48, 4.8, 0.06), (0, 3.1, 0.37), (math.radians(-2), 0, 0), m["crimson"])
    add_box("Canopy", (0.98, 2.15, 0.66), (0, 0.15, 0.72), (math.radians(-6), 0, 0), m["glass"], 0.08)
    add_sphere("AstromechDome", 0.36, 10, 8, (0, -1.65, 0.76), (1, 1, 0.9), m["cobalt"])
    # 4 separate S-Foil wing objects pivoted at fuselage hinge!
    for label, sx, sz in [("SFoil_TL", -1, 1), ("SFoil_TR", 1, 1), ("SFoil_BL", -1, -1), ("SFoil_BR", 1, -1)]:
        hinge = add_empty(label, (sx * 0.92, -1.65, sz * 0.28))
        add_box(f"{label}_Blade", (4.2, 2.15, 0.18), (sx * 2.1, -0.15, 0), (0, 0, 0), m["hull_ivory"], 0.04, parent=hinge)
        add_box(f"{label}_Stripe", (3.6, 0.42, 0.21), (sx * 2.0, -0.20, 0), (0, 0, 0), m["crimson"], 0.0, parent=hinge)
        add_cyl(f"{label}_Engine", 0.44, 2.55, 10, (sx * 0.75, -0.35, sz * 0.24), (math.radians(90), 0, 0), m["hull_grey"], parent=hinge)
        add_cyl(f"{label}_Glow", 0.34, 0.20, 10, (sx * 0.75, -1.65, sz * 0.24), (math.radians(90), 0, 0), m["eng_red"], parent=hinge)
        add_cyl(f"{label}_Laser", 0.08, 3.8, 8, (sx * 4.18, 1.45, 0), (math.radians(90), 0, 0), m["hull_dark"], parent=hinge)
        add_cyl(f"{label}_Tip", 0.11, 0.45, 8, (sx * 4.18, 3.35, 0), (math.radians(90), 0, 0), m["beskar"], parent=hinge)
    render_thumb("xwing_thumb.png", (9.2, 8.8, 4.4), (0, 0.6, 0))
    return export_glb("ship_xwing.glb")


def build_delta7():
    clear_scene()
    m = shared_mats()
    # Sleek Jedi wedge starfighter
    add_box("CenterSpine", (0.95, 7.2, 0.72), (0, 0.4, 0), (0, 0, 0), m["hull_ivory"], 0.10)
    add_box("LeftWing", (2.6, 6.4, 0.28), (-1.45, -0.5, -0.05), (0, 0, math.radians(-22)), m["crimson"], 0.06)
    add_box("RightWing", (2.6, 6.4, 0.28), (1.45, -0.5, -0.05), (0, 0, math.radians(22)), m["crimson"], 0.06)
    add_box("Canopy", (0.76, 1.65, 0.54), (0, -1.35, 0.46), (math.radians(-8), 0, 0), m["glass"], 0.08)
    add_sphere("Astromech", 0.26, 10, 8, (-0.82, 0.55, 0.24), (1, 1, 0.8), m["beskar"])
    for sx in (-1, 1):
        add_cyl(f"Engine_{sx}", 0.30, 1.2, 10, (sx * 0.72, -3.1, -0.08), (math.radians(90), 0, 0), m["eng_cyan"])
    return export_glb("ship_delta7.glb")


def build_firespray():
    clear_scene()
    m = shared_mats()
    # Upright armored gunship silhouette (inspired by classic outer-rim patrol craft)
    add_box("SaucerSkirt", (4.9, 3.6, 1.35), (0, -0.6, -1.2), (0, 0, 0), m["olive"], 0.22)
    add_box("UpperSpine", (2.4, 2.5, 4.8), (0, 0.4, 1.5), (math.radians(-10), 0, 0), m["hull_grey"], 0.20)
    add_box("CockpitDome", (2.1, 1.4, 1.55), (0, 1.45, 1.65), (math.radians(-16), 0, 0), m["glass"], 0.16)
    add_box("CrimsonTrim", (5.1, 0.55, 0.40), (0, -0.1, -1.1), (0, 0, 0), m["crimson"])
    for sx in (-1, 1):
        add_box(f"SideWing_{sx}", (1.35, 0.95, 3.2), (sx * 2.85, 0.0, 0.35), (0, 0, 0), m["beskar"], 0.08)
        add_cyl(f"TwinCannon_{sx}", 0.12, 1.9, 8, (sx * 0.55, 1.9, -1.85), (math.radians(90), 0, 0), m["hull_dark"])
    add_cyl("RearDrive", 0.95, 0.40, 12, (0, -2.35, -1.2), (math.radians(90), 0, 0), m["eng_amber"])
    return export_glb("ship_firespray.glb")


def build_yt1300():
    clear_scene()
    m = shared_mats()
    # Iconic asymmetric disc freighter with twin forward mandibles & side cockpit tube
    add_cyl("MainHull", 6.2, 2.15, 18, (0, -0.4, 0), (0, 0, 0), m["hull_ivory"])
    add_cyl("UpperDeck", 4.6, 0.55, 16, (0, -0.4, 1.18), (0, 0, 0), m["hull_grey"])
    # Twin forward mandibles
    for sx in (-1, 1):
        add_box(f"Mandible_{sx}", (2.2, 6.2, 1.35), (sx * 2.15, 5.4, -0.10), (0, 0, math.radians(sx * 7)), m["hull_ivory"], 0.18)
        add_box(f"MandibleStripe_{sx}", (0.65, 4.6, 0.14), (sx * 2.15, 5.2, 0.62), (0, 0, math.radians(sx * 7)), m["crimson"])
    # Side cockpit corridor + cone
    add_cyl("CockpitTube", 0.92, 4.8, 10, (5.2, 1.6, 0.15), (math.radians(90), 0, math.radians(-26)), m["hull_grey"])
    add_cyl("CockpitCone", 1.05, 1.9, 10, (6.0, 3.8, 0.15), (math.radians(-90), 0, 0), m["glass"], r2=0.55)
    # Docking rings + radar dish
    add_cyl("DockRingL", 1.35, 0.65, 12, (-6.2, -0.4, 0), (0, math.radians(90), 0), m["hull_grey"])
    add_cyl("RadarDish", 0.85, 0.18, 12, (-2.1, 1.4, 1.88), (math.radians(65), 0, math.radians(-20)), m["hull_grey"])
    # Wide cyan rear hyperdrive engine vent
    add_box("HyperVent", (7.6, 0.48, 0.72), (0, -6.5, 0.0), (0, 0, 0), m["eng_cyan"], 0.06)
    # Quad dorsal turret
    add_cyl("TurretBase", 1.0, 0.35, 10, (0, -0.4, 1.62), (0, 0, 0), m["hull_dark"])
    add_cyl("TurretGun1", 0.08, 1.8, 6, (-0.25, 0.4, 1.85), (math.radians(90), 0, 0), m["beskar"])
    add_cyl("TurretGun2", 0.08, 1.8, 6, (0.25, 0.4, 1.85), (math.radians(90), 0, 0), m["beskar"])
    render_thumb("yt1300_thumb.png", (15.5, 14.2, 6.2), (0.8, 1.0, 0.0))
    return export_glb("ship_yt1300.glb")


def build_uwing():
    clear_scene()
    m = shared_mats()
    add_box("TroopBay", (2.6, 7.0, 1.75), (0, -0.4, -0.15), (0, 0, 0), m["hull_ivory"], 0.16)
    add_box("ForwardDeck", (2.1, 3.8, 0.92), (0, 4.4, 0.12), (0, 0, 0), m["glass"], 0.10)
    add_box("StripeTop", (1.2, 6.2, 0.08), (0, -0.2, 0.76), (0, 0, 0), m["cobalt"])
    for sx in (-1, 1):
        add_box(f"Prong_{sx}", (0.85, 7.4, 0.42), (sx * 1.45, 5.2, 0.0), (0, 0, math.radians(sx * 4)), m["hull_ivory"], 0.06)
        add_box(f"SweptWing_{sx}", (5.6, 1.85, 0.24), (sx * 3.6, -2.5, 0.22), (0, 0, math.radians(sx * 18)), m["cobalt"], 0.04)
        add_cyl(f"Engine_{sx}", 0.56, 3.2, 10, (sx * 1.95, -2.4, -0.12), (math.radians(90), 0, 0), m["hull_grey"])
        add_cyl(f"Glow_{sx}", 0.44, 0.24, 10, (sx * 1.95, -4.05, -0.12), (math.radians(90), 0, 0), m["eng_amber"])
    return export_glb("ship_uwing.glb")


def build_wildspace_custom():
    clear_scene()
    m = shared_mats()
    add_box("CoreHull", (3.6, 6.8, 1.55), (0, 0.0, 0.0), (0, 0, 0), m["ochre"], 0.18)
    add_box("BowProw", (2.2, 3.4, 1.15), (0, 4.6, -0.1), (0, 0, 0), m["beskar"], 0.14)
    add_box("Canopy", (1.65, 2.2, 0.92), (0, 2.1, 1.02), (math.radians(-12), 0, 0), m["glass"], 0.12)
    for sx in (-1, 1):
        add_box(f"Outrigger_{sx}", (2.4, 3.8, 0.42), (sx * 2.8, -0.4, 0.0), (0, 0, math.radians(sx * -12)), m["hull_grey"], 0.08)
        add_cyl(f"Drive_{sx}", 0.68, 2.8, 10, (sx * 3.2, -1.6, 0.0), (math.radians(90), 0, 0), m["hull_dark"])
        add_cyl(f"Glow_{sx}", 0.52, 0.24, 10, (sx * 3.2, -3.05, 0.0), (math.radians(90), 0, 0), m["eng_cyan"])
    return export_glb("ship_wildspace_custom.glb")


def build_freighter_interior():
    clear_scene()
    m = shared_mats()
    # Walkable deck length: Y from -7 (rear ramp) to +7 (panoramic cockpit nose)
    # Width: X from -4.2 to +4.2, Ceiling Z = 3.2
    add_box("Floor", (8.6, 14.4, 0.24), (0, 0, -0.12), (0, 0, 0), m["hull_dark"])
    add_box("Ceiling", (8.6, 14.4, 0.24), (0, 0, 3.32), (0, 0, 0), m["hull_grey"])
    add_box("WallL", (0.28, 14.4, 3.4), (-4.25, 0, 1.6), (0, 0, 0), m["hull_ivory"])
    add_box("WallR", (0.28, 14.4, 3.4), (4.25, 0, 1.6), (0, 0, 0), m["hull_ivory"])
    add_box("WallBackL", (2.8, 0.28, 3.4), (-2.9, -7.1, 1.6), (0, 0, 0), m["hull_grey"])
    add_box("WallBackR", (2.8, 0.28, 3.4), (2.9, -7.1, 1.6), (0, 0, 0), m["hull_grey"])
    # Open rear boarding ramp
    add_box("BoardingRamp", (2.9, 3.6, 0.20), (0, -8.8, -0.35), (math.radians(10), 0, 0), m["beskar"])
    # Panoramic cockpit frame + consoles + pilot seat (+Y)
    add_box("CockpitConsole", (3.8, 1.15, 0.92), (0, 5.85, 0.46), (0, 0, 0), m["hull_dark"], 0.06)
    add_box("ConsoleGlow", (3.0, 0.38, 0.08), (0, 5.65, 0.94), (math.radians(22), 0, 0), m["holo"])
    add_box("PilotSeatBase", (0.76, 0.72, 0.52), (0, 4.45, 0.26), (0, 0, 0), m["leather"], 0.05)
    add_box("PilotSeatBack", (0.74, 0.18, 1.02), (0, 4.10, 0.92), (math.radians(-10), 0, 0), m["leather"], 0.05)
    # Canopy struts (panoramic forward window left open!)
    for sx in (-1, 1):
        add_box(f"CanopyStrut_{sx}", (0.24, 0.24, 3.4), (sx * 2.1, 6.95, 1.6), (math.radians(-10), 0, math.radians(sx * -10)), m["hull_dark"])
    add_box("CanopyTopBar", (8.6, 0.45, 0.36), (0, 7.05, 3.05), (0, 0, 0), m["hull_dark"])
    # Center-left curved lounge booth + Holo-Sabacc table
    add_cyl("SabaccTable", 0.95, 0.80, 12, (-1.85, 1.2, 0.40), (0, 0, 0), m["hull_grey"])
    add_cyl("SabaccHolo", 0.55, 0.08, 12, (-1.85, 1.2, 0.86), (0, 0, 0), m["holo"])
    add_box("LoungeSofa", (2.6, 0.85, 0.62), (-1.85, -0.35, 0.31), (0, 0, 0), m["leather"], 0.08)
    # Right side: Bacta healing pod + Onboard Fabrication Workbench
    add_cyl("BactaPod", 0.66, 2.35, 12, (2.95, 1.85, 1.18), (0, 0, 0), m["bacta"])
    add_cyl("BactaCap", 0.78, 0.30, 12, (2.95, 1.85, 2.45), (0, 0, 0), m["beskar"])
    add_box("Workbench", (1.25, 2.25, 0.92), (3.15, -2.1, 0.46), (0, 0, 0), m["hull_grey"], 0.06)
    add_box("WorkbenchGlow", (0.72, 1.35, 0.06), (3.08, -2.1, 0.94), (0, 0, 0), m["eng_amber"])
    # Grated Cyan Hyperdrive Core at rear-left
    add_cyl("HyperdriveCore", 0.82, 2.75, 12, (-2.85, -4.4, 1.38), (0, 0, 0), m["eng_cyan"])
    add_cyl("HyperdriveRing1", 1.05, 0.22, 12, (-2.85, -4.4, 0.55), (0, 0, 0), m["beskar"])
    add_cyl("HyperdriveRing2", 1.05, 0.22, 12, (-2.85, -4.4, 2.15), (0, 0, 0), m["beskar"])
    render_thumb("interior_thumb.png", (1.2, -5.8, 2.0), (-0.4, 3.8, 1.1))
    return export_glb("ship_interior_freighter.glb")


def main():
    exported = []
    exported.append(build_tie_ln())
    exported.append(build_tie_in())
    exported.append(build_xwing())
    exported.append(build_delta7())
    exported.append(build_firespray())
    exported.append(build_yt1300())
    exported.append(build_uwing())
    exported.append(build_wildspace_custom())
    exported.append(build_freighter_interior())

    if os.path.exists(MANIFEST_PATH):
        with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
            manifest = json.load(f)
        for rel in exported:
            manifest.setdefault("assets", {})[rel] = {
                "source": "blender_5.3_mcp_procedural",
                "license": "CC0-1.0",
                "type": "glb_model",
            }
        with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
            json.dump(manifest, f, indent=2)
    print("ALL_M4_SHIPS_DONE:", len(exported))


if __name__ == "__main__":
    main()
