"""
Star Wars: Wild Space — M6.2 AAA Dedicated 1P Cockpits Builder (concept_04 fidelity!).
Builds 4 ultra-detailed 1P cockpit GLBs in assets/models/cockpits/, ALL modeled around
pilot camera origin (0, 0, 0) looking forward along +Y in Blender (-> -Z in Godot):
  1. cockpit_fighter.glb        (X-Wing / Delta-7 / Custom — faithful to concept_04!)
  2. cockpit_tie.glb            (TIE/ln & TIE/IN — iconic 8-spoke Imperial octagonal spider-web!)
  3. cockpit_freighter.glb      (Firespray / U-Wing / Outrigger — armored twin-pilot greenhouse!)
  4. cockpit_capital_bridge.glb (CR90 / Arquitens / Venator — monumental Command Bridge overlooking bow!)

Every cockpit exports separate child objects:
  - CockpitRadarScreen  (live 3D spherical radar SubViewportTexture bound in SixDofShip!)
  - FlightStickL        (animated w/ pitch & roll)
  - FlightStickR        (animated w/ pitch & roll)
  - ThrottleLever       (animated w/ throttle)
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
    PROJECT_ROOT, clear_scene, make_pbr_mat,
    add_box, add_cyl, add_sphere, add_torus,
    finalize_mesh, export_glb, render_preview,
)

OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "cockpits")
os.makedirs(OUT_DIR, exist_ok=True)


def _cockpit_mats():
    return [
        make_pbr_mat("CockpitStrut",   "hull_gunmetal_ribbed",  metallic=0.72, roughness=0.40), # 0
        make_pbr_mat("CockpitConsole", "cockpit_console_panel", metallic=0.56, roughness=0.38, use_emission_map=True, em_strength=2.4), # 1
        make_pbr_mat("CockpitTrim",    "hull_imperial_slate",   metallic=0.60, roughness=0.44), # 2
        make_pbr_mat("TrimBrass",      None, tint=(0.76, 0.56, 0.28, 1.0), metallic=0.80, roughness=0.34), # 3
        make_pbr_mat("StickGrip",      None, tint=(0.11, 0.11, 0.12, 1.0), metallic=0.25, roughness=0.62), # 4
        make_pbr_mat("FireRed",        None, tint=(0.88, 0.16, 0.12, 1.0), metallic=0.10, roughness=0.32, emission=((1.0, 0.22, 0.12, 1.0), 1.8)), # 5
        make_pbr_mat("LedAmber",       None, tint=(1.0, 0.72, 0.26, 1.0),  metallic=0.0,  roughness=0.20, emission=((1.0, 0.66, 0.20, 1.0), 4.2)), # 6
        make_pbr_mat("LedCyan",        None, tint=(0.26, 0.86, 1.0, 1.0),  metallic=0.0,  roughness=0.20, emission=((0.24, 0.84, 1.0, 1.0), 4.2)), # 7
        make_pbr_mat("LedGreen",       None, tint=(0.28, 0.90, 0.44, 1.0), metallic=0.0,  roughness=0.20, emission=((0.24, 0.88, 0.40, 1.0), 4.0)), # 8
        make_pbr_mat("CopperWire",     None, tint=(0.66, 0.34, 0.18, 1.0), metallic=0.82, roughness=0.36), # 9
    ]


def _add_radar_quad(center, w, h, tilt_deg, mat_placeholder):
    """Dedicated UV-mapped quad named CockpitRadarScreen facing pilot (-Y) at origin."""
    bm = bmesh.new()
    hw, hh = w * 0.5, h * 0.5
    ang = math.radians(tilt_deg)
    ca, sa = math.cos(ang), math.sin(ang)
    def pt(lx, lz):
        return (center[0] + lx, center[1] - lz * sa, center[2] + lz * ca)
    v0 = bm.verts.new(pt(-hw, -hh))
    v1 = bm.verts.new(pt( hw, -hh))
    v2 = bm.verts.new(pt( hw,  hh))
    v3 = bm.verts.new(pt(-hw,  hh))
    f = bm.faces.new((v0, v1, v2, v3))
    uv_l = bm.loops.layers.uv.verify()
    f.loops[0][uv_l].uv = (0, 0)
    f.loops[1][uv_l].uv = (1, 0)
    f.loops[2][uv_l].uv = (1, 1)
    f.loops[3][uv_l].uv = (0, 1)
    finalize_mesh("CockpitRadarScreen", bm, [mat_placeholder], box_uv=False)


def _add_flight_stick(name, pivot_loc, mats, is_yoke_bar=False):
    bm = bmesh.new()
    add_cyl(bm, 0, 0.032, 0.08, (0, 0, 0.03), segs=10)
    add_box(bm, 4, (0.044, 0.056, 0.16), (0, -0.01, 0.12), (-10, 0, 0), bevel=0.012)
    add_box(bm, 0, (0.052, 0.068, 0.042), (0, -0.024, 0.20), (-12, 0, 0), bevel=0.008)
    add_cyl(bm, 5, 0.011, 0.020, (0, -0.056, 0.205), (90, 0, 0), segs=8)
    add_cyl(bm, 3, 0.010, 0.018, (0.018, -0.050, 0.190), (90, 0, 0), segs=6)
    add_torus(bm, 4, 0.044, 0.012, (0, 0, 0.015), maj_segs=12, min_segs=6)
    if is_yoke_bar:
        add_box(bm, 0, (0.28, 0.032, 0.028), (0, 0, 0.07), bevel=0.006)
    finalize_mesh(name, bm, mats, uv_scale=2.2, loc=pivot_loc)


def _add_throttle_lever(pivot_loc, mats):
    bm = bmesh.new()
    add_box(bm, 0, (0.016, 0.028, 0.14), (0, 0, 0.07), bevel=0.004)
    add_box(bm, 4, (0.088, 0.052, 0.044), (0, 0, 0.145), bevel=0.010)
    add_box(bm, 6, (0.042, 0.012, 0.012), (0, -0.026, 0.155), bevel=0.002)
    finalize_mesh("ThrottleLever", bm, mats, uv_scale=2.0, loc=pivot_loc)


def _add_analog_dial_bezel(bm, center, radius, tilt_deg, mats):
    add_torus(bm, 2, radius, radius * 0.14, center, (90 - tilt_deg, 0, 0), maj_segs=16, min_segs=6)
    add_cyl(bm, 1, radius * 0.90, 0.012, center, (90 - tilt_deg, 0, 0), segs=16)
    add_box(bm, 6, (0.004, 0.008, radius * 0.65), (center[0] + 0.008, center[1] - 0.008, center[2] + 0.008), (tilt_deg, 32, 0), bevel=0.0)


def _cockpit_lights():
    return [
        ((0.0, 0.45, -0.05), (0.68, 0.86, 1.0), 3.6, 0.35),
        ((-0.55, 0.42, -0.02), (1.0, 0.72, 0.34), 2.4, 0.28),
        ((0.55, 0.42, -0.02), (1.0, 0.74, 0.36), 2.4, 0.28),
        ((0.0, 0.10, 0.38), (0.78, 0.86, 1.0), 2.8, 0.45),
    ]


def build_cockpit_fighter():
    """concept_04 hero starfighter cockpit: riveted angled canopy, recessed center radar screen, dials, switches, twin animated sticks!"""
    clear_scene()
    mats = _cockpit_mats()
    m_radar = make_pbr_mat("RadarPlaceholder", None, tint=(0.06, 0.32, 0.34, 1.0), emission=((0.20, 0.88, 0.90, 1.0), 2.4))
    bm = bmesh.new()

    # 1. Contoured Armored Glare-Shield & Sloped Main Dashboard (pushed down slightly so radar, dials & sticks shine!)
    add_box(bm, 0, (1.42, 0.28, 0.10), (0.0, 0.90, -0.19), (6, 0, 0), bevel=0.024, taper_x=0.86)
    add_box(bm, 1, (1.36, 0.12, 0.34), (0.0, 0.84, -0.36), (-20, 0, 0), bevel=0.016)
    # Recessed Center CRT / Holo Radar Bezel Housing (open front facing -Y towards pilot!)
    add_box(bm, 2, (0.34, 0.08, 0.036), (0.0, 0.74, -0.225), (-20, 0, 0), bevel=0.008)
    add_box(bm, 2, (0.34, 0.08, 0.036), (0.0, 0.67, -0.445), (-20, 0, 0), bevel=0.008)
    for sx in (-1, 1):
        add_box(bm, 2, (0.036, 0.08, 0.24), (sx * 0.155, 0.705, -0.335), (-20, 0, 0), bevel=0.008)
        # Angled Left & Right Instrument Wing Consoles wrapping toward pilot
        add_box(bm, 1, (0.50, 0.44, 0.24), (sx * 0.56, 0.68, -0.34), (-20, 0, sx * -24), bevel=0.018)
        add_box(bm, 0, (0.14, 0.72, 0.16), (sx * 0.80, 0.40, -0.28), (0, 0, sx * -8), bevel=0.018)
        add_cyl(bm, 9, 0.009, 0.58, (sx * 0.44, 0.82, -0.135), (0, 90, sx * -10), segs=8)
        # Illuminated status annunciator pips left & right of radar well
        for pi in range(4):
            led_m = 6 if pi % 2 == 0 else (8 if pi == 1 else 5)
            add_box(bm, led_m, (0.024, 0.014, 0.018), (sx * (0.21 + pi * 0.034), 0.73, -0.25), (-20, 0, 0), bevel=0.002)

    # Physical raised Analog Circular Dial Bezels (right cluster matching concept_04!)
    _add_analog_dial_bezel(bm, (0.24, 0.74, -0.31), 0.044, 20, mats)
    _add_analog_dial_bezel(bm, (0.35, 0.72, -0.31), 0.040, 20, mats)
    _add_analog_dial_bezel(bm, (0.24, 0.70, -0.41), 0.038, 20, mats)

    # 3D Toggle Switches along left console
    for si in range(6):
        add_box(bm, 2, (0.016, 0.022, 0.026), (-0.36 + si * 0.030, 0.72, -0.35), (-20, 0, 0), bevel=0.002)
        add_cyl(bm, 3, 0.005, 0.024, (-0.36 + si * 0.030, 0.695, -0.345), (55, 0, 0), segs=6)

    # 2. Riveted Multi-Facet Canopy Frame Struts (wide unobstructed forward sightline!)
    add_box(bm, 0, (1.26, 0.075, 0.068), (0.0, 0.84, 0.42), (18, 0, 0), bevel=0.012)
    add_box(bm, 2, (1.14, 0.038, 0.034), (0.0, 0.81, 0.405), (18, 0, 0), bevel=0.006)
    for sx in (-1, 1):
        add_box(bm, 0, (0.056, 0.062, 0.78), (sx * 0.56, 0.82, 0.11), (-12, 0, sx * 22), bevel=0.012)
        add_box(bm, 2, (0.095, 0.075, 0.085), (sx * 0.46, 0.83, 0.38), (0, 0, sx * 22), bevel=0.010)
        add_box(bm, 2, (0.105, 0.085, 0.085), (sx * 0.66, 0.82, -0.14), (0, 0, sx * 12), bevel=0.010)
        add_box(bm, 0, (0.048, 0.96, 0.052), (sx * 0.68, 0.34, 0.42), (0, 0, sx * -10), bevel=0.010)
        add_box(bm, 0, (0.046, 0.96, 0.055), (sx * 0.78, 0.30, -0.10), (0, 0, sx * -8), bevel=0.010)

    # Small recessed overhead targeting reticle projector
    add_box(bm, 0, (0.16, 0.08, 0.055), (-0.22, 0.86, -0.13), bevel=0.008)
    add_box(bm, 7, (0.08, 0.015, 0.012), (-0.22, 0.815, -0.13), bevel=0.002)

    finalize_mesh("CockpitFighterFrame", bm, mats, uv_scale=1.6)
    # Recessed Radar Screen sits CLEANLY in front of housing facing pilot (-Y)!
    _add_radar_quad((0.0, 0.705, -0.335), 0.27, 0.195, -20.0, m_radar)
    _add_flight_stick("FlightStickL", (-0.27, 0.56, -0.44), mats)
    _add_flight_stick("FlightStickR", ( 0.27, 0.56, -0.44), mats)
    _add_throttle_lever((-0.56, 0.52, -0.32), mats)

    render_preview("cockpit_fighter_pov.png", (0.0, 0.0, 0.0), (0.0, 1.0, -0.18), lens=18.0,
                   world_bg=(0.015, 0.018, 0.032), interior_lights=_cockpit_lights())
    export_glb(os.path.join(OUT_DIR, "cockpit_fighter.glb"))


def build_cockpit_tie():
    """Iconic 8-spoke Imperial octagonal spider-web viewport + TIE twin yoke!"""
    clear_scene()
    mats = _cockpit_mats()
    m_radar = make_pbr_mat("RadarPlaceholder", None, tint=(0.05, 0.26, 0.34, 1.0), emission=((0.24, 0.82, 1.0, 1.0), 2.2))
    bm = bmesh.new()

    add_torus(bm, 0, 0.25, 0.018, (0.0, 0.82, 0.04), (90, 0, 0), maj_segs=8, min_segs=6)
    add_torus(bm, 0, 0.64, 0.036, (0.0, 0.82, 0.04), (90, 0, 0), maj_segs=8, min_segs=6)
    for k in range(8):
        ang = math.radians(k * 45.0 + 22.5)
        cx = math.cos(ang) * 0.445
        cz = 0.04 + math.sin(ang) * 0.445
        add_box(bm, 0, (0.38, 0.042, 0.026), (cx, 0.82, cz), (0, -math.degrees(ang), 0), bevel=0.005)
    add_box(bm, 0, (1.24, 0.24, 0.14), (0.0, 0.84, -0.27), (-16, 0, 0), bevel=0.020)
    add_box(bm, 1, (1.02, 0.14, 0.28), (0.0, 0.78, -0.39), (-20, 0, 0), bevel=0.014)
    # Open Radar Bezel
    add_box(bm, 2, (0.30, 0.07, 0.030), (0.0, 0.69, -0.27), (-20, 0, 0), bevel=0.006)
    add_box(bm, 2, (0.30, 0.07, 0.030), (0.0, 0.63, -0.46), (-20, 0, 0), bevel=0.006)
    for sx in (-1, 1):
        add_box(bm, 2, (0.030, 0.07, 0.20), (sx * 0.135, 0.66, -0.365), (-20, 0, 0), bevel=0.006)
        add_box(bm, 5, (0.04, 0.014, 0.018), (sx * 0.24, 0.68, -0.29), (-20, 0, 0), bevel=0.002)
        add_box(bm, 7, (0.04, 0.014, 0.018), (sx * 0.30, 0.68, -0.29), (-20, 0, 0), bevel=0.002)
        add_box(bm, 0, (0.12, 0.18, 0.10), (sx * 0.24, 0.72, 0.46), bevel=0.012)
        add_box(bm, 5, (0.05, 0.02, 0.02), (sx * 0.24, 0.63, 0.44), bevel=0.002)

    finalize_mesh("CockpitTieFrame", bm, mats, uv_scale=1.6)
    _add_radar_quad((0.0, 0.66, -0.365), 0.23, 0.17, -20.0, m_radar)
    _add_flight_stick("FlightStickL", (-0.20, 0.56, -0.48), mats, is_yoke_bar=True)
    _add_flight_stick("FlightStickR", ( 0.20, 0.56, -0.48), mats, is_yoke_bar=True)
    _add_throttle_lever((-0.44, 0.52, -0.36), mats)

    render_preview("cockpit_tie_pov.png", (0.0, 0.0, 0.0), (0.0, 1.0, -0.14), lens=18.0,
                   world_bg=(0.015, 0.018, 0.032), interior_lights=_cockpit_lights())
    export_glb(os.path.join(OUT_DIR, "cockpit_tie.glb"))


def build_cockpit_freighter():
    """Wide armored twin-pilot greenhouse canopy + dual console (Firespray / U-Wing / Outrigger)."""
    clear_scene()
    mats = _cockpit_mats()
    m_radar = make_pbr_mat("RadarPlaceholder", None, tint=(0.05, 0.28, 0.30, 1.0), emission=((0.24, 0.88, 0.90, 1.0), 2.2))
    bm = bmesh.new()

    add_box(bm, 0, (1.60, 0.30, 0.12), (0.0, 0.92, -0.22), (6, 0, 0), bevel=0.024)
    add_box(bm, 1, (1.54, 0.14, 0.36), (0.0, 0.86, -0.38), (-20, 0, 0), bevel=0.018)
    add_box(bm, 2, (0.36, 0.08, 0.036), (0.0, 0.77, -0.24), (-20, 0, 0), bevel=0.008)
    add_box(bm, 2, (0.36, 0.08, 0.036), (0.0, 0.70, -0.46), (-20, 0, 0), bevel=0.008)
    add_box(bm, 0, (1.66, 0.095, 0.085), (0.0, 0.86, 0.44), (14, 0, 0), bevel=0.016)
    for sx in (-1, 1):
        add_box(bm, 2, (0.036, 0.08, 0.24), (sx * 0.165, 0.735, -0.35), (-20, 0, 0), bevel=0.008)
        add_box(bm, 0, (0.068, 0.072, 0.86), (sx * 0.74, 0.82, 0.10), (-10, 0, sx * 14), bevel=0.012)
        add_box(bm, 0, (0.048, 0.056, 0.84), (sx * 0.34, 0.86, 0.10), (-10, 0, sx * 6), bevel=0.008)
        _add_analog_dial_bezel(bm, (sx * 0.30, 0.76, -0.33), 0.046, 20, mats)
        add_box(bm, 6, (0.08, 0.014, 0.018), (sx * 0.46, 0.76, -0.29), (-20, 0, 0), bevel=0.002)
    add_box(bm, 1, (0.64, 0.32, 0.08), (0.0, 0.64, 0.48), (18, 0, 0), bevel=0.012)

    finalize_mesh("CockpitFreighterFrame", bm, mats, uv_scale=1.5)
    _add_radar_quad((0.0, 0.735, -0.35), 0.28, 0.195, -20.0, m_radar)
    _add_flight_stick("FlightStickL", (-0.28, 0.56, -0.48), mats, is_yoke_bar=True)
    _add_flight_stick("FlightStickR", ( 0.28, 0.56, -0.48), mats, is_yoke_bar=True)
    _add_throttle_lever((-0.62, 0.52, -0.34), mats)

    render_preview("cockpit_freighter_pov.png", (0.0, 0.0, 0.0), (0.0, 1.0, -0.16), lens=18.0,
                   world_bg=(0.015, 0.018, 0.032), interior_lights=_cockpit_lights())
    export_glb(os.path.join(OUT_DIR, "cockpit_freighter.glb"))


def build_cockpit_capital_bridge():
    """Monumental Star Wars Capital Command Bridge — wide panoramic window mullions overlooking colossal bow!"""
    clear_scene()
    mats = _cockpit_mats()
    m_radar = make_pbr_mat("RadarPlaceholder", None, tint=(0.05, 0.28, 0.36, 1.0), emission=((0.24, 0.86, 1.0, 1.0), 2.4))
    bm = bmesh.new()

    add_box(bm, 0, (2.40, 0.14, 0.10), (0.0, 1.08, 0.52), (10, 0, 0), bevel=0.020)
    add_box(bm, 0, (2.40, 0.22, 0.12), (0.0, 1.06, -0.30), (-8, 0, 0), bevel=0.020)
    for sx in (-1, 1):
        add_box(bm, 0, (0.068, 0.10, 0.92), (sx * 0.94, 1.06, 0.12), (0, 0, sx * 8), bevel=0.012)
        add_box(bm, 0, (0.036, 0.06, 0.90), (sx * 0.46, 1.08, 0.12), (0, 0, sx * 2), bevel=0.006)
        add_box(bm, 2, (0.68, 0.06, 0.04), (sx * 0.62, 0.72, -0.36), bevel=0.008)
        add_cyl(bm, 3, 0.014, 0.66, (sx * 0.62, 0.68, -0.32), (0, 90, 0), segs=8)
        add_box(bm, 7, (0.28, 0.02, 0.018), (sx * 0.48, 0.92, -0.29), (-14, 0, 0), bevel=0.002)
        add_box(bm, 6, (0.16, 0.02, 0.018), (sx * 0.78, 0.92, -0.29), (-14, 0, 0), bevel=0.002)

    # Central Tactical Command Helm Pedestal with open recessed radar screen well!
    add_box(bm, 0, (0.62, 0.28, 0.32), (0.0, 0.84, -0.44), (-22, 0, 0), bevel=0.020)
    add_box(bm, 2, (0.36, 0.08, 0.036), (0.0, 0.72, -0.27), (-22, 0, 0), bevel=0.006)
    add_box(bm, 2, (0.36, 0.08, 0.036), (0.0, 0.64, -0.48), (-22, 0, 0), bevel=0.006)
    for sx in (-1, 1):
        add_box(bm, 2, (0.036, 0.08, 0.23), (sx * 0.165, 0.68, -0.375), (-22, 0, 0), bevel=0.006)

    finalize_mesh("CockpitCapitalBridge", bm, mats, uv_scale=1.2)
    _add_radar_quad((0.0, 0.68, -0.375), 0.29, 0.195, -22.0, m_radar)
    _add_throttle_lever((-0.36, 0.62, -0.36), mats)
    _add_flight_stick("FlightStickL", (-0.22, 0.56, -0.48), mats, is_yoke_bar=False)
    _add_flight_stick("FlightStickR", ( 0.22, 0.56, -0.48), mats, is_yoke_bar=False)

    render_preview("cockpit_capital_bridge_pov.png", (0.0, 0.0, 0.0), (0.0, 1.0, -0.16), lens=18.0,
                   world_bg=(0.015, 0.020, 0.036), interior_lights=_cockpit_lights())
    export_glb(os.path.join(OUT_DIR, "cockpit_capital_bridge.glb"))


def main():
    build_cockpit_fighter()
    build_cockpit_tie()
    build_cockpit_freighter()
    build_cockpit_capital_bridge()
    print("ALL_4_AAA_COCKPITS_DONE")


if __name__ == "__main__":
    main()
