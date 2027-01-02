"""
Star Wars: Wild Space - set pieces for the mission scenarios (crashed transport, raider camp, forge, sanctum, bay 327 ...).
Run:  blender --background --python tools/blender_scripts/build_mission_sets.py -- [names...] [--preview DIR]
Exports to assets/models/missions/. Blender +Y is Godot -Z (front), Z is up.
"""
import math
import os
import random
import sys
import bpy
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import aaa_ship_lib as lib
from aaa_ship_lib import make_pbr_mat, add_box, add_cyl, add_sphere, add_torus, add_wedge, finalize_mesh, export_glb

OUT_DIR = os.path.join(HERE, "..", "..", "assets", "models", "missions")

IVORY, CRIMSON, SLATE, GUN, FLOOR, WALL, GREEBLE, CONSOLE, SCORCH, SAND, WOOD, CANVAS, BRONZE = range(13)
AMBER, CYAN, RED, GREEN, LAVA, WHITE, CRYSTAL, BLACK, MEMBRANE, DUNE = range(13, 23)


def mats():
    k = lib.TEX_KESS
    glow = lambda n, c, e: make_pbr_mat(n, None, tint=(*c, 1), roughness=0.2, emission=((*c, 1), e))
    return [
        make_pbr_mat("MsIvory", "hull_plated_ivory", tint=(0.86, 0.80, 0.70, 1), metallic=0.25, roughness=0.62),
        make_pbr_mat("MsCrimson", "hull_painted_crimson", tint=(0.95, 0.80, 0.72, 1), metallic=0.25, roughness=0.60),
        make_pbr_mat("MsSlate", "hull_imperial_slate", metallic=0.40, roughness=0.50),
        make_pbr_mat("MsGunmetal", "hull_gunmetal_ribbed", metallic=0.55, roughness=0.50),
        make_pbr_mat("MsFloor", "cabin_grated_floor", metallic=0.45, roughness=0.60),
        make_pbr_mat("MsWall", "cabin_padded_wall", tint=(0.80, 0.74, 0.66, 1), metallic=0.05, roughness=0.80),
        make_pbr_mat("MsGreeble", "capital_hull_greeble", metallic=0.45, roughness=0.55, use_emission_map=True, em_strength=1.6),
        make_pbr_mat("MsConsole", "cockpit_console_panel", metallic=0.30, roughness=0.45, use_emission_map=True, em_strength=2.4),
        make_pbr_mat("MsScorch", "hull_gunmetal_ribbed", tint=(0.20, 0.17, 0.15, 1), metallic=0.15, roughness=0.92),
        make_pbr_mat("MsSand", "canyon_strata", tex_dir=k, tint=(0.92, 0.80, 0.66, 1), metallic=0.0, roughness=0.95),
        make_pbr_mat("MsWood", "weathered_wood", tex_dir=k, metallic=0.0, roughness=0.88),
        make_pbr_mat("MsCanvas", "bazaar_canvas", tex_dir=k, tint=(0.82, 0.60, 0.44, 1), metallic=0.0, roughness=0.94, double_sided=True),
        make_pbr_mat("MsBronze", "oxidized_bronze", tex_dir=k, metallic=0.70, roughness=0.45),
        glow("MsAmber", (1.0, 0.56, 0.16), 3.0),
        glow("MsCyan", (0.24, 0.82, 1.0), 3.0),
        glow("MsRed", (1.0, 0.16, 0.10), 3.2),
        glow("MsGreen", (0.30, 1.0, 0.46), 2.6),
        glow("MsLava", (1.0, 0.30, 0.05), 4.0),
        glow("MsWhite", (0.86, 0.93, 1.0), 2.6),
        glow("MsCrystal", (0.42, 0.96, 0.84), 1.8),
        make_pbr_mat("MsObsidian", "hull_imperial_slate", tint=(0.16, 0.15, 0.18, 1), metallic=0.35, roughness=0.34),
        make_pbr_mat("MsMembrane", None, tint=(0.16, 0.42, 0.44, 1), roughness=0.55, emission=((0.10, 0.42, 0.42, 1), 0.35), double_sided=True),
        make_pbr_mat("MsDune", None, tint=(0.60, 0.34, 0.19, 1), roughness=1.0),
    ]


class Part:
    """One mesh object; use as a context manager."""

    def __init__(self, name, loc=(0, 0, 0), rot=(0, 0, 0), uv=0.28):
        self.name, self.loc, self.rot, self.uv = name, loc, rot, uv

    def __enter__(self):
        self.bm = bmesh.new()
        return self.bm

    def __exit__(self, *_a):
        for f in self.bm.faces:  # flat caps, or cylinder ends shade like balls
            if len(f.verts) > 4:
                f.smooth = False
        ob = finalize_mesh(self.name, self.bm, mats(), uv_scale=self.uv, loc=self.loc)
        ob.rotation_euler = [math.radians(r) for r in self.rot]


def ring(bm, y, length, radius, zc, mat, missing=(), thick=0.16, n=8, squash=1.0):
    """One octagonal hull ring made of plates; `missing` plates leave a hole. Plate 0 is right of the top."""
    w = 2.0 * radius * math.tan(math.pi / n) * 1.02
    for k in range(n):
        if k in missing:
            continue
        a = 90.0 - (k + 0.5) * 360.0 / n
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        add_box(bm, mat[k % len(mat)] if isinstance(mat, (list, tuple)) else mat, (w, length, thick),
                (ca * radius, y, zc + sa * radius * squash), (0, 90.0 - a, 0), bevel=0.03)


def rib(bm, y, radius, zc, mat, n=8, size=0.24):
    w = 2.0 * radius * math.tan(math.pi / n)
    for k in range(n):
        a = 90.0 - (k + 0.5) * 360.0 / n
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        add_box(bm, mat, (w * 1.05, size, size), (ca * radius, y, zc + sa * radius), (0, 90.0 - a, 0), bevel=0.03)


def crate(bm, pos, size=(1.1, 0.8, 0.7), rot=0.0, mat=IVORY, light=AMBER):
    x, y, z = pos
    sx, sy, sz = size
    add_box(bm, mat, size, (x, y, z + sz * 0.5), (0, 0, rot), bevel=0.05)
    add_box(bm, GUN, (sx * 1.03, sy * 0.16, sz * 1.03), (x, y, z + sz * 0.5), (0, 0, rot), bevel=0.02)
    add_box(bm, light, (sx * 0.2, sy * 1.03, 0.05), (x, y, z + sz * 0.72), (0, 0, rot), bevel=0.0)


def scatter_scrap(bm, count, r0, r1, seed, mat=(IVORY, SCORCH, GUN, CRIMSON), y_stretch=1.0):
    rnd = random.Random(seed)
    for _ in range(count):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(r0, r1)
        s = rnd.uniform(0.3, 1.3)
        add_box(bm, rnd.choice(mat), (s, s * rnd.uniform(0.4, 1.4), 0.09), (math.cos(a) * r, math.sin(a) * r * y_stretch, rnd.uniform(0.0, 0.18)),
                (rnd.uniform(-30, 30), rnd.uniform(-30, 30), rnd.uniform(0, 180)), bevel=0.02)


# ------------------------------------------------------------------ Kessara

def crashed_transport():
    """A 34 m hauler broken in two. The nose lies on its side, the walkable hold ends at the engine room bulkhead."""
    r, zc = 3.5, 2.75
    # Aft hold: y -16..-1, open at the break (front), engine room behind the bulkhead at y=-10
    with Part("WreckHold", (0, 0, 0), (0, 0, 0)) as bm:
        hull = [IVORY, IVORY, CRIMSON, IVORY, SLATE, SLATE, IVORY, CRIMSON]
        for i, y in enumerate((-2.2, -4.6, -7.0, -9.4, -11.8, -14.2)):
            miss = {0: (0, 1, 7), 1: (0,), 2: (6,), 3: ()}.get(i, ())
            ring(bm, y, 2.34, r, zc, [SCORCH] * 8 if i == 0 else hull, miss)
        for y in (-1.0, -3.4, -5.8, -8.2, -10.6, -13.0, -15.4):
            rib(bm, y, r - 0.18, zc, GUN)
        add_box(bm, FLOOR, (5.3, 14.6, 0.24), (0, -8.2, 0.12), bevel=0.02)
        # Torn stringers reaching towards the nose
        for x, z, l, rx in ((-2.7, 1.2, 2.6, 9), (2.8, 2.4, 1.9, -12), (1.3, 5.6, 2.4, -22), (-1.6, 5.9, 1.5, 14), (0.4, 0.2, 2.2, 4)):
            add_box(bm, SCORCH, (0.2, l, 0.2), (x, -0.9 + l * 0.4, z), (rx, 0, x * 5), bevel=0.02)
        # Engine room bulkhead with a 1.9 m doorway (the blast door is its own model)
        for x in (-2.0, 2.0):
            add_box(bm, SLATE, (2.1, 0.3, 5.6), (x, -9.6, 2.85), bevel=0.04)
        add_box(bm, SLATE, (2.0, 0.3, 2.9), (0, -9.6, 4.35), bevel=0.04)
        add_box(bm, AMBER, (1.9, 0.34, 0.07), (0, -9.6, 2.95), bevel=0.0)
        # Cargo netting shelves and crates that slid down the hold
        for y in (-3.6, -6.4):
            add_box(bm, GUN, (0.8, 2.2, 0.08), (-2.55, y, 1.5), bevel=0.01)
            crate(bm, (-2.45, y - 0.5, 1.54), (0.7, 0.8, 0.55), 6, SLATE, CYAN)
        crate(bm, (2.0, -7.9, 0.24), (1.2, 0.9, 0.8), 14)
        crate(bm, (2.1, -6.6, 0.24), (1.1, 0.9, 0.7), -25, CRIMSON)
        crate(bm, (-1.9, -8.6, 0.24), (1.0, 1.0, 0.9), 38, SLATE, CYAN)
        add_box(bm, CONSOLE, (0.14, 1.5, 0.9), (2.88, -5.0, 1.9), (0, -12, 0), bevel=0.02)
        # Hyperdrive cradle in the engine room
        add_cyl(bm, GUN, 1.15, 0.4, (0, -13.2, 0.44), segs=20)
        for a in range(0, 360, 60):
            add_box(bm, BRONZE, (0.18, 0.34, 1.5), (math.cos(math.radians(a)) * 1.05, -13.2 + math.sin(math.radians(a)) * 1.05, 1.2), (0, 0, a), bevel=0.03)
        for x in (-2.3, 2.3):
            add_cyl(bm, GREEBLE, 0.5, 4.4, (x, -13.0, 1.5), (90, 0, 0), segs=14)
    # Engine block: one engine still attached, one ripped off beside the wreck
    with Part("WreckEngines") as bm:
        add_cyl(bm, SLATE, 3.55, 0.5, (0, -15.7, 2.75), (90, 0, 0), segs=8)
        for x, z in ((-1.7, 3.0), (1.7, 3.0)):
            add_cyl(bm, GUN, 1.25, 2.2, (x, -16.8, z), (90, 0, 0), segs=20, r2=1.5)
            add_cyl(bm, SCORCH, 1.1, 0.2, (x, -17.9, z), (90, 0, 0), segs=20)
        add_box(bm, CRIMSON, (0.35, 4.2, 3.4), (0, -14.0, 7.3), (-16, 0, 0), bevel=0.08, taper_y=0.6)
        add_box(bm, IVORY, (5.4, 3.2, 0.42), (-5.6, -11.8, 2.4), (0, 14, 8), bevel=0.08, taper_z=0.7)
        add_box(bm, SCORCH, (2.1, 2.8, 0.4), (4.2, -12.0, 1.9), (0, 24, -10), bevel=0.06)
    with Part("WreckLostEngine", (10.5, -13.5, 0.7), (8, 12, 58)) as bm:
        add_cyl(bm, GUN, 1.25, 4.6, (0, 0, 0.6), (90, 0, 0), segs=20, r2=1.5)
        add_cyl(bm, SCORCH, 1.2, 0.3, (0, -2.3, 0.6), (90, 0, 0), segs=20)
        add_torus(bm, CRIMSON, 1.42, 0.14, (0, 1.2, 0.6), (90, 0, 0))
        for a in range(0, 360, 45):
            add_box(bm, GREEBLE, (0.4, 1.8, 0.2), (math.cos(math.radians(a)) * 1.36, 0, 0.6 + math.sin(math.radians(a)) * 1.36), (0, 90 - a, 0), bevel=0.02)
    # Nose section rolled 24 degrees, 6 m in front of the hold and turned away
    with Part("WreckNose", (2.6, 7.6, -0.7), (-5, 24, -17)) as bm:
        nose = [IVORY, IVORY, CRIMSON, IVORY, IVORY, IVORY, IVORY, CRIMSON]
        ring(bm, -1.6, 2.4, r, zc, [SCORCH] * 8, (0, 7, 2))
        ring(bm, 0.8, 2.4, r, zc, nose, ())
        rib(bm, -2.7, r - 0.18, zc, GUN)
        rib(bm, 2.0, r - 0.1, zc, GUN)
        add_wedge(bm, IVORY, 6.4, 3.0, 5.4, 5.4, 2.0, (0, 4.7, 2.5), bevel=0.25)
        add_box(bm, GUN, (4.7, 1.5, 0.95), (0, 4.0, 4.55), (-24, 0, 0), bevel=0.1, taper_y=0.7)
        for x in (-1.5, 0, 1.5):
            add_box(bm, CONSOLE, (1.25, 0.12, 0.72), (x, 4.78, 4.45), (-38, 0, 0), bevel=0.02)
        add_box(bm, FLOOR, (5.0, 4.6, 0.2), (0, 0, 0.55), bevel=0.02)
        add_box(bm, CRIMSON, (6.7, 0.5, 0.7), (0, 2.5, 2.6), bevel=0.06)
        add_cyl(bm, GUN, 0.09, 2.6, (1.9, 1.0, 6.9), (14, 9, 0), segs=8)
        add_sphere(bm, RED, 0.16, (2.1, 0.7, 8.15))
    # Skid trench, berms and scrap
    with Part("WreckGround", uv=0.12) as bm:
        rnd = random.Random(7)
        for i in range(6):
            for sx in (-1, 1):
                add_sphere(bm, DUNE, 1.0, (sx * (5.2 + rnd.uniform(0, 0.6)), -17 + i * 4.6, -0.6),
                           (rnd.uniform(2.4, 3.0), rnd.uniform(4.6, 6.0), rnd.uniform(1.1, 1.7)), segs=14, rings=8)
        add_sphere(bm, DUNE, 1.0, (3.6, 14.8, -0.5), (5.4, 3.2, 2.3), segs=16, rings=8)
        for sx in (-1, 1):
            add_sphere(bm, DUNE, 1.0, (sx * 4.2, -27, -0.6), (1.9, 11.0, 1.25), segs=12, rings=10)
    with Part("WreckScrap") as bm:
        scatter_scrap(bm, 34, 6.0, 15.0, 11, y_stretch=1.25)
    return "crashed_transport", (22, 17, 11), (0, -2, 2), 30


def engine_door():
    with Part("EngineDoor") as bm:
        add_box(bm, CRIMSON, (1.0, 0.18, 2.9), (-0.5, 0, 1.45), bevel=0.05)
        add_box(bm, CRIMSON, (1.0, 0.18, 2.9), (0.5, 0, 1.45), bevel=0.05)
        add_box(bm, GUN, (0.1, 0.24, 2.9), (0, 0, 1.45), bevel=0.02)
        for z in (0.5, 1.45, 2.4):
            add_box(bm, GUN, (1.9, 0.24, 0.14), (0, 0, z), bevel=0.02)
        add_box(bm, RED, (0.34, 0.28, 0.12), (0, 0, 1.75), bevel=0.01)
    return "engine_door", (3, 5, 2.5), (0, 0, 1.4), 35


def hyperdrive_motivator():
    with Part("Motivator", uv=0.8) as bm:
        add_cyl(bm, BRONZE, 0.34, 0.9, (0, 0, 0.62), segs=16)
        add_cyl(bm, CYAN, 0.27, 0.98, (0, 0, 0.62), segs=16)
        for z in (0.2, 0.62, 1.04):
            add_torus(bm, GUN, 0.38, 0.07, (0, 0, z))
        for a in range(0, 360, 90):
            add_box(bm, IVORY, (0.12, 0.16, 1.05), (math.cos(math.radians(a)) * 0.4, math.sin(math.radians(a)) * 0.4, 0.62), (0, 0, a), bevel=0.02)
        add_cyl(bm, GUN, 0.2, 0.3, (0, 0, 1.24), segs=12, r2=0.1)
    return "hyperdrive_motivator", (2, 2, 1.5), (0, 0, 0.6), 45


def escape_pod():
    with Part("Pod", (0, 0, 0.55), (-24, 10, 0)) as bm:
        add_cyl(bm, IVORY, 1.35, 2.6, (0, 0, 0.6), (90, 0, 0), segs=16)
        add_cyl(bm, CRIMSON, 1.38, 0.4, (0, 0.55, 0.6), (90, 0, 0), segs=16)
        add_cyl(bm, IVORY, 1.35, 0.9, (0, 1.7, 0.6), (-90, 0, 0), segs=16, r2=0.7)
        add_cyl(bm, SCORCH, 1.4, 0.35, (0, -1.4, 0.6), (90, 0, 0), segs=16)
        for a in range(45, 360, 90):
            add_cyl(bm, GUN, 0.32, 0.6, (math.cos(math.radians(a)) * 0.78, -1.75, 0.6 + math.sin(math.radians(a)) * 0.78), (90, 0, 0), segs=12, r2=0.42)
        add_box(bm, GUN, (1.3, 1.5, 0.16), (0, -0.25, 1.95), bevel=0.05)
        add_box(bm, CONSOLE, (0.9, 0.5, 0.2), (0, -0.55, 2.0), bevel=0.03)
        add_sphere(bm, AMBER, 0.13, (0, 0.9, 2.02))
    with Part("PodHatch", (2.5, -0.6, 0.1), (6, -8, 34)) as bm:
        add_box(bm, IVORY, (1.3, 1.5, 0.14), (0, 0, 0.06), bevel=0.05)
        add_box(bm, GUN, (0.8, 0.2, 0.1), (0, 0, 0.16), bevel=0.02)
    with Part("PodGround", uv=0.12) as bm:
        for x, y, s in ((-1.7, 0.7, 1.2), (1.6, 1.2, 1.3), (0, 2.4, 1.7), (-1.5, -0.8, 0.8), (1.5, -1.0, 0.8)):
            add_sphere(bm, DUNE, 1.0, (x, y, -0.35), (s, s * 1.2, s * 0.72), segs=9, rings=6)
        scatter_scrap(bm, 10, 2.6, 5.0, 3)
        crate(bm, (-2.8, -2.2, 0), (0.9, 0.7, 0.55), 22, SLATE, CYAN)
    return "escape_pod", (6, -6, 4), (0, 0, 0.9), 35


def relay_mast():
    """Lookout relay: 9 m lattice mast with a dish and an open circuit cabinet at the foot (front = -Y)."""
    with Part("Mast") as bm:
        add_box(bm, SAND, (2.6, 2.6, 0.5), (0, 0, 0.15), bevel=0.12)
        for sx in (-1, 1):
            for sy in (-1, 1):
                add_box(bm, GUN, (0.14, 0.14, 8.6), (sx * 0.55, sy * 0.55, 4.6), (sy * 3.0, -sx * 3.0, 0), bevel=0.02)
        for i in range(6):
            z, w = 1.2 + i * 1.35, 1.3 - i * 0.12
            for rot in (0, 90):
                for off in (-w / 2, w / 2):
                    c = (0, off, z) if rot == 0 else (off, 0, z)
                    add_box(bm, BRONZE, (w, 0.08, 0.08), c, (0, 32 if i % 2 else -32, rot), bevel=0.0)
        add_cyl(bm, IVORY, 1.25, 0.34, (0, -0.55, 8.7), (68, 0, 0), segs=20, r2=0.35)
        add_cyl(bm, GUN, 0.05, 1.2, (0, -1.05, 8.9), (68, 0, 0), segs=8)
        add_sphere(bm, RED, 0.14, (0, 0, 9.6))
        add_cyl(bm, GUN, 0.05, 1.0, (0, 0, 9.1), segs=8)
        add_box(bm, SLATE, (1.3, 0.55, 1.5), (0, -1.0, 1.1), bevel=0.05)
        add_box(bm, CONSOLE, (1.0, 0.08, 1.05), (0, -1.28, 1.15), bevel=0.01)
        add_box(bm, SLATE, (0.09, 0.75, 1.4), (0.86, -1.55, 1.1), (0, 0, 24), bevel=0.02)
        for i in range(5):
            add_cyl(bm, (RED, AMBER, CYAN)[i % 3], 0.025, 0.7, (-0.4 + i * 0.2, -1.4, 0.55), (28, (i - 2) * 9, 0), segs=6)
    return "relay_mast", (7, -11, 6), (0, 0, 4.4), 32


def raider_camp():
    """Raider chop camp: canvas lean-to over a strip bench, scrap wall, lookout, fire barrel (open side = -Y)."""
    with Part("CampTent", uv=0.4) as bm:
        for x in (-4.0, 0.0, 4.0):
            add_cyl(bm, WOOD, 0.1, 3.6, (x, -1.6, 1.8), segs=8)
            add_cyl(bm, WOOD, 0.1, 2.5, (x, 3.0, 1.25), segs=8)
        for i in range(8):
            sag = 0.22 * math.sin(math.pi * ((i % 4) + 0.5) / 4)
            add_box(bm, CANVAS if i % 2 else CRIMSON, (1.08, 5.7, 0.05), (-3.78 + i * 1.08, 0.7, 3.12 - sag), (-13.5, 0, 0), bevel=0.0)
        add_box(bm, CANVAS, (8.4, 0.06, 2.3), (0, 3.05, 1.3), (6, 0, 0), bevel=0.0)
    with Part("CampBench") as bm:
        add_box(bm, WOOD, (3.4, 1.0, 0.12), (0.4, 1.6, 0.95), bevel=0.02)
        for x in (-1.1, 1.9):
            add_box(bm, GUN, (0.12, 0.9, 0.9), (x, 1.6, 0.45), bevel=0.02)
        add_cyl(bm, GUN, 0.16, 0.5, (-0.7, 1.6, 1.12), (0, 90, 20), segs=10)
        add_box(bm, IVORY, (0.7, 0.4, 0.12), (1.4, 1.7, 1.07), (0, 0, 24), bevel=0.02)
        crate(bm, (-3.0, 1.9, 0), (1.3, 1.0, 0.8), 8, SLATE)
        crate(bm, (-2.9, 1.8, 0.8), (0.9, 0.7, 0.55), -18, CRIMSON)
        crate(bm, (3.2, 2.1, 0), (1.2, 0.9, 0.9), -12)
    with Part("CampWall") as bm:
        rnd = random.Random(5)
        for i in range(9):  # curved scrap barricade in front, low enough to shoot over
            a = math.radians(212 + i * 14.5)
            add_box(bm, rnd.choice((IVORY, SCORCH, GUN, CRIMSON, SLATE)), (2.3, 0.16, rnd.uniform(1.0, 1.5)),
                    (math.cos(a) * 9.5, 1.0 + math.sin(a) * 9.5, 0.55), (rnd.uniform(-12, 12), 0, 212 + i * 14.5 + 90), bevel=0.03)
            add_box(bm, WOOD, (0.12, 0.12, 1.8), (math.cos(a) * 9.2, 1.0 + math.sin(a) * 9.2, 0.8), (rnd.uniform(-8, 8), rnd.uniform(-8, 8), 0), bevel=0.0)
        # Lookout platform with banner
        for sx in (-1, 1):
            for sy in (-1, 1):
                add_cyl(bm, WOOD, 0.12, 3.4, (7.5 + sx * 1.1, 2.5 + sy * 1.1, 1.7), segs=8)
        add_box(bm, WOOD, (3.0, 3.0, 0.16), (7.5, 2.5, 3.35), bevel=0.02)
        add_box(bm, SCORCH, (3.0, 0.1, 0.8), (7.5, 1.05, 3.85), bevel=0.02)
        add_box(bm, SCORCH, (0.1, 3.0, 0.8), (8.95, 2.5, 3.85), bevel=0.02)
        for i in range(9):
            add_box(bm, WOOD, (0.8, 0.1, 0.07), (6.0 - i * 0.17, 2.5, 3.2 - i * 0.36), (0, 0, 90), bevel=0.0)
        add_cyl(bm, GUN, 0.07, 4.6, (8.6, 3.7, 5.4), segs=8)
        add_box(bm, CRIMSON, (1.5, 0.04, 2.0), (7.8, 3.7, 6.5), bevel=0.0)
        add_box(bm, BLACK, (0.7, 0.06, 0.7), (7.8, 3.7, 6.7), (0, 45, 0), bevel=0.0)
    with Part("CampFire") as bm:
        add_cyl(bm, SCORCH, 0.42, 0.95, (-1.6, -4.0, 0.47), segs=14)
        add_cyl(bm, LAVA, 0.36, 0.08, (-1.6, -4.0, 0.95), segs=14)
        for i in range(4):
            a = i * 1.7 + 0.4
            crate(bm, (-1.6 + math.cos(a) * 1.9, -4.0 + math.sin(a) * 1.9, 0), (0.8, 0.6, 0.45), i * 40, WOOD, GUN)
        scatter_scrap(bm, 16, 4.0, 10.0, 21)
    return "raider_camp", (12, -17, 10), (0, 0, 1.5), 30


# ------------------------------------------------------------------ Shared props

def imperial_terminal():
    with Part("Terminal", uv=0.6) as bm:
        add_box(bm, SLATE, (1.1, 0.6, 1.05), (0, 0, 0.52), bevel=0.06, taper_y=0.8)
        add_box(bm, CONSOLE, (0.96, 0.5, 0.06), (0, -0.08, 1.12), (24, 0, 0), bevel=0.01)
        add_box(bm, SLATE, (1.0, 0.12, 0.9), (0, 0.22, 1.62), bevel=0.04)
        add_box(bm, CYAN, (0.84, 0.03, 0.6), (0, 0.15, 1.66), bevel=0.0)
        for i, z in enumerate((1.5, 1.62, 1.76, 1.86)):
            add_box(bm, WHITE, (0.3 + 0.12 * (i % 3), 0.02, 0.03), (-0.12, 0.128, z), bevel=0.0)
        add_cyl(bm, GUN, 0.035, 0.5, (0.42, 0.22, 2.3), segs=8)
        add_sphere(bm, RED, 0.06, (0.42, 0.22, 2.58))
        add_box(bm, RED, (0.16, 0.04, 0.05), (0, -0.31, 0.8), bevel=0.0)
    return "imperial_terminal", (2.5, -3.5, 2.4), (0, 0, 1.2), 38


def supply_cache():
    with Part("Cache", uv=0.5) as bm:
        crate(bm, (0, 0, 0), (1.5, 0.95, 0.75), 0, SLATE, CYAN)
        crate(bm, (0.15, 0.05, 0.75), (0.95, 0.7, 0.5), 12)
        add_box(bm, CONSOLE, (0.3, 0.05, 0.22), (0, -0.5, 0.45), bevel=0.01)
    return "supply_cache", (2.4, -2.8, 1.8), (0, 0, 0.6), 38


def data_recorder():
    with Part("Recorder", uv=0.9) as bm:
        add_box(bm, CRIMSON, (0.7, 0.46, 0.4), (0, 0, 0.24), bevel=0.05)
        add_box(bm, GUN, (0.76, 0.12, 0.46), (0, 0, 0.24), bevel=0.02)
        add_box(bm, CONSOLE, (0.34, 0.04, 0.2), (0.12, -0.24, 0.26), bevel=0.0)
        add_sphere(bm, AMBER, 0.06, (-0.2, -0.1, 0.48))
        add_torus(bm, GUN, 0.12, 0.025, (0, 0, 0.5), (90, 0, 0))
    return "data_recorder", (1.3, -1.6, 1.1), (0, 0, 0.25), 38


# ------------------------------------------------------------------ Ignis

def beskar_forge():
    """Buried Mandalorian forge: ring of basalt pillars, central crucible, three quench valves, armor alcoves. 24 m."""
    with Part("ForgeFloor", uv=0.2) as bm:
        add_cyl(bm, BLACK, 11.5, 0.5, (0, 0, 0.0), segs=12, smooth=False)
        add_cyl(bm, GUN, 8.4, 0.2, (0, 0, 0.27), segs=12, smooth=False)
        for a in range(0, 360, 30):
            add_box(bm, LAVA, (0.16, 4.2, 0.06), (math.sin(math.radians(a)) * 5.6, math.cos(math.radians(a)) * 5.6, 0.37), (0, 0, -a), bevel=0.0)
        for a in range(0, 360, 90):  # ramps
            add_wedge(bm, BLACK, 4.0, 5.0, 3.4, 0.5, 0.04, (math.sin(math.radians(a)) * 12.4, math.cos(math.radians(a)) * 12.4, 0.0), (0, 0, -a))
    with Part("ForgeCrucible") as bm:
        add_cyl(bm, GUN, 2.2, 1.0, (0, 0, 0.85), segs=16, r2=1.7)
        add_cyl(bm, BRONZE, 1.6, 1.1, (0, 0, 1.8), segs=16, r2=2.0)
        add_cyl(bm, LAVA, 1.75, 0.1, (0, 0, 2.33), segs=16)
        add_torus(bm, BRONZE, 1.95, 0.14, (0, 0, 2.38))
        for a in range(0, 360, 120):
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            add_box(bm, BLACK, (0.6, 0.6, 6.4), (s * 3.0, c * 3.0, 3.4), (c * 7, -s * 7, -a), bevel=0.08)
        add_cyl(bm, BRONZE, 1.5, 1.7, (0, 0, 6.9), segs=12, r2=2.7)
        add_cyl(bm, GUN, 1.1, 5.0, (0, 0, 10.0), segs=12, r2=0.8)
        add_torus(bm, LAVA, 1.5, 0.08, (0, 0, 6.02))
        for a in (60, 180, 300):  # mythosaur-like tusks over the hood
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            add_cyl(bm, IVORY, 0.28, 2.8, (s * 2.7, c * 2.7, 7.6), (-c * 38, s * 38, 0), segs=8, r2=0.05)
    with Part("ForgeRing") as bm:
        for i, a in enumerate(range(15, 360, 30)):
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            h = 6.2 if i % 3 else 3.8
            add_cyl(bm, BLACK, 0.85, h, (s * 10.4, c * 10.4, h * 0.5), segs=6, r2=0.62, smooth=False)
            add_box(bm, LAVA, (0.12, 0.1, h * 0.5), (s * 9.66, c * 9.66, h * 0.45), (0, 0, -a), bevel=0.0)
        for a in (60, 150, 330):  # broken lintels between pillars
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            add_box(bm, BLACK, (5.2, 0.9, 0.7), (s * 10.1, c * 10.1, 6.3), (0, 0, -a), bevel=0.1)
            add_box(bm, BRONZE, (1.0, 0.98, 1.0), (s * 10.1, c * 10.1, 6.3), (0, 45, -a), bevel=0.06)
        # Armor alcove with three helmets on stands
        for x in (-1.5, 0, 1.5):
            add_box(bm, BLACK, (0.7, 0.7, 1.2), (x, 8.0, 0.9), bevel=0.06)
            add_sphere(bm, GUN, 0.27, (x, 8.0, 1.78), (0.9, 1.0, 1.15), segs=12, rings=8)
            add_box(bm, BLACK, (0.36, 0.1, 0.07), (x, 7.76, 1.83), bevel=0.0)
            add_box(bm, BLACK, (0.07, 0.1, 0.28), (x, 7.76, 1.7), bevel=0.0)
    return "beskar_forge", (19, -21, 14), (0, 0, 3.0), 32


def forge_valve():
    with Part("Valve", uv=0.6) as bm:
        add_box(bm, GUN, (0.7, 0.7, 0.3), (0, 0, 0.15), bevel=0.05)
        add_cyl(bm, BRONZE, 0.2, 1.1, (0, 0, 0.75), segs=12)
        add_torus(bm, CRIMSON, 0.42, 0.06, (0, -0.24, 1.25), (90, 0, 0))
        for a in (0, 60, 120):
            add_box(bm, CRIMSON, (0.8, 0.06, 0.06), (0, -0.24, 1.25), (0, a, 0), bevel=0.0)
        add_cyl(bm, GUN, 0.12, 1.6, (0, 0.7, 0.4), (90, 0, 0), segs=10)
        add_box(bm, AMBER, (0.16, 0.04, 0.16), (0, -0.22, 0.75), bevel=0.0)
    return "forge_valve", (2, -2.5, 1.8), (0, 0, 0.7), 38


def drill_rig():
    with Part("DrillRig") as bm:
        for a in (45, 135, 225, 315):
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            add_box(bm, CRIMSON, (0.42, 0.42, 7.4), (s * 2.3, c * 2.3, 3.5), (c * 16, -s * 16, 0), bevel=0.05)
            add_box(bm, GUN, (1.3, 1.3, 0.35), (s * 3.4, c * 3.4, 0.15), (0, 0, -a), bevel=0.06)
        for z in (2.2, 4.4):
            w = 4.6 - z * 0.42
            for rot, off in ((0, 1), (0, -1), (90, 1), (90, -1)):
                c = (0, off * w / 2, z) if rot == 0 else (off * w / 2, 0, z)
                add_box(bm, GUN, (w, 0.18, 0.18), c, (0, 0, rot), bevel=0.02)
        add_box(bm, SLATE, (2.2, 2.2, 1.4), (0, 0, 7.4), bevel=0.12)
        add_box(bm, GREEBLE, (2.3, 1.2, 0.9), (0, 0, 7.4), bevel=0.04)
        add_cyl(bm, GUN, 0.5, 5.4, (0, 0, 4.2), segs=14)
        add_cyl(bm, BRONZE, 0.8, 1.7, (0, 0, 0.85), (180, 0, 0), segs=12, r2=0.1)
        for z in (2.0, 3.0, 4.0, 5.0):
            add_torus(bm, AMBER, 0.55, 0.05, (0, 0, z))
        add_box(bm, CRIMSON, (4.4, 0.9, 0.5), (3.4, 0, 1.6), (0, 20, 0), bevel=0.04)
        crate(bm, (6.0, 0, 0), (1.9, 1.5, 1.1), 0, SLATE)
        add_box(bm, SLATE, (1.0, 0.5, 1.2), (0, -3.6, 0.6), bevel=0.05)
        add_box(bm, CONSOLE, (0.85, 0.4, 0.06), (0, -3.7, 1.26), (24, 0, 0), bevel=0.0)
        add_sphere(bm, RED, 0.16, (0, 0, 8.3))
    return "drill_rig", (12, -13, 8), (0, 0, 3.6), 34


def obsidian_sanctum():
    """Vader's meditation hall: black walls, open roof ring, lava channels, dais with pod. Entrance = -Y, 44 m long."""
    with Part("SanctumFloor", uv=0.16) as bm:
        add_box(bm, BLACK, (27, 44, 0.6), (0, 0, 0.0), bevel=0.06)
        for x in (-6.5, 6.5):  # lava channels, bridged in the middle
            for y in (-9.5, 11.0):
                add_box(bm, LAVA, (1.5, 15.0, 0.06), (x, y, 0.30), bevel=0.0)
                for sx in (-0.85, 0.85):
                    add_box(bm, GUN, (0.18, 15.2, 0.16), (x + sx, y, 0.36), bevel=0.02)
        add_wedge(bm, BLACK, 7.5, 9.0, 4.0, 0.6, 0.05, (0, -23.6, 0.0), (0, 0, 180))
        add_cyl(bm, SLATE, 5.2, 0.16, (0, 2.0, 0.34), segs=8, smooth=False)
        add_torus(bm, RED, 4.7, 0.05, (0, 2.0, 0.42), maj_segs=32)
        for i in range(3):  # dais
            add_box(bm, BLACK, (11 - i * 1.6, 6.5 - i * 1.1, 0.35), (0, 17.6 + i * 0.3, 0.45 + i * 0.35), bevel=0.05)
    with Part("SanctumWalls", uv=0.16) as bm:
        for sx in (-1, 1):
            add_box(bm, BLACK, (1.4, 44, 9.0), (sx * 13.6, 0, 4.4), bevel=0.12)
            for i, y in enumerate(range(-18, 20, 6)):
                add_box(bm, BLACK, (1.6, 1.5, 13.0), (sx * 12.3, y, 6.2), (0, -sx * 5, 0), bevel=0.14, taper_x=0.6)
                add_box(bm, RED, (0.08, 0.3, 5.5), (sx * 11.42, y, 4.0), (0, -sx * 5, 0), bevel=0.0)
                if i < 6:
                    add_box(bm, GREEBLE, (0.2, 3.4, 1.5), (sx * 12.85, y + 3, 1.8), bevel=0.03)
        add_box(bm, BLACK, (28.6, 1.4, 12.0), (0, 22.2, 5.8), bevel=0.14)
        for x in (-9.4, 9.4):
            add_box(bm, BLACK, (9.8, 1.6, 9.0), (x, -22.0, 4.4), bevel=0.14)
        add_box(bm, BLACK, (10.0, 1.8, 3.0), (0, -22.0, 8.6), bevel=0.14)
        for sx in (-1, 1):  # gate towers
            add_box(bm, BLACK, (3.4, 3.4, 17.0), (sx * 7.2, -22.6, 8.0), (0, 0, 45), bevel=0.2, taper_x=0.35, taper_y=0.35)
            add_box(bm, RED, (0.2, 0.2, 7.0), (sx * 7.2, -24.6, 6.0), (4, 0, 45), bevel=0.0)
        for y in (-14, -4, 6, 16):  # roof ribs, open to the ash sky
            add_box(bm, BLACK, (27.0, 0.9, 1.1), (0, y, 11.6), bevel=0.1)
            for sx in (-1, 1):
                add_box(bm, BLACK, (6.5, 0.8, 0.9), (sx * 10.6, y, 10.0), (0, sx * 38, 0), bevel=0.08)
    with Part("SanctumDais") as bm:
        # Split meditation sphere, hung banners, tall slit window
        add_sphere(bm, SLATE, 1.9, (0, 18.8, 1.2), (1, 1, 0.62), segs=20, rings=12)
        add_sphere(bm, BLACK, 1.9, (0, 19.3, 4.7), (1, 1, 0.55), segs=20, rings=12)
        add_torus(bm, WHITE, 1.65, 0.06, (0, 18.8, 2.32))
        for x in (-1.5, 1.5):
            add_box(bm, GUN, (0.2, 0.3, 2.8), (x, 20.0, 3.2), bevel=0.03)
        add_box(bm, LAVA, (1.5, 0.12, 6.4), (0, 21.44, 8.0), bevel=0.0)
        for x in (-8.0, 8.0):
            add_box(bm, CRIMSON, (2.4, 0.08, 7.0), (x, 21.4, 6.8), bevel=0.0)
            add_torus(bm, BLACK, 0.7, 0.09, (x, 21.3, 7.8), (90, 0, 0))
            for a in range(0, 180, 60):
                add_box(bm, BLACK, (1.3, 0.06, 0.09), (x, 21.3, 7.8), (0, a, 0), bevel=0.0)
    return "obsidian_sanctum", (0, -52, 20), (0, 0, 4), 30


def sanctum_gate():
    with Part("SanctumGate") as bm:
        for sx in (-1, 1):
            add_box(bm, BLACK, (4.45, 0.6, 7.2), (sx * 2.25, 0, 3.6), bevel=0.08)
            for z in (1.4, 3.6, 5.8):
                add_box(bm, GUN, (3.8, 0.75, 0.3), (sx * 2.25, 0, z), bevel=0.04)
        add_cyl(bm, GUN, 0.95, 0.9, (0, 0, 3.6), (90, 0, 0), segs=6, smooth=False)
        add_torus(bm, RED, 0.72, 0.08, (0, -0.46, 3.6), (90, 0, 0))
        add_box(bm, RED, (0.07, 0.7, 5.6), (0, 0, 3.6), bevel=0.0)
    return "sanctum_gate", (6, -12, 5), (0, 0, 3.4), 34


# ------------------------------------------------------------------ Virelia

def poacher_drill():
    """Poachers' crystal drill chewing on a kyber outcrop."""
    with Part("KyberDrill") as bm:
        add_box(bm, SLATE, (3.2, 5.0, 0.9), (0, -2.4, 0.95), bevel=0.12)
        for sx in (-1, 1):
            add_box(bm, GUN, (0.8, 5.6, 1.0), (sx * 1.8, -2.4, 0.5), bevel=0.2)
        add_box(bm, CRIMSON, (2.2, 1.7, 1.6), (0, -3.7, 2.1), bevel=0.14, taper_y=0.7)
        add_box(bm, CONSOLE, (1.7, 0.08, 0.6), (0, -4.6, 2.2), bevel=0.0)
        add_box(bm, GUN, (0.6, 5.6, 0.6), (0, -0.4, 2.4), (-5, 0, 0), bevel=0.06)
        add_box(bm, GUN, (1.0, 0.9, 1.6), (0, -1.6, 1.8), bevel=0.08)
        add_cyl(bm, BRONZE, 0.62, 1.6, (0, 2.7, 2.0), (-108, 0, 0), segs=14, r2=0.08)
        add_torus(bm, AMBER, 0.62, 0.06, (0, 1.95, 2.2), (-108, 0, 0))
        for x in (-0.9, 0.9):
            add_cyl(bm, GUN, 0.14, 1.2, (x, -4.0, 3.3), segs=10)
        add_box(bm, SLATE, (0.9, 0.45, 1.1), (2.9, -3.2, 0.55), bevel=0.05)
        add_box(bm, CONSOLE, (0.75, 0.36, 0.05), (2.9, -3.28, 1.16), (24, 0, 0), bevel=0.0)
    with Part("KyberVein") as bm:
        rnd = random.Random(9)
        for i in range(13):
            a, r0 = rnd.uniform(0, math.tau), rnd.uniform(0.2, 1.9)
            h = rnd.uniform(1.4, 4.2) * (1.3 - r0 * 0.35)
            add_cyl(bm, CRYSTAL, 0.36, h, (math.cos(a) * r0, 5.0 + math.sin(a) * r0, h * 0.42),
                    (math.sin(a) * -16 * r0, math.cos(a) * 16 * r0, 0), segs=6, r2=0.06, smooth=False)
        for i in range(9):
            a = i * 0.7
            add_sphere(bm, BLACK, 0.8, (math.cos(a) * 2.1, 5.0 + math.sin(a) * 2.1, 0.0), (1, 1, 0.7), segs=8, rings=5, smooth=False)
    return "poacher_drill", (10, -8, 6), (0, 0.5, 1.6), 34


def creature_cage():
    with Part("Cage", uv=0.6) as bm:
        add_box(bm, GUN, (2.0, 2.0, 0.22), (0, 0, 0.2), bevel=0.04)
        add_box(bm, GUN, (2.0, 2.0, 0.18), (0, 0, 2.3), bevel=0.04)
        for i in range(6):
            o = -0.9 + i * 0.36
            for p in ((o, -0.92), (o, 0.92), (-0.92, o), (0.92, o)):
                add_cyl(bm, BRONZE, 0.035, 2.0, (p[0], p[1], 1.25), segs=6)
        add_box(bm, CRIMSON, (0.5, 0.18, 0.4), (0, -1.0, 1.2), bevel=0.03)
        add_box(bm, RED, (0.2, 0.2, 0.1), (0, -1.03, 1.26), bevel=0.0)
        add_torus(bm, GUN, 0.22, 0.05, (0, 0, 2.55), (90, 0, 0))
    return "creature_cage", (3.4, -4, 2.4), (0, 0, 1.2), 38


# ------------------------------------------------------------------ Space

def cargo_pod():
    with Part("CargoPod", uv=0.2) as bm:
        add_box(bm, IVORY, (4.2, 7.0, 4.2), (0, 0, 0), bevel=0.35)
        for y in (-2.6, 0, 2.6):
            add_box(bm, GUN, (4.5, 0.6, 4.5), (0, y, 0), bevel=0.1)
        for sx in (-1, 1):
            add_box(bm, GREEBLE, (0.3, 5.2, 1.6), (sx * 2.15, 0, 0), bevel=0.04)
            add_box(bm, AMBER, (0.12, 5.6, 0.2), (sx * 2.28, 0, 1.5), bevel=0.0)
        add_cyl(bm, GUN, 1.2, 0.8, (0, 3.7, 0), (90, 0, 0), segs=16)
        add_sphere(bm, GREEN, 0.4, (0, 0, 2.7))
    return "cargo_pod", (12, -13, 8), (0, 0, 0), 34


def comm_relay():
    with Part("CommRelay", uv=0.12) as bm:
        add_cyl(bm, SLATE, 3.0, 15.0, (0, 0, 0), segs=8, smooth=False)
        for z in (-6, -2, 2, 6):
            add_torus(bm, GUN, 3.2, 0.35, (0, 0, z), maj_segs=24)
        for z in (-4, 0, 4):
            add_cyl(bm, GREEBLE, 3.15, 1.4, (0, 0, z), segs=8, smooth=False)
        add_cyl(bm, IVORY, 6.5, 2.2, (0, 0, 9.6), segs=24, r2=1.4)
        add_cyl(bm, GUN, 0.25, 7.0, (0, 0, 12.6), segs=8)
        add_sphere(bm, RED, 0.6, (0, 0, 16.2))
        for sx in (-1, 1):
            add_box(bm, GUN, (7.0, 0.5, 0.5), (sx * 6.2, 0, 0), bevel=0.05)
            add_box(bm, GUN, (11.0, 0.2, 5.6), (sx * 15.0, 0, 0), bevel=0.02)
            for z in (-1.4, 1.4):
                add_box(bm, CYAN, (10.6, 0.26, 0.08), (sx * 15.0, 0, z), bevel=0.0)
            for x in (10.2, 15.0, 19.8):
                add_box(bm, GUN, (0.3, 0.35, 6.0), (sx * x, 0, 0), bevel=0.02)
    return "comm_relay", (26, -34, 18), (0, 0, 2), 32


def death_star_bay():
    """Docking Bay 327: 44 x 50 m hangar box cut into the station hull, open towards -Y. Control gallery on the right,
    tractor beam shaft at the back. Deck at z=0."""
    w, l, h = 44.0, 50.0, 17.0
    with Part("BayShell", uv=0.10) as bm:
        add_box(bm, SLATE, (w + 24, l + 6, 1.0), (0, 3, -0.5), bevel=0.0)
        add_box(bm, GREEBLE, (w + 24, l + 6, 6.0), (0, 3, -4.2), bevel=0.0)
        add_box(bm, SLATE, (w + 24, l + 6, 1.0), (0, 3, h + 0.5), bevel=0.0)
        add_box(bm, GREEBLE, (w + 24, l + 6, 9.0), (0, 3, h + 5.5), bevel=0.0)
        for sx in (-1, 1):
            add_box(bm, GREEBLE, (11.0, l + 6, h), (sx * (w / 2 + 6.5), 3, h / 2), bevel=0.0)
            add_box(bm, SLATE, (1.0, l, h), (sx * (w / 2 + 0.5), 0, h / 2), bevel=0.0)
        add_box(bm, SLATE, (w, 1.0, h), (0, l / 2 + 0.5, h / 2), bevel=0.0)
        # Lit mouth frame
        for sx in (-1, 1):
            add_box(bm, WHITE, (0.4, 0.4, h), (sx * (w / 2 - 0.2), -l / 2 + 0.2, h / 2), bevel=0.0)
        add_box(bm, WHITE, (w, 0.4, 0.4), (0, -l / 2 + 0.2, h - 0.2), bevel=0.0)
        add_box(bm, WHITE, (w, 0.4, 0.06), (0, -l / 2 + 0.4, 0.03), bevel=0.0)
    with Part("BayTrim", uv=0.2) as bm:
        for i in range(8):
            y = -21 + i * 6
            for sx in (-1, 1):
                add_box(bm, GUN, (0.9, 1.1, h), (sx * (w / 2 - 0.4), y, h / 2), bevel=0.1)
                for z in (4.0, 7.0, 10.0):
                    add_box(bm, WHITE, (0.1, 3.4, 0.55), (sx * (w / 2 - 0.06), y + 3, z), bevel=0.0)
            add_box(bm, GUN, (w, 0.9, 0.9), (0, y, h - 0.5), bevel=0.06)
            add_box(bm, WHITE, (9.0, 0.5, 0.12), (0, y + 3, h - 0.12), bevel=0.0)
        # Landing pad marking and lift outline
        add_cyl(bm, GUN, 9.0, 0.06, (0, -6, 0.03), segs=32)
        add_torus(bm, AMBER, 8.6, 0.09, (0, -6, 0.07), maj_segs=40)
        for a in range(0, 360, 45):
            add_box(bm, WHITE, (0.35, 1.6, 0.05), (math.sin(math.radians(a)) * 7.0, -6 + math.cos(math.radians(a)) * 7.0, 0.075), (0, 0, -a), bevel=0.0)
        # Cover: crates and fuel carts
        for x, y, r in ((-13, 4, 0), (-15.5, 4.5, 20), (13, 2, -14), (-6, 13, 8), (7, 12, -5), (15.5, -9, 30), (-16, -11, 5)):
            crate(bm, (x, y, 0), (2.4, 1.7, 1.45), r, SLATE, CYAN)
        for x, y in ((-12.0, -12.5), (11.0, 9.0)):
            add_cyl(bm, IVORY, 0.8, 3.2, (x, y, 1.1), (90, 0, 0), segs=14)
            add_box(bm, GUN, (1.5, 3.0, 0.4), (x, y, 0.3), bevel=0.05)
        # Back wall: tractor beam shaft between two blast doors
        add_cyl(bm, GUN, 3.4, 13.0, (0, 23.4, 6.5), segs=20)
        for z in (2.5, 5.0, 7.5, 10.0):
            add_torus(bm, CYAN, 3.5, 0.13, (0, 23.4, z), maj_segs=28)
        for x in (-13, 13):
            add_box(bm, GUN, (6.0, 0.6, 5.6), (x, 24.7, 2.8), bevel=0.1)
            add_box(bm, BLACK, (5.0, 0.7, 4.8), (x, 24.6, 2.4), bevel=0.05)
            add_box(bm, RED, (5.0, 0.8, 0.12), (x, 24.6, 5.0), bevel=0.0)
    with Part("BayGallery", uv=0.2) as bm:
        # Raised control gallery on the right with a ramp
        add_box(bm, SLATE, (7.0, 18.0, 0.5), (18.3, 12.5, 3.75), bevel=0.03)
        add_box(bm, GUN, (0.4, 18.0, 3.6), (15.0, 12.5, 1.8), bevel=0.03)
        add_box(bm, FLOOR, (3.2, 10.6, 0.3), (19.8, -1.5, 1.86), (-20.6 * -1, 0, 0), bevel=0.02)
        for y in range(4, 22, 3):
            add_cyl(bm, GUN, 0.05, 1.0, (15.0, y, 4.5), segs=6)
        add_box(bm, GUN, (0.1, 17.5, 0.1), (15.0, 12.5, 5.0), bevel=0.0)
        for y in (8, 12, 16):
            add_box(bm, SLATE, (1.0, 2.6, 1.0), (21.2, y, 4.5), bevel=0.06)
            add_box(bm, CONSOLE, (0.7, 2.4, 0.06), (21.0, y, 5.04), (0, -18, 0), bevel=0.0)
            add_box(bm, CYAN, (0.06, 2.0, 1.1), (21.7, y, 6.2), bevel=0.0)
    return "death_star_bay", (0, -62, 14), (0, 0, 6), 26


def tractor_coupling():
    with Part("Coupling", uv=0.4) as bm:
        add_cyl(bm, GUN, 0.95, 0.4, (0, 0, 0.2), segs=16)
        add_cyl(bm, SLATE, 0.55, 2.3, (0, 0, 1.5), segs=14)
        for z in (0.9, 1.5, 2.1):
            add_torus(bm, CYAN, 0.6, 0.07, (0, 0, z))
        add_cyl(bm, GUN, 0.8, 0.35, (0, 0, 2.8), segs=16, r2=0.5)
        add_box(bm, SLATE, (0.6, 0.35, 0.9), (0, -0.75, 0.9), bevel=0.04)
        add_box(bm, RED, (0.12, 0.1, 0.4), (0, -0.96, 1.05), (20, 0, 0), bevel=0.01)
    return "tractor_coupling", (3, -4, 3), (0, 0, 1.4), 38


def air_valve():
    """Air post of the old gas miners: a pipe out of the rock with a hand wheel (front = -Y), a mushroom vent and a storm lamp on top.
    The lamp is its own mesh, canyon_gas.gd lights it while air comes out."""
    with Part("Post", uv=0.5) as bm:
        add_box(bm, SLATE, (1.5, 1.3, 0.5), (0, 0.05, 0.02), (0, 0, 8), bevel=0.14)
        add_cyl(bm, SCORCH, 0.42, 0.16, (0, 0, 0.32), segs=10)
        for a in range(0, 360, 60):
            add_cyl(bm, BRONZE, 0.035, 0.1, (math.cos(math.radians(a)) * 0.34, math.sin(math.radians(a)) * 0.34, 0.43), segs=6)
        add_cyl(bm, GUN, 0.17, 2.3, (0, 0, 1.45), segs=14)
        for z in (0.62, 1.72, 2.42):
            add_cyl(bm, BRONZE, 0.235, 0.09, (0, 0, z), segs=14)
            add_cyl(bm, GUN, 0.235, 0.05, (0, 0, z + 0.075), segs=14)
        # Valve body, spindle and hand wheel
        add_sphere(bm, BRONZE, 0.27, (0, -0.02, 1.2), scale=(1, 1, 1.1), segs=16, rings=10)
        add_cyl(bm, GUN, 0.055, 0.5, (0, -0.36, 1.2), (90, 0, 0), segs=10)
        add_torus(bm, CRIMSON, 0.32, 0.042, (0, -0.56, 1.2), (90, 0, 0), maj_segs=28)
        for a in (0, 60, 120):
            add_cyl(bm, CRIMSON, 0.026, 0.62, (0, -0.56, 1.2), (0, a, 0), segs=8)
        add_cyl(bm, GUN, 0.085, 0.1, (0, -0.58, 1.2), (90, 0, 0), segs=12)
        # Gauge, warning plate, a second pipe with a bend that goes back into the rock
        add_cyl(bm, IVORY, 0.13, 0.07, (0.25, -0.2, 1.74), (90, 0, 20), segs=16)
        add_cyl(bm, AMBER, 0.095, 0.02, (0.265, -0.24, 1.74), (90, 0, 20), segs=16)
        add_box(bm, IVORY, (0.5, 0.03, 0.34), (-0.02, -0.2, 2.06), (0, 3, 0), bevel=0.01)
        add_box(bm, CRIMSON, (0.5, 0.035, 0.07), (-0.02, -0.2, 2.17), (0, 3, 0), bevel=0.0)
        add_cyl(bm, GUN, 0.1, 1.0, (0.0, 0.5, 0.62), (90, 0, 0), segs=10)
        add_cyl(bm, GUN, 0.1, 0.9, (0.0, 1.0, 0.2), segs=10)
        add_sphere(bm, GUN, 0.115, (0, 1.0, 0.62), segs=10, rings=6)
        # Mushroom vent: the air comes out below the hat
        for a in range(0, 360, 45):
            add_box(bm, GUN, (0.05, 0.03, 0.26), (math.cos(math.radians(a)) * 0.2, math.sin(math.radians(a)) * 0.2, 2.72), (0, 0, a), bevel=0.0)
        add_cyl(bm, IVORY, 0.52, 0.2, (0, 0, 2.94), segs=18, r2=0.16)
        add_cyl(bm, CRIMSON, 0.53, 0.05, (0, 0, 2.83), segs=18)
        # Lamp cage
        add_cyl(bm, GUN, 0.05, 0.3, (0, 0, 3.12), segs=8)
        add_cyl(bm, GUN, 0.17, 0.05, (0, 0, 3.27), segs=12)
        for a in range(0, 360, 90):
            add_cyl(bm, GUN, 0.016, 0.34, (math.cos(math.radians(a)) * 0.15, math.sin(math.radians(a)) * 0.15, 3.44), segs=6)
        add_cyl(bm, GUN, 0.19, 0.12, (0, 0, 3.66), segs=12, r2=0.05)
    with Part("Lamp") as bm:
        add_cyl(bm, WHITE, 0.11, 0.3, (0, 0, 3.44), segs=12)
    return "air_valve", (2.6, -4.4, 2.6), (0, 0, 1.8), 36


def air_shelter():
    """Gas miners' refuge: a ribbed pressure hut, half buried, with a round door (front = -Y), a lit porthole and its air tanks."""
    r = 2.5
    with Part("Hut", uv=0.24) as bm:
        add_box(bm, SLATE, (7.2, 8.4, 0.5), (0, 0.4, -0.05), bevel=0.2)
        for i, y in enumerate((-2.1, -0.3, 1.5, 3.3)):
            ring(bm, y, 1.76, r, 1.15, [IVORY, SLATE, IVORY, SCORCH, SCORCH, SCORCH, IVORY, CRIMSON if i == 1 else SLATE], (), thick=0.18)
        for y in (-3.0, -1.2, 0.6, 2.4, 4.2):
            rib(bm, y, r + 0.06, 1.15, GUN, size=0.26)
        # End walls
        add_cyl(bm, SLATE, r * 1.06, 0.24, (0, 4.1, 1.15), (90, 0, 0), segs=8)
        add_cyl(bm, SLATE, r * 1.06, 0.24, (0, -2.95, 1.15), (90, 0, 0), segs=8)
        # Door: round hatch in a heavy frame, with a wheel, hinges and a scorched edge where somebody tried to force it
        add_torus(bm, GUN, 1.12, 0.16, (0, -3.12, 1.35), (90, 0, 0), maj_segs=32)
        add_cyl(bm, IVORY, 1.06, 0.18, (0, -3.14, 1.35), (90, 0, 0), segs=28)
        add_cyl(bm, CRIMSON, 0.8, 0.06, (0, -3.24, 1.35), (90, 0, 0), segs=28)
        add_cyl(bm, IVORY, 0.68, 0.08, (0, -3.25, 1.35), (90, 0, 0), segs=28)
        add_torus(bm, BRONZE, 0.36, 0.045, (0, -3.42, 1.2), (90, 0, 0), maj_segs=24)
        for a in (30, 90, 150):
            add_cyl(bm, BRONZE, 0.03, 0.7, (0, -3.42, 1.2), (0, a, 0), segs=8)
        add_cyl(bm, GUN, 0.07, 0.2, (0, -3.34, 1.2), (90, 0, 0), segs=10)
        for z in (0.8, 1.9):
            add_cyl(bm, GUN, 0.1, 0.36, (-1.16, -3.2, z), segs=10)
        for a, l in ((20, 0.5), (42, 0.7), (64, 0.4)):
            add_box(bm, SCORCH, (l, 0.07, 0.24), (math.cos(math.radians(a)) * 1.02, -3.25, 1.35 + math.sin(math.radians(a)) * 1.02), (0, -a, 0), bevel=0.02)
        add_cyl(bm, AMBER, 0.2, 0.05, (0, -3.28, 1.78), (90, 0, 0), segs=16)
        add_torus(bm, GUN, 0.22, 0.04, (0, -3.29, 1.78), (90, 0, 0), maj_segs=18)
        # Step, lamp over the door and two side windows
        add_box(bm, FLOOR, (2.2, 1.3, 0.22), (0, -3.9, 0.2), bevel=0.03)
        add_box(bm, GUN, (1.5, 0.5, 0.12), (0, -3.35, 2.85), (-14, 0, 0), bevel=0.03)
        add_box(bm, GREEN, (0.6, 0.1, 0.08), (0, -3.5, 2.74), bevel=0.0)
        for sx in (-1, 1):
            for y in (-0.3, 1.5):
                add_cyl(bm, AMBER, 0.26, 0.1, (sx * (r + 0.08), y, 1.35), (0, 90, 0), segs=16)
                add_torus(bm, GUN, 0.29, 0.06, (sx * (r + 0.1), y, 1.35), (0, 90, 0), maj_segs=18)
        # Air tanks on the side, joined by pipes, and the vents on the roof
        for i, y in enumerate((-1.9, -1.0)):
            add_cyl(bm, (CRIMSON, IVORY)[i], 0.36, 1.7, (3.15, y, 1.05), segs=16)
            add_sphere(bm, (CRIMSON, IVORY)[i], 0.36, (3.15, y, 1.9), scale=(1, 1, 0.6), segs=16, rings=8)
            add_cyl(bm, BRONZE, 0.07, 0.3, (3.15, y, 2.2), segs=8)
            for z in (0.6, 1.5):
                add_cyl(bm, GUN, 0.375, 0.07, (3.15, y, z), segs=16)
        add_cyl(bm, BRONZE, 0.05, 1.2, (3.15, -1.45, 2.3), (90, 0, 0), segs=8)
        add_cyl(bm, BRONZE, 0.05, 1.2, (2.6, -1.45, 2.3), (0, 90, 0), segs=8)
        for y in (0.6, 2.7):
            add_cyl(bm, GUN, 0.2, 0.8, (-0.5, y, 3.85), segs=12)
            add_cyl(bm, IVORY, 0.4, 0.18, (-0.5, y, 4.28), segs=14, r2=0.14)
        # Signal lamp: three short, three long
        add_cyl(bm, GUN, 0.05, 1.9, (0.9, -2.2, 4.4), segs=8)
        add_cyl(bm, GUN, 0.16, 0.06, (0.9, -2.2, 5.3), segs=12)
        add_cyl(bm, GUN, 0.18, 0.1, (0.9, -2.2, 5.66), segs=12, r2=0.05)
        # Life outside the door: crates, a bench, rope
        crate(bm, (-2.7, -3.4, 0.2), (1.0, 0.8, 0.7), 18, SLATE, CYAN)
        crate(bm, (-2.6, -3.35, 0.9), (0.7, 0.6, 0.5), -12, IVORY)
        for x in (1.5, 2.5):
            add_box(bm, GUN, (0.08, 0.4, 0.45), (x, -3.75, 0.4), bevel=0.01)
        add_box(bm, WOOD, (1.4, 0.45, 0.08), (2.0, -3.75, 0.66), bevel=0.02)
        for i in range(3):
            add_torus(bm, CANVAS, 0.24 - i * 0.02, 0.045, (-1.75, -3.7, 0.25 + i * 0.08), maj_segs=16)
    with Part("Skirt", uv=0.12) as bm:
        rnd = random.Random(5)
        for i in range(22):
            a = i / 22 * math.tau
            x, y = math.sin(a) * 3.3, 0.9 + math.cos(a) * 4.0
            if y < -2.0 and abs(x) < 2.9:
                continue
            s = rnd.uniform(0.8, 1.35)
            add_sphere(bm, DUNE, 1.0, (x, y, -0.3), (s * 1.1, s * 1.2, s * rnd.uniform(0.7, 1.1)), segs=10, rings=6)
    with Part("Signal") as bm:
        add_cyl(bm, WHITE, 0.12, 0.3, (0.9, -2.2, 5.46), segs=12)
    return "air_shelter", (7.5, -10, 5), (0, -0.6, 1.5), 34


def rescue_cork():
    """The Cork: the miners' rescue capsule for one person. Two shells around a seat, open at the front (-Y), a float ring with repulsors."""
    with Part("Capsule", uv=0.5) as bm:
        add_cyl(bm, GUN, 0.95, 0.16, (0, 0, 0.22), segs=20)
        add_cyl(bm, SCORCH, 0.6, 0.18, (0, 0, 0.08), segs=16, r2=0.8)
        # Body: staves like a barrel, the three in front are left out
        n = 14
        for k in range(n):
            a = -90 + (k + 0.5) * 360 / n
            if abs(((a + 90 + 180) % 360) - 180) < 42:
                continue
            x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
            add_box(bm, CRIMSON if k % 7 == 3 else IVORY, (0.405, 0.09, 2.0), (x * 0.86, y * 0.86, 1.3), (0, 0, a + 90), bevel=0.02)
        for z in (0.34, 2.3):
            add_torus(bm, GUN, 0.88, 0.07, (0, 0, z), maj_segs=28)
        add_sphere(bm, IVORY, 0.9, (0, 0, 2.32), scale=(1, 1, 0.55), segs=20, rings=10)
        add_cyl(bm, GUN, 0.3, 0.16, (0, 0, 2.84), segs=14, r2=0.16)
        # Cork ring: a fat float under the dome with four repulsor cups under it
        add_torus(bm, WOOD, 1.12, 0.24, (0, 0.0, 2.32), maj_segs=32, min_segs=12)
        for a in range(45, 360, 90):
            x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
            add_box(bm, BRONZE, (0.16, 0.56, 0.54), (x * 1.12, y * 1.12, 2.32), (0, 0, a - 90), bevel=0.03)
            add_cyl(bm, GUN, 0.2, 0.26, (x * 1.15, y * 1.15, 1.96), segs=12, r2=0.13)
            add_cyl(bm, CYAN, 0.15, 0.04, (x * 1.15, y * 1.15, 1.82), segs=12)
        # Seat, belts and a small console inside
        add_box(bm, WALL, (0.72, 0.6, 0.16), (0, 0.14, 0.72), bevel=0.05)
        add_box(bm, WALL, (0.72, 0.14, 1.1), (0, 0.48, 1.28), (-6, 0, 0), bevel=0.05)
        add_box(bm, GUN, (0.5, 0.45, 0.4), (0, 0.2, 0.45), bevel=0.03)
        for sx in (-1, 1):
            add_box(bm, BRONZE, (0.07, 0.03, 0.95), (sx * 0.17, 0.39, 1.3), (-6, 0, 0), bevel=0.0)
        add_box(bm, CONSOLE, (0.1, 0.34, 0.4), (0.68, -0.1, 1.5), bevel=0.02)
        add_box(bm, GREEN, (0.34, 0.06, 0.06), (0, -0.8, 2.36), bevel=0.0)
    with Part("Door", (-0.86, -0.72, 0), (0, 0, -62), uv=0.5) as bm:
        add_box(bm, IVORY, (0.96, 0.08, 1.86), (-0.4, 0, 1.3), bevel=0.03)
        add_cyl(bm, AMBER, 0.2, 0.1, (-0.4, 0, 1.75), (90, 0, 0), segs=16)
        add_torus(bm, GUN, 0.23, 0.045, (-0.4, 0, 1.75), (90, 0, 0), maj_segs=18)
        add_box(bm, CRIMSON, (0.5, 0.1, 0.07), (-0.4, 0, 1.1), bevel=0.0)
    with Part("Lamp") as bm:
        add_sphere(bm, WHITE, 0.13, (0, 0, 2.99), segs=12, rings=8)
    return "rescue_cork", (2.8, -5.2, 2.6), (0, 0, 1.5), 38


ALL = [crashed_transport, engine_door, hyperdrive_motivator, escape_pod, relay_mast, raider_camp, imperial_terminal, supply_cache,
       data_recorder, beskar_forge, forge_valve, drill_rig, obsidian_sanctum, sanctum_gate, poacher_drill, creature_cage,
       cargo_pod, comm_relay, death_star_bay, tractor_coupling, air_valve, air_shelter, rescue_cork]


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    preview = None
    if "--preview" in args:
        i = args.index("--preview")
        preview = args[i + 1]
        del args[i:i + 2]
    for fn in ALL:
        if args and fn.__name__ not in args:
            continue
        lib.clear_scene()
        name, cam, target, lens = fn()
        tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
        export_glb(os.path.join(OUT_DIR, name + ".glb"))
        print("SET", name, "tris", tris)
        if preview:
            lib.REVIEW_DIR = preview
            lib.render_preview(name + ".png", cam, target, lens=lens, world_bg=(0.16, 0.15, 0.17))


main()
