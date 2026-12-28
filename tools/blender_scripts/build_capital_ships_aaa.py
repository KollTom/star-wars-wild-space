"""
Star Wars: Wild Space — M6.2 AAA MASSIVE Capital Ships Builder!
Uses our 2K capital_hull_greeble texture (+ lit micro-viewport emission!) to create
3 GENUINELY MASSIVE Star Wars capital vessels:
  1. ship_cr90_corvette.glb     (~64m long × 22m wide × 15m tall — Blockade Runner w/ 11 cyan engines!)
  2. ship_arquitens_cruiser.glb (~105m long × 44m wide × 20m tall — Split-bow Imperial Light Cruiser!)
  3. ship_venator_destroyer.glb (~185m long × 92m wide × 42m tall — Republic Star Destroyer w/ crimson deck & twin towers!)
All face +Y in Blender (-> -Z Godot forward).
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


def _cap_mats():
    return [
        make_pbr_mat("CapHull",     "capital_hull_greeble", metallic=0.52, roughness=0.46, use_emission_map=True, em_strength=1.8), # 0
        make_pbr_mat("CapDark",     "hull_gunmetal_ribbed", metallic=0.76, roughness=0.42), # 1
        make_pbr_mat("CapSlate",    "hull_imperial_slate",  metallic=0.58, roughness=0.44), # 2
        make_pbr_mat("CapCrimson",  "hull_painted_crimson", metallic=0.22, roughness=0.50), # 3
        make_pbr_mat("DriveCyan",   None, tint=(0.45, 0.90, 1.0, 1.0), emission=((0.28, 0.84, 1.0, 1.0), 8.5)), # 4
        make_pbr_mat("BridgeGlow",  None, tint=(1.0, 0.86, 0.56, 1.0), emission=((1.0, 0.80, 0.42, 1.0), 3.6)), # 5
        make_pbr_mat("TrimBrass",   None, tint=(0.76, 0.58, 0.30, 1.0), metallic=0.82, roughness=0.32), # 6
    ]


def build_cr90_corvette():
    """CR90 Corellian Blockade Runner — ~64m long, iconic hammerhead prow + 11 blazing cyan stern drives!"""
    clear_scene()
    mats = _cap_mats()
    bm = bmesh.new()

    # Iconic Hammerhead Command Prow (forward at Y = +24..+32!)
    add_box(bm, 0, (11.2, 8.6, 5.4), (0, 27.6, 7.6), bevel=0.65, taper_x=0.84, taper_y=0.90)
    add_box(bm, 3, (11.5, 2.2, 0.72), (0, 27.8, 10.4), bevel=0.08)
    add_box(bm, 5, (8.4, 0.4, 1.1), (0, 31.8, 8.0), bevel=0.04)  # lit bridge window strip!
    # Forward tapered neck + twin dorsal/ventral heavy dual-turbolaser turrets
    add_cyl(bm, 0, 3.6, 15.0, (0, 16.5, 7.6), (90, 0, 0), segs=16)
    for tz in (11.2, 4.0):
        add_cyl(bm, 1, 1.6, 1.2, (0, 14.0, tz), segs=12)
        for tx in (-0.42, 0.42):
            add_cyl(bm, 6, 0.16, 4.6, (tx, 16.2, tz + (0.3 if tz > 8 else -0.3)), (90, 0, 0), segs=8)
    # Massive Central Armored Hull Block + Escape Pod Rings + Radar Dish
    add_box(bm, 0, (18.4, 19.0, 9.2), (0, 1.2, 7.6), bevel=0.95, taper_y=0.88)
    add_box(bm, 3, (18.8, 3.8, 0.65), (0, 2.5, 12.2), bevel=0.08)
    for sx in (-1, 1):
        add_cyl(bm, 2, 3.6, 4.2, (sx * 10.2, 1.8, 7.6), (0, 90, 0), segs=16)
        add_torus(bm, 1, 3.65, 0.35, (sx * 11.8, 1.8, 7.6), (0, 90, 0), maj_segs=16, min_segs=6)
    add_cyl(bm, 2, 2.8, 0.45, (0, 0.5, 13.8), (65, 0, 0), segs=16)
    # Aft Engine Neck + Iconic 11-Engine Blazing Cyan Stern Turbine Block (Y = -20..-32!)
    add_cyl(bm, 1, 4.6, 10.5, (0, -13.0, 7.6), (90, 0, 0), segs=14)
    add_box(bm, 1, (20.8, 10.5, 10.4), (0, -23.0, 7.6), bevel=0.85, taper_x=0.92)
    add_box(bm, 3, (21.2, 2.2, 0.6), (0, -22.0, 12.8), bevel=0.06)
    # 11-engine grid (3 top, 5 mid, 3 bottom)
    eng_pts = [(-6.0, 10.6), (0.0, 10.6), (6.0, 10.6),
               (-7.4, 7.6), (-3.7, 7.6), (0.0, 7.6), (3.7, 7.6), (7.4, 7.6),
               (-6.0, 4.6), (0.0, 4.6), (6.0, 4.6)]
    for ex, ez in eng_pts:
        add_cyl(bm, 1, 1.75, 4.2, (ex, -29.4, ez), (90, 0, 0), segs=14, r2=1.42)
        add_cyl(bm, 4, 1.32, 0.55, (ex, -31.5, ez), (90, 0, 0), segs=14)
        add_torus(bm, 2, 1.50, 0.18, (ex, -31.3, ez), (90, 0, 0), maj_segs=14, min_segs=6)

    finalize_mesh("CR90CorvetteHull", bm, mats, uv_scale=0.06)
    render_preview("capital_cr90_aaa.png", (52.0, 48.0, 24.0), (0, 0.0, 7.6), lens=32.0)
    export_glb(os.path.join(OUT_DIR, "ship_cr90_corvette.glb"))


def build_arquitens_cruiser():
    """Arquitens-Class Light Cruiser — ~105m long, split-bow armored forks + elevated bridge + 3 giant ion drives!"""
    clear_scene()
    mats = _cap_mats()
    bm = bmesh.new()

    # Main armored triangular dorsal hull (105m length: Y = -46 .. +59)
    add_wedge(bm, 0, 40.0, 16.0, 70.0, 10.5, 4.8, (0, -8.0, 10.0), bevel=0.8)
    # Flush-seated stepped dorsal superstructure deck angled onto primary hull slope!
    add_wedge(bm, 2, 34.0, 13.0, 56.0, 5.2, 3.0, (0, -10.0, 14.0), (-2.2, 0, 0), bevel=0.4)
    # Split-Bow Twin Armored Forward Forks (Y = +22..+58) framing recessed launch trench!
    for sx in (-1, 1):
        add_wedge(bm, 0, 10.5, 4.6, 36.0, 5.2, 2.6, (sx * 8.2, 39.0, 10.0), (0, 0, sx * 7), bevel=0.45)
        add_box(bm, 3, (1.8, 26.0, 0.45), (sx * 8.6, 36.0, 12.6), (0, 0, sx * 7), bevel=0.06)
        # Heavy side sponson quad-turbolaser wings!
        add_box(bm, 0, (12.0, 18.0, 4.8), (sx * 19.5, -12.0, 10.2), (0, 0, sx * -10), bevel=0.45)
        for ty in (-18.0, -6.0):
            add_cyl(bm, 1, 2.2, 1.8, (sx * 15.5, ty, 14.5), segs=12)
            for tx in (-0.6, 0.6):
                add_cyl(bm, 6, 0.24, 6.2, (sx * 15.5 + tx, ty + 3.2, 15.2), (90, 0, 0), segs=8)
    # Recessed Command Bridge Tower overlooking bow
    add_box(bm, 2, (12.5, 9.5, 8.2), (0, -16.0, 20.5), bevel=0.55, taper_x=0.82)
    add_box(bm, 0, (17.5, 6.8, 3.8), (0, -16.0, 25.4), bevel=0.35)
    add_box(bm, 5, (12.0, 0.5, 1.2), (0, -12.5, 25.4), bevel=0.04)
    # 3 Colossal Stern Ion Drive Bells (Y = -44..-52!)
    for ex, er in ((-10.5, 4.4), (0.0, 5.4), (10.5, 4.4)):
        add_cyl(bm, 1, er * 1.15, 9.5, (ex, -44.0, 10.0), (90, 0, 0), segs=18, r2=er * 0.92)
        add_cyl(bm, 4, er * 0.85, 0.9, (ex, -48.9, 10.0), (90, 0, 0), segs=18)
        add_torus(bm, 2, er * 0.98, 0.45, (ex, -48.5, 10.0), (90, 0, 0), maj_segs=18, min_segs=6)

    finalize_mesh("ArquitensCruiserHull", bm, mats, uv_scale=0.038)
    render_preview("capital_arquitens_aaa.png", (78.0, 74.0, 42.0), (0, 2.0, 12.0), lens=32.0)
    export_glb(os.path.join(OUT_DIR, "ship_arquitens_cruiser.glb"))


def build_venator_destroyer():
    """Venator-Class Star Destroyer — ~185m long × 92m wide × 42m tall (ACTUALLY MASSIVE!)."""
    clear_scene()
    mats = _cap_mats()
    bm = bmesh.new()

    # Colossal Republic Dagger-Wedge Primary Hull (Y = -82 .. +103 = 185m!!)
    add_wedge(bm, 0, 88.0, 14.0, 168.0, 22.0, 7.2, (0, 10.0, 11.0), bevel=1.4)
    # Solid ventral armored keel belly spine (classic Star Destroyer silhouette!)
    add_wedge(bm, 1, 52.0, 10.0, 144.0, 11.5, 2.8, (0, 2.0, 3.5), (2.4, 0, 0), bevel=0.8)
    # Iconic Dorsal Stepped Superstructure Deck seated flush onto the primary wedge!
    add_wedge(bm, 2, 68.0, 11.0, 146.0, 12.0, 5.2, (0, 4.0, 17.6), (-3.1, 0, 0), bevel=0.6)
    add_wedge(bm, 3, 18.0, 7.5, 138.0, 1.4, 0.9, (0, 6.0, 21.8), (-3.1, 0, 0), bevel=0.1)
    # Dark Centerline Dorsal Hangar Bay Trench Doors
    add_box(bm, 1, (7.4, 88.0, 0.8), (0, 14.0, 21.4), (-3.1, 0, 0), bevel=0.08)
    # Flanking Notched Mid-Ship Wing Cuts & 8 Heavy Dual-Turbolaser Deck Batteries!
    for sx in (-1, 1):
        add_box(bm, 1, (10.5, 22.0, 7.8), (sx * 36.0, -32.0, 11.5), bevel=0.6)
        add_box(bm, 3, (12.0, 46.0, 1.0), (sx * 24.0, -14.0, 19.6), (-3.1, 0, sx * 12), bevel=0.08)
        for bi in range(4):
            by = -38.0 + bi * 18.5
            bx = sx * (28.0 - bi * 3.8)
            bz = 23.4 - bi * 1.15
            add_box(bm, 1, (4.8, 5.6, 3.6), (bx, by, bz - 0.6), bevel=0.35)
            for gx in (-1.0, 1.0):
                add_cyl(bm, 6, 0.34, 9.5, (bx + gx, by + 5.2, bz + 0.5), (90, 0, 0), segs=8)
    # Terraced Aft Reactor Deck & Twin Iconic Command Bridge Towers!
    add_box(bm, 0, (44.0, 32.0, 10.5), (0, -48.0, 24.5), bevel=1.0, taper_x=0.84)
    add_box(bm, 3, (46.0, 6.5, 1.1), (0, -42.0, 29.8), bevel=0.15)
    for sx in (-1, 1):
        # Twin bridge necks + angled Republic command pods (starboard tower hosts player's Bridge!)
        add_box(bm, 2, (5.2, 10.5, 14.5), (sx * 11.5, -46.0, 33.5), (0, sx * -10, 0), bevel=0.55)
        add_box(bm, 0, (12.4, 8.2, 4.6), (sx * 11.5, -45.5, 41.2), bevel=0.45)
        add_box(bm, 3, (12.8, 2.2, 0.9), (sx * 11.5, -45.5, 43.8), bevel=0.10)
        add_box(bm, 5, (8.8, 0.5, 1.4), (sx * 11.5, -41.4, 41.2), bevel=0.05) # panoramic lit bridge windows!
        # Dorsal sensor spire
        add_cyl(bm, 1, 0.48, 8.2, (sx * 11.5, -47.0, 47.6), segs=8, r2=0.16)
    # 8 GIGANTIC Blazing Cyan Stern Sublight Drive Bells (Y = -74..-86!)
    for ex, ez, er in [
        (-28.0, 12.5, 6.2), (-15.0, 14.5, 7.6), (15.0, 14.5, 7.6), (28.0, 12.5, 6.2),
        (-22.0, 6.5, 4.2),  (-8.0, 6.5, 4.8),   (8.0, 6.5, 4.8),   (22.0, 6.5, 4.2),
    ]:
        add_cyl(bm, 1, er * 1.15, 14.0, (ex, -76.0, ez), (90, 0, 0), segs=18, r2=er * 0.94)
        add_cyl(bm, 4, er * 0.86, 1.4, (ex, -83.4, ez), (90, 0, 0), segs=18)
        add_torus(bm, 2, er * 0.98, 0.55, (ex, -82.8, ez), (90, 0, 0), maj_segs=18, min_segs=6)

    finalize_mesh("VenatorDestroyerHull", bm, mats, uv_scale=0.024)
    render_preview("capital_venator_aaa.png", (132.0, 118.0, 74.0), (0, 2.0, 16.0), lens=32.0)
    export_glb(os.path.join(OUT_DIR, "ship_venator_destroyer.glb"))


def main():
    build_cr90_corvette()
    build_arquitens_cruiser()
    build_venator_destroyer()
    print("ALL_3_MASSIVE_CAPITAL_SHIPS_DONE")


if __name__ == "__main__":
    main()
