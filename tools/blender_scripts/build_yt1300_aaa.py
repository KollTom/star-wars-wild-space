"""
Star Wars: Wild Space — M6.2 AAA Walkable YT-1300 Freighter & concept_02 Interior Builder.
Builds assets/models/ships/ship_yt1300.glb matching concept_02 inside:
  - Perforated industrial steel deck grating (cabin_grated_floor)
  - Ribbed semicircular beveled structural arches + overhead copper/steel pipe bundles
  - Left foreground: Engineering Workbench + pegboard tool wall + Sozai CC0 wrenches! + retro amber CRT + 2 stools
  - Center-left: Curved diamond-tufted cognac leather booth + Corellian woven rug + pedestal Holo-Sabacc table + wireframe geometric holo
  - Forward-right: Pressurized cylindrical Bacta pod + ribs + oxygen canisters
  - Rear-right: Quilted Corellian thermal padded bulkhead wall + twin caged wire-grate doors + glowing cyan Hyperdrive Core
  - Rear-left: Crew Quarters beveled durasteel & brass Wardrobe Mirror alcove
  - Forward: Panoramic spider-web conservatory cockpit canopy (UNOBSTRUCTED view!) + contoured flight console + CockpitRadarScreen + dual pilot seats!
And AAA weathered Corellian exterior hull fitting cleanly on the Mos Vespera pad with articulated landing struts (bottom at Z=0.0) & animated BoardingRamp!
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

SCRIPT_DIR = r"c:\Users\Tom\Documents\Coding\Star Wars Wild Space\tools\blender_scripts"
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import (
    PROJECT_ROOT, SOZAI_DIR, clear_scene, make_pbr_mat,
    add_box, add_cyl, add_sphere, add_torus, add_curved_arch_rib,
    finalize_mesh, export_glb, render_preview,
)

OUT_PATH = os.path.join(PROJECT_ROOT, "assets", "models", "ships", "ship_yt1300.glb")


def import_sozai_wrench(glb_rel, loc, rot_deg, scale=1.0, mat_override=None):
    p = os.path.join(SOZAI_DIR, glb_rel)
    if not os.path.isfile(p):
        return None
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=p)
    added = [o for o in bpy.data.objects if o not in before]
    for o in added:
        if o.type == 'MESH':
            o.location = loc
            o.rotation_euler = tuple(math.radians(a) for a in rot_deg)
            o.scale = (scale, scale, scale)
            if mat_override is not None:
                o.data.materials.clear()
                o.data.materials.append(mat_override)
    return added


def build_yt1300_aaa():
    clear_scene()
    m_ivory    = make_pbr_mat("HullIvory",       "hull_plated_ivory",    metallic=0.22, roughness=0.56)
    m_slate    = make_pbr_mat("HullSlate",       "hull_imperial_slate",  metallic=0.52, roughness=0.46)
    m_gun      = make_pbr_mat("HullGunmetal",    "hull_gunmetal_ribbed", metallic=0.72, roughness=0.42)
    m_crimson  = make_pbr_mat("HullCrimson",     "hull_painted_crimson", metallic=0.20, roughness=0.52)
    m_copper   = make_pbr_mat("PipeCopper",      None, tint=(0.68, 0.36, 0.20, 1.0), metallic=0.84, roughness=0.36)
    m_brass    = make_pbr_mat("TrimBrass",       None, tint=(0.78, 0.58, 0.28, 1.0), metallic=0.82, roughness=0.32)
    m_grate    = make_pbr_mat("DeckGrating",     "cabin_grated_floor",   metallic=0.74, roughness=0.46)
    m_padded   = make_pbr_mat("PaddedBulkhead",  "cabin_padded_wall",    metallic=0.0,  roughness=0.88)
    m_leather  = make_pbr_mat("TuftedLeather",   "cabin_tufted_leather", metallic=0.0,  roughness=0.52)
    m_rug      = make_pbr_mat("CorellianRug",    "cabin_woven_rug",      metallic=0.0,  roughness=0.95)
    m_console  = make_pbr_mat("CockpitConsole",  "cockpit_console_panel",metallic=0.56, roughness=0.38, use_emission_map=True, em_strength=2.6)
    m_amber    = make_pbr_mat("GlowAmber",       None, tint=(1.0, 0.78, 0.36, 1.0), metallic=0.0, roughness=0.2, emission=((1.0, 0.68, 0.22, 1.0), 4.6))
    m_cyan     = make_pbr_mat("GlowCyan",        None, tint=(0.30, 0.88, 1.0, 1.0), metallic=0.0, roughness=0.2, emission=((0.24, 0.84, 1.0, 1.0), 5.2))
    m_bacta    = make_pbr_mat("GlowBacta",       None, tint=(0.14, 0.62, 0.52, 1.0), metallic=0.1, roughness=0.12, emission=((0.16, 0.86, 0.64, 1.0), 1.6))
    m_holo     = make_pbr_mat("GlowHoloAmber",   None, tint=(1.0, 0.74, 0.32, 1.0), metallic=0.0, roughness=0.1, emission=((1.0, 0.66, 0.22, 1.0), 2.8))
    m_dark_crt = make_pbr_mat("RadarPlaceholder",None, tint=(0.04, 0.14, 0.16, 1.0), metallic=0.1, roughness=0.2, emission=((0.14, 0.66, 0.74, 1.0), 1.4))

    mats = [
        m_ivory,    # 0
        m_slate,    # 1
        m_gun,      # 2
        m_crimson,  # 3
        m_copper,   # 4
        m_brass,    # 5
        m_grate,    # 6
        m_padded,   # 7
        m_leather,  # 8
        m_rug,      # 9
        m_console,  # 10
        m_amber,    # 11
        m_cyan,     # 12
        m_bacta,    # 13
        m_holo,     # 14
    ]

    bm = bmesh.new()

    # =========================================================================
    # A. EXTERIOR AAA CORELLIAN FREIGHTER HULL (fits cleanly on Mos Vespera pad!)
    # =========================================================================
    # 1. Articulated Hydraulic Landing Gear Struts (feet flush at Z = 0.0)
    for sx in (-1, 1):
        for sy in (-3.2, 2.9):
            add_box(bm, 2, (0.90, 1.18, 0.18), (sx * 3.75, sy, 0.09), bevel=0.04)
            add_box(bm, 1, (0.52, 0.74, 0.16), (sx * 3.75, sy, 0.24), bevel=0.03)
            add_cyl(bm, 5, 0.14, 0.68, (sx * 3.65, sy, 0.56), (0, sx * 12, 0), segs=10)
            add_cyl(bm, 2, 0.20, 0.34, (sx * 3.62, sy, 0.76), (0, sx * 12, 0), segs=10)

    # 2. Hollow Walkable Deck Floor Slab (Grated Deck top Z = 0.22)
    add_box(bm, 6, (7.8, 10.8, 0.22), (0, 0.0, 0.11), bevel=0.02)
    # Recessed dark solid center walkway seam strips & maintenance hatch
    for sx in (-1.35, 1.35):
        add_box(bm, 2, (0.18, 10.4, 0.04), (sx, 0.0, 0.22), bevel=0.01)
    add_cyl(bm, 1, 0.85, 0.05, (0.0, -2.0, 0.225), segs=16)
    add_torus(bm, 5, 0.82, 0.04, (0.0, -2.0, 0.24), maj_segs=20, min_segs=6)

    # 3. Sculpted Corellian Saucer-Disc Carapace Roof (cleanly OUTSIDE X=±3.95 so cabin stays 100% open!)
    add_cyl(bm, 0, 5.45, 0.42, (0, -0.1, 3.44), segs=24, r2=4.95)
    add_cyl(bm, 1, 4.10, 0.42, (0, -0.25, 3.84), segs=20, r2=3.55)
    add_cyl(bm, 2, 2.80, 0.22, (0, -0.35, 4.10), segs=16, r2=2.35)
    for sx in (-1, 1):
        # Inner sealed cabin walls + exterior chamfered Corellian saucer shoulder fairings (cleanly OUTSIDE |X|<=3.9!)
        add_box(bm, 1, (0.30, 10.4, 3.12), (sx * 3.92, 0.0, 1.76), bevel=0.03)
        add_box(bm, 0, (1.45, 9.2, 1.25), (sx * 4.55, 0.0, 2.86), (0, sx * 28, 0), bevel=0.18, taper_y=0.82)
        add_box(bm, 0, (2.25, 8.2, 1.56), (sx * 5.05, -0.2, 1.66), bevel=0.34, taper_x=0.72, taper_y=0.78, segs=2, smooth=True)
        add_box(bm, 3, (0.76, 5.8, 0.16), (sx * 5.05, -0.2, 2.48), bevel=0.03)
        add_box(bm, 2, (2.05, 7.2, 0.48), (sx * 4.82, -0.2, 0.64), (0, sx * 12, 0), bevel=0.14)
        # Beveled angled front shoulder fairings framing the panoramic canopy!
        add_box(bm, 0, (1.35, 1.85, 2.55), (sx * 4.25, 4.92, 1.92), (0, sx * 8, sx * -24), bevel=0.18, taper_y=0.72)
        # Heavy side thruster nacelles + docking ring collars + cyan vernier thrusters
        add_box(bm, 2, (0.98, 4.8, 1.18), (sx * 5.88, -1.1, 1.56), bevel=0.18, taper_x=0.82)
        add_cyl(bm, 1, 0.94, 0.56, (sx * 6.24, 1.25, 1.66), (0, 90, 0), segs=20)
        add_torus(bm, 5, 0.92, 0.09, (sx * 6.44, 1.25, 1.66), (0, 90, 0), maj_segs=20, min_segs=6)
        add_cyl(bm, 12, 0.48, 0.34, (sx * 5.88, -3.55, 1.56), (90, 0, 0), segs=16)
        add_torus(bm, 2, 0.54, 0.09, (sx * 5.88, -3.62, 1.56), (90, 0, 0), maj_segs=16, min_segs=6)
        # Swept stylized dorsal stabilizer fins & maintenance grates
        add_box(bm, 1, (0.34, 4.5, 1.22), (sx * 2.18, -1.65, 4.35), (0, sx * -14, 0), bevel=0.08, taper_y=0.70)
        add_box(bm, 3, (0.38, 3.2, 0.26), (sx * 2.25, -1.65, 4.55), (0, sx * -14, 0), bevel=0.03)
        for vy in (-2.4, 0.5, 2.5):
            add_box(bm, 2, (0.62, 0.92, 0.14), (sx * 2.85, vy, 3.72), bevel=0.02)

    # Dorsal Quad Turret Cupola & Sensor Dish
    add_cyl(bm, 2, 1.12, 0.42, (0, 0.5, 4.30), segs=16, r2=0.88)
    for tx in (-0.32, -0.11, 0.11, 0.32):
        add_cyl(bm, 5, 0.055, 1.65, (tx, 1.48, 4.38), (82, 0, 0), segs=8)
    add_cyl(bm, 1, 0.78, 0.16, (-2.35, 2.15, 4.24), (62, 0, -22), segs=16)
    add_cyl(bm, 5, 0.12, 0.45, (-2.35, 2.15, 4.02), segs=8)

    # Forward Twin Beveled Mandibles + Chin Laser Cannons + Docking Headlamps
    for sx in (-1, 1):
        add_box(bm, 0, (2.15, 3.85, 1.16), (sx * 2.18, 7.15, 0.92), (5, 0, sx * 7), bevel=0.16, taper_x=0.70, taper_y=0.78)
        add_box(bm, 3, (0.62, 2.95, 0.12), (sx * 2.18, 7.10, 1.50), (5, 0, sx * 7), bevel=0.02)
        add_box(bm, 2, (0.82, 1.25, 0.54), (sx * 2.18, 8.95, 0.76), (0, 0, sx * 7), bevel=0.06)
        add_box(bm, 11, (0.36, 0.12, 0.20), (sx * 2.18, 9.54, 0.78), bevel=0.01)
        add_cyl(bm, 5, 0.08, 1.55, (sx * 1.32, 8.35, 0.68), (90, 0, 0), segs=8, r2=0.05)
    add_box(bm, 2, (2.55, 2.35, 0.56), (0, 6.45, 0.54), (8, 0, 0), bevel=0.08)

    # Rear Bulkhead + Wide Sublight Hyperdrive Vent Grille
    add_box(bm, 1, (2.35, 0.36, 3.05), (-2.75, -5.35, 1.72), bevel=0.04)
    add_box(bm, 1, (2.35, 0.36, 3.05), ( 2.75, -5.35, 1.72), bevel=0.04)
    add_box(bm, 1, (3.4, 0.38, 0.65), (0, -5.35, 2.95), bevel=0.04)
    add_box(bm, 2, (8.4, 0.62, 1.22), (0, -5.72, 2.35), bevel=0.10)
    add_box(bm, 12, (7.6, 0.25, 0.56), (0, -6.00, 2.35), bevel=0.04)
    for gx in (-2.6, -1.3, 0.0, 1.3, 2.6):
        add_box(bm, 2, (0.14, 0.32, 0.68), (gx, -6.04, 2.35), bevel=0.02)
    add_box(bm, 11, (2.6, 0.16, 0.14), (0, -5.24, 2.58), bevel=0.01)

    # =========================================================================
    # B. AAA WALKABLE INTERIOR — CONCEPT_02 FIDELITY!
    # =========================================================================
    # 1. Arched Beveled Structural Cabin Ribs framing entire interior bay
    for ry in (-3.8, -1.6, 0.6, 2.8, 4.7):
        add_curved_arch_rib(bm, 2, 7.65, 2.92, 0.34, 0.28, ry, z_base=0.22, segs=12)

    # 2. Overhead Copper & Gunmetal Pipe Bundles + Slatted Ceiling Vents + Caged Amber Sconces!
    for px, pz, pr, pm in [(-0.85, 3.02, 0.055, 4), (-0.62, 3.06, 0.04, 2), (0.65, 3.04, 0.055, 4),
                           (0.88, 3.00, 0.042, 2), (2.95, 2.75, 0.06, 4), (3.12, 2.58, 0.045, 2),
                           (-3.12, 2.65, 0.05, 4), (-3.25, 2.48, 0.04, 2)]:
        add_cyl(bm, pm, pr, 9.6, (px, -0.1, pz), (90, 0, 0), segs=10)
    # Ceiling ventilation louver slats
    for vy in (-2.7, -0.5, 1.7):
        add_box(bm, 2, (1.65, 0.85, 0.10), (0.0, vy, 3.16), bevel=0.02)
        # Caged industrial ceiling light fixture
        add_box(bm, 2, (0.58, 0.28, 0.14), (0.0, vy, 3.08), bevel=0.02)
        add_box(bm, 11, (0.44, 0.18, 0.10), (0.0, vy, 3.03), bevel=0.01)
    # Wall bulkhead caged amber sconces along structural ribs
    for ry in (-3.6, -1.4, 0.8, 3.0):
        for sx in (-1, 1):
            add_box(bm, 2, (0.18, 0.26, 0.34), (sx * 3.56, ry, 2.15), bevel=0.02)
            add_box(bm, 11, (0.14, 0.18, 0.24), (sx * 3.48, ry, 2.15), bevel=0.01)

    # 3. Right Rear Bulkhead: Iconic Corellian Quilted Thermal Wall Padding (concept_02 right!)
    add_box(bm, 7, (0.24, 5.4, 2.65), (3.62, -1.9, 1.60), bevel=0.06)
    # Left Rear Bulkhead: Quilted padding + Wardrobe Mirror Alcove
    add_box(bm, 7, (0.24, 3.2, 2.45), (-3.62, -3.5, 1.50), bevel=0.05)

    # 4. Forward Right: Pressurized Cylindrical Bacta Healing Pod (concept_02 right mid!)
    bx, by = 2.68, 2.35
    add_cyl(bm, 1, 0.78, 0.34, (bx, by, 0.39), segs=18)
    add_cyl(bm, 1, 0.78, 0.38, (bx, by, 2.55), segs=18)
    add_cyl(bm, 13, 0.56, 1.92, (bx, by, 1.47), segs=20)
    for k in range(4):
        ang = math.radians(k * 90 + 45)
        add_cyl(bm, 2, 0.055, 2.15, (bx + math.cos(ang) * 0.66, by + math.sin(ang) * 0.66, 1.47), segs=8)
    add_torus(bm, 5, 0.64, 0.04, (bx, by, 0.92), maj_segs=18, min_segs=6)
    add_torus(bm, 5, 0.64, 0.04, (bx, by, 2.02), maj_segs=18, min_segs=6)
    # Side oxygen canisters beside bacta pod
    for ox, oy in [(3.32, 1.45), (3.32, 1.78)]:
        add_cyl(bm, 2, 0.13, 0.88, (ox, oy, 0.68), segs=10)
        add_cyl(bm, 5, 0.08, 0.12, (ox, oy, 1.15), segs=8)

    # 5. Right Rear: Caged Glowing Cyan Hyperdrive Reactor Bay (concept_02 far right!)
    hx, hy = 2.65, -2.25
    add_cyl(bm, 12, 0.58, 2.38, (hx, hy, 1.48), segs=16)
    for rz in (0.68, 1.22, 1.76, 2.32):
        add_torus(bm, 2, 0.74, 0.08, (hx, hy, rz), maj_segs=18, min_segs=6)
    # Twin industrial wire-grated sliding reactor cage doors enclosing core!
    for dy_off in (-0.95, 0.05):
        add_box(bm, 2, (0.08, 0.92, 2.45), (1.76, hy + dy_off, 1.48), bevel=0.02)
        for gx in range(-3, 4):
            add_box(bm, 2, (0.03, 0.03, 2.32), (1.76, hy + dy_off + gx * 0.12, 1.48), bevel=0.0)
        for gz in range(0, 7):
            add_box(bm, 2, (0.03, 0.86, 0.03), (1.76, hy + dy_off, 0.45 + gz * 0.34), bevel=0.0)
    # Copper coolant pipes running into reactor cage
    for pz in (0.9, 1.5, 2.1):
        add_cyl(bm, 4, 0.06, 1.3, (hx + 0.55, hy + 0.9, pz), (90, 0, 0), segs=8)

    # 6. Center-Left: Corellian Woven Rug + Curved Diamond-Tufted Leather Lounge + Pedestal Holo-Sabacc Table!
    add_box(bm, 9, (3.25, 2.75, 0.035), (-1.55, 0.85, 0.24), bevel=0.005)
    # Multi-segment curved semicircular tufted leather sofa (pushed clear of workbench stools & angled cleanly around table!)
    sx_c, sy_c = -1.55, 1.05
    for k in range(6):
        ang = math.radians(102 + k * 25)
        rx = sx_c + math.cos(ang) * 1.68
        ry = sy_c + math.sin(ang) * 1.68
        yaw = math.degrees(ang) - 90.0
        add_box(bm, 8, (0.72, 0.68, 0.44), (rx, ry, 0.50), (0, 0, yaw), bevel=0.08, smooth=True)
        add_box(bm, 8, (0.72, 0.22, 0.66), (rx + math.cos(ang) * 0.26, ry + math.sin(ang) * 0.26, 0.94), (-10, 0, yaw), bevel=0.07, smooth=True)
        add_box(bm, 2, (0.70, 0.60, 0.22), (rx, ry, 0.32), (0, 0, yaw), bevel=0.02)
    # Pedestal Holo-Sabacc table with brushed steel rim, dark inlays & wireframe amber polyhedron!
    tx_c, ty_c = -1.50, 1.05
    add_cyl(bm, 1, 0.30, 0.74, (tx_c, ty_c, 0.60), segs=16)
    add_cyl(bm, 1, 0.86, 0.14, (tx_c, ty_c, 1.00), segs=22)
    add_torus(bm, 5, 0.84, 0.055, (tx_c, ty_c, 1.04), maj_segs=24, min_segs=6)
    add_cyl(bm, 12, 0.32, 0.05, (tx_c, ty_c, 1.08), segs=16)
    # Refined translucent thin amber wireframe holo projection (concept_02 subtlety!)
    m_holo_soft = make_pbr_mat("GlowHoloSoft", None, tint=(1.0, 0.72, 0.28, 1.0), metallic=0.0, roughness=0.1, emission=((1.0, 0.64, 0.20, 1.0), 2.8))
    add_torus(bm, 14, 0.34, 0.008, (tx_c, ty_c, 1.46), (22, 18, 0), maj_segs=20, min_segs=5)
    add_torus(bm, 14, 0.34, 0.008, (tx_c, ty_c, 1.46), (-55, 42, 0), maj_segs=20, min_segs=5)
    add_torus(bm, 14, 0.24, 0.007, (tx_c, ty_c, 1.46), (78, 12, 0), maj_segs=18, min_segs=5)
    add_sphere(bm, 14, 0.05, (tx_c, ty_c, 1.46), segs=10, rings=8)

    # 7. Left Foreground: Engineering Workbench + Pegboard Tool Wall + Retro Amber CRT (using console schematic!) + 2 Stools
    wx, wy = -2.92, -2.05
    add_box(bm, 1, (1.14, 2.20, 0.12), (wx, wy, 1.04), bevel=0.03)
    for ly in (-0.98, 0.98):
        add_box(bm, 2, (0.94, 0.12, 0.80), (wx, wy + ly, 0.62), bevel=0.02)
    add_box(bm, 2, (0.10, 2.20, 1.15), (wx - 0.54, wy, 1.65), bevel=0.02)
    add_box(bm, 1, (0.46, 0.54, 0.42), (wx - 0.16, wy + 0.62, 1.32), (0, 0, -20), bevel=0.04)
    # Retro CRT diagnostic screen uses detailed waveform cockpit_console_panel (NOT blank white!)
    add_box(bm, 10, (0.04, 0.42, 0.30), (wx + 0.08, wy + 0.54, 1.33), (0, 0, -20), bevel=0.01)
    add_cyl(bm, 5, 0.032, 0.30, (wx + 0.14, wy - 0.25, 1.14), (72, 0, 24), segs=10)
    add_torus(bm, 4, 0.18, 0.022, (wx + 0.12, wy - 0.72, 1.12), maj_segs=14, min_segs=6)
    for sy_s in (wy - 0.50, wy + 0.32):
        add_box(bm, 1, (0.38, 0.38, 0.07), (wx + 0.86, sy_s, 0.74), bevel=0.02)
        for lx in (-0.14, 0.14):
            for ly in (-0.14, 0.14):
                add_cyl(bm, 2, 0.024, 0.54, (wx + 0.86 + lx, sy_s + ly, 0.48), (0, 0, 0), segs=6)

    # 8. Rear-Left Crew Quarters Wardrobe Mirror Alcove (replaces procedural box!)
    add_box(bm, 2, (0.28, 1.18, 1.92), (-3.42, -3.55, 1.18), bevel=0.03)
    add_box(bm, 5, (0.08, 1.02, 1.62), (-3.28, -3.55, 1.22), bevel=0.01)
    add_box(bm, 12, (0.05, 0.86, 1.44), (-3.24, -3.55, 1.22), bevel=0.01)
    add_box(bm, 11, (0.14, 0.86, 0.08), (-3.26, -3.55, 2.12), bevel=0.01)

    # 9. FORWARD PANORAMIC SPIDER-WEB CONSERVATORY CANOPY (concept_02 centerpiece!)
    # Completely unobstructed glass openings looking straight out over planet or space!
    add_box(bm, 2, (7.8, 0.54, 0.88), (0, 5.42, 0.66), bevel=0.06)
    # Sleek forward-angled armored cockpit brow visor (~22° slope instead of flat lintel bar!)
    add_box(bm, 2, (7.9, 0.92, 0.46), (0, 5.42, 3.16), (22, 0, 0), bevel=0.10, taper_y=0.78)
    add_box(bm, 3, (5.2, 0.24, 0.12), (0, 5.38, 3.42), (22, 0, 0), bevel=0.02)
    # Curved radial spider-web canopy mullions framing view
    for sx in (-1, 1):
        add_box(bm, 2, (0.24, 0.28, 2.28), (sx * 3.52, 5.40, 2.02), (0, sx * -10, 0), bevel=0.03)
        add_box(bm, 2, (0.14, 0.16, 2.22), (sx * 1.95, 5.46, 2.02), (0, sx * -16, 0), bevel=0.02)
        add_box(bm, 2, (0.11, 0.14, 2.18), (sx * 0.86, 5.52, 2.04), (0, sx * -20, 0), bevel=0.02)
    # Horizontal curved transom ring bar
    add_curved_arch_rib(bm, 2, 7.2, 1.92, 0.14, 0.11, 5.48, z_base=0.95, segs=12)
    add_curved_arch_rib(bm, 2, 5.0, 1.25, 0.10, 0.08, 5.52, z_base=0.98, segs=10)

    # Contoured Cockpit Flight Console + Dual High-Back Leather Pilot Seats
    add_box(bm, 10, (4.4, 1.05, 0.84), (0.0, 4.82, 0.64), bevel=0.06)
    add_box(bm, 10, (3.8, 0.52, 0.30), (0.0, 4.72, 1.12), (24, 0, 0), bevel=0.03)
    for sx in (-0.92, 0.92):
        # Sculpted leather pilot & copilot seats
        add_box(bm, 8, (0.68, 0.68, 0.42), (sx, 3.88, 0.46), bevel=0.07)
        add_box(bm, 8, (0.64, 0.18, 0.98), (sx, 3.55, 1.02), (-10, 0, 0), bevel=0.06)
        add_box(bm, 2, (0.28, 0.28, 0.24), (sx, 3.88, 0.28), bevel=0.02)
        # Dual flight yoke arms
        add_cyl(bm, 2, 0.03, 0.36, (sx, 4.35, 1.02), (0, 0, 0), segs=8)
        add_box(bm, 2, (0.34, 0.06, 0.12), (sx, 4.32, 1.20), bevel=0.015)

    finalize_mesh("FrontierFreighterHull", bm, mats, uv_scale=0.34)

    # Separate named CockpitRadarScreen quad right on center pilot console (receives live SubViewportTexture!)
    rbm = bmesh.new()
    v0 = rbm.verts.new((-0.24, 4.46, 0.96))
    v1 = rbm.verts.new(( 0.24, 4.46, 0.96))
    v2 = rbm.verts.new(( 0.24, 4.62, 1.32))
    v3 = rbm.verts.new((-0.24, 4.62, 1.32))
    f = rbm.faces.new((v0, v1, v2, v3))
    uv_l = rbm.loops.layers.uv.verify()
    f.loops[0][uv_l].uv = (0, 0)
    f.loops[1][uv_l].uv = (1, 0)
    f.loops[2][uv_l].uv = (1, 1)
    f.loops[3][uv_l].uv = (0, 1)
    finalize_mesh("CockpitRadarScreen", rbm, [m_dark_crt], box_uv=False)

    # Integrate edited Sozai CC0 wrenches onto the workbench & pegboard!
    import_sozai_wrench("combination_wrench/combination_wrench_1k.glb", (wx + 0.08, wy + 0.10, 1.12), (0, 0, 38), scale=1.15)
    import_sozai_wrench("adjustable_wrench/adjustable_wrench_1k.glb",   (wx - 0.48, wy - 0.25, 1.72), (90, 0, 12), scale=1.15)

    # Animated Rear BoardingRamp pivot (kept separate for SixDofShip ramp animation!)
    ramp_pivot = bpy.data.objects.new("BoardingRamp", None)
    bpy.context.scene.collection.objects.link(ramp_pivot)
    ramp_pivot.location = (0.0, -5.4, 0.22)
    abm = bmesh.new()
    add_box(abm, 2, (3.1, 3.2, 0.16), (0.0, -1.56, -0.10), (-3.5, 0, 0), bevel=0.03)
    add_box(abm, 6, (2.7, 2.9, 0.04), (0.0, -1.56, -0.01), (-3.5, 0, 0), bevel=0.005)
    for sx in (-1, 1):
        add_box(abm, 5, (0.14, 3.05, 0.20), (sx * 1.48, -1.52, 0.06), (-3.5, 0, 0), bevel=0.02)
    finalize_mesh("BoardingRampMesh", abm, mats, uv_scale=0.38, parent=ramp_pivot)

    # Render interior (matching concept_02 camera!) + exterior beauty shot for inspection
    render_preview("yt1300_interior_concept02.png", (-0.15, -3.95, 1.78), (-0.45, 3.2, 1.25), lens=20.0,
                   world_bg=(0.01, 0.015, 0.03),
                   interior_lights=[
                       ((0.0, 1.8, 2.7), (1.0, 0.78, 0.46), 110.0, 0.8),
                       ((-2.2, -1.6, 2.2), (1.0, 0.74, 0.36), 95.0, 0.7),
                       ((2.3, -2.0, 1.8), (0.28, 0.86, 1.0), 120.0, 0.7),
                       ((2.4, 2.1, 1.8), (0.26, 0.92, 0.66), 80.0, 0.6),
                       ((-1.5, 1.0, 1.8), (1.0, 0.72, 0.30), 85.0, 0.5),
                   ])
    render_preview("yt1300_exterior_aaa.png", (15.5, 14.5, 7.2), (0.0, 0.8, 1.8), lens=32.0)
    export_glb(OUT_PATH)


if __name__ == "__main__":
    build_yt1300_aaa()
