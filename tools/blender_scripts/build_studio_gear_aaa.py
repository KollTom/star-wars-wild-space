"""
Star Wars: Wild Space — AAA Studio Gear GLBs for ModularOutfitter!
Exports 4 detailed PBR assets to assets/models/weapons/:
  - armor_frontier.glb
  - armor_beskar.glb
  - helmet_scout.glb
  - helmet_mando.glb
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
    add_box, add_cyl, add_sphere, add_torus,
    finalize_mesh, export_glb, render_preview,
)

OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")


def _gear_mats():
    return [
        make_pbr_mat("Beskar",   None, tint=(0.72, 0.75, 0.80, 1.0), metallic=0.92, roughness=0.22), # 0
        make_pbr_mat("Gunmetal", "hull_gunmetal_ribbed", metallic=0.74, roughness=0.40), # 1
        make_pbr_mat("Leather",  "cabin_tufted_leather", metallic=0.0,  roughness=0.62), # 2
        make_pbr_mat("Crimson",  "hull_painted_crimson", metallic=0.24, roughness=0.48), # 3
        make_pbr_mat("Brass",    None, tint=(0.78, 0.58, 0.28, 1.0), metallic=0.84, roughness=0.30), # 4
        make_pbr_mat("Visor",    None, tint=(0.05, 0.09, 0.12, 1.0), metallic=0.96, roughness=0.06), # 5
        make_pbr_mat("GlowCyan", None, tint=(0.30, 0.88, 1.0, 1.0), emission=((0.24, 0.84, 1.0, 1.0), 4.8)), # 6
    ]


def build_armor_frontier():
    clear_scene()
    mats = _gear_mats()
    bm = bmesh.new()
    # Sculpted leather cuirass vest + chestplate + bandolier + belt + asymmetric pauldron
    add_box(bm, 2, (0.44, 0.26, 0.54), (0, 0, 0.04), bevel=0.05, taper_x=1.10, smooth=True)
    add_box(bm, 1, (0.38, 0.08, 0.28), (0, 0.12, 0.14), bevel=0.025)
    add_box(bm, 0, (0.14, 0.06, 0.12), (0, 0.16, 0.16), bevel=0.01)
    # Cross-chest leather bandolier + brass ammo cartridges
    add_box(bm, 3, (0.46, 0.06, 0.09), (0, 0.13, 0.08), (0, -34, 0), bevel=0.015)
    for k in range(-2, 3):
        add_cyl(bm, 4, 0.016, 0.06, (k * 0.075, 0.165, 0.08 - k * 0.05), (90, 0, 0), segs=8)
    # Asymmetric left beskar shoulder pauldron
    add_sphere(bm, 0, 0.14, (-0.28, 0.0, 0.24), (1.05, 1.15, 0.65), segs=14, rings=8)
    add_box(bm, 2, (0.20, 0.22, 0.06), (0.26, 0.0, 0.26), (0, -18, 0), bevel=0.02)
    # Utility belt + pouches + brass buckle
    add_box(bm, 2, (0.46, 0.29, 0.08), (0, 0, -0.18), bevel=0.02)
    add_box(bm, 4, (0.10, 0.05, 0.07), (0, 0.155, -0.18), bevel=0.01)
    for sx in (-0.18, 0.18):
        add_box(bm, 1, (0.09, 0.07, 0.10), (sx, 0.15, -0.18), bevel=0.015)
    finalize_mesh("ArmorFrontier", bm, mats, uv_scale=1.6)
    export_glb(os.path.join(OUT_DIR, "armor_frontier.glb"))


def build_armor_beskar():
    clear_scene()
    mats = _gear_mats()
    bm = bmesh.new()
    # Full Mandalorian Beskar Cuirass + layered plates + dual pauldrons + chest diamond + cape clasp
    add_box(bm, 2, (0.44, 0.26, 0.56), (0, 0, 0.04), bevel=0.05, taper_x=1.08, smooth=True)
    # Sculpted twin pectoral & abdominal beskar plates
    for sx in (-1, 1):
        add_box(bm, 0, (0.18, 0.07, 0.18), (sx * 0.11, 0.13, 0.17), (6, sx * -10, 0), bevel=0.025)
        add_box(bm, 0, (0.16, 0.06, 0.13), (sx * 0.09, 0.125, -0.02), (0, sx * -6, 0), bevel=0.02)
        # Dual sculpted heavy Mandalorian pauldrons w/ crimson signet trim!
        add_sphere(bm, 0, 0.155, (sx * 0.30, 0.0, 0.25), (1.05, 1.25, 0.72), segs=16, rings=10)
        add_box(bm, 3, (0.18, 0.06, 0.08), (sx * 0.31, 0.10, 0.27), (0, sx * 20, 0), bevel=0.01)
    # Iconic center iron-heart chest diamond
    add_box(bm, 0, (0.09, 0.05, 0.11), (0, 0.185, 0.15), (0, 45, 0), bevel=0.012)
    add_box(bm, 4, (0.05, 0.04, 0.06), (0, 0.205, 0.15), (0, 45, 0), bevel=0.008)
    # Collar armor ring + rear dorsal plate
    add_torus(bm, 0, 0.15, 0.032, (0, 0, 0.31), maj_segs=16, min_segs=6)
    add_box(bm, 0, (0.38, 0.07, 0.42), (0, -0.14, 0.08), bevel=0.025)
    # Heavy utility belt + brass buckle
    add_box(bm, 2, (0.48, 0.30, 0.09), (0, 0, -0.19), bevel=0.02)
    add_box(bm, 4, (0.12, 0.05, 0.08), (0, 0.16, -0.19), bevel=0.01)
    finalize_mesh("ArmorBeskar", bm, mats, uv_scale=1.6)
    render_preview("studio_armor_beskar.png", (0.75, 0.85, 0.32), (0, 0, 0.06), lens=45.0)
    export_glb(os.path.join(OUT_DIR, "armor_beskar.glb"))


def build_helmet_scout():
    clear_scene()
    mats = _gear_mats()
    bm = bmesh.new()
    # Angled Rebel/Frontier Scout Helmet + visor brim + glowing blue tactical lens + ear commlinks
    add_sphere(bm, 1, 0.155, (0, 0.0, 0.06), (0.96, 1.08, 1.02), segs=18, rings=12)
    add_box(bm, 1, (0.25, 0.24, 0.16), (0, 0.02, -0.05), bevel=0.035, smooth=True)
    add_box(bm, 3, (0.06, 0.26, 0.12), (0, -0.01, 0.18), bevel=0.015)  # Crest stripe
    # Extended sun-visor brim + recessed tactical visor glass + micro LED strip
    add_box(bm, 1, (0.24, 0.12, 0.035), (0, 0.17, 0.10), (-12, 0, 0), bevel=0.01)
    add_box(bm, 5, (0.21, 0.05, 0.075), (0, 0.145, 0.045), bevel=0.012)
    add_box(bm, 6, (0.045, 0.018, 0.020), (0.085, 0.168, 0.05), bevel=0.004)
    # Side ear commlink pods + respirator chin grille
    for sx in (-1, 1):
        add_cyl(bm, 0, 0.048, 0.04, (sx * 0.155, -0.01, 0.02), (0, 90, 0), segs=12)
    add_box(bm, 4, (0.12, 0.04, 0.05), (0, 0.14, -0.06), bevel=0.01)
    finalize_mesh("HelmetScout", bm, mats, uv_scale=2.2)
    export_glb(os.path.join(OUT_DIR, "helmet_scout.glb"))


def build_helmet_mando():
    clear_scene()
    mats = _gear_mats()
    bm = bmesh.new()
    # Iconic Mandalorian Beskar T-Visor Helmet!
    add_sphere(bm, 0, 0.158, (0, 0.0, 0.07), (0.96, 1.06, 1.02), segs=22, rings=14)
    add_box(bm, 0, (0.26, 0.25, 0.20), (0, 0.01, -0.05), bevel=0.04, taper_x=0.92, smooth=True)
    # Crimson forehead fin / raised dome ridge
    add_box(bm, 0, (0.036, 0.28, 0.030), (0, -0.01, 0.21), bevel=0.008)
    # Recessed black glossy T-Visor!
    add_box(bm, 5, (0.21, 0.045, 0.048), (0, 0.158, 0.050), bevel=0.008)
    add_box(bm, 5, (0.046, 0.045, 0.155), (0, 0.154, -0.036), bevel=0.008)
    # Angled cheek recesses + ear caps + side rangefinder stalk mount
    for sx in (-1, 1):
        add_box(bm, 1, (0.07, 0.14, 0.10), (sx * 0.115, 0.075, -0.04), (0, 0, sx * -22), bevel=0.015)
        add_box(bm, 0, (0.035, 0.095, 0.13), (sx * 0.155, -0.01, 0.02), bevel=0.01)
    add_box(bm, 4, (0.038, 0.035, 0.05), (0.168, -0.01, 0.08), bevel=0.006)
    finalize_mesh("HelmetMando", bm, mats, uv_scale=2.2)
    render_preview("studio_helmet_mando.png", (0.48, 0.56, 0.18), (0, 0, 0.04), lens=50.0)
    export_glb(os.path.join(OUT_DIR, "helmet_mando.glb"))


def main():
    build_armor_frontier()
    build_armor_beskar()
    build_helmet_scout()
    build_helmet_mando()
    print("STUDIO_GEAR_AAA_DONE")


if __name__ == "__main__":
    main()
