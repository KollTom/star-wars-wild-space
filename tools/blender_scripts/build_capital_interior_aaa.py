"""
Star Wars: Wild Space — AAA Capital Ship Command Bridge & Operations Interior!
Exports assets/models/ships/ship_interior_capital.glb (~14m wide x 24m long x 4.8m tall, floor Z = 0.0).
Facing +Y in Blender -> -Z forward in Godot!
Sections:
  - Forward Command Bridge (Y = +4..+11.5 -> Godot Z = -11.5..-4.0): panoramic viewport, twin crew pits, Captain's chair, Holoprojector war table
  - Central Tactical Ops (Y = -3..+4 -> Godot Z = -4.0..+3.0): grated catwalk, cable trenches, twin Turbolaser fire-control consoles
  - Port Operations Wing (X = -6.8..-3.8): Medical Bacta Tank, Officer's Sabacc Lounge, Armory Wardrobe Locker
  - Starboard Engineering Wing (X = +3.8..+6.8): Heavy Fabrication Workbench, Towering Cyan Hyperdrive Reactor Core, crates
  - Aft Shuttle Airlock & Lift Bay (Y = -11.5..-4 -> Godot Z = +4.0..+11.5): blast door, hazard striping, boarding lift console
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
    add_box, add_cyl, add_sphere, add_torus, add_curved_arch_rib,
    finalize_mesh, export_glb, render_preview,
)

OUT_PATH = os.path.join(PROJECT_ROOT, "assets", "models", "ships", "ship_interior_capital.glb")


def build_capital_interior():
    clear_scene()
    m_cap     = make_pbr_mat("CapHull",        "capital_hull_greeble",  metallic=0.52, roughness=0.46, use_emission_map=True, em_strength=1.4) # 0
    m_grate   = make_pbr_mat("DeckGrating",    "cabin_grated_floor",    metallic=0.74, roughness=0.44) # 1
    m_slate   = make_pbr_mat("BulkheadSlate",  "hull_imperial_slate",   metallic=0.58, roughness=0.44) # 2
    m_gun     = make_pbr_mat("GunmetalRib",    "hull_gunmetal_ribbed",  metallic=0.76, roughness=0.38) # 3
    m_ivory   = make_pbr_mat("IvoryTrim",      "hull_plated_ivory",     metallic=0.22, roughness=0.54) # 4
    m_crimson = make_pbr_mat("CrimsonStripe",  "hull_painted_crimson",  metallic=0.20, roughness=0.48) # 5
    m_padded  = make_pbr_mat("PaddedWall",     "cabin_padded_wall",     metallic=0.0,  roughness=0.88) # 6
    m_leather = make_pbr_mat("TuftedLeather",  "cabin_tufted_leather",  metallic=0.0,  roughness=0.50) # 7
    m_rug     = make_pbr_mat("LoungeRug",      "cabin_woven_rug",       metallic=0.0,  roughness=0.94) # 8
    m_console = make_pbr_mat("BridgeConsole",  "cockpit_console_panel", metallic=0.56, roughness=0.36, use_emission_map=True, em_strength=2.8) # 9
    m_brass   = make_pbr_mat("TrimBrass",      None, tint=(0.78, 0.58, 0.28, 1.0), metallic=0.84, roughness=0.30) # 10
    m_copper  = make_pbr_mat("PipeCopper",     None, tint=(0.68, 0.36, 0.20, 1.0), metallic=0.84, roughness=0.36) # 11
    m_cyan    = make_pbr_mat("GlowCyan",       None, tint=(0.30, 0.88, 1.0, 1.0), emission=((0.24, 0.84, 1.0, 1.0), 5.6)) # 12
    m_amber   = make_pbr_mat("GlowAmber",      None, tint=(1.0, 0.74, 0.30, 1.0), emission=((1.0, 0.64, 0.20, 1.0), 4.6)) # 13
    m_bacta   = make_pbr_mat("GlowBacta",      None, tint=(0.14, 0.64, 0.54, 1.0), metallic=0.08, roughness=0.14, emission=((0.16, 0.86, 0.64, 1.0), 1.8)) # 14
    m_glass   = make_pbr_mat("ViewportGlass",  None, tint=(0.16, 0.24, 0.32, 1.0), metallic=0.25, roughness=0.08, alpha=0.16, double_sided=True) # 15

    mats = [
        m_cap, m_grate, m_slate, m_gun, m_ivory, m_crimson,
        m_padded, m_leather, m_rug, m_console, m_brass, m_copper,
        m_cyan, m_amber, m_bacta, m_glass,
    ]
    bm = bmesh.new()

    # =========================================================================
    # 1. MAIN DECK, STRUCTURAL SHELL & MONUMENTAL ARCHED RIBS
    # =========================================================================
    add_box(bm, 1, (14.4, 24.4, 0.36), (0, 0.0, -0.18), bevel=0.02)
    # Recessed illuminated centerline walkway strips & brass edge rails
    for sx in (-1.65, 1.65):
        add_box(bm, 3, (0.22, 22.8, 0.04), (sx, 0.0, 0.02), bevel=0.01)
        add_box(bm, 12, (0.06, 22.2, 0.02), (sx * 0.92, 0.0, 0.03), bevel=0.0)
    # Outer armored hull walls (X = ±7.0)
    for sx in (-1, 1):
        add_box(bm, 2, (0.48, 24.2, 4.9), (sx * 7.05, 0.0, 2.45), bevel=0.06)
        add_box(bm, 5, (0.08, 22.6, 0.42), (sx * 6.76, 0.0, 1.18), bevel=0.02)
        add_box(bm, 6, (0.14, 9.6, 2.4), (sx * 6.76, -1.2, 2.65), bevel=0.04)
    # Ceiling armored deck + spine skylight ribs (open feel with height 4.8m!)
    add_box(bm, 2, (14.4, 24.2, 0.42), (0, 0.0, 4.86), bevel=0.05)
    for ry in (-10.2, -7.2, -4.0, -0.8, 2.4, 5.6, 8.6):
        add_curved_arch_rib(bm, 3, 13.8, 4.35, 0.44, 0.38, ry, z_base=0.15, segs=12)
        # Caged ceiling light strips
        add_box(bm, 3, (2.4, 0.38, 0.16), (0, ry, 4.56), bevel=0.02)
        add_box(bm, 13, (2.0, 0.20, 0.08), (0, ry, 4.49), bevel=0.01)
    # Overhead copper & durasteel engineering conduit runs
    for px, pz, pr, pm in [(-2.4, 4.36, 0.08, 11), (-2.1, 4.40, 0.06, 3), (2.4, 4.36, 0.08, 11), (2.1, 4.40, 0.06, 3),
                           (-5.4, 3.85, 0.09, 11), (5.4, 3.85, 0.09, 11)]:
        add_cyl(bm, pm, pr, 23.0, (px, 0.0, pz), (90, 0, 0), segs=10)
    # Wall sconces
    for ry in (-8.5, -5.2, -2.0, 1.2, 4.4, 7.6):
        for sx in (-1, 1):
            add_box(bm, 3, (0.22, 0.32, 0.48), (sx * 6.66, ry, 2.65), bevel=0.02)
            add_box(bm, 13, (0.14, 0.22, 0.34), (sx * 6.56, ry, 2.65), bevel=0.01)

    # =========================================================================
    # 2. FORWARD COMMAND BRIDGE (Y = +4.0 .. +11.6 -> Godot Z = -11.6 .. -4.0)
    # =========================================================================
    # Panoramic sloped forward window wall with armored mullions (Y = +11.6)
    add_box(bm, 2, (14.2, 0.55, 1.38), (0, 11.75, 0.68), bevel=0.06)  # Lower parapet
    add_box(bm, 2, (14.2, 0.55, 0.92), (0, 11.45, 4.32), bevel=0.06)  # Upper header
    for mx in (-6.5, -3.4, 0.0, 3.4, 6.5):
        add_box(bm, 3, (0.42, 0.52, 3.35), (mx, 11.65, 2.55), (-8, 0, 0), bevel=0.04)
    # Thin subtle translucent glass pane so planet/stars stay crystal clear!
    add_box(bm, 15, (13.4, 0.06, 2.75), (0, 11.65, 2.60), (-8, 0, 0), bevel=0.0)

    # Elevated Captain's Command Dais (Y = +8.8..+10.5 -> Godot Z = -10.5..-8.8)
    add_box(bm, 2, (4.2, 2.8, 0.28), (0, 9.2, 0.14), bevel=0.04)
    add_box(bm, 10, (4.3, 0.08, 0.06), (0, 7.82, 0.30), bevel=0.01)
    # Captain's Pilot Helm Console + Armored Swivel Chair (facing +Y forward!)
    add_box(bm, 9, (3.6, 0.92, 1.05), (0, 10.65, 0.88), (-18, 0, 0), bevel=0.05)
    add_box(bm, 12, (2.8, 0.14, 0.08), (0, 10.45, 1.38), bevel=0.01)
    add_box(bm, 7, (0.86, 0.82, 0.34), (0, 9.35, 0.68), bevel=0.06)
    add_box(bm, 7, (0.86, 0.26, 1.18), (0, 8.95, 1.28), (-10, 0, 0), bevel=0.06)
    add_cyl(bm, 3, 0.22, 0.36, (0, 9.35, 0.42), segs=12)

    # Twin Recessed Crew Console Pits (left & right of bridge!)
    for sx in (-1, 1):
        add_box(bm, 2, (3.6, 4.2, 0.12), (sx * 4.5, 8.8, 0.06), bevel=0.02)
        add_box(bm, 10, (0.08, 4.2, 0.82), (sx * 2.75, 8.8, 0.45), bevel=0.01)
        for cy in (7.4, 9.0, 10.4):
            add_box(bm, 9, (2.6, 0.82, 0.96), (sx * 4.85, cy, 0.62), (-16, sx * 12, 0), bevel=0.04)
            add_box(bm, 12, (1.8, 0.10, 0.38), (sx * 4.85, cy + 0.25, 1.22), (-12, sx * 12, 0), bevel=0.01)

    # Central Holoprojector War Table (Y = +5.8 -> Godot Z = -5.8!)
    wx_t, wy_t = 0.0, 5.8
    add_cyl(bm, 2, 1.65, 0.22, (wx_t, wy_t, 0.11), segs=24)
    add_cyl(bm, 3, 1.32, 0.72, (wx_t, wy_t, 0.54), segs=20)
    add_torus(bm, 10, 1.34, 0.08, (wx_t, wy_t, 0.92), maj_segs=24, min_segs=6)
    add_cyl(bm, 12, 0.96, 0.08, (wx_t, wy_t, 0.94), segs=20)
    # Glowing wireframe tactical planet & fleet rings hovering above table!
    add_sphere(bm, 12, 0.34, (wx_t, wy_t, 1.65), segs=16, rings=10)
    add_torus(bm, 13, 0.68, 0.018, (wx_t, wy_t, 1.65), (18, 12, 0), maj_segs=24, min_segs=6)
    add_torus(bm, 13, 0.92, 0.014, (wx_t, wy_t, 1.65), (-22, 34, 0), maj_segs=24, min_segs=6)

    # =========================================================================
    # 3. CENTRAL TACTICAL OPS & TURBOLASER CONSOLES (Y = -3..+4 -> Godot Z = -4..+3)
    # =========================================================================
    for sx in (-1, 1):
        # Turbolaser Fire-Control Consoles at Godot (±3.4, 0.2, -0.8) -> Blender (±3.4, +0.8)
        add_box(bm, 9, (1.45, 2.35, 1.12), (sx * 3.4, 0.8, 0.68), (0, sx * -14, 0), bevel=0.05)
        add_box(bm, 5, (1.52, 2.42, 0.14), (sx * 3.4, 0.8, 0.14), bevel=0.02)
        add_box(bm, 13, (0.12, 1.65, 0.56), (sx * 3.72, 0.8, 1.48), (0, sx * -14, 0), bevel=0.02)

    # =========================================================================
    # 4. PORT OPERATIONS WING (X = -6.5 .. -3.8): Bacta, Sabacc Lounge, Wardrobe
    # =========================================================================
    # Medical Bacta Tank at Godot (-5.2, 0.2, 1.8) -> Blender (-5.2, -1.8)
    bx, by = -5.2, -1.8
    add_cyl(bm, 2, 0.92, 0.42, (bx, by, 0.21), segs=18)
    add_cyl(bm, 2, 0.92, 0.44, (bx, by, 3.02), segs=18)
    add_cyl(bm, 14, 0.68, 2.48, (bx, by, 1.62), segs=20)
    for k in range(4):
        ang = math.radians(k * 90 + 45)
        add_cyl(bm, 3, 0.065, 2.68, (bx + math.cos(ang) * 0.78, by + math.sin(ang) * 0.78, 1.62), segs=8)
    add_torus(bm, 10, 0.76, 0.045, (bx, by, 0.95), maj_segs=18, min_segs=6)
    add_torus(bm, 10, 0.76, 0.045, (bx, by, 2.25), maj_segs=18, min_segs=6)

    # Officer's Holo-Sabacc Lounge at Godot (-5.0, 0.2, -2.0) -> Blender (-5.0, +2.0)
    lx, ly = -5.0, 2.0
    add_box(bm, 8, (3.0, 2.8, 0.03), (lx, ly, 0.02), bevel=0.0)
    add_cyl(bm, 2, 0.28, 0.72, (lx, ly, 0.36), segs=16)
    add_cyl(bm, 2, 0.84, 0.14, (lx, ly, 0.76), segs=20)
    add_torus(bm, 10, 0.82, 0.05, (lx, ly, 0.80), maj_segs=20, min_segs=6)
    add_cyl(bm, 12, 0.30, 0.05, (lx, ly, 0.84), segs=16)
    add_box(bm, 7, (0.68, 2.0, 0.44), (lx - 1.15, ly, 0.34), bevel=0.06)
    add_box(bm, 7, (0.22, 2.0, 0.68), (lx - 1.48, ly, 0.78), bevel=0.05)

    # Armory Wardrobe Mirror Locker at Godot (-5.4, 0.2, 4.6) -> Blender (-5.4, -4.6)
    add_box(bm, 3, (1.15, 2.15, 2.45), (-5.95, -4.6, 1.24), bevel=0.05)
    add_box(bm, 10, (0.08, 1.85, 2.12), (-5.35, -4.6, 1.26), bevel=0.02)
    add_box(bm, 12, (0.06, 1.45, 1.65), (-5.32, -4.6, 1.28), bevel=0.01)

    # =========================================================================
    # 5. STARBOARD ENGINEERING WING (X = +3.8 .. +6.5): Workbench & Hyperdrive Reactor
    # =========================================================================
    # Heavy Fabrication Workbench at Godot (+5.2, 0.2, 1.8) -> Blender (+5.2, -1.8)
    add_box(bm, 2, (1.35, 3.0, 0.14), (5.55, -1.8, 0.96), bevel=0.03)
    for wy_o in (-3.05, -0.55):
        add_box(bm, 3, (1.15, 0.16, 0.86), (5.55, wy_o, 0.44), bevel=0.02)
    add_box(bm, 9, (0.18, 2.8, 1.45), (6.32, -1.8, 1.72), bevel=0.03)
    add_box(bm, 13, (0.12, 1.4, 0.56), (6.24, -1.8, 1.85), bevel=0.02)

    # Towering Glowing Cyan Hyperdrive Reactor Core at Godot (+5.2, 0.2, -2.2) -> Blender (+5.2, +2.2)
    rx_c, ry_c = 5.45, 2.2
    add_cyl(bm, 12, 0.92, 4.1, (rx_c, ry_c, 2.15), segs=20)
    for rz in (0.65, 1.45, 2.25, 3.05, 3.85):
        add_torus(bm, 3, 1.18, 0.12, (rx_c, ry_c, rz), maj_segs=20, min_segs=6)
    for k in range(4):
        ang = math.radians(k * 90 + 45)
        add_cyl(bm, 11, 0.10, 4.3, (rx_c + math.cos(ang) * 1.24, ry_c + math.sin(ang) * 1.24, 2.15), segs=8)

    # =========================================================================
    # 6. AFT SHUTTLE AIRLOCK & HANGAR LIFT BAY (Y = -11.5..-4.0 -> Godot Z = +4.0..+11.5)
    # =========================================================================
    # Massive armored blast door at Y = -11.5 (Godot Z = +11.5)
    add_box(bm, 2, (14.2, 0.65, 4.9), (0, -11.85, 2.45), bevel=0.06)
    add_box(bm, 3, (5.8, 0.35, 3.8), (0, -11.35, 1.95), bevel=0.06)
    add_box(bm, 5, (0.28, 0.40, 3.4), (0, -11.25, 1.92), bevel=0.02)
    # Hazard boarding pad markings & Shuttle Lift Console at Godot (0, 0.2, 9.4) -> Blender (0, -9.4)
    add_box(bm, 10, (5.4, 0.18, 0.03), (0, -8.2, 0.02), bevel=0.0)
    add_box(bm, 10, (5.4, 0.18, 0.03), (0, -10.8, 0.02), bevel=0.0)
    add_box(bm, 9, (1.4, 0.65, 1.05), (1.95, -9.8, 0.65), (0, 0, -24), bevel=0.04)
    add_box(bm, 12, (0.95, 0.10, 0.42), (1.88, -9.56, 1.25), (0, 0, -24), bevel=0.01)
    # Supply crates flanking airlock
    for sx in (-1, 1):
        add_box(bm, 4, (1.15, 0.85, 0.72), (sx * 4.8, -8.6, 0.38), (0, 0, sx * 12), bevel=0.05)
        add_box(bm, 3, (0.95, 0.72, 0.62), (sx * 5.2, -9.9, 0.32), (0, 0, sx * -8), bevel=0.04)

    finalize_mesh("CapitalCommandInterior", bm, mats, uv_scale=0.18, ao_strength=0.22)

    lights_fwd = [
        ((0.0, 7.6, 3.8), (0.68, 0.88, 1.0), 140.0, 1.4),
        ((0.0, 5.8, 2.2), (0.34, 0.86, 1.0), 95.0, 1.0),
        ((-5.0, 2.0, 2.8), (1.0, 0.76, 0.38), 110.0, 1.2),
        ((5.2, 2.2, 2.8), (0.28, 0.86, 1.0), 135.0, 1.2),
        ((0.0, -7.8, 3.6), (1.0, 0.78, 0.42), 120.0, 1.4),
    ]
    render_preview("capital_interior_bridge.png", (-2.6, -4.6, 2.35), (0.0, 10.6, 1.95), lens=21.0, interior_lights=lights_fwd)
    render_preview("capital_interior_ops.png", (2.4, 8.8, 2.45), (-0.8, -8.5, 1.45), lens=21.0, interior_lights=lights_fwd)
    export_glb(OUT_PATH)
    print("CAPITAL_INTERIOR_AAA_DONE")


if __name__ == "__main__":
    build_capital_interior()
