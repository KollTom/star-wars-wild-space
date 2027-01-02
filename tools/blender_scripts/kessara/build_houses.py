# Outsides of the enterable houses, plus the plants that are scattered over the desert.
# Every house keeps the walls, door and windows of scripts/worlds/enterable_house_builder.gd (front is +z, floor at 0.10).
# Run: blender --background --factory-startup --python build_houses.py
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from city_core import *

PALE = (0.86, 0.69, 0.51)
DW, DH, WT = 1.95, 2.45, 0.42  # door, wall thickness


def shell(w, d, h, mat="plaster", tint=PLASTER, foot=STONE_D, skin=0.14, floor_mat="wood"):
    """Walls around the plan, wide open door and side windows, slab roof."""
    X, Z, k = w / 2 + skin, d / 2 + skin, 0.2  # k: fine grid, or the baked shade behind frames and stones smears over the wall

    def wall(lo, hi):
        gridbox(mat, lo, hi, k, tint)
    wall((-X, -0.6, -Z), (X, h, -d / 2 + WT))
    for s in (-1, 1):
        a, b = sorted((s * X, s * (w / 2 - WT)))
        zi = d / 2 - WT
        wall((a, -0.6, -zi), (b, h, -d * 0.14))
        wall((a, -0.6, d * 0.14), (b, h, zi))
        wall((a, -0.6, -d * 0.14), (b, 1.35, d * 0.14))
        wall((a, 2.35, -d * 0.14), (b, h, d * 0.14))
        for y, dy in ((1.33, 0.14), (2.42, 0.22)):  # sill and lintel
            block("stone", (s * (X - 0.05), y, 0), (0.42, dy, d * 0.28 + 0.4), None, 0.04, jit(PALE), 0.01)
        for zz in (-1, 1):
            block("stone", (s * (X - 0.03), 1.87, zz * d * 0.145), (0.34, 1.0, 0.2), None, 0.04, jit(PALE), 0.01)
        a, b = sorted((s * X, s * DW / 2))
        wall((a, -0.6, d / 2 - WT), (b, h, Z))
    wall((-DW / 2, DH, d / 2 - WT), (DW / 2, h, Z))
    if foot:
        for a, b in (((X, -Z), (-X, -Z)), ((-X, -Z), (-X, Z)), ((X, Z), (X, -Z)), ((-X, Z), (-DW / 2 - 0.35, Z)), ((DW / 2 + 0.35, Z), (X, Z))):
            stone_wall(a, b, -1.0, 0.62, 0.34, 0.5, foot)
    # Door surround and step
    for s in (-1, 1):
        for i in range(4):
            block("stone", (s * (DW / 2 + 0.16), 0.30 + i * 0.60, Z), (0.34 + 0.12 * (i % 2), 0.57, 0.40), None, 0.05, jit(PALE, 0.08), 0.012)
    for i in range(7):
        x = (i - 3) * (DW + 0.7) / 7
        block("stone", (x, DH + 0.24 + 0.05 * math.cos(x), Z), ((DW + 0.7) / 7 - 0.02, 0.44 + (0.10 if i == 3 else 0), 0.44), None, 0.05, jit(PALE, 0.08), 0.012)
    for i in range(3):
        block("stone", ((i - 1) * 0.95, 0.0, d / 2 + 0.62), (0.93, 0.24, 1.15), None, 0.05, jit((0.85, 0.67, 0.50), 0.08), 0.012)
    gridbox(floor_mat, (-w / 2 + 0.1, 0.04, -d / 2 + 0.1), (w / 2 - 0.1, 0.115, d / 2 - 0.02), 0.9, (0.70, 0.56, 0.46))
    block(mat, (0, h + 0.19, 0), (2 * X + 0.12, 0.4, 2 * Z + 0.12), None, 0.10, tint)
    for i in range(3):
        beam("wood", (-w / 2 + 0.3, h - 0.12, (i - 1) * d * 0.3), (w / 2 - 0.3, h - 0.12, (i - 1) * d * 0.3), 0.16, 0.2, (0.5, 0.42, 0.38))
    return X, Z


def roof_edge(X, Z, h, hh=0.42):
    for a, b in (((-X, Z), (X, Z)), ((X, Z), (X, -Z)), ((X, -Z), (-X, -Z)), ((-X, -Z), (-X, Z))):
        coping(a, b, h + 0.36, 0.42, hh)


def quoins(X, Z, h, tint=PALE):
    for sx in (-1, 1):
        for sz in (-1, 1):
            for i in range(int((h - 0.6) / 0.52)):
                k = i % 2
                block("stone", (sx * (X - (0.18 if k else 0.08)), 0.88 + i * 0.52, sz * (Z - (0.08 if k else 0.18))), (0.62 if k else 0.36, 0.48, 0.36 if k else 0.62), None, 0.05, jit(tint, 0.09), 0.015)


def dome(c, R, D, mat="copper", ribs=8, tint=(1, 1, 1), rib_tint=(0.74, 0.62, 0.58)):
    pr = [(R * math.cos(q), D * math.sin(q)) for q in np.linspace(0, math.pi / 2 * 0.95, 8)]
    lathe("stone", c, [(R + 0.22, -0.12), (R + 0.26, 0.05), (R + 0.02, 0.12)], 24, PALE)
    lathe(mat, c, pr, 24, tint)
    for i in range(ribs):
        a = math.tau * (i + 0.5) / ribs
        for (r0, y0), (r1, y1) in zip(pr, pr[1:]):
            q = lambda r, y: (c[0] + (r + 0.02) * math.cos(a), c[1] + y + 0.02, c[2] + (r + 0.02) * math.sin(a))
            beam(mat, q(r0, y0), q(r1, y1), 0.05 * R + 0.04, 0.10, rib_tint, 0.02)


def door_awning(Z, mat, h=3.0, depth=1.7, half=1.65):
    awning([(-half, h, Z + 0.1), (half, h, Z + 0.1), (-half - 0.15, h - 0.45, Z + depth), (half + 0.15, h - 0.45, Z + depth)], mat, 0.14, 7, 5, 0.2)
    for s in (-1, 1):
        beam("wood", (s * (half + 0.05), 1.7, Z + 0.1), (s * (half + 0.05), h - 0.45, Z + depth - 0.1), 0.09, tint=WOOD)


def side_lantern(X, Z, s=1):
    x = s * (DW / 2 + 0.75)
    beam("metal", (x, 2.5, Z), (x, 2.5, Z + 0.5), 0.06, tint=IRON)
    lantern((x, 2.5, Z + 0.45), 0.9, True)


def vent(x, y, z, s=1.0):
    lathe("metal", (x, y, z), [(0.28 * s, 0), (0.28 * s, 0.7 * s), (0.42 * s, 0.75 * s), (0.10 * s, 1.0 * s)], 9, (0.72, 0.62, 0.55))


def antenna(x, y, z, h=2.2):
    beam("metal", (x, y, z), (x, y + h, z), 0.07, tint=IRON)
    for k in range(3):
        beam("metal", (x - 0.42 + k * 0.1, y + h * (0.6 + k * 0.16), z), (x + 0.42 - k * 0.1, y + h * (0.6 + k * 0.16), z), 0.04, tint=IRON)


def dome_homestead():
    w, d, h = 6.0, 5.6, 3.3
    X, Z = shell(w, d, h)
    quoins(X, Z, h)
    roof_edge(X, Z, h)
    dome((0, h + 0.42, 0), 2.15, 1.75)
    door_awning(Z, "cloth_ochre")
    side_lantern(X, Z)
    vent(2.2, h + 0.4, -1.9)
    antenna(-2.3, h + 0.4, -2.0)
    pot(-2.35, 0, Z + 0.6, 1.0)
    pot(-1.8, 0, Z + 0.75, 0.7, (0.62, 0.40, 0.32), 2)
    banner(-X + 0.75, 3.0, Z + 0.1, 0, 1.6, 0.6, "cloth_rust")


def oasis_waystation():
    w, d, h = 6.8, 6.0, 3.4
    X, Z = shell(w, d, h, tint=(1.0, 0.98, 0.94))
    quoins(X, Z, h)
    roof_edge(X, Z, h)
    dome((0.6, h + 0.42, -0.2), 2.2, 2.0)
    dome((-2.4, h + 0.42, 1.7), 0.8, 0.8, ribs=6)
    awning([(-X, 3.1, Z + 0.1), (X, 3.1, Z + 0.1), (-X - 0.3, 2.5, Z + 2.6), (X + 0.3, 2.5, Z + 2.6)], "cloth_teal", 0.3, 12, 6)
    for s in (-1, 1):
        beam("wood", (s * (X + 0.2), -0.6, Z + 2.5), (s * (X + 0.2), 2.75, Z + 2.5), 0.15, tint=WOOD, warp=0.02)
    side_lantern(X, Z)
    side_lantern(X, Z, -1)
    for x, k in ((-2.9, 0), (-2.4, 2), (2.8, 1)):
        pot(x, 0, Z + 0.6, 1.1, kind=k)


def cliff_sanctuary():
    w, d, h = 6.6, 6.2, 3.7
    X, Z = shell(w, d, h, "stone", (0.74, 0.52, 0.40), floor_mat="stone")
    for sx in (-1, 1):  # buttresses like fins of rock
        for z in (-2.2, 2.6):
            block("stone", (sx * (X + 0.25), 1.6, z), (0.9, 4.4, 0.9), yaw_axes(8 * sx), 0.25, (0.70, 0.46, 0.35), 0.08)
            block("stone", (sx * (X + 0.12), 3.9, z), (0.65, 1.3, 0.65), yaw_axes(-12 * sx), 0.2, (0.78, 0.54, 0.41), 0.07)
        lathe("cyan", (sx * 1.95, 0.2, Z + 0.6), [(0.05, 0), (0.22, 0.5), (0.16, 0.9), (0.01, 1.5)], 6)
        lathe("stone", (sx * 1.95, -0.3, Z + 0.6), [(0.55, 0), (0.5, 0.45), (0.3, 0.62)], 8, STONE_D)
    roof_edge(X, Z, h, 0.34)
    dome((0, h + 0.42, 0), 2.35, 1.5, "stone", 10, (0.80, 0.60, 0.46), (0.72, 0.50, 0.38))
    lathe("cyan", (0, h + 1.85, 0), [(0.05, 0), (0.18, 0.35), (0.01, 1.0)], 6)
    banner(-2.4, 3.3, Z + 0.12, 0, 2.2, 0.7, "cloth_teal")
    banner(2.4, 3.3, Z + 0.12, 0, 2.2, 0.7, "cloth_teal")


def smuggler_safehouse():
    w, d, h = 6.2, 5.6, 3.2
    X, Z = shell(w, d, h, tint=(0.92, 0.80, 0.66))
    for x, y, ww, hh, side in ((-1.9, 2.3, 1.3, 1.0, 1), (2.2, 1.6, 1.0, 1.4, 1), (0.6, 2.2, 1.8, 0.9, -1), (-2.0, 1.4, 1.2, 1.2, -1)):  # patched with hull plates
        block("metal", (x, y, side * (Z + 0.03)), (ww, hh, 0.08), None, 0.02, jit((0.66, 0.48, 0.38), 0.15))
    roof_edge(X, Z, h, 0.3)
    dome((-0.5, h + 0.42, -0.3), 2.0, 1.35, "plaster", 0, (0.92, 0.80, 0.66))
    awning([(-X, 3.0, Z + 0.1), (0.2, 3.0, Z + 0.1), (-X - 0.6, 2.4, Z + 2.2), (0.4, 2.45, Z + 2.2)], "cloth_plum", 0.3, 8, 5)
    beam("wood", (-X - 0.5, -0.6, Z + 2.1), (-X - 0.5, 2.6, Z + 2.1), 0.14, tint=WOOD, warp=0.03)
    vent(2.2, h + 0.4, 1.4, 1.2)
    antenna(2.3, h + 0.4, -2.0, 3.0)
    for s in (-1, 1):  # curved ribs over the roof line
        for k in range(5):
            a0, a1 = 0.25 * k, 0.25 * (k + 1)
            beam("bone", (s * (X + 0.3 - math.sin(a0) * 0.8), h * a0 / 1.0 - 0.4, -Z + 0.7), (s * (X + 0.3 - math.sin(a1) * 0.8), h * a1 - 0.4, -Z + 0.7), 0.32 - 0.04 * k, tint=(0.88, 0.80, 0.66), bevel=0.1)
    crate(2.7, 0, Z + 0.7, 0.8, 14)
    barrel(3.3, 0, Z + 0.2, 0.9)
    side_lantern(X, Z)


def salvage_shack():
    w, d, h = 5.6, 5.2, 3.1
    X, Z = shell(w, d, h, "metal", (0.66, 0.48, 0.38), None, 0.10, "metal")
    for side, zz in ((0, Z), (1, -Z)):
        x = -X
        while x < X - 0.3:
            ww = rng.uniform(0.6, 1.2)
            if side or abs(x + ww / 2) > DW / 2 + ww / 2 + 0.3:
                hh = rng.uniform(1.6, 2.9)
                block("metal", (min(x + ww / 2, X - ww / 2), hh / 2, zz + (0.05 if zz > 0 else -0.05)), (ww, hh, 0.07), [(1, rng.uniform(-.03, .03), 0), (0, 1, 0), (0, 0, 1)], 0.02,
                      jit(rng.choice(((0.72, 0.46, 0.33), (0.55, 0.56, 0.56), (0.80, 0.62, 0.42), (0.50, 0.34, 0.28))), 0.12))
            x += ww * 0.92
    for i in range(8):  # corrugated roof, tilted
        block("metal", (-X - 0.1 + (i + 0.5) * (2 * X + 0.5) / 8, h + 0.75, 0.2), ((2 * X + 0.5) / 8 - 0.02, 0.08, 2 * Z + 1.6), [(1, 0, 0), (0, 0.99, 0.13), (0, -0.13, 0.99)], 0.02, jit((0.70, 0.50, 0.38), 0.15))
    lathe("metal", (1.7, h + 0.9, -1.2), [(0.7, 0), (0.75, 0.2), (0.75, 1.0), (0.4, 1.35)], 12, (0.55, 0.50, 0.50))
    antenna(-2.0, h + 0.8, -1.6, 2.6)
    with at((-3.9, 0, 0.6), 70):  # half an engine beside the wall
        lathe("metal", (0, 0.2, 0), [(0.7, 0), (0.85, 0.3), (0.85, 1.3), (0.55, 1.7), (0.6, 1.8)], 14, (0.60, 0.52, 0.48))
        lathe("dark", (0, 1.99, 0), [(0.45, 0), (0.45, 0.03)], 12)
    crate(2.4, 0, Z + 0.8, 0.8, 30, "metal")
    crate(2.2, 0.8, Z + 0.8, 0.5, 60)
    side_lantern(X, Z)


def imperial_bunker():
    w, d, h = 7.6, 6.8, 3.6
    grey = (0.46, 0.45, 0.49)
    X, Z = shell(w, d, h, "metal", grey, None, 0.12, "metal")
    for sx in (-1, 1):
        for z in np.linspace(-Z + 0.5, Z - 0.5, 4):  # sloped armour ribs
            if abs(z) < 1.2:
                continue
            block("metal", (sx * (X + 0.38), 1.55, z), (0.8, 4.0, 0.7), [(0.97, 0.24 * sx, 0), (-0.24 * sx, 0.97, 0), (0, 0, 1)], 0.06, jit((0.38, 0.38, 0.42), 0.06))
        for x in (2.2, 3.5):
            block("metal", (sx * x, 1.55, Z + 0.32), (0.75, 4.0, 0.7), [(1, 0, 0), (0, 0.97, -0.24), (0, 0.24, 0.97)], 0.06, jit((0.38, 0.38, 0.42), 0.06))
        beam("red", (sx * 1.45, 0.4, Z + 0.22), (sx * 1.45, 2.5, Z + 0.22), 0.07, bevel=0)
    block("metal", (0, h + 0.5, 0), (2 * X + 0.9, 0.35, 2 * Z + 0.9), None, 0.12, (0.34, 0.34, 0.38))
    block("metal", (0, h + 0.95, -0.4), (4.4, 0.7, 3.8), None, 0.18, grey)
    lathe("metal", (0, h + 1.25, -0.4), [(1.2, 0), (1.1, 0.5), (0.5, 0.75)], 12, (0.36, 0.36, 0.40))
    for x in (-0.22, 0.22):
        beam("metal", (x, h + 1.65, 0.2), (x, h + 1.75, 2.3), 0.12, tint=(0.24, 0.24, 0.27))
    lathe("metal", (2.7, h + 0.6, -2.2), [(0.12, 0), (0.08, 2.4), (0.9, 2.9), (0.95, 3.0), (0.1, 2.7)], 14, (0.62, 0.62, 0.66))
    beam("red", (-2.8, h + 0.6, -2.2), (-2.8, h + 3.2, -2.2), 0.05, bevel=0)
    block("metal", (0, DH + 0.75, Z + 0.2), (3.6, 0.5, 0.7), None, 0.08, (0.34, 0.34, 0.38))
    beam("red", (-1.5, DH + 0.62, Z + 0.56), (1.5, DH + 0.62, Z + 0.56), 0.06, bevel=0)


def ranger_watchtower():
    w, d, h = 5.4, 5.4, 4.2
    X, Z = shell(w, d, h, "stone", (0.80, 0.60, 0.45))
    quoins(X, Z, h)
    for sx in (-1, 1):  # look-out deck on timber brackets
        for sz in (-1, 1):
            beam("wood", (sx * X, h - 1.0, sz * X), (sx * (X + 0.7), h + 0.3, sz * (X + 0.7)), 0.2, tint=WOOD)
            beam("wood", (sx * w * 0.38, h + 0.3, sz * w * 0.38), (sx * w * 0.38, h + 2.95, sz * w * 0.38), 0.24, tint=WOOD, warp=0.02)
    for i in range(12):
        block("wood", (-X - 0.7 + (i + 0.5) * (2 * X + 1.4) / 12, h + 0.42, 0), ((2 * X + 1.4) / 12 - 0.03, 0.1, 2 * X + 1.4), None, 0.02, jit(WOOD, 0.12))
    e = X + 0.6
    for a, b in (((-e, e), (e, e)), ((e, e), (e, -e)), ((e, -e), (-e, -e)), ((-e, -e), (-e, e))):
        for k in range(4):
            q = Vector((a[0], h + 0.4, a[1])).lerp(Vector((b[0], h + 0.4, b[1])), k / 4)
            beam("wood", q, q + Vector((0, 1.0, 0)), 0.12, tint=WOOD)
        beam("wood", (a[0], h + 1.4, a[1]), (b[0], h + 1.4, b[1]), 0.12, tint=WOOD)
        beam("wood", (a[0], h + 0.9, a[1]), (b[0], h + 0.9, b[1]), 0.08, tint=WOOD)
    lathe("copper", (0, h + 2.9, 0), [(3.7, 0), (3.75, 0.12), (2.2, 0.95), (0.7, 1.75), (0.15, 2.3)], 8)
    beam("metal", (0, h + 5.1, 0), (0, h + 7.4, 0), 0.07, tint=IRON)
    banner(0.5, h + 7.2, 0, 0, 0.7, 1.0, "cloth_teal")
    lantern((0, h + 2.8, 0), 1.6, True)
    side_lantern(X, Z)


def tent(kind):
    """Small camp shelter used in the outer regions."""
    awning([(-2.0, 2.7, 0), (2.0, 2.7, 0), (-2.4, 0.35, 2.3), (2.4, 0.35, 2.3)], kind, 0.25, 8, 6, 0.1)
    awning([(2.0, 2.7, 0), (-2.0, 2.7, 0), (2.4, 0.35, -2.3), (-2.4, 0.35, -2.3)], kind, 0.25, 8, 6, 0.1)
    for s in (-1, 1):
        beam("wood", (s * 2.0, -0.4, 0), (s * 2.0, 3.0, 0), 0.13, tint=WOOD, warp=0.02)
    crate(1.2, 0, -0.5, 0.6, 20)


def cairn():
    y = -0.15
    for i, s in enumerate((0.95, 0.75, 0.6, 0.42, 0.28)):
        hh = 0.34 - 0.03 * i
        block("stone", (rng.uniform(-.06, .06), y + hh / 2, rng.uniform(-.06, .06)), (s, hh, s * 0.85), yaw_axes(rng.uniform(0, 90)), 0.10, jit((0.78, 0.58, 0.44), 0.12), 0.05)
        y += hh - 0.02
    lathe("glow", (0, y, 0), [(0.05, 0), (0.09, 0.08), (0.03, 0.2)], 6)


def scrub():
    for i in range(4):
        a = i * 1.7
        tuft(math.cos(a) * 0.3 * (i > 0), 0, math.sin(a) * 0.3 * (i > 0), 1.5 - 0.15 * i)


def main():
    reset()
    for fn in (dome_homestead, oasis_waystation, cliff_sanctuary, smuggler_safehouse, salvage_shack, imperial_bunker, ranger_watchtower):
        with group("house_" + fn.__name__):
            fn()
    plants = [("palm_a", lambda: palm(0, 0, 0, 7.4, 1.0)), ("palm_b", lambda: palm(0, 0, 0, 5.4, 0.7)), ("palm_c", lambda: palm(0, 0, 0, 9.2, 1.6)), ("agave", lambda: agave(0, 0, 0, 1.0)),
              ("scrub", scrub), ("cairn", cairn), ("tent_ochre", lambda: tent("cloth_ochre")), ("tent_plum", lambda: tent("cloth_plum"))]
    for name, fn in plants:
        with group(name):
            fn()
    COLS.clear()  # the game keeps its own collision for all of these
    LANTERNS.clear()
    finish("kessara_houses.glb", rays=20, alone=True)


main()
