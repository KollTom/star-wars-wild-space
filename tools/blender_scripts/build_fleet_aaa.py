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
    add_box, add_cyl, add_sphere, add_torus, add_wedge,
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


def build_xwing():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    # Sculpted tapered Incom T-65 fuselage + chisel nose + torpedo vents + cockpit + R2 dome
    add_box(bm, 0, (1.88, 4.4, 1.44), (0, -1.35, 0.85), bevel=0.14, taper_y=0.94)
    add_wedge(bm, 0, 1.72, 0.76, 5.4, 1.24, 0.52, (0, 3.45, 0.76), bevel=0.08)
    add_box(bm, 2, (0.72, 1.15, 0.48), (0, 6.45, 0.66), bevel=0.08, taper_x=0.72)
    # Red Five crimson nose stripes (flush angled along wedge sides!) + recessed torpedo tubes
    add_box(bm, 3, (0.44, 4.4, 0.05), (0, 3.05, 1.15), (-7.5, 0, 0), bevel=0.01)
    for sx in (-1, 1):
        add_box(bm, 3, (0.10, 4.2, 0.20), (sx * 0.62, 3.00, 0.78), (0, 0, sx * 5.0), bevel=0.01)
        add_cyl(bm, 2, 0.11, 0.55, (sx * 0.42, 4.95, 0.58), (90, 0, 0), segs=10)
        # Landing skids flush at Z = 0.0
        add_box(bm, 2, (0.28, 0.58, 0.10), (sx * 0.86, -1.6, 0.05), bevel=0.02)
        add_cyl(bm, 11, 0.06, 0.58, (sx * 0.82, -1.6, 0.34), (0, 0, 0), segs=8)
    add_box(bm, 2, (0.34, 0.62, 0.10), (0.0, 4.35, 0.05), bevel=0.02)
    add_cyl(bm, 11, 0.06, 0.52, (0.0, 4.35, 0.30), (0, 0, 0), segs=8)
    # Aft reactor vent plate + thruster details
    add_box(bm, 2, (1.56, 0.38, 1.18), (0, -3.62, 0.85), bevel=0.06)
    # R2 Astromech Dome in dorsal socket
    add_sphere(bm, 4, 0.38, (0, -1.72, 1.56), (1, 1, 0.92), segs=14, rings=10)
    add_box(bm, 11, (0.18, 0.08, 0.10), (0, -1.36, 1.66), bevel=0.01)
    finalize_mesh("XWingFuselage", bm, mats, uv_scale=0.36)

    # Canopy kept named Canopy so 1P fighter cam hides exterior glass cleanly!
    cbm = bmesh.new()
    add_wedge(cbm, 7, 1.04, 0.68, 2.25, 0.66, 0.28, (0, 0.28, 1.68), bevel=0.06)
    finalize_mesh("Canopy", cbm, mats, uv_scale=0.5)

    # 4 Articulated Hinged S-Foil Wings (exact names SFoil_TL / TR / BL / BR!)
    for label, sx, sz in [("SFoil_TL", -1, 1), ("SFoil_TR", 1, 1), ("SFoil_BL", -1, -1), ("SFoil_BR", 1, -1)]:
        hinge = bpy.data.objects.new(label, None)
        bpy.context.scene.collection.objects.link(hinge)
        hinge.location = (sx * 0.92, -1.65, 0.85 + sz * 0.28)
        wbm = bmesh.new()
        add_box(wbm, 0, (4.35, 2.25, 0.16), (sx * 2.15, -0.15, 0), bevel=0.04, taper_y=0.78)
        add_box(wbm, 3, (3.65, 0.44, 0.19), (sx * 2.05, -0.22, 0), bevel=0.01)
        add_box(wbm, 2, (0.75, 1.35, 0.18), (sx * 3.15, -0.05, 0), bevel=0.02)
        # Incom 4L4 turbine nacelle w/ intake cowl, fan ring & blazing pink-red exhaust
        add_cyl(wbm, 1, 0.46, 2.85, (sx * 0.82, -0.25, sz * 0.26), (90, 0, 0), segs=14)
        add_torus(wbm, 2, 0.46, 0.06, (sx * 0.82, 1.15, sz * 0.26), (90, 0, 0), maj_segs=14, min_segs=6)
        add_torus(wbm, 2, 0.44, 0.06, (sx * 0.82, -1.68, sz * 0.26), (90, 0, 0), maj_segs=14, min_segs=6)
        add_cyl(wbm, 8, 0.34, 0.18, (sx * 0.82, -1.72, sz * 0.26), (90, 0, 0), segs=14)
        # KX9 wingtip laser cannon w/ cooling shroud & flash suppressor
        add_box(wbm, 2, (0.28, 1.55, 0.28), (sx * 4.30, -0.15, 0), bevel=0.03)
        add_cyl(wbm, 2, 0.075, 3.65, (sx * 4.30, 1.85, 0), (90, 0, 0), segs=10)
        add_cyl(wbm, 11, 0.10, 0.42, (sx * 4.30, 3.65, 0), (90, 0, 0), segs=10)
        add_box(wbm, 11, (0.22, 0.44, 0.04), (sx * 4.30, 3.75, 0), bevel=0.008)
        finalize_mesh(f"{label}_Mesh", wbm, mats, uv_scale=0.45, parent=hinge)

    render_preview("fleet_xwing_aaa.png", (9.6, 8.8, 5.2), (0, 0.6, 0.9), lens=32.0)
    export_glb(os.path.join(OUT_DIR, "ship_xwing.glb"))


def build_tie_ln():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    add_sphere(bm, 1, 1.18, (0, 0, 2.55), (1, 1, 1), segs=18, rings=12)
    add_torus(bm, 2, 0.72, 0.07, (0, 1.00, 2.55), (90, 0, 0), maj_segs=8, min_segs=6)
    add_cyl(bm, 2, 0.50, 0.18, (0, 0, 3.72), segs=8)
    add_cyl(bm, 8, 0.40, 0.24, (0, -1.08, 2.55), (90, 0, 0), segs=12)
    for sx in (-1, 1):
        add_cyl(bm, 1, 0.28, 1.95, (sx * 1.72, 0, 2.55), (0, 90, 0), segs=10)
        add_torus(bm, 2, 0.36, 0.06, (sx * 1.32, 0, 2.55), (0, 90, 0), maj_segs=10, min_segs=6)
        # Beveled hex solar collector wings resting flush at Z = 0.0!
        add_cyl(bm, 6, 2.85, 0.10, (sx * 2.66, 0, 2.55), (0, 90, 0), segs=6)
        add_torus(bm, 1, 2.86, 0.11, (sx * 2.66, 0, 2.55), (0, 90, 0), maj_segs=6, min_segs=6)
        for k in range(3):
            add_box(bm, 1, (0.16, 5.4, 0.14), (sx * 2.66, 0, 2.55), (k * 60, 0, 0), bevel=0.02)
        add_cyl(bm, 2, 0.065, 0.52, (sx * 0.34, 1.12, 2.02), (90, 0, 0), segs=8)
    finalize_mesh("TieLnHull", bm, mats, uv_scale=0.38)
    cbm = bmesh.new()
    add_cyl(cbm, 7, 0.68, 0.16, (0, 1.02, 2.55), (90, 0, 0), segs=8)
    finalize_mesh("Viewport", cbm, mats, uv_scale=0.6)
    export_glb(os.path.join(OUT_DIR, "ship_tie_ln.glb"))


def build_tie_in():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    add_sphere(bm, 1, 1.14, (0, 0, 2.25), (1, 1, 1), segs=18, rings=12)
    add_torus(bm, 2, 0.72, 0.07, (0, 0.98, 2.25), (90, 0, 0), maj_segs=8, min_segs=6)
    add_cyl(bm, 8, 0.42, 0.24, (0, -1.06, 2.25), (90, 0, 0), segs=12)
    for sx in (-1, 1):
        add_cyl(bm, 1, 0.26, 2.05, (sx * 1.72, 0, 2.25), (0, 90, 0), segs=10)
        add_cyl(bm, 2, 0.06, 0.52, (sx * 0.34, 1.10, 1.74), (90, 0, 0), segs=8)
        for sz in (-1, 1):
            add_box(bm, 6, (0.12, 4.55, 2.30), (sx * 2.78, 0.55, 2.25 + sz * 1.08), (sz * 10, sx * sz * -24, 0), bevel=0.03)
            add_box(bm, 1, (0.18, 4.65, 0.22), (sx * 3.00, 0.58, 2.25 + sz * 2.02), (sz * 10, sx * sz * -24, 0), bevel=0.03)
            add_cyl(bm, 2, 0.065, 1.45, (sx * 2.94, 2.86, 2.25 + sz * 1.56), (90, 0, 0), segs=8)
    finalize_mesh("TieInHull", bm, mats, uv_scale=0.38)
    cbm = bmesh.new()
    add_cyl(cbm, 7, 0.68, 0.16, (0, 1.00, 2.25), (90, 0, 0), segs=8)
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


def build_firespray():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    add_box(bm, 5, (5.15, 3.8, 1.48), (0, -0.5, 0.76), bevel=0.34, taper_x=0.86, taper_y=0.86, segs=2, smooth=True)
    add_box(bm, 3, (5.30, 0.62, 0.42), (0, -0.1, 0.82), bevel=0.06)
    add_box(bm, 1, (2.55, 2.6, 4.95), (0, 0.35, 3.25), (-10, 0, 0), bevel=0.26, taper_x=0.78)
    for sx in (-1, 1):
        add_box(bm, 11, (1.42, 0.96, 3.4), (sx * 3.05, -0.1, 2.25), bevel=0.10, taper_y=0.76)
        add_cyl(bm, 2, 0.12, 2.1, (sx * 0.58, 1.95, 0.42), (90, 0, 0), segs=10)
    add_cyl(bm, 10, 1.02, 0.36, (0, -2.42, 0.82), (90, 0, 0), segs=16)
    add_torus(bm, 2, 1.08, 0.12, (0, -2.35, 0.82), (90, 0, 0), maj_segs=16, min_segs=6)
    finalize_mesh("FiresprayHull", bm, mats, uv_scale=0.36)
    cbm = bmesh.new()
    add_box(cbm, 7, (2.15, 1.42, 1.62), (0, 1.45, 3.35), (-16, 0, 0), bevel=0.18)
    finalize_mesh("CockpitDome", cbm, mats, uv_scale=0.5)
    render_preview("fleet_firespray_aaa.png", (9.2, 8.8, 5.2), (0, 0.2, 2.2), lens=32.0)
    export_glb(os.path.join(OUT_DIR, "ship_firespray.glb"))


def build_uwing():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    add_box(bm, 0, (2.75, 7.2, 1.80), (0, -0.4, 1.15), bevel=0.18)
    add_box(bm, 4, (1.28, 6.4, 0.12), (0, -0.2, 2.08), bevel=0.02)
    for sx in (-1, 1):
        add_box(bm, 0, (0.92, 7.6, 0.42), (sx * 1.48, 5.1, 1.25), (0, 0, sx * 4), bevel=0.08, taper_x=0.68)
        add_box(bm, 4, (5.8, 1.92, 0.24), (sx * 3.7, -2.6, 1.45), (0, 0, sx * 18), bevel=0.05)
        for sz in (-0.42, 0.42):
            add_cyl(bm, 1, 0.42, 3.3, (sx * 1.98, -2.4, 1.15 + sz), (90, 0, 0), segs=12)
            add_cyl(bm, 10, 0.32, 0.20, (sx * 1.98, -4.08, 1.15 + sz), (90, 0, 0), segs=12)
        add_cyl(bm, 2, 0.08, 0.32, (sx * 1.2, 1.5, 0.16), segs=8)
    finalize_mesh("UWingHull", bm, mats, uv_scale=0.34)
    cbm = bmesh.new()
    add_wedge(cbm, 7, 2.2, 1.4, 3.9, 0.96, 0.48, (0, 4.45, 1.38), bevel=0.10)
    finalize_mesh("ForwardDeck", cbm, mats, uv_scale=0.5)
    export_glb(os.path.join(OUT_DIR, "ship_uwing.glb"))


def build_wildspace_custom():
    clear_scene()
    mats = _fleet_mats()
    bm = bmesh.new()
    add_box(bm, 5, (3.8, 7.0, 1.62), (0, 0.0, 1.15), bevel=0.22, taper_x=0.88)
    add_wedge(bm, 1, 2.4, 1.5, 3.5, 1.2, 0.72, (0, 4.65, 1.05), bevel=0.12)
    add_box(bm, 3, (1.1, 6.2, 0.14), (0, -0.2, 2.00), bevel=0.02)
    for sx in (-1, 1):
        add_box(bm, 1, (2.5, 3.9, 0.46), (sx * 2.95, -0.4, 1.15), (0, 0, sx * -12), bevel=0.08)
        add_cyl(bm, 2, 0.72, 3.1, (sx * 3.35, -1.65, 1.15), (90, 0, 0), segs=14)
        add_cyl(bm, 9, 0.54, 0.24, (sx * 3.35, -3.22, 1.15), (90, 0, 0), segs=14)
        add_cyl(bm, 11, 0.10, 0.42, (sx * 1.6, -1.4, 0.21), segs=8)
    finalize_mesh("OutriggerHull", bm, mats, uv_scale=0.35)
    cbm = bmesh.new()
    add_box(cbm, 7, (1.68, 2.25, 0.94), (0, 2.1, 2.12), (-12, 0, 0), bevel=0.12)
    finalize_mesh("Canopy", cbm, mats, uv_scale=0.5)
    export_glb(os.path.join(OUT_DIR, "ship_wildspace_custom.glb"))


def main():
    build_xwing()
    build_tie_ln()
    build_tie_in()
    build_delta7()
    build_firespray()
    build_uwing()
    build_wildspace_custom()
    print("ALL_7_AAA_FLEET_SHIPS_DONE")


if __name__ == "__main__":
    main()
