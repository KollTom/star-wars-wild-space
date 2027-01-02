# Builds Mos Vespera on the ground prepared by land.py. City features stand where kessara_places.gd (NEW_CITY) says.
# Run: blender --background --factory-startup --python build_city.py [-- draft]
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from city_core import *

T = 5.0  # terrace and north yard
PALE = (0.86, 0.69, 0.51)
DARKWOOD = (0.5, 0.42, 0.38)


# ---------------------------------------------------------------- building blocks
def string(a, b, sag, n, bulb=0.62):
    a, b = Vector(a), Vector(b)
    prev = a
    for i in range(1, n * 2 + 1):
        t = i / (n * 2)
        p = a.lerp(b, t) - Vector((0, sag * 4 * t * (1 - t), 0))
        beam("metal", prev, p, 0.03, tint=(0.25, 0.2, 0.2), bevel=0)
        if i % 2:
            lathe("glow", p - Vector((0, 0.34 * bulb, 0)), [(0.06 * bulb, 0), (0.13 * bulb, 0.10 * bulb), (0.11 * bulb, 0.26 * bulb)], 6)
            lathe("metal", p - Vector((0, 0.09 * bulb, 0)), [(0.14 * bulb, 0), (0.03, 0.09 * bulb)], 6, IRON)
        prev = p


def pole(x, y, z, h):
    beam("wood", (x, y - 0.2, z), (x + rng.uniform(-.08, .08), y + h, z), 0.19, tint=DARKWOOD, warp=0.02, col=True)


def town_wall(a, b, y0, h):
    """Plastered wall on a stone foot with piers and stepped merlons."""
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    yaw = math.degrees(math.atan2(out.x, out.z))
    with at(((a[0] + b[0]) / 2, y0, (a[1] + b[1]) / 2), yaw):
        x = L / 2
        gridbox("plaster", (-x, 0.6, -0.42), (x, h, 0.42), 1.1, PLASTER, 0.05, True)
        stone_wall((-x, 0), (x, 0), -0.9, 1.25, 1.15, 0.62)
        coping((-x, 0), (x, 0), h - 0.02, 1.15, 0.24)
        n = max(1, int(L / 2.3))
        for i in range(n):
            if rng.random() > 0.12:
                block("stone", ((i + 0.5) * L / n - x, h + 0.55, 0), (rng.uniform(0.95, 1.3), 0.72, 0.62), None, 0.07, jit(PALE), 0.03, True)
        m = max(1, round(L / 6.5))
        for i in range(1, m):
            px = i * L / m - x
            for s in (-1, 1):
                for k, (w, dep) in enumerate(((1.5, 0.75), (1.25, 0.55), (1.0, 0.36))):
                    y = -0.4 + k * h * 0.31
                    block("stone", (px, y + h * 0.155, s * (0.42 + dep / 2)), (w, h * 0.31 + 0.02, dep), None, 0.08, jit(STONE, 0.07), 0.03, k == 0)


def gate(x, y, z, yaw, r=3.1, flag="cloth_rust"):
    """Town gate: arched passage between two square towers. Passage runs along local z."""
    with at((x, y, z), yaw):
        gate_arch(0.0, -0.95, 0.95, -r - 0.9, r + 0.9, 0.0, r, 2.5, 6.6)
        for s in (-1, 1):
            cx = s * (r + 1.9)
            gridbox("plaster", (cx - 1.5, -0.5, -1.7), (cx + 1.5, 8.6, 1.7), 0.9, PLASTER, 0.18, True)
            block("stone", (cx, 0.2, 0), (3.4, 1.7, 3.8), None, 0.12, STONE_D, 0.03, True)
            block("stone", (cx, 8.75, 0), (3.2, 0.34, 3.6), None, 0.08, PALE, 0.02)
            for zz in (-1.72, 1.72):
                arched_opening((cx, 5.2, zz - math.copysign(0.14, zz)), 0 if zz > 0 else 180, 0.62, 1.35, "lit", 0.2)
                banner(cx, 4.7, zz + math.copysign(0.1, zz), 0, 2.5, 1.0, flag)
            for yy in range(8):  # quoins
                for zz in (-1.62, 1.62):
                    block("stone", (cx + s * (1.42 - 0.02 * yy), 1.4 + yy * 0.86, zz), (0.62 if yy % 2 else 0.42, 0.76, 0.42 if yy % 2 else 0.62), None, 0.05, jit(PALE, 0.08), 0.015)
            dome = [(1.62 * math.cos(t), 9.0 + 1.35 * math.sin(t)) for t in np.linspace(0, math.pi / 2 * 0.93, 6)]
            lathe("copper", (cx, 0, 0), [(1.72, 8.9), (1.8, 9.02), (1.62, 9.12)], 20, (0.8, 0.7, 0.66))
            lathe("copper", (cx, 0, 0), dome, 20, (1, 1, 1), True)
            beam("metal", (cx, 10.3, 0), (cx, 11.7, 0), 0.06, tint=IRON)


def stall_counter(w, d=0.9, mat="wood", tint=(0.72, 0.56, 0.44)):
    block(mat, (0, 0.45, 0), (w, 0.9, d), None, 0.04, tint, 0.01, True)
    block(mat, (0, 0.94, 0), (w + 0.25, 0.09, d + 0.22), None, 0.02, tuple(min(1, c * 1.28) for c in tint))


def rug(x, y, z, yaw, w, d, mat):
    with at((x, y + 0.03, z), yaw):
        n = 6
        vs = [((i / n - 0.5) * w, rng.uniform(0, 0.02), s * d / 2) for i in range(n + 1) for s in (-1, 1)]
        bk(mat).add(vs, [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(n)], (1, 1, 1), [(v[0], (v[2] / d + 0.5) * 0.95) for v in vs])


def planter(x, y, z, r=1.1, tree=0.0):
    for i in range(10):
        a = math.tau * i / 10
        o = Vector((math.cos(a), 0, math.sin(a)))
        block("stone", Vector((x, y + 0.27, z)) + o * r, (math.tau * r / 10 - 0.03, 0.56, 0.34), [(-o.z, 0, o.x), (0, 1, 0), o], 0.06, jit(STONE, 0.09), 0.02)
    lathe("clay", (x, y, z), [(r, 0), (r, 0.42)], 10, (0.52, 0.36, 0.28))
    lathe(None, (x, y, z), [(r + 0.17, 0), (r + 0.17, 0.55)], 10, col=True)
    if tree:
        palm(x, y + 0.4, z, tree)
    for i in range(4):
        a = rng.uniform(0, math.tau)
        q = (x + math.cos(a) * r * 0.6, y + 0.42, z + math.sin(a) * r * 0.6)
        agave(*q, rng.uniform(0.6, 0.95)) if i % 2 else tuft(*q, 1.4)


def cargo(x, y, z, yaw):
    """Hover cart with load."""
    with at((x, y, z), yaw):
        block("metal", (0, 0.42, 0), (2.4, 0.2, 1.3), None, 0.05, (0.66, 0.50, 0.40), 0.01, True)
        for s in (-1, 1):
            block("metal", (s * 0.8, 0.22, 0), (0.55, 0.22, 1.15), None, 0.05, (0.42, 0.38, 0.40))
            block("cyan", (s * 0.8, 0.1, 0), (0.4, 0.04, 0.9), None, 0.0)
            beam("metal", (-1.15, 0.5, s * 0.6), (1.15, 0.5, s * 0.6), 0.07, 0.24, IRON)
        beam("metal", (1.2, 0.5, 0.45), (1.7, 1.15, 0.45), 0.06, tint=IRON)
        beam("metal", (1.2, 0.5, -0.45), (1.7, 1.15, -0.45), 0.06, tint=IRON)
        beam("metal", (1.7, 1.15, -0.5), (1.7, 1.15, 0.5), 0.07, tint=IRON)
        crate(-0.6, 0.52, 0.1, 0.72, 8)
        crate(0.35, 0.52, -0.15, 0.6, -14, "metal")
        barrel(0.85, 0.52, 0.25, 0.6)
        lathe("clay", (-0.1, 0.52, 0.42), [(0.22, 0), (0.30, 0.18), (0.24, 0.42), (0.08, 0.5)], 8, (0.76, 0.62, 0.42))


def clothes_line(a, b, n=5):
    a, b = Vector(a), Vector(b)
    beam("metal", a, b, 0.025, tint=(0.3, 0.25, 0.22), bevel=0)
    yaw = math.degrees(math.atan2(-(b - a).z, (b - a).x))
    for i in range(n):
        p = a.lerp(b, (i + 0.7) / (n + 0.4))
        banner(p.x, p.y, p.z, yaw, rng.uniform(0.7, 1.3), rng.uniform(0.5, 0.95), rng.choice(("cloth_rust", "cloth_ochre", "cloth_teal", "cloth_plum")))


# ---------------------------------------------------------------- terrace
def terrace():
    floor("flag", [(-38, 13.8), (-17.4, 14.2), (-15.2, 4), (-10.2, -4.4), (-7.2, -4.4), (-7.2, -13), (-0.8, -13), (-0.8, -4.4), (7.4, -4.4), (9.0, -30), (-26, -30), (-38, -22)], T, 1.3, skirt=5.8)
    for a, b in (((-0.8, -4.2), (7.2, -4.2)), ((-0.8, -13.2), (-0.8, -4.2)), ((-7.2, -4.2), (-7.2, -13.2)), ((-10.2, -4.2), (-7.2, -4.2)), ((-15.2, 4), (-10.2, -4.2)),
                 ((-17.4, 14.5), (-15.2, 4)), ((7.2, -4.2), (8.8, -28)), ((-41, 14.4), (-17.4, 14.4))):
        stone_wall(a, b, -0.4 if a != (7.2, -4.2) else -1, T)
        coping(a, b, T - 0.02)
    for x, z, w in ((-0.8, -4.2, 0), (-7.2, -4.2, 0), (7.2, -4.2, 0), (-15.2, 4, 28), (-10.2, -4.2, 28), (-17.4, 14.4, 14)):
        block("stone", (x, T / 2 + 0.5, z), (1.5, T + 1.3, 1.5), yaw_axes(w), 0.12, jit(STONE), 0.03, True)
        block("stone", (x, T + 1.25, z), (1.75, 0.28, 1.75), yaw_axes(w), 0.09, PALE, 0.02)
    stairs((-4, -3.6), (-4, -13), 0, T, 5.6, 26)
    for pts in ([(-0.2, -5.0), (6.4, -5.0)], [(-10.8, -4.4), (-15.4, 3.2)], [(-15.9, 4.8), (-17.6, 13.4)], [(7.3, -5.4), (8.2, -20)], [(8.2, -20), (8.7, -29)],
                [(-0.8, -5.3), (-0.8, -12.8)], [(-7.2, -5.3), (-7.2, -12.8)], [(-18.2, 14.0), (-28.2, 14.0)], [(-30.9, 14.0), (-37, 14.0)]):
        railing(pts, T)
    # Second way up, along the terrace wall behind the cantina
    stairs((-19.6, 15.9), (-28.3, 15.9), 0, T, 2.2, 24)
    railing([(-19.8, 17.0), (-28.3, 17.0)], [0.1, T])
    gridbox("stone", (-31.0, -0.4, 14.6), (-28.2, T - 0.02, 17.1), 1.0, STONE_D, 0, True)
    block("stone", (-29.6, T - 0.06, 15.7), (2.9, 0.16, 2.9), None, 0.04, PALE, 0.0, True)
    railing([(-28.4, 17.0), (-30.8, 17.0)], T)
    railing([(-30.8, 17.0), (-30.8, 14.5)], T)

    # Lantern arch at the foot of the wide stairs
    for sx in (-1, 1):
        x = -4 + sx * 3.3
        block("stone", (x, 1.1, -2.9), (0.95, 2.3, 0.95), None, 0.10, jit(STONE), 0.03, True)
        block("stone", (x, 2.35, -2.9), (1.15, 0.24, 1.15), None, 0.07, PALE, 0.02)
        lantern((x, 3.45, -2.55), 1.0)
        beam("metal", (x, 2.4, -2.9), (x, 3.45, -2.9), 0.07, tint=IRON)
        beam("metal", (x, 3.42, -2.95), (x, 3.42, -2.5), 0.05, tint=IRON)
    for i in range(13):
        t0, t1 = math.pi * i / 13, math.pi * (i + 1) / 13
        for rr, w in ((3.3, 0.13), (2.95, 0.08)):
            beam("metal", (-4 + rr * math.cos(t0), 2.4 + rr * 0.62 * math.sin(t0), -2.9), (-4 + rr * math.cos(t1), 2.4 + rr * 0.62 * math.sin(t1), -2.9), w, 0.22, IRON)
    lantern((-4, 4.2, -2.9), 1.7, True)
    tower(T)
    gatehouse(T)
    gate_arch(T)

    # Rust awning on the gatehouse, tea corner beside it
    awning([(3.2, T + 4.1, -14.7), (6.0, T + 4.1, -14.7), (3.0, T + 3.0, -12.4), (6.2, T + 3.05, -12.3)], "cloth_rust", 0.22, 8, 5)
    for x in (3.05, 6.15):
        beam("wood", (x, T, -12.4), (x, T + 3.2, -12.4), 0.12, tint=WOOD, col=True)
    table(4.7, T, -13.4, 0.55, 3)
    lantern((4.6, T + 3.2, -13.2), 0.9, True)
    table(3.2, T, -8.4, 0.6, 4)
    bench(5.9, T, -9.6, 90, 2.0)
    planter(1.2, T, -11.2, 0.8)
    pot(6.6, T, -6.2, 1.1)
    pot(6.2, T, -5.7, 0.8, (0.62, 0.40, 0.32), 2)
    crate(-0.5, T, -15.6, 0.8, 12)
    barrel(-8.6, T, -15.7)
    barrel(-9.3, T, -15.3, 0.85)
    string((-10.1, 12.2, -10.0), (0.6, 12.4, -14.2), 1.5, 7)
    string((5.9, 11.4, -14.0), (9.2, 7.2, -5.2), 0.8, 4)
    pole(9.1, -0.2, -5.15, 7.8)
    string((-11.4, 9.6, -8.2), (-16.4, 8.6, 9.5), 1.3, 7)
    pole(-16.4, T, 9.5, 3.8)

    # West terrace: house yard, trader, roof garden
    string((-16.4, 8.6, 9.5), (-29.2, 9.0, 12.6), 1.2, 6)
    pole(-29.2, T, 12.6, 4.2)
    clothes_line((-31.0, T + 2.5, 0.5), (-31.4, T + 2.4, 7.5), 6)
    pole(-31.0, T, 0.5, 2.7)
    pole(-31.4, T, 7.5, 2.6)
    with at((-20.4, T, 8.4), 120):
        stall_counter(2.6)
        for i in range(2):
            goods(-1.2 + i * 1.2, -0.1 + i * 1.2, 1.05, 0, np.eye(3), np.zeros(3), [FRUIT[2 + i]])
        awning([(-1.6, 3.0, -1.1), (1.6, 3.0, -1.1), (-1.8, 2.3, 1.1), (1.8, 2.3, 1.1)], "cloth_plum", 0.2, 8, 5)
        for sx in (-1, 1):
            beam("wood", (sx * 1.6, -0.1, -1.1), (sx * 1.6, 3.05, -1.1), 0.12, tint=WOOD, col=True)
            beam("wood", (sx * 1.75, -0.1, 1.05), (sx * 1.75, 2.35, 1.05), 0.12, tint=WOOD, col=True)
        lantern((0, 2.3, 0.3), 0.9, True)
    planter(-34.5, T, 10.6, 1.2, 5.0)
    planter(-20.0, T, -5.6, 1.1)
    bench(-22.6, T, -5.8, 0, 2.0)
    lamp_post(0.1, T, -6.6, 200, False)
    lamp_post(-28.0, T, -1.8, 20)


# ---------------------------------------------------------------- lower town
LOWER = [(-15.0, 4), (-10, -4), (7, -4), (10.6, -4), (11.4, -1), (11.4, 5), (8.6, 8.8), (2.6, 10.4), (0.2, 13.4), (-1.2, 18), (-1.2, 47), (-3, 48.4), (-14, 52),
         (-26, 54), (-34, 53.6), (-41, 52), (-48, 51), (-55, 43), (-57.6, 36), (-58.6, 30), (-57.6, 24), (-57, 19), (-50, 10), (-43, 13), (-17.2, 14.6)]


def plaza():
    # Cistern
    for i in range(14):
        a = math.tau * i / 14
        o = Vector((math.cos(a), 0, math.sin(a)))
        for y, h, w in ((0.28, 0.56, 0.50), (0.66, 0.20, 0.66)):
            block("stone", Vector((1.2, y, 4.6)) + o * 1.45, (2 * math.pi * 1.45 / 14 - 0.03, h, w), [(-o.z, 0, o.x), (0, 1, 0), o], 0.06, jit(STONE, 0.09), 0.02)
    lathe("dark", (1.2, 0, 4.6), [(1.25, 0.1), (1.25, 0.42)], 14)
    lathe(None, (1.2, 0, 4.6), [(1.75, 0), (1.75, 0.76)], 14, col=True)
    for sx in (-1, 1):  # winch over the well
        beam("wood", (1.2 + sx * 1.5, 0.6, 4.6), (1.2 + sx * 1.3, 2.7, 4.6), 0.15, tint=WOOD, warp=0.02)
    beam("wood", (-0.3, 2.6, 4.6), (2.7, 2.6, 4.6), 0.14, tint=WOOD)
    lathe("wood", (1.2, 2.05, 4.6), [(0.16, 0), (0.22, 0.3), (0.2, 0.32)], 8, WOOD)
    beam("metal", (1.2, 2.3, 4.6), (1.2, 2.6, 4.6), 0.03, tint=IRON, bevel=0)
    pot(3.1, 0, 5.3, 1.0, kind=2)
    pot(3.5, 0, 4.6, 0.8, (0.62, 0.40, 0.32))
    lamp_post(-9.6, 0, 13.4, 150)
    lamp_post(10.4, 0, 6.0, 160)
    # Rim parapet; open at the bridge and at the stairs down
    parapet([(11.6, 4.9), (8.8, 9.0), (2.8, 10.7), (0.4, 13.6), (-0.9, 17.8)], 0)
    parapet([(-0.9, 22.4), (-0.9, 30.5), (-0.9, 38.5), (-0.9, 46.6)], 0)
    parapet([(7.8, -4.3), (10.8, -4.1), (11.6, -0.9)], 0)
    for x, z, s in ((-2.0, 13.9, 1.2), (-1.8, 17.2, 0.9), (1.6, 11.3, 1.0), (7.7, 8.7, 0.9), (-14.6, 5.2, 1.0), (-9.8, -3.3, 1.0), (6.6, -3.4, 0.9), (-1.5, 24.6, 1.1), (-0.6, 5.2, 1.0),
                    (-23.0, 17.5, 1.0), (-36.0, 30.6, 1.2), (-52.5, 41.5, 1.3), (-2.0, 44.6, 1.2), (-31.0, 50.5, 1.1), (-15.5, 48.8, 1.0)):
        tuft(x, 0, z, s)
    for x, y, z, s in ((3.0, -0.6, 13.3, 1.6), (6.3, -1.4, 14.1, 1.4), (8.9, -1.9, 16.2, 1.3), (1.4, -1.3, 15.8, 1.3)):
        tuft(x, y, z, s)

    # Workbench corner: canopy on the terrace wall
    awning([(-15.75, 3.9, 6.6), (-16.75, 3.9, 11.8), (-12.6, 2.85, 7.2), (-13.4, 2.85, 12.2)], "cloth_ochre", 0.35, 8, 6)
    for x, z in ((-12.7, 7.2), (-13.5, 12.1)):
        beam("wood", (x, -0.1, z), (x, 3.05, z), 0.15, tint=WOOD, warp=0.02, col=True)
    crate(-15.2, 0, 11.7, 0.8, 15)
    crate(-15.1, 0.8, 11.7, 0.55, 40, "metal")
    barrel(-15.0, 0, 6.7)
    lantern((-14.4, 3.1, 9.2), 1.0, True)
    for q in ((-14.9, 0, 12.7),):
        pot(*q, 1.1)

    # Mission corner: a mast with banners, strings to the workbench and the broker
    pole(-3.6, 0, 11.9, 4.6)
    banner(-3.6, 4.3, 12.05, 0, 1.9, 0.8, "cloth_teal")
    string((-3.6, 4.5, 11.9), (-12.7, 3.0, 7.2), 0.7, 7)
    string((-3.6, 4.5, 11.9), (9.4, 3.9, 6.9), 1.0, 9)
    bench(-7.2, 0, 24.6, 0, 2.0)
    cargo(-17.3, 0, 17.8, 75)
    planter(-18.6, 0, 24.6, 1.15, 6.4)
    planter(-9.0, 0, 28.4, 1.0)


def overlook():
    y = -2.6
    floor("flag", [(3.6, 18.0), (9, 18.6), (15, 19.4), (21, 21.6), (21.8, 32), (22, 36), (3.6, 36)], y, skirt=3.0)
    stairs((3.9, 20.1), (-1.4, 20.1), y, 0, 3.8, 15)
    for z in (18.0, 22.2):  # stair cheeks
        a, b = Vector((4.1, y - 0.1, z)), Vector((-1.2, -0.1, z))
        d = (b - a).normalized()
        s = Vector((0, 0, 1))
        block("stone", (a + b) / 2 - Vector((0, 0.15, 0)), ((b - a).length, 1.0, 0.5), [d, s.cross(d), s], 0.08, STONE, 0.02, True)
        railing([(4.0, z), (-0.6, z)], [y + 0.35, -0.02])
    parapet([(5.6, 18.2), (9.2, 18.8), (15, 19.6), (20.8, 21.7)], y, 0.55)
    railing([(9.6, 18.9), (14.6, 19.5)], y + 0.75, 0.75)
    railing([(15.4, 19.7), (20.4, 21.5)], y + 0.75, 0.75)
    lamp_post(19.8, y, 23.0, 170)
    lamp_post(4.6, y, 24.2, 20, False)
    stone_wall((3.7, 22.6), (3.7, 36.0), y - 0.4, 0.4, 0.8)
    coping((3.7, 22.6), (3.7, 36.0), 0.38, 1.0)
    # Look-out: benches, telescope, planters, a cooking fire
    bench(9.0, y, 20.4, 8, 2.2)
    bench(14.2, y, 21.1, 8, 2.2)
    with at((17.8, y, 22.6), 20):
        for i in range(3):
            a = math.tau * i / 3
            beam("wood", (math.cos(a) * 0.45, 0, math.sin(a) * 0.45), (0, 1.25, 0), 0.07, tint=DARKWOOD)
        beam("copper", (0, 1.25, 0.35), (0, 1.55, -0.6), 0.16, tint=(0.95, 0.85, 0.7))
        beam("copper", (0, 1.52, -0.5), (0, 1.60, -0.8), 0.22, tint=(0.95, 0.85, 0.7))
    planter(19.4, y, 32.6, 1.2, 6.0)
    planter(6.0, y, 33.6, 1.0, 4.6)
    for i in range(9):
        a = math.tau * i / 9
        block("stone", (12.2 + math.cos(a) * 0.8, y + 0.14, 30.2 + math.sin(a) * 0.8), (0.5, 0.3, 0.34), yaw_axes(math.degrees(-a) + 90), 0.08, jit(STONE_D, 0.15), 0.03)
    lathe("glow", (12.2, y, 30.2), [(0.45, 0.02), (0.3, 0.12), (0.05, 0.4)], 7)
    LANTERNS.append(Vector((12.2, y + 0.9, 30.2)))
    bench(12.2, y, 32.4, 0, 2.0)
    bench(9.8, y, 30.0, 90, 1.7)
    rug(14.9, y, 30.4, 80, 2.2, 1.5, "cloth_rust")
    awning([(8.2, y + 3.0, 35.6), (17.2, y + 3.0, 35.4), (8.0, y + 2.6, 32.9), (17.4, y + 2.6, 32.8)], "cloth_ochre", 0.4, 12, 5)
    for x, z in ((8.1, 32.9), (17.3, 32.8), (8.3, 35.5), (17.1, 35.4)):
        beam("wood", (x, y - 0.1, z), (x, y + 3.05, z), 0.14, tint=WOOD, warp=0.02, col=True)
    barrel(4.9, y, 26.0)
    pot(5.0, y, 26.9, 1.1)
    pot(4.8, y, 27.6, 0.9, (0.6, 0.4, 0.33), 1)
    crate(5.1, y, 29.0, 0.85, 10)
    for x, z, s in ((4.2, 18.6, 1.3), (20.6, 25.0, 1.2), (20.9, 30.4, 1.2)):
        tuft(x, y, z, s)


def cantina():
    """12 x 12 m, enterable, front to the plaza."""
    H = 4.3
    with at((-29, 0, 24.5), 90):
        w, t = 6.0, 0.6
        gridbox("plaster", (-w, -0.3, -w), (w, H, -w + t), 0.9, PLASTER, 0, True)
        for s in (-1, 1):
            a, b = sorted((s * w, s * (w - t)))
            gridbox("plaster", (a, -0.3, -w + t), (b, H, w - t), 0.9, PLASTER, 0, True)
        gate_arch(0.0, w - t, w, -w, w, 0.0, 1.35, 1.75, H)
        block("stone", (0, 0.35, -w - 0.02), (2 * w + 0.3, 1.0, 0.3), None, 0.08, STONE_D, 0.02)
        for s in (-1, 1):
            block("stone", (s * (w + 0.02), 0.35, 0), (0.3, 1.0, 2 * w + 0.3), None, 0.08, STONE_D, 0.02)
            block("stone", (s * 3.9, 0.35, w + 0.02), (4.3, 1.0, 0.3), None, 0.08, STONE_D, 0.02, True)
            for z in (-3.2, 0.2, 3.4):
                arched_opening((s * w, 1.35, z), s * 90, 0.95, 1.7, "lit", 0.24)
            arched_opening((s * 3.7, 1.35, w), 0, 1.05, 1.75, "lit", 0.24)
            for zz in (-w, w):  # rounded corner buttresses
                lathe("plaster", (s * (w - 0.1), 0, zz - math.copysign(0.1, zz)), [(1.05, -0.3), (0.95, 1.6), (0.72, H)], 14, PLASTER, True)
                lathe("stone", (s * (w - 0.1), 0, zz - math.copysign(0.1, zz)), [(1.12, -0.3), (1.10, 0.7), (0.98, 0.8)], 14, STONE_D)
        # Roof with parapet, big ribbed dome and a small one
        block("plaster", (0, H + 0.18, 0), (2 * w + 0.35, 0.4, 2 * w + 0.35), None, 0.1, PLASTER, 0, True)
        for a, b in (((-w, w), (w, w)), ((w, w), (w, -w)), ((w, -w), (-w, -w)), ((-w, -w), (-w, w))):
            stone_wall(a, b, H + 0.3, H + 0.95, 0.42, 0.34, (0.84, 0.66, 0.48))
            coping(a, b, H + 0.95, 0.62, 0.16)
        for c, R, D in (((0, H + 0.3, -0.4), 4.0, 2.9), ((4.2, H + 0.3, 4.0), 1.35, 1.2), ((-4.2, H + 0.3, 4.0), 1.35, 1.2)):
            lathe("plaster", c, [(R + 0.2, 0), (R + 0.2, 0.7 * R / 4), (R, 0.75 * R / 4)], 36 if R > 2 else 18, PLASTER)
            dome = [(R * math.cos(q), 0.75 * R / 4 + D * math.sin(q)) for q in np.linspace(0, math.pi / 2 * 0.95, 9)]
            lathe("copper", c, dome, 36 if R > 2 else 18, (1, 1, 1), True)
            for i in range(10 if R > 2 else 6):
                a = math.tau * (i + 0.5) / (10 if R > 2 else 6)
                for (r0, y0), (r1, y1) in zip(dome, dome[1:]):
                    q = lambda r, y: (c[0] + (r + 0.02) * math.cos(a), c[1] + y + 0.02, c[2] + (r + 0.02) * math.sin(a))
                    beam("copper", q(r0, y0), q(r1, y1), 0.05 * R, 0.03 * R, (0.74, 0.62, 0.58), 0.02)
            beam("metal", (c[0], c[1] + 0.7 * R / 4 + D, c[2]), (c[0], c[1] + D + R * 0.5, c[2]), 0.06, tint=IRON)
        beam("metal", (-3.6, H, -4.6), (-3.6, H + 4.2, -4.6), 0.09, tint=IRON)
        for k in range(3):
            beam("metal", (-4.2 + k * 0.1, H + 3.0 + k * 0.45, -4.6), (-3.0 - k * 0.1, H + 3.0 + k * 0.45, -4.6), 0.05, tint=IRON)
        lathe("metal", (3.6, H + 0.3, -4.4), [(0.5, 0), (0.55, 0.9), (0.3, 1.2), (0.32, 1.5)], 10, (0.72, 0.62, 0.55))
        # Porch
        awning([(-2.6, 3.6, w + 0.05), (2.6, 3.6, w + 0.05), (-2.9, 3.05, w + 1.9), (2.9, 3.05, w + 1.9)], "cloth_rust", 0.18, 9, 6, 0.2)
        for s in (-1, 1):
            beam("wood", (s * 2.8, -0.1, w + 1.85), (s * 2.8, 3.2, w + 1.85), 0.16, tint=WOOD, warp=0.02, col=True)
            lantern((s * 2.2, 2.7, w + 1.2), 1.0, s > 0)
            banner(s * 5.2, 3.7, w + 0.2, 0, 2.0, 0.8, "cloth_teal")
        block("wood", (0, 3.95, w + 0.12), (2.6, 0.62, 0.16), None, 0.04, (0.55, 0.40, 0.32))  # sign with a glass and a star
        lathe("amber", (-0.5, 3.75, w + 0.24), [(0.03, 0), (0.05, 0.12), (0.16, 0.36)], 8)
        for i in range(4):
            a = math.pi * i / 4
            beam("amber", (0.5 - math.cos(a) * 0.2, 3.95 - math.sin(a) * 0.2, w + 0.22), (0.5 + math.cos(a) * 0.2, 3.95 + math.sin(a) * 0.2, w + 0.22), 0.04, bevel=0)

        # Inside
        gridbox("wood", (-w + t, 0.0, -w + t), (w - t, 0.035, w - t), 0.9, (0.62, 0.48, 0.40), 0, True)
        for i in range(5):
            beam("wood", (-w + 0.4, H - 0.2, -4.4 + i * 2.2), (w - 0.4, H - 0.2, -4.4 + i * 2.2), 0.24, 0.3, DARKWOOD)
        for i in range(9):  # bar
            block("wood", (-3.2 + i * 0.8, 0.55, -2.9), (0.78, 1.05, 0.5), None, 0.03, jit((0.56, 0.42, 0.36), 0.1))
        block("copper", (0, 1.12, -2.85), (7.6, 0.10, 0.85), None, 0.04, (1.0, 0.92, 0.85))
        block(None, (0, 0.58, -2.85), (7.6, 1.16, 0.85), col=True)
        beam("metal", (-3.6, 0.25, -2.45), (3.6, 0.25, -2.45), 0.07, tint=(0.8, 0.6, 0.4))
        for i in range(5):
            lathe("metal", (-3.0 + i * 1.5, 0, -1.95), [(0.22, 0), (0.05, 0.06), (0.05, 0.62), (0.21, 0.66), (0.21, 0.76)], 10, (0.62, 0.42, 0.34))
        for k in range(3):  # shelves of bottles
            block("wood", (0, 1.35 + k * 0.62, -5.15), (7.0, 0.07, 0.42), None, 0.02, DARKWOOD)
            for i in range(17):
                if rng.random() > 0.2:
                    r = rng.uniform(0.05, 0.09)
                    lathe(rng.choice(("clay", "amber", "clay", "teal", "clay")), (-3.3 + i * 0.41, 1.39 + k * 0.62, -5.12), [(r, 0), (r, 0.2), (r * 0.4, 0.3), (r * 0.4, rng.uniform(0.36, 0.44))], 7,
                          rng.choice(((0.4, 0.5, 0.42), (0.62, 0.3, 0.22), (0.75, 0.62, 0.42))))
        for s in (-1, 1):
            block("wood", (s * 3.55, 1.5, -5.15), (0.12, 3.0, 0.45), None, 0.02, DARKWOOD)
        for i in range(3):  # tap column where drinks are ordered
            lathe("copper", (1.7 + i * 0.35, 1.16, -2.95), [(0.05, 0), (0.05, 0.42), (0.11, 0.46), (0.02, 0.56)], 8)
        with at((3.3, 0, 1.6)):  # sabacc table
            lathe("wood", (0, 0, 0), [(0.45, 0), (0.16, 0.12), (0.16, 0.66), (0.5, 0.72), (1.15, 0.74), (1.15, 0.86)], 18, (0.5, 0.38, 0.32))
            lathe("cloth_teal", (0, 0, 0), [(1.0, 0.86), (1.0, 0.875)], 18)
            lathe("copper", (0, 0, 0), [(1.18, 0.78), (1.2, 0.84), (1.0, 0.9)], 18)
            lathe(None, (0, 0, 0), [(0.9, 0), (0.9, 0.9)], 10, col=True)
            for i in range(5):
                a = math.tau * i / 5 + 0.3
                lathe("wood", (math.cos(a) * 1.75, 0, math.sin(a) * 1.75), [(0.2, 0), (0.14, 0.2), (0.14, 0.44), (0.25, 0.47), (0.25, 0.54)], 9, (0.62, 0.36, 0.30))
        with at((-5.15, 0, 1.5), 90):  # bounty board
            block("wood", (0, 1.55, 0.1), (2.6, 1.7, 0.1), None, 0.03, (0.66, 0.50, 0.40), 0, True)
            for x in (-1.3, 0, 1.3):
                beam("wood", (x, 0, 0.1), (x, 2.6, 0.1), 0.14, tint=DARKWOOD)
            for i in range(9):
                block("clay", (-0.95 + (i % 5) * 0.47 + rng.uniform(-.05, .05), 1.95 - (i // 5) * 0.62 + rng.uniform(-.06, .06), 0.17), (0.34, 0.46, 0.012), None, 0, jit((0.90, 0.80, 0.62), 0.06))
        for x, z in ((-3.2, 4.3), (3.9, 4.4), (-1.3, 1.0)):
            table(x, 0.03, z, 0.6, 3)
        for s in (-1, 1):
            lantern((s * 2.4, H - 0.4, 1.6), 1.4, True)
        lantern((0, H - 0.4, -4.0), 1.2, True)
        rug(0, 0.04, 2.2, 0, 2.0, 3.4, "cloth_rust")


def west_quarter():
    # Speeder shed beside the west gate
    with at((-50.0, 0, 18.6), 0):
        for x in (-4.4, 0, 4.4):
            for z in (-2.6, 3.0):
                beam("metal", (x, -0.2, z), (x, 4.3 if z > 0 else 3.6, z), 0.26, tint=(0.58, 0.46, 0.40), bevel=0.04, col=True)
        for i in range(11):
            x = -4.9 + i * 0.98
            block("metal", (x, 4.12, 0.3), (0.96, 0.1, 6.6), [(1, 0, 0), (0, 0.993, 0.12), (0, -0.12, 0.993)], 0.02, jit((0.72, 0.52, 0.42) if i % 4 else (0.56, 0.58, 0.58), 0.12), 0.0, True)
        beam("metal", (-5.2, 4.25, 3.1), (5.2, 4.25, 3.1), 0.24, tint=(0.5, 0.4, 0.36))
        stone_wall((-4.6, -2.7), (4.6, -2.7), -0.4, 2.2, 0.6)
        coping((-4.6, -2.7), (4.6, -2.7), 2.2, 0.8, 0.2)
        block("metal", (-2.4, 0.45, -1.9), (3.0, 0.9, 0.8), None, 0.04, (0.55, 0.50, 0.50), 0.01, True)
        for i in range(6):
            block("metal", (-3.6 + i * 0.45, 1.6 + 0.2 * (i % 2), -2.33), (0.1, 0.5, 0.06), yaw_axes(0), 0.01, (0.75, 0.68, 0.62))
        lathe("metal", (-2.9, 0.9, -1.9), [(0.3, 0), (0.34, 0.12), (0.2, 0.3), (0.22, 0.46)], 10, (0.8, 0.72, 0.62))
        with at((2.4, 0, -0.9), 25):  # stripped speeder on stands
            for s in (-1, 1):
                beam("metal", (s * 0.9, 0, -0.4), (s * 0.9, 0.7, 0), 0.1, tint=IRON)
                beam("metal", (s * 0.9, 0, 0.4), (s * 0.9, 0.7, 0), 0.1, tint=IRON)
            beam("metal", (-1.5, 0.85, 0), (1.3, 0.85, 0), 0.42, 0.32, (0.62, 0.36, 0.26), 0.08, True)
            beam("metal", (1.2, 0.8, 0.22), (2.6, 0.7, 0.22), 0.08, tint=IRON)
            beam("metal", (1.2, 0.8, -0.22), (2.6, 0.7, -0.22), 0.08, tint=IRON)
            block("wood", (-0.5, 1.08, 0), (0.8, 0.14, 0.3), None, 0.05, (0.42, 0.28, 0.24))
        for x, z, s in ((4.0, 1.9, 0.8), (4.1, 2.8, 0.6)):
            crate(x, 0, z, s, rng.uniform(0, 40), "metal")
        barrel(-4.0, 0, 1.6)
        barrel(-3.9, 0, 2.4, 0.9)
        lantern((0, 4.0, 1.0), 1.3, True)
    bay(-49.0, 0.0, 26.5)
    cargo(-38.0, 0, 33.4, 10)
    lamp_post(-42.4, 0, 22.4, 200)
    lamp_post(-37.2, 0, 37.0, 40)
    planter(-52.6, 0, 35.8, 1.2, 6.6)
    # Water tower
    with at((-39.6, 0, 46.8), 20):
        for x in (-1.1, 1.1):
            for z in (-1.1, 1.1):
                beam("wood", (x * 1.25, -0.2, z * 1.25), (x, 4.2, z), 0.2, tint=DARKWOOD, warp=0.02, col=True)
        for h in (1.4, 2.9):
            for s in (-1, 1):
                beam("wood", (-1.25, h, s * 1.2), (1.25, h, s * 1.2), 0.1, tint=DARKWOOD)
                beam("wood", (s * 1.2, h, -1.25), (s * 1.2, h, 1.25), 0.1, tint=DARKWOOD)
        lathe("copper", (0, 4.2, 0), [(1.5, 0), (1.65, 0.1), (1.65, 2.2), (1.72, 2.3), (0.9, 2.95), (0.1, 3.1)], 18, (0.95, 0.9, 0.86), True)
        for h in (0.5, 1.2, 1.9):
            lathe("metal", (0, 4.2 + h, 0), [(1.67, 0), (1.70, 0.04), (1.67, 0.09)], 18, IRON)
        beam("metal", (1.0, 4.2, 0), (1.0, 0.8, 0), 0.12, tint=IRON)
    string((-35.2, 4.8, 30.5), (-42.0, 5.2, 38.8), 0.9, 5)
    string((-35.2, 4.6, 19.0), (-44.8, 4.3, 21.6), 0.8, 5)
    clothes_line((-41.6, 3.6, 38.4), (-39.9, 4.2, 45.6), 5)


def south_market():
    # Covered hall of timber posts and cloth
    x0, x1, z0, z1 = -29.5, -18.5, 39.5, 46.5
    for x in (x0, (x0 + x1) / 2, x1):
        for z in (z0, z1):
            beam("wood", (x, -0.1, z), (x, 3.7, z), 0.22, tint=WOOD, warp=0.02, col=True)
            lathe("stone", (x, 0, z), [(0.36, -0.1), (0.34, 0.25), (0.24, 0.34)], 8, STONE_D)
        beam("wood", (x, 3.6, z0), (x, 3.6, z1), 0.16, tint=WOOD)
        beam("wood", (x, 3.6, z0), (x, 4.9, 43), 0.12, tint=WOOD)
        beam("wood", (x, 3.6, z1), (x, 4.9, 43), 0.12, tint=WOOD)
    for z in (z0, z1):
        beam("wood", (x0 - 0.4, 3.62, z), (x1 + 0.4, 3.62, z), 0.18, tint=WOOD)
    beam("wood", (x0 - 0.4, 4.9, 43), (x1 + 0.4, 4.9, 43), 0.18, tint=WOOD)
    xm = (x0 + x1) / 2
    for a, b, m in ((x0 - 0.3, xm, "cloth_ochre"), (xm, x1 + 0.3, "cloth_rust")):
        awning([(a, 4.98, 43), (b, 4.98, 43), (a, 3.62, z0 - 0.5), (b, 3.62, z0 - 0.5)], m, 0.12, 8, 6)
        awning([(b, 4.98, 43), (a, 4.98, 43), (b, 3.62, z1 + 0.5), (a, 3.62, z1 + 0.5)], m, 0.12, 8, 6)
    with at((-27.0, 0, 44.4), 180):
        stall_counter(3.4)
        for i in range(3):
            goods(-1.6 + i * 1.1, -0.6 + i * 1.1, 1.05, 0, np.eye(3), np.zeros(3), [FRUIT[i]])
    with at((-20.9, 0, 44.4), 180):
        stall_counter(3.2, tint=(0.60, 0.45, 0.38))
        for i in range(5):  # cloth bales
            beam(rng.choice(("cloth_rust", "cloth_teal", "cloth_plum", "cloth_ochre")), (-1.2 + i * 0.6, 1.12, -0.35), (-1.2 + i * 0.6, 1.12, 0.35), 0.26, 0.26, bevel=0.09)
    with at((-28.4, 0, 41.2), 90):
        for i in range(3):
            block("wood", (0, 0.4 + i * 0.55, -0.4), (2.2, 0.07, 0.5), None, 0.02, (0.78, 0.60, 0.47))
            for k in range(4):
                pot(-0.8 + k * 0.52, 0.44 + i * 0.55, -0.4, 0.5, rng.choice(((0.80, 0.46, 0.30), (0.42, 0.46, 0.46), (0.86, 0.66, 0.46))), (i + k) % 3)
        block(None, (0, 0.8, -0.4), (2.3, 1.6, 0.5), col=True)
    rug(-22.0, 0, 41.2, 0, 2.8, 1.7, "cloth_plum")
    rug(-25.2, 0, 40.9, 8, 2.0, 1.5, "cloth_teal")
    pot(-22.7, 0.03, 41.4, 0.7)
    pot(-21.6, 0.03, 41.0, 0.6, (0.42, 0.46, 0.46), 1)
    lantern((-24.0, 4.7, 43), 1.3, True)
    cargo(-15.6, 0, 42.6, 100)
    planter(-13.0, 0, 48.0, 1.2, 7.0)
    lamp_post(-16.2, 0, 34.4, 210)
    # Exile Quarters court
    planter(-9.8, 0, 36.8, 0.9)
    bench(-9.6, 0, 30.6, 90, 1.8)
    pot(-8.9, 0, 35.6, 1.1)
    pot(-9.2, 0, 34.9, 0.75, (0.42, 0.46, 0.46), 1)
    clothes_line((-2.0, 3.0, 38.2), (-2.0, 3.1, 44.0), 5)
    pole(-2.0, 0, 38.2, 3.1)
    pole(-2.0, 0, 44.0, 3.2)
    lamp_post(-8.8, 0, 38.6, 190)
    crate(-5.0, 0, 41.8, 0.9, 20)
    crate(-4.0, 0, 42.3, 0.75, 50)
    barrel(-5.9, 0, 42.6)
    string((-9.0, 3.5, 38.6), (-18.6, 3.7, 39.6), 0.7, 5)


# ---------------------------------------------------------------- stalls the prompts belong to
def booths():
    with group("booth_food_stall"):  # greengrocer under a big striped awning
        ax = yaw_axes(58.6)
        o = np.array([-12.2, 0, 0.6])
        W = lambda x, y, z: o + np.array([x, y, z]) @ ax
        awning([W(-3.4, 3.7, 0.1), W(3.2, 3.9, 0.1), W(-3.7, 2.55, 3.4), W(3.5, 2.7, 3.2)], "cloth_rust", 0.42)
        for x, y, z in ((-3.55, 2.7, 3.35), (3.35, 2.85, 3.15)):
            beam("wood", W(x, -0.1, z), W(x, y + 0.35, z), 0.15, tint=WOOD, warp=0.02, col=True)
        beam("wood", W(-3.6, 2.62, 3.3), W(3.5, 2.75, 3.12), 0.10, tint=WOOD)
        block("wood", W(-0.5, 0.45, 2.3), (4.6, 0.9, 0.9), ax, 0.03, (0.72, 0.56, 0.44), col=True)
        for i in range(5):
            block("wood", W(-2.55 + i * 1.03, 0.45, 2.78), (0.12, 0.92, 0.07), ax, 0.02, (0.55, 0.42, 0.34))
        block("wood", W(-0.5, 0.95, 2.35), (4.9, 0.09, 1.15), ax, 0.02, (0.92, 0.72, 0.54))
        for i in range(4):
            goods(-2.75 + i * 1.15, -1.7 + i * 1.15, 1.08, 2.4, ax, o, [FRUIT[i]])
        for x, z, s, k in ((2.6, 2.6, 1.1, 1), (2.9, 1.8, 1.0, 1), (-3.1, 1.0, 1.0, 0)):
            pot(*W(x, 0, z), s, kind=k)
        crate(*W(2.5, 0, 0.9), 0.8, 30)
        lantern(W(-1.6, 2.36, 2.2), 1.0, True)
    with group("booth_curio_stall"):  # potter and relic dealer against the stair wall
        awning([(1.0, 3.75, -3.7), (4.6, 3.9, -3.7), (0.7, 2.6, -0.9), (4.9, 2.75, -0.7)], "cloth_ochre", 0.30)
        for x, z in ((0.8, -0.95), (4.8, -0.75)):
            beam("wood", (x, -0.1, z), (x + 0.05, 3.1, z), 0.14, tint=WOOD, warp=0.02, col=True)
        for i, yy in enumerate((0.5, 1.15, 1.8)):
            block("wood", (2.9, yy, -3.2), (3.2, 0.08, 0.6), None, 0.02, (0.80, 0.62, 0.48))
            for k in range(6):
                if (i + k) % 5 != 4:
                    pot(1.6 + k * 0.52, yy + 0.04, -3.15, 0.52, [(0.80, 0.46, 0.30), (0.62, 0.36, 0.28), (0.86, 0.66, 0.46), (0.42, 0.46, 0.46)][(i * 2 + k) % 4], (i + k) % 3)
                else:  # relics between the pots: a glowing shard on a stand
                    lathe("cyan", (1.6 + k * 0.52, yy + 0.06, -3.15), [(0.02, 0), (0.08, 0.14), (0.01, 0.34)], 5)
        for x in (1.35, 4.45):
            beam("wood", (x, 0, -3.2), (x, 2.1, -3.2), 0.12, tint=WOOD)
        block(None, (2.9, 1, -3.2), (3.3, 2, 0.7), col=True)
        for x, z, s, k in ((1.2, -1.9, 1.35, 2), (1.75, -1.5, 1.1, 0), (4.3, -1.7, 1.3, 1), (3.9, -1.2, 0.9, 0), (1.1, -1.2, 0.8, 1)):
            pot(x, 0, z, s, kind=k)
        lantern((2.8, 2.46, -1.6), 0.9, True)
    with group("booth_munitions_stall"):  # patched tent, weapon rack, metal bench
        c = Vector((7.9, 0, -2.0))
        ridge0, ridge1 = c + Vector((-1.9, 3.3, -0.9)), c + Vector((1.9, 3.3, -0.7))
        awning([ridge0, ridge1, c + Vector((-2.1, 2.2, 1.5)), c + Vector((2.2, 2.25, 1.6))], "cloth_teal", 0.20, 8, 5, 0.18)
        awning([ridge1, ridge0, c + Vector((2.1, 2.1, -1.8)), c + Vector((-2.1, 2.1, -1.9))], "cloth_teal", 0.12, 8, 4, 0.12)
        for x, z in ((-2.1, 1.5), (2.2, 1.6)):
            beam("wood", c + Vector((x, -0.1, z)), c + Vector((x * 0.97, 2.5, z)), 0.12, tint=WOOD, col=True)
        for x, z in ((-1.9, -0.9), (1.9, -0.7)):
            beam("wood", c + Vector((x, -0.1, z)), c + Vector((x, 3.6, z)), 0.14, tint=WOOD, col=True)
        block("metal", c + Vector((0, 0.42, 0.55)), (3.0, 0.84, 0.85), None, 0.06, (0.60, 0.50, 0.45), col=True)
        block("metal", c + Vector((0, 0.88, 0.55)), (3.2, 0.08, 1.0), None, 0.02, (0.80, 0.74, 0.70))
        for i in range(3):  # rifles
            p = c + Vector((-1.0 + i * 0.75, 0.98, 0.55))
            beam("metal", p + Vector((-0.1, 0, -0.38)), p + Vector((0.1, 0, 0.36)), 0.07, 0.09, (0.32, 0.30, 0.32))
            beam("wood", p + Vector((0.06, -0.01, 0.12)), p + Vector((0.13, -0.01, 0.42)), 0.07, 0.13, DARKWOOD)
        for i in range(4):  # grenades
            lathe("metal", c + Vector((1.0 + 0.16 * i, 0.92, 0.4 + 0.12 * (i % 2))), [(0.03, 0), (0.07, 0.05), (0.07, 0.10), (0.02, 0.15)], 7, (0.62, 0.36, 0.26))
        block("wood", c + Vector((0, 1.45, -1.1)), (3.4, 1.7, 0.08), None, 0.02, (0.52, 0.40, 0.34))
        for i in range(6):
            beam("metal", c + Vector((-1.4 + i * 0.55, 0.9, -1.0)), c + Vector((-1.35 + i * 0.55, 2.05, -1.0)), 0.07, 0.10, (0.36, 0.33, 0.34))
        crate(c.x - 1.1, 0, c.z - 0.4, 0.6, 8, "metal")
        lantern(c + Vector((0, 2.5, 0.1)), 0.85, True)
    with group("booth_vendor"), at((-13.5, 0, 26.8), 180):  # round parts kiosk at the south end of the plaza
        for i in range(8):
            a0, a1 = math.tau * (i + 0.5) / 8, math.tau * (i + 1.5) / 8
            p, q = Vector((math.cos(a0), 0, math.sin(a0))) * 1.9, Vector((math.cos(a1), 0, math.sin(a1))) * 1.9
            m = (p + q) / 2
            n = m.normalized()
            block("wood", m + Vector((0, 0.48, 0)), ((q - p).length, 0.96, 0.3), [(q - p).normalized(), (0, 1, 0), n], 0.03, jit((0.70, 0.52, 0.42), 0.08), 0.01)
            block("wood", m * 1.03 + Vector((0, 0.99, 0)), ((q - p).length + 0.2, 0.08, 0.6), [(q - p).normalized(), (0, 1, 0), n], 0.02, (0.92, 0.72, 0.54))
            beam("wood", p, p + Vector((0, 3.0, 0)), 0.12, tint=WOOD)
            top = Vector((0, 4.3, 0))
            e = 1.45
            awning([top, top + (q - p) * 0.02, p * e + Vector((0, 2.75, 0)), q * e + Vector((0, 2.75, 0))], "cloth_ochre" if i % 2 else "cloth_rust", 0.08, 3, 5, 0.22)
            k = m * 0.98 + Vector((0, 1.03, 0))
            kind = i % 4
            if kind == 0:
                for j in range(3):  # ingots
                    block("copper" if j else "metal", k + (q - p) * (0.22 * (j - 1)) + Vector((0, 0.05, 0)), (0.24, 0.1, 0.4), [(q - p).normalized(), (0, 1, 0), n], 0.02, (0.95, 0.85, 0.75))
            elif kind == 1:
                lathe("metal", k, [(0.22, 0), (0.26, 0.10), (0.24, 0.26), (0.10, 0.34)], 10, (0.80, 0.78, 0.76))
                lathe("cyan", k + Vector((0, 0.34, 0)), [(0.05, 0), (0.05, 0.06)], 8)
            elif kind == 2:
                block("metal", k + Vector((0, 0.14, 0)), (0.5, 0.26, 0.34), [(q - p).normalized(), (0, 1, 0), n], 0.04, (0.72, 0.42, 0.30))
                beam("metal", k + Vector((0, 0.3, 0)), k + Vector((0.1, 0.62, 0)), 0.05, tint=IRON)
            else:
                for j in range(4):
                    lathe("metal", k + (q - p) * (0.16 * (j - 1.5)), [(0.07, 0), (0.07, 0.3), (0.04, 0.34)], 8, jit((0.7, 0.55, 0.42), 0.2))
        lathe(None, (0, 0, 0), [(2.05, 0), (2.05, 1.0)], 12, col=True)
        lathe("metal", (0, 4.25, 0), [(0.2, 0), (0.24, 0.1), (0.05, 0.4)], 8, IRON)
        lantern((0, 3.6, 0), 1.3, True)
    with group("booth_black_market"), at((-39.0, 0, 17.4), 0):  # half-hidden slicer den in the alley
        awning([(-2.0, 3.3, -1.9), (2.0, 3.3, -1.9), (-2.3, 2.25, 1.1), (2.3, 2.25, 1.1)], "cloth_plum", 0.25, 9, 6)
        banner(-2.1, 2.3, -0.3, 90, 2.0, 2.4, "cloth_plum")
        for x in (-2.15, 2.15):
            beam("wood", (x, -0.1, 1.05), (x, 2.45, 1.05), 0.13, tint=DARKWOOD, warp=0.02, col=True)
            beam("wood", (x * 0.93, -0.1, -1.85), (x * 0.93, 3.4, -1.85), 0.13, tint=DARKWOOD, col=True)
        stall_counter(3.0, 0.8, "metal", (0.40, 0.36, 0.40))
        for x, h, m in ((-1.0, 0.5, "cyan"), (-0.35, 0.36, "red"), (0.5, 0.62, "cyan")):
            block("metal", (x, 0.99 + h / 2, -0.12), (0.52, h, 0.12), None, 0.02, (0.35, 0.32, 0.35))
            block(m, (x, 0.99 + h / 2, -0.05), (0.42, h - 0.12, 0.02), None, 0)
        for i in range(5):
            beam("metal", (-1.2 + i * 0.5, 0.9, -0.3), (-1.0 + i * 0.35, 0.1, -0.9), 0.04, tint=(0.3, 0.2, 0.22), bevel=0)
        crate(1.5, 0, -1.2, 0.8, 12, "metal")
        crate(1.4, 0.8, -1.2, 0.5, 35, "metal")
        crate(-1.4, 0, -1.3, 0.7, -8, "metal")
        lathe("red", (0, 2.2, 0.6), [(0.05, 0), (0.1, 0.1), (0.03, 0.2)], 8)
    with group("booth_shipyard_broker"), at((8.1, 0, 6.0), -125):  # broker's desk with a holo ship
        awning([(-1.9, 3.2, -1.0), (1.9, 3.2, -1.0), (-2.0, 2.5, 1.2), (2.0, 2.5, 1.2)], "cloth_teal", 0.2, 8, 5)
        for x in (-1.85, 1.85):
            beam("metal", (x, -0.1, -0.95), (x, 3.25, -0.95), 0.12, tint=IRON, col=True)
            beam("metal", (x, -0.1, 1.15), (x, 2.6, 1.15), 0.12, tint=IRON, col=True)
        stall_counter(2.8, 0.85, "metal", (0.58, 0.48, 0.42))
        lathe("metal", (0.2, 0.98, 0), [(0.34, 0), (0.34, 0.08), (0.26, 0.12)], 14, (0.5, 0.46, 0.46))
        for a, b, w in (((-0.35, 1.5, 0), (0.75, 1.5, 0), 0.12), ((0.0, 1.5, -0.45), (0.1, 1.5, 0.45), 0.09), ((-0.25, 1.5, 0), (-0.3, 1.75, 0), 0.07)):
            beam("cyan", a, b, w, 0.07)
        block("metal", (-0.95, 1.2, 0.05), (0.5, 0.36, 0.06), None, 0.02, (0.35, 0.32, 0.35))
        block("amber", (-0.95, 1.2, 0.09), (0.42, 0.28, 0.02), None, 0)
        block("wood", (0, 1.9, -1.0), (3.2, 0.9, 0.06), None, 0.02, (0.5, 0.38, 0.32))
        for i in range(4):
            block("clay", (-1.1 + i * 0.72, 1.92, -0.95), (0.6, 0.62, 0.015), None, 0, jit((0.42, 0.52, 0.58), 0.1))
        lantern((0, 2.6, 0.2), 0.85, True)


# ---------------------------------------------------------------- walls, yard, pad
def outer_walls():
    def end(x, z, yaw, side, half=6.4):
        a = math.radians(yaw)
        return (x + side * half * math.cos(a), z - side * half * math.sin(a))
    W, SW, NG = (-57.5, 30, 90), (-34, 52.4, -14), (1.0, -45.0, -20)
    gate(W[0], 0, W[1], W[2], flag="cloth_teal")
    gate(SW[0], 0, SW[1], SW[2], flag="cloth_ochre")
    town_wall((-40.6, 13.6), (-51.5, 11.5), -0.3, 4.6)
    town_wall((-51.5, 11.5), end(*W, 1), -0.3, 4.6)
    town_wall(end(*W, -1), (-54.5, 43.5), -0.3, 4.6)
    town_wall((-54.5, 43.5), (-47.5, 50.8), -0.3, 4.6)
    town_wall((-47.5, 50.8), end(*SW, -1), -0.3, 4.6)
    town_wall(end(*SW, 1), (-15, 52.4), -0.3, 4.6)
    town_wall((-15, 52.4), (-2.2, 48.8), -0.3, 4.6)
    for x, z in ((-54.5, 43.5), (-47.5, 50.8), (-15, 52.4), (-2.2, 48.8)):
        lathe("plaster", (x, -0.4, z), [(1.75, 0), (1.55, 1.2), (1.4, 6.0)], 18, PLASTER, True)
        lathe("stone", (x, -0.4, z), [(1.9, -0.4), (1.86, 1.2), (1.6, 1.35)], 18, STONE_D)
        lathe("stone", (x, 5.6, z), [(1.4, 0), (1.66, 0.12), (1.66, 0.4), (1.3, 0.46)], 18, PALE)
        lathe("copper", (x, 6.0, z), [(1.5, 0), (1.35, 0.5), (0.9, 0.95), (0.2, 1.2)], 18)
    with group("yard"):
        gate(NG[0], T, NG[1], NG[2], flag="cloth_rust")
        town_wall((-21.0, -42.5), end(*NG, -1), T - 0.3, 4.0)
        town_wall(end(*NG, 1), (12.2, -40.6), T - 0.3, 4.0)


def yard():
    floor("flag", [(9.0, -30), (9.4, -35), (11.2, -41), (-1, -46.6), (-19, -44), (-26, -30)], T, 1.4, skirt=3.0)
    railing([(8.8, -29.2), (9.2, -35)], T)
    railing([(9.2, -35), (11.0, -40)], T)
    bay(-10.0, T, -36.4)
    lamp_post(-5.8, T, -40.6, 100)
    lamp_post(-9.5, T, -20.4, 300)
    cargo(-14.6, T, -30.4, 30)
    for x, z, s, m in ((-17.0, -36.4, 1.0, "metal"), (-16.8, -37.7, 0.8, "wood"), (-15.8, -36.9, 0.7, "metal"), (7.2, -29.6, 0.9, "wood"), (7.4, -30.8, 0.7, "metal")):
        crate(x, T, z, s, rng.uniform(0, 60), m)
    crate(-17.0, T + 1.0, -36.5, 0.7, 30)
    # Broken walls for cover: the old skirmish yard
    for a, b, h in (((-6.4, -26.0), (-3.2, -26.6), 1.35), ((1.4, -25.0), (3.6, -26.2), 1.2)):
        stone_wall(a, b, T - 0.3, T + h, 0.8, 0.5, STONE_D)
    for x, z in ((-13.6, -25.6), (7.0, -24.6)):  # leaning old columns with iron rings
        lathe("stone", (x, T, z), [(1.0, -0.2), (0.95, 0.5), (0.72, 0.6), (0.66, 5.0), (0.9, 5.3), (0.9, 5.7)], 12, STONE, True)
        lathe("metal", (x, T + 4.2, z), [(0.72, 0), (0.76, 0.1), (0.72, 0.2)], 12, IRON)
    planter(-17.6, T, -26.6, 1.2, 5.6)
    string((-13.6, T + 5.2, -25.6), (-8.0, T + 6.4, -18.4), 0.8, 4)
    for x, z, s in ((-18.0, -40.6, 1.3), (8.2, -36.0, 1.2), (-11.6, -43.0, 1.1), (6.0, -22.4, 1.0)):
        tuft(x, T, z, s)


def pad_props():
    crate(23.2, 0.0, -5.6, 0.9, 28)
    crate(24.4, 0.0, -6.7, 0.7, 5, "metal")
    crate(23.3, 0.9, -5.7, 0.55, 50)
    barrel(22.8, 0, 8.4)
    barrel(23.6, 0, 9.0, 0.9)
    with at((24.6, 0, 9.6), 40):  # fuel station with hoses
        block("metal", (0, 0.75, 0), (1.3, 1.5, 0.7), None, 0.06, (0.72, 0.46, 0.34), 0, True)
        block("cyan", (0.2, 1.15, 0.37), (0.5, 0.3, 0.02), None, 0)
        for s, c in ((-1, (0.70, 0.20, 0.16)), (1, (0.25, 0.36, 0.58))):
            pts = [Vector((s * 0.4, 0.9, 0.36)), Vector((s * 0.6, 0.35, 0.8)), Vector((s * 1.0, 0.06, 1.4)), Vector((s * 1.8, 0.06, 1.7)), Vector((s * 2.4, 0.06, 1.2))]
            for p, q in zip(pts, pts[1:]):
                beam("clay", p, q, 0.1, tint=c, bevel=0.03)


def main():
    reset()
    with group("terrace"):
        terrace()
    with group("lower"):
        floor("flag", LOWER, 0.0, 1.3, skirt=3.0)
        plaza()
    with group("overlook"):
        overlook()
    with group("cantina"):
        cantina()
    with group("west"):
        west_quarter()
    with group("south"):
        south_market()
    with group("walls"):
        outer_walls()
    with group("yard"):
        yard()
    with group("pad"):
        pad()
        pad_props()
    booths()
    finish("kessara_city.glb", rays=5 if "draft" in sys.argv else 24)


main()
