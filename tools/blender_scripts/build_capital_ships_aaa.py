"""
Star Wars: Wild Space — HOLLOW Ground-Resting Capital Ships with Open Starfighter Hangar Bays
& Monumental Multi-Deck Interiors!
Exports 3 AAA capital ships facing +Y in Blender (-> -Z forward in Godot), landing feet at Z = 0.0:
  1. ship_cr90_corvette.glb     (~96m long, 24x28x11.5m open aft hangar bay + 22x30x6.5m bridge/ops deck)
  2. ship_arquitens_cruiser.glb (~128m long, 26x32x12.0m open side+aft hangar bay + 22x30x6.5m bridge/ops deck)
  3. ship_venator_destroyer.glb (~185m long, 32x38x13.0m twin open side hangar bays + 22x30x6.5m bridge/ops deck)
Every ship includes a named rear/ground `BoardingRamp` object (hinged at Z=0.35, open flat/sloped at rot.x=0).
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


def _cap_mats():
    return [
        make_pbr_mat("CapHull",       "capital_hull_greeble",  metallic=0.52, roughness=0.46, use_emission_map=True, em_strength=1.5), # 0
        make_pbr_mat("CapDark",       "hull_gunmetal_ribbed",  metallic=0.76, roughness=0.42), # 1
        make_pbr_mat("CapSlate",      "hull_imperial_slate",   metallic=0.58, roughness=0.44), # 2
        make_pbr_mat("CapCrimson",    "hull_painted_crimson",  metallic=0.22, roughness=0.50), # 3
        make_pbr_mat("DriveCyan",     None, tint=(0.45, 0.90, 1.0, 1.0), emission=((0.28, 0.84, 1.0, 1.0), 8.2)), # 4
        make_pbr_mat("BridgeGlow",    None, tint=(1.0, 0.82, 0.42, 1.0), emission=((1.0, 0.72, 0.28, 1.0), 4.0)), # 5
        make_pbr_mat("TrimBrass",     None, tint=(0.78, 0.58, 0.30, 1.0), metallic=0.84, roughness=0.30), # 6
        make_pbr_mat("DeckGrating",   "cabin_grated_floor",    metallic=0.74, roughness=0.44), # 7
        make_pbr_mat("PaddedWall",    "cabin_padded_wall",     metallic=0.0,  roughness=0.88), # 8
        make_pbr_mat("ConsolePanel",  "cockpit_console_panel", metallic=0.56, roughness=0.36, use_emission_map=True, em_strength=2.6), # 9
        make_pbr_mat("TuftedLeather", "cabin_tufted_leather",  metallic=0.0,  roughness=0.52), # 10
        make_pbr_mat("GlowBacta",     None, tint=(0.14, 0.64, 0.54, 1.0), emission=((0.16, 0.86, 0.64, 1.0), 1.9)), # 11
        make_pbr_mat("ViewportGlass", None, tint=(0.16, 0.24, 0.32, 1.0), metallic=0.22, roughness=0.08, alpha=0.14, double_sided=True), # 12
    ]


def _make_capital_ramp(mats, width, length, hinge_loc):
    """Articulated giant ground BoardingRamp hinged at hinge_loc (open flat to Z=0.0 at rot.x=0)."""
    hinge = bpy.data.objects.new("BoardingRamp", None)
    bpy.context.scene.collection.objects.link(hinge)
    hinge.location = hinge_loc
    rbm = bmesh.new()
    slope_deg = math.degrees(math.atan2(hinge_loc[2], max(length, 1.0)))
    add_box(rbm, 7, (width, length, 0.22), (0, -length * 0.5, -hinge_loc[2] * 0.5), (slope_deg, 0, 0), bevel=0.03)
    for sx in (-1, 1):
        add_box(rbm, 1, (0.28, length, 0.52), (sx * (width * 0.5 + 0.12), -length * 0.5, -hinge_loc[2] * 0.5 + 0.24), (slope_deg, 0, 0), bevel=0.03)
        add_box(rbm, 5, (0.14, length * 0.85, 0.06), (sx * (width * 0.5 - 0.35), -length * 0.5, -hinge_loc[2] * 0.5 + 0.14), (slope_deg, 0, 0), bevel=0.01)
    finalize_mesh("BoardingRampMesh", rbm, mats, uv_scale=0.16, parent=hinge)
    return hinge


def _build_hollow_multi_deck(bm, mats, hangar_w, hangar_l, hangar_h, open_sides=False):
    """
    Shared monumental hollow multi-deck interior embedded cleanly inside EVERY capital ship:
      - Open Starfighter Hangar Bay: Y = -hangar_l .. 0 (Godot Z = 0 .. +hangar_l), floor top Z = 0.35
      - Grand Central Illuminated Ramp: Y = 0 .. +10, Z = 0.35 -> 4.60
      - Upper Operations & Panoramic Command Bridge: Y = +10 .. +40 (Godot Z = -40 .. -10), floor top Z = 4.60
    """
    hx = hangar_w * 0.5
    hy_aft = -hangar_l
    hy_mid = -hangar_l * 0.5

    # 1. Ground Landing Feet (flush at Z = 0.0!)
    for sx in (-1, 1):
        for sy in (hy_aft + 4.0, -3.0, 18.0, 34.0):
            add_box(bm, 1, (2.6, 3.6, 0.35), (sx * (hx + 2.5), sy, 0.175), bevel=0.04)

    # 2. OPEN STARFIGHTER HANGAR BAY (Floor top Z = 0.35)
    add_box(bm, 7, (hangar_w + 1.2, hangar_l + 2.0, 0.35), (0, hy_mid, 0.175), bevel=0.02)
    # Landing Pad Markings (center fighter box + glowing amber/cyan guidance strips!)
    add_box(bm, 5, (14.0, 0.28, 0.04), (0, hy_mid - 6.0, 0.36), bevel=0.0)
    add_box(bm, 5, (14.0, 0.28, 0.04), (0, hy_mid + 6.0, 0.36), bevel=0.0)
    for sx in (-7.0, 7.0):
        add_box(bm, 4, (0.28, 12.2, 0.04), (sx, hy_mid, 0.36), bevel=0.0)
    # Hangar ceiling slab & monumental gantry ribs
    add_box(bm, 2, (hangar_w + 2.0, hangar_l + 1.0, 0.8), (0, hy_mid, hangar_h + 0.4), bevel=0.06)
    n_ribs = 5
    for ri in range(n_ribs):
        ry = hy_aft + 3.0 + ri * ((hangar_l - 6.0) / max(1, n_ribs - 1))
        add_box(bm, 1, (hangar_w + 0.8, 0.9, 0.85), (0, ry, hangar_h - 0.35), bevel=0.04)
        add_box(bm, 5, (hangar_w * 0.65, 0.32, 0.16), (0, ry, hangar_h - 0.82), bevel=0.01)
    # Side walls (left OPEN on wide side-hangar ships like Arquitens/Venator with flanking pillars!)
    for sx in (-1, 1):
        if open_sides:
            # Wide open side hangar portals (22m wide clear opening!) framed by armored end pillars & cyan guide bars
            add_box(bm, 2, (1.6, 5.2, hangar_h), (sx * (hx + 0.6), hy_aft + 2.6, hangar_h * 0.5), bevel=0.08)
            add_box(bm, 2, (1.6, 5.2, hangar_h), (sx * (hx + 0.6), -2.6, hangar_h * 0.5), bevel=0.08)
            add_box(bm, 4, (0.18, hangar_l - 10.4, 0.22), (sx * (hx + 0.1), hy_mid, 0.9), bevel=0.01)
            add_box(bm, 4, (0.18, hangar_l - 10.4, 0.22), (sx * (hx + 0.1), hy_mid, hangar_h - 0.9), bevel=0.01)
        else:
            add_box(bm, 2, (1.6, hangar_l, hangar_h), (sx * (hx + 0.6), hy_mid, hangar_h * 0.5), bevel=0.08)
            add_box(bm, 3, (0.14, hangar_l - 2.0, 0.9), (sx * (hx - 0.25), hy_mid, 2.2), bevel=0.02)
            # Glowing recessed hangar sconces
            for ry in (hy_aft + 6.0, hy_mid, -6.0):
                add_box(bm, 5, (0.16, 1.4, 0.48), (sx * (hx - 0.22), ry, hangar_h * 0.55), bevel=0.01)
    # Aft Hangar Portal Frame (wide OPEN flight aperture + glowing cyan containment rail!)
    portal_w = min(max(18.0, hangar_w - 6.0), hangar_w - 4.4)
    pillar_w = max(2.2, (hangar_w - portal_w) * 0.5)
    for sx in (-1, 1):
        add_box(bm, 2, (pillar_w, 1.8, hangar_h), (sx * (hx - pillar_w * 0.5 + 0.2), hy_aft, hangar_h * 0.5), bevel=0.08)
    add_box(bm, 2, (hangar_w + 1.2, 1.8, 1.8), (0, hy_aft, hangar_h - 0.9), bevel=0.08)
    add_box(bm, 4, (portal_w, 0.18, 0.24), (0, hy_aft, hangar_h - 1.9), bevel=0.01)

    # Hangar Bay Ship Spawner Kiosk at Godot (-9.5, 0.35, +14.0) -> Blender (-9.5, -14.0)
    add_box(bm, 1, (1.5, 1.0, 1.85), (-9.5, -14.0, 1.27), bevel=0.04)
    add_box(bm, 4, (1.15, 0.16, 0.65), (-9.5, -13.48, 1.65), bevel=0.01)
    # Supply crates flanking Hangar Bay
    for sx in (-1, 1):
        add_box(bm, 1, (2.2, 1.4, 1.1), (sx * (hx - 2.6), -4.5, 0.90), bevel=0.05)

    # 3. GRAND CENTRAL ILLUMINATED RAMP (Y = 0..+10, Z = 0.35 -> 4.60, 5.6m wide!)
    ramp_len = math.sqrt(10.0 * 10.0 + 4.25 * 4.25)
    ramp_deg = math.degrees(math.atan2(4.25, 10.0))
    add_box(bm, 7, (5.8, ramp_len, 0.36), (0, 5.0, 2.30), (ramp_deg, 0, 0), bevel=0.03)
    for sx in (-2.95, 2.95):
        add_box(bm, 6, (0.18, ramp_len, 0.95), (sx, 5.0, 2.92), (ramp_deg, 0, 0), bevel=0.02)
        add_box(bm, 4, (0.10, ramp_len * 0.94, 0.08), (sx * 0.88, 5.0, 2.52), (ramp_deg, 0, 0), bevel=0.01)
    # Forward Hangar bulkhead flanking the grand ramp
    for sx in (-1, 1):
        side_w = (hangar_w - 6.0) * 0.5
        add_box(bm, 2, (side_w, 1.4, hangar_h), (sx * (3.0 + side_w * 0.5), 0.2, hangar_h * 0.5), bevel=0.06)
    add_box(bm, 2, (6.4, 1.4, hangar_h - 8.2), (0, 0.2, hangar_h - (hangar_h - 8.2) * 0.5), bevel=0.05)

    # 4. MONUMENTAL UPPER OPS DECK & PANORAMIC COMMAND BRIDGE (22m wide x 30m long x 6.5m tall!)
    # Floor top Z = 4.60, Y = +10.0 .. +40.0 (Godot Z = -40.0 .. -10.0)
    up_w, up_l, up_h, up_z = 22.0, 30.0, 6.5, 4.60
    add_box(bm, 7, (up_w + 1.0, up_l + 1.0, 0.50), (0, 25.0, up_z - 0.25), bevel=0.02)
    add_box(bm, 2, (up_w + 1.6, up_l + 1.6, 0.60), (0, 25.0, up_z + up_h + 0.30), bevel=0.06)
    for sx in (-1, 1):
        add_box(bm, 2, (0.9, up_l, up_h), (sx * (up_w * 0.5 + 0.45), 25.0, up_z + up_h * 0.5), bevel=0.06)
        add_box(bm, 3, (0.14, up_l - 2.0, 0.65), (sx * (up_w * 0.5 - 0.05), 25.0, up_z + 1.55), bevel=0.02)
        add_box(bm, 8, (0.18, 12.0, 3.2), (sx * (up_w * 0.5 - 0.08), 18.0, up_z + 3.0), bevel=0.03)
    for ry in (12.5, 19.0, 25.5, 32.0, 38.0):
        add_curved_arch_rib(bm, 1, up_w - 0.4, up_h - 0.5, 0.55, 0.45, ry, z_base=up_z, segs=12)
        add_box(bm, 5, (4.2, 0.28, 0.12), (0, ry, up_z + up_h - 0.28), bevel=0.01)
    # Recessed illuminated centerline walkway strips
    for sx in (-2.2, 2.2):
        add_box(bm, 4, (0.12, up_l - 2.0, 0.04), (sx, 25.0, up_z + 0.02), bevel=0.0)

    # Panoramic Sloped Forward Bridge Viewport (Y = +40.0 -> Godot Z = -40.0)
    add_box(bm, 2, (up_w + 1.0, 0.8, 1.55), (0, 40.2, up_z + 0.78), bevel=0.06)
    add_box(bm, 2, (up_w + 1.0, 0.8, 1.15), (0, 39.8, up_z + up_h - 0.55), bevel=0.06)
    for mx in (-9.6, -4.8, 0.0, 4.8, 9.6):
        add_box(bm, 1, (0.55, 0.70, 4.4), (mx, 40.0, up_z + 3.4), (-8, 0, 0), bevel=0.04)
    add_box(bm, 12, (up_w - 1.2, 0.08, 3.8), (0, 40.0, up_z + 3.4), (-8, 0, 0), bevel=0.0)

    # Captain's Command Dais & Helm Chair (Godot (0, 5.2, -36.5) -> Blender (0, 36.5))
    add_box(bm, 2, (5.8, 4.0, 0.36), (0, 36.5, up_z + 0.18), bevel=0.04)
    add_box(bm, 9, (4.8, 1.15, 1.18), (0, 38.4, up_z + 0.96), (-18, 0, 0), bevel=0.05)
    add_box(bm, 10, (1.05, 0.95, 0.42), (0, 36.6, up_z + 0.76), bevel=0.06)
    add_box(bm, 10, (1.05, 0.30, 1.38), (0, 36.15, up_z + 1.48), (-10, 0, 0), bevel=0.06)

    # Twin Recessed Crew Console Pits (X = ±6.5)
    for sx in (-1, 1):
        add_box(bm, 6, (0.10, 7.6, 0.90), (sx * 4.2, 34.5, up_z + 0.48), bevel=0.01)
        for cy in (31.8, 34.6, 37.2):
            add_box(bm, 9, (3.4, 0.95, 1.08), (sx * 6.8, cy, up_z + 0.56), (-16, sx * 12, 0), bevel=0.04)
            add_box(bm, 4, (2.4, 0.12, 0.48), (sx * 6.8, cy + 0.3, up_z + 1.24), (-12, sx * 12, 0), bevel=0.01)

    # Holoprojector War Table (Godot (0, 5.0, -31.0) -> Blender (0, 31.0))
    add_cyl(bm, 2, 2.3, 0.28, (0, 31.0, up_z + 0.14), segs=24)
    add_cyl(bm, 1, 1.85, 0.88, (0, 31.0, up_z + 0.70), segs=20)
    add_torus(bm, 6, 1.88, 0.10, (0, 31.0, up_z + 1.15), maj_segs=24, min_segs=6)
    add_cyl(bm, 4, 1.35, 0.10, (0, 31.0, up_z + 1.18), segs=20)
    add_sphere(bm, 4, 0.52, (0, 31.0, up_z + 2.18), segs=16, rings=10)
    add_torus(bm, 5, 1.05, 0.025, (0, 31.0, up_z + 2.18), (18, 12, 0), maj_segs=24, min_segs=6)
    add_torus(bm, 5, 1.42, 0.020, (0, 31.0, up_z + 2.18), (-22, 34, 0), maj_segs=24, min_segs=6)

    # Port Ops Wing: Medical Bacta Tank, Officer's Sabacc Lounge, Wardrobe Mirror, Port Turbolaser Console
    add_cyl(bm, 11, 0.82, 3.0, (-8.8, 16.5, up_z + 1.95), segs=18)
    add_torus(bm, 6, 0.94, 0.07, (-8.8, 16.5, up_z + 1.15), maj_segs=18, min_segs=6)
    add_torus(bm, 6, 0.94, 0.07, (-8.8, 16.5, up_z + 2.85), maj_segs=18, min_segs=6)
    add_cyl(bm, 2, 1.05, 0.16, (-8.6, 22.0, up_z + 0.88), segs=18)
    add_cyl(bm, 4, 0.42, 0.06, (-8.6, 22.0, up_z + 0.98), segs=14)
    add_box(bm, 10, (0.75, 2.8, 0.48), (-10.0, 22.0, up_z + 0.36), bevel=0.06)
    add_box(bm, 1, (1.35, 2.5, 2.95), (-9.8, 12.2, up_z + 1.50), bevel=0.05)
    add_box(bm, 4, (0.08, 1.85, 2.05), (-9.08, 12.2, up_z + 1.56), bevel=0.01)

    # Starboard Engineering Wing: Heavy Workbench & Towering Twin Cyan Hyperdrive Reactors!
    add_box(bm, 2, (1.8, 4.2, 0.20), (9.2, 16.5, up_z + 1.05), bevel=0.04)
    add_box(bm, 9, (0.24, 3.8, 1.75), (10.2, 16.5, up_z + 1.95), bevel=0.03)
    for ry_c in (21.5, 25.0):
        add_cyl(bm, 4, 1.15, 5.4, (9.0, ry_c, up_z + 2.9), segs=20)
        for rz in (0.9, 2.2, 3.5, 4.8):
            add_torus(bm, 1, 1.48, 0.15, (9.0, ry_c, up_z + rz), maj_segs=20, min_segs=6)

    # Twin Turbolaser Fire-Control Consoles overlooking central ramp landing (Y = +13.5, X = ±4.8)
    for sx in (-1, 1):
        add_box(bm, 9, (1.6, 2.6, 1.2), (sx * 4.8, 13.5, up_z + 0.72), bevel=0.05)
        add_box(bm, 5, (0.16, 1.8, 0.62), (sx * 5.2, 13.5, up_z + 1.58), bevel=0.02)


def build_cr90_corvette():
    clear_scene()
    mats = _cap_mats()
    bm = bmesh.new()
    _build_hollow_multi_deck(bm, mats, hangar_w=24.0, hangar_l=28.0, hangar_h=11.5, open_sides=False)

    # Iconic CR90 Hammerhead Command Prow (forward at Y = +40..+54!)
    add_box(bm, 0, (24.0, 11.0, 7.6), (0, 46.2, 8.2), bevel=0.9, taper_x=0.88)
    add_box(bm, 3, (24.6, 2.8, 0.9), (0, 46.5, 12.1), bevel=0.1)
    # Flush dorsal/ventral collar armor sealing prow seam (Y = +38..+44) and side deck seams
    add_box(bm, 0, (25.2, 6.2, 1.4), (0, 40.8, 11.8), bevel=0.25)
    add_box(bm, 2, (25.2, 6.2, 4.4), (0, 40.8, 2.3), bevel=0.25)
    # Flanking Corellian escape pod rings & dorsal radar dish
    for sx in (-1, 1):
        add_cyl(bm, 2, 4.6, 5.2, (sx * 16.0, 18.0, 7.8), (0, 90, 0), segs=16)
        add_torus(bm, 1, 4.7, 0.45, (sx * 18.2, 18.0, 7.8), (0, 90, 0), maj_segs=16, min_segs=6)
        # Exterior side hull armor ribs flush against hollow hangar & ops deck (zero seam gap!)
        add_box(bm, 0, (5.2, 64.0, 11.8), (sx * 14.4, 9.0, 6.1), bevel=0.6)
        add_box(bm, 2, (3.6, 62.0, 1.0), (sx * 12.4, 9.0, 11.9), bevel=0.15)
        add_box(bm, 3, (4.8, 10.0, 0.9), (sx * 14.4, 16.0, 12.3), bevel=0.1)
    # Flush dorsal roof slab over upper ops deck connecting port/starboard armor
    add_box(bm, 0, (26.0, 32.0, 0.8), (0, 25.0, 11.9), bevel=0.15)
    # Dorsal radar dish & turrets
    add_cyl(bm, 2, 3.6, 0.6, (0, 14.0, 13.6), (62, 0, 0), segs=16)
    for ex, ez in [(-14.5, 10.5), (-14.5, 5.2), (14.5, 10.5), (14.5, 5.2), (-9.0, 12.8), (9.0, 12.8), (0.0, 12.8)]:
        add_cyl(bm, 1, 2.1, 6.2, (ex, -31.0, ez), (90, 0, 0), segs=14)
        add_cyl(bm, 4, 1.6, 0.8, (ex, -34.2, ez), (90, 0, 0), segs=14)

    finalize_mesh("CR90CorvetteHull", bm, mats, uv_scale=0.05)
    _make_capital_ramp(mats, 6.4, 7.5, (0, -28.0, 0.35))
    render_preview("cap_cr90_ext.png", (62.0, -76.0, 26.0), (0, -6.0, 6.0), lens=28.0)
    render_preview("cap_cr90_hangar.png", (-6.5, -24.0, 4.2), (0, 32.0, 5.2), lens=20.0,
                   interior_lights=[((0, -12, 8.5), (0.8, 0.9, 1.0), 420.0, 2.5), ((0, 25, 9.0), (0.5, 0.85, 1.0), 380.0, 2.5)])
    export_glb(os.path.join(OUT_DIR, "ship_cr90_corvette.glb"))


def build_arquitens_cruiser():
    clear_scene()
    mats = _cap_mats()
    bm = bmesh.new()
    # Sealed armored port/starboard hangar walls (open wide Aft Portal only — zero see-through holes!)
    _build_hollow_multi_deck(bm, mats, hangar_w=26.0, hangar_l=32.0, hangar_h=12.0, open_sides=False)

    # Flush dorsal/ventral collar plates bridging center hangar/ops deck to outer sponsons & bow forks
    add_box(bm, 0, (34.0, 74.0, 1.0), (0, 6.0, 12.8), bevel=0.2)
    add_box(bm, 2, (34.0, 70.0, 0.34), (0, 6.0, 0.08), bevel=0.05)
    # Split-Bow Armored Forward Forks framing bridge viewport (Y = +40..+72!)
    for sx in (-1, 1):
        add_wedge(bm, 0, 12.6, 5.4, 34.0, 7.6, 3.8, (sx * 16.2, 56.0, 6.4), (0, 0, sx * 7), bevel=0.55)
        add_box(bm, 3, (2.2, 24.0, 0.55), (sx * 16.2, 54.0, 10.3), (0, 0, sx * 7), bevel=0.06)
        # Solid side sponson armor & structural bulkhead seals outboard of X=±14.0
        add_box(bm, 0, (14.0, 68.0, 11.4), (sx * 20.6, 4.0, 6.2), bevel=0.55)
        add_box(bm, 2, (12.0, 34.0, 6.2), (sx * 23.2, 18.0, 8.6), (0, 0, sx * -8), bevel=0.5)
        # 2 giant flanking stern ion drive nacelles framing the open aft hangar portal!
        add_cyl(bm, 1, 5.2, 16.0, (sx * 19.5, -28.0, 8.4), (90, 0, 0), segs=18)
        add_cyl(bm, 4, 4.1, 1.2, (sx * 19.5, -36.2, 8.4), (90, 0, 0), segs=18)
    # Recessed elevated dorsal command fin
    add_box(bm, 2, (16.0, 14.0, 6.8), (0, 18.0, 15.8), bevel=0.6)
    add_box(bm, 0, (22.0, 8.5, 4.2), (0, 18.0, 20.5), bevel=0.4)

    finalize_mesh("ArquitensCruiserHull", bm, mats, uv_scale=0.036)
    _make_capital_ramp(mats, 6.8, 7.5, (0, -32.0, 0.35))
    render_preview("cap_arquitens_ext.png", (76.0, -78.0, 32.0), (0, -2.0, 8.0), lens=26.0)
    render_preview("cap_arquitens_hangar.png", (-8.0, -28.0, 4.6), (0, 30.0, 5.2), lens=20.0,
                   interior_lights=[((0, -14, 9.0), (0.8, 0.9, 1.0), 420.0, 2.5), ((0, 25, 9.0), (0.5, 0.85, 1.0), 380.0, 2.5)])
    export_glb(os.path.join(OUT_DIR, "ship_arquitens_cruiser.glb"))


def build_venator_destroyer():
    clear_scene()
    mats = _cap_mats()
    bm = bmesh.new()
    # Sealed armored port/starboard hangar walls (no side holes into hollow wings or ground!)
    _build_hollow_multi_deck(bm, mats, hangar_w=32.0, hangar_l=38.0, hangar_h=13.0, open_sides=False)

    # Flush continuous dorsal roof & ventral belly bridging across the ENTIRE central deck width
    # so there is ZERO empty trench/void between the red dorsal deck and outer dagger wings!
    add_box(bm, 0, (66.0, 86.0, 1.6), (0, 5.0, 13.8), bevel=0.35)
    add_box(bm, 2, (58.0, 82.0, 0.36), (0, 4.0, 0.09), bevel=0.05)
    add_box(bm, 0, (44.0, 52.0, 1.8), (0, 62.0, 8.4), bevel=0.5, taper_x=0.58)
    add_box(bm, 3, (12.0, 102.0, 0.9), (0, 30.0, 15.1), bevel=0.12)

    # Colossal Republic Dagger-Wedge Flanking Hulls seated strictly outboard of X = ±17.2 (clear of hangar walls!)
    for sx in (-1, 1):
        # Solid structural side bulkhead fillers locking hangar wall (X=±16.6) seamlessly to dagger wings
        add_box(bm, 2, (14.0, 82.0, 13.4), (sx * 24.2, 4.0, 7.0), bevel=0.35)
        add_wedge(bm, 0, 24.0, 7.5, 138.0, 14.5, 5.2, (sx * 32.8, 22.0, 7.6), (0, 0, sx * 8), bevel=0.9)
        add_box(bm, 3, (9.5, 92.0, 0.9), (sx * 27.5, 20.0, 14.6), (0, 0, sx * 8), bevel=0.1)
        # Iconic Twin Command Bridge Towers!
        add_box(bm, 2, (6.0, 12.0, 16.0), (sx * 16.5, -24.0, 22.0), (0, sx * -10, 0), bevel=0.6)
        add_box(bm, 0, (14.0, 9.2, 5.2), (sx * 16.5, -23.5, 31.0), bevel=0.45)
        add_box(bm, 3, (14.4, 2.4, 1.0), (sx * 16.5, -23.5, 33.9), bevel=0.1)
        add_box(bm, 5, (10.0, 0.5, 1.5), (sx * 16.5, -18.8, 31.0), bevel=0.05)
        # Flanking Stern Sublight Drive Banks (clear of wide open aft hangar portal!)
        for ex_off, er in [(24.0, 6.2), (35.0, 5.0)]:
            add_cyl(bm, 1, er * 1.12, 16.0, (sx * ex_off, -34.0, 8.8), (90, 0, 0), segs=18)
            add_cyl(bm, 4, er * 0.85, 1.4, (sx * ex_off, -42.2, 8.8), (90, 0, 0), segs=18)

    finalize_mesh("VenatorDestroyerHull", bm, mats, uv_scale=0.025)
    _make_capital_ramp(mats, 7.6, 8.0, (0, -38.0, 0.35))
    render_preview("cap_venator_ext.png", (105.0, -96.0, 44.0), (0, -4.0, 10.0), lens=26.0)
    render_preview("cap_venator_top.png", (38.0, -52.0, 66.0), (0, 8.0, 10.0), lens=26.0)
    render_preview("cap_venator_hangar.png", (-10.0, -32.0, 5.0), (0, 30.0, 5.2), lens=20.0,
                   interior_lights=[((0, -16, 10.0), (0.8, 0.9, 1.0), 460.0, 2.5), ((0, 25, 9.0), (0.5, 0.85, 1.0), 400.0, 2.5)])
    export_glb(os.path.join(OUT_DIR, "ship_venator_destroyer.glb"))


def main():
    build_cr90_corvette()
    build_arquitens_cruiser()
    build_venator_destroyer()
    print("HOLLOW_CAPITAL_SHIPS_DONE")


if __name__ == "__main__":
    main()
