"""
Star Wars: Wild Space — M6.2 AAA Speeders Builder (74-Z, X-34, Armored Skiff).
Fixes the disconnected 74-Z handlebar stem with a SOLID angled steering column connecting
directly from the chassis neck to the twin handlebar grips & dial pod!
Exports WebP-compressed PBR GLBs to assets/models/vehicles/.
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

OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "vehicles")
os.makedirs(OUT_DIR, exist_ok=True)


def _speeder_mats():
    return [
        make_pbr_mat("SpeederBrown",  "hull_plated_ivory",    tint=(0.56, 0.36, 0.24, 1.0), metallic=0.35, roughness=0.52), # 0
        make_pbr_mat("SpeederRust",   "hull_painted_crimson", tint=(0.95, 0.68, 0.44, 1.0), metallic=0.25, roughness=0.54), # 1
        make_pbr_mat("SpeederIvory",  "hull_plated_ivory",    metallic=0.20, roughness=0.56), # 2
        make_pbr_mat("SpeederGun",    "hull_gunmetal_ribbed", metallic=0.76, roughness=0.40), # 3
        make_pbr_mat("SpeederLeather","cabin_tufted_leather", metallic=0.0,  roughness=0.62), # 4
        make_pbr_mat("SpeederCopper", None, tint=(0.70, 0.38, 0.20, 1.0), metallic=0.84, roughness=0.34), # 5
        make_pbr_mat("GlowCyan",      None, tint=(0.30, 0.88, 1.0, 1.0), emission=((0.26, 0.84, 1.0, 1.0), 4.6)), # 6
        make_pbr_mat("GlowAmber",     None, tint=(1.0, 0.72, 0.28, 1.0), emission=((1.0, 0.64, 0.20, 1.0), 4.2)), # 7
        make_pbr_mat("Windshield",    None, tint=(0.12, 0.22, 0.28, 1.0), metallic=0.86, roughness=0.08), # 8
        make_pbr_mat("DeckGrating",   "cabin_grated_floor",   metallic=0.74, roughness=0.46), # 9
    ]


def build_speeder_74z():
    clear_scene()
    mats = _speeder_mats()
    bm = bmesh.new()
    # Rear power chassis + cowling + copper repulsor coils
    add_box(bm, 0, (0.58, 1.48, 0.44), (0, -0.35, 0.56), bevel=0.08, taper_y=0.88)
    add_box(bm, 3, (0.46, 0.62, 0.30), (0, -0.30, 0.82), bevel=0.05)
    add_box(bm, 4, (0.44, 0.68, 0.14), (0, -0.52, 0.84), bevel=0.04)  # leather saddle
    add_box(bm, 4, (0.38, 0.36, 0.28), (0, -1.04, 0.72), bevel=0.04)  # rear bedroll pack
    for sx in (-1, 1):
        add_cyl(bm, 5, 0.08, 0.92, (sx * 0.32, -0.15, 0.52), (90, 0, 0), segs=10)
        # Foot pedals anchored securely to lower frame
        add_box(bm, 3, (0.28, 0.08, 0.04), (sx * 0.36, -0.18, 0.34), bevel=0.01)
        # Twin forward steering outrigger forks & angled control vanes!
        add_box(bm, 3, (0.09, 1.85, 0.10), (sx * 0.28, 1.15, 0.50), bevel=0.02)
        add_box(bm, 0, (0.14, 0.68, 0.22), (sx * 0.32, 2.05, 0.50), (0, 0, sx * 10), bevel=0.03)
    # Cross-fork bridge + belly nose blaster cannon
    add_box(bm, 3, (0.64, 0.22, 0.16), (0, 0.62, 0.52), bevel=0.03)
    add_cyl(bm, 3, 0.045, 0.88, (0, 0.72, 0.30), (90, 0, 0), segs=8)
    # SOLID CONNECTED ANGLED STEERING COLUMN STEM (chassis neck -> handlebar clamp -> dial pod -> twin grips!)
    add_box(bm, 3, (0.22, 0.26, 0.16), (0, 0.28, 0.68), bevel=0.03) # chassis collar base
    add_cyl(bm, 3, 0.055, 0.44, (0, 0.32, 0.88), (-22, 0, 0), segs=10) # angled solid steering stem!
    add_box(bm, 3, (0.18, 0.14, 0.10), (0, 0.40, 1.06), (-18, 0, 0), bevel=0.02) # upper riser clamp
    add_box(bm, 7, (0.12, 0.03, 0.06), (0, 0.33, 1.10), (-18, 0, 0), bevel=0.005) # illuminated dial pod
    add_cyl(bm, 3, 0.028, 0.88, (0, 0.38, 1.05), (0, 90, 0), segs=10) # handlebar crossbar
    for sx in (-1, 1):
        add_cyl(bm, 4, 0.038, 0.22, (sx * 0.40, 0.34, 1.05), (0, 90, sx * 16), segs=10) # leather grips
    # Glowing rear repulsor thruster cone
    add_cyl(bm, 6, 0.18, 0.18, (0, -1.16, 0.50), (90, 0, 0), segs=12)
    add_torus(bm, 3, 0.21, 0.03, (0, -1.14, 0.50), (90, 0, 0), maj_segs=12, min_segs=6)

    finalize_mesh("Speeder74ZHull", bm, mats, uv_scale=0.65)
    render_preview("speeder_74z_stem_closeup.png", (2.6, 1.8, 1.85), (0.0, 0.25, 0.72), lens=38.0)
    export_glb(os.path.join(OUT_DIR, "speeder_74z.glb"))


def build_landspeeder_x34():
    clear_scene()
    mats = _speeder_mats()
    bm = bmesh.new()
    # Sculpted rounded desert-rust & ivory X-34 cruiser hull
    add_box(bm, 1, (2.05, 3.65, 0.56), (0, 0.0, 0.56), bevel=0.20, taper_y=0.92, segs=2, smooth=True)
    add_box(bm, 2, (1.88, 1.55, 0.12), (0, 1.02, 0.86), bevel=0.04) # ivory hood stripe
    add_box(bm, 3, (1.72, 1.18, 0.18), (0, -0.35, 0.78), bevel=0.04) # cockpit tub floor
    for sx in (-0.44, 0.44):
        add_box(bm, 4, (0.56, 0.52, 0.18), (sx, -0.52, 0.84), bevel=0.05)
        add_box(bm, 4, (0.54, 0.16, 0.56), (sx, -0.78, 1.12), (-10, 0, 0), bevel=0.05)
    # Curved framed tinted windshield
    add_box(bm, 8, (1.76, 0.12, 0.38), (0, 0.48, 1.04), (36, 0, 0), bevel=0.03)
    add_box(bm, 3, (1.82, 0.06, 0.06), (0, 0.62, 1.19), bevel=0.01)
    # Exposed copper port turbine service bay
    add_cyl(bm, 5, 0.08, 0.72, (-1.04, 0.35, 0.60), (90, 0, 0), segs=8)
    # 3 SoroSuub turbo-repulsor jet engines (port, starboard, dorsal center!)
    for ex, ey, ez in [(-1.32, -0.95, 0.68), (1.32, -0.95, 0.68), (0.0, -1.25, 0.96)]:
        add_cyl(bm, 3, 0.28, 1.18, (ex, ey, ez), (90, 0, 0), segs=16)
        add_torus(bm, 5, 0.28, 0.035, (ex, ey + 0.56, ez), (90, 0, 0), maj_segs=16, min_segs=6)
        add_cyl(bm, 6, 0.21, 0.16, (ex, ey - 0.62, ez), (90, 0, 0), segs=14)
    # Steering yoke connected to dash
    add_cyl(bm, 3, 0.03, 0.28, (-0.44, 0.26, 0.92), (55, 0, 0), segs=8)
    add_box(bm, 3, (0.30, 0.05, 0.08), (-0.44, 0.14, 1.00), bevel=0.01)
    finalize_mesh("LandspeederX34Hull", bm, mats, uv_scale=0.52)
    render_preview("speeder_x34_aaa.png", (4.8, 4.4, 2.4), (0.0, 0.0, 0.7), lens=34.0)
    export_glb(os.path.join(OUT_DIR, "landspeeder_x34.glb"))


def build_repulsor_skiff():
    clear_scene()
    mats = _speeder_mats()
    bm = bmesh.new()
    # Heavy beveled desert cargo barge w/ grated deck + angled bow ram + guardrails + elevated helm!
    add_box(bm, 3, (2.95, 5.15, 0.58), (0, 0.0, 0.58), bevel=0.14)
    add_box(bm, 9, (2.68, 4.75, 0.06), (0, 0.0, 0.89), bevel=0.01)
    add_wedge(bm, 0, 2.85, 1.95, 1.25, 0.56, 0.24, (0, 3.05, 0.56), bevel=0.08)
    for sx in (-1, 1):
        # Side repulsor skirts & guardrails
        add_box(bm, 0, (0.32, 4.4, 0.42), (sx * 1.56, -0.1, 0.48), bevel=0.06)
        add_box(bm, 3, (0.09, 4.6, 0.09), (sx * 1.38, -0.1, 1.56), bevel=0.02)
        for py in (-2.2, -0.8, 0.6, 2.0):
            add_cyl(bm, 3, 0.045, 0.72, (sx * 1.38, py, 1.24), segs=8)
        # Rear stabilizer steering vanes & glowing stern drives
        add_box(bm, 5, (0.12, 1.15, 0.72), (sx * 1.15, -2.95, 0.85), (0, 0, sx * -14), bevel=0.03)
        add_cyl(bm, 6, 0.26, 0.20, (sx * 0.82, -2.68, 0.58), (90, 0, 0), segs=12)
    # Elevated rear helm console
    add_box(bm, 3, (1.15, 0.55, 0.85), (0, -1.95, 1.32), bevel=0.05)
    add_box(bm, 7, (0.68, 0.06, 0.24), (0, -1.66, 1.56), (-18, 0, 0), bevel=0.01)
    finalize_mesh("RepulsorSkiffHull", bm, mats, uv_scale=0.45)
    export_glb(os.path.join(OUT_DIR, "repulsor_skiff.glb"))


def main():
    build_speeder_74z()
    build_landspeeder_x34()
    build_repulsor_skiff()
    print("ALL_3_AAA_SPEEDERS_DONE")


if __name__ == "__main__":
    main()
