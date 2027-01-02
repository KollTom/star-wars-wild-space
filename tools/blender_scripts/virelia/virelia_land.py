# The shape of Virelia: one height function for the whole 1440 m wrap-around world, laid out after
# assets/textures/maps/virelia_surface_map.png. Outlines are given in pixels of that 1024 px map; the woods are read
# straight from its painted trees. Helpers and grid come from Kessara, so all planets are read by the same code.
import math
import os
import sys
from multiprocessing import get_context

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "kessara"))
from land import N, STEP, W, chaikin, d_wrap, dunes, grid, inside, outline, sample, sdf, seg_dist, smooth  # noqa: F401  (for the builders)

MAP = os.path.join(HERE, "..", "..", "..", "assets", "textures", "maps", "virelia_surface_map.png")


def m(*px):
    return [(a * W / 1024 - W / 2, b * W / 1024 - W / 2) for a, b in px]


CENTRES = {"sylvan_spire": (0, 0), "mistwood_village": (-290, -250), "crystal_lagoon": (280, -260), "elder_ruins": (-30, -480),
           "emerald_outpost": (390, 90), "sunken_vault": (-350, 330), "starlight_ridge": (270, 370)}
VISTA = (-366, 548)  # hidden meditation place of the old concept picture, at the end of the lantern path
RESERVED = {"poachers": (-180, -150, 34)}

# ---- the city: ring wall, temple terrace, pool; the river runs round it, the east side stands on a gorge
CITY = (0.0, -8.0, 63.0, 53.0)  # middle and half axes of the ring wall
PAD = (90.0, 38.0)
TOP = 5.0     # temple terrace
BACK = 2.6    # houses and trees in the north of the city

# River: it comes down from the northern hills, splits behind the city and leaves through both sides of the map
SOURCE = [(150, -492), (146, -470), (138, -440), (118, -396), (92, -352), (74, -318), (66, -292), (70, -262), (64, -230), (48, -196), (30, -166), (14, -136), (2, -112), (0, -92)]
WEST = [(0, -92), (-42, -86), (-78, -66), (-101, -36), (-112, -8), (-138, 0)] + m((398, 497), (360, 487), (290, 482), (200, 492), (110, 492), (24, 483), (-10, 475), (-24, 473))
EAST = [(0, -92), (44, -86), (80, -62), (97, -30), (101, -4), (104, 30), (122, 58), (152, 62)] + m((640, 540), (700, 535), (740, 515), (800, 495), (860, 470), (920, 460), (1000, 462), (1024, 473), (1040, 477))
LOW = -9.0    # level of the river at the edges of the map, and of the big lake
POND = 1.0    # level behind the city
# Cascades: arm, metres along it, height of the drop
DROPS = {"source": [(66, 1.5), (118, 2.5), (172, 7.5), (232, 1.5), (300, 1.5)], "west": [(96, 1.4), (150, 2.2), (214, 2.4), (300, 2.0), (420, 2.0)], "east": [(130, 10.0)]}
HALF = {"source": 3.2, "west": 8.5, "east": 8.5}

# Lakes: outline, level
LAKES = {
    "nw": (m((252, 137), (272, 146), (287, 172), (289, 205), (280, 235), (262, 251), (240, 249), (224, 230), (215, 200), (216, 168), (228, 145)), 2.0),
    "north": (m((615, 41), (636, 50), (651, 78), (656, 112), (648, 146), (632, 170), (612, 178), (594, 168), (582, 140), (579, 104), (586, 68), (598, 48)), 9.0),
    "east": (m((905, 562), (950, 562), (985, 578), (1003, 610), (1006, 660), (1010, 720), (1006, 780), (985, 812), (945, 828), (900, 820), (862, 800), (840, 772), (846, 725), (862, 690), (868, 655), (850, 625), (852, 596), (872, 572)), LOW),
    "sw": (m((-60, 800), (-10, 806), (30, 822), (62, 846), (90, 882), (104, 925), (96, 968), (62, 1000), (10, 1008), (-40, 1000), (-76, 950), (-80, 870)), -6.0),
    "lagoon": ([(280 + (31 + 4 * math.sin(a * 3 + 1) + 2.5 * math.sin(a * 5)) * math.cos(a), -258 + (27 + 4 * math.sin(a * 3 + 1) + 2 * math.sin(a * 7)) * math.sin(a)) for a in np.arange(26) * math.tau / 26], 0.6),
    "fall": ([(77 + (8.5 + math.sin(a * 3)) * math.cos(a), -323.5 + (8.0 + math.sin(a * 2 + 1)) * math.sin(a)) for a in np.arange(14) * math.tau / 14], 4.0),  # pool under the great waterfall
}

# Table lands with cliffs: outline, height of the top, how rough the top is
PLATEAUS = [
    (m((455, 345), (522, 322), (576, 298), (640, 252), (697, 212), (712, 120), (704, 40), (655, 16), (570, 14), (480, 22), (402, 30), (392, 108), (424, 184), (462, 216), (470, 262), (446, 304)), 13.0, 1.0),
    (m((180, 58), (262, 30), (326, 84), (352, 196), (404, 262), (418, 330), (402, 392), (346, 424), (236, 414), (172, 394), (130, 330), (136, 200)), 8.0, 0.6),
    (m((556, 762), (580, 742), (640, 764), (668, 742), (744, 742), (772, 796), (826, 832), (862, 858), (910, 872), (992, 876), (1004, 912), (960, 950), (872, 990), (760, 992), (668, 966), (612, 920), (600, 850)), 14.0, 3.0),
    (m((8, 684), (46, 700), (80, 748), (108, 806), (142, 868), (150, 940), (180, 930), (196, 850), (150, 770), (110, 700), (60, 650), (12, 640)), 9.0, 1.0),
]
STEPS = [
    ([(-30 + 40 * math.cos(a), -486 + 34 * math.sin(a)) for a in np.arange(14) * math.tau / 14], 24.0),          # rock of the monoliths
    ([(270 + 27.5 * math.cos(a), 370 + 27.5 * math.sin(a)) for a in np.arange(16) * math.tau / 16], 34.0),        # rock of the observatory
    (m((690, 800), (740, 812), (800, 846), (850, 880), (838, 930), (760, 950), (690, 930), (660, 870)), 23.0),     # ridge behind it
    (m((346, 350), (380, 356), (410, 400), (414, 440), (380, 452), (352, 440), (340, 396)), 5.5),                 # ledges beside the Mistwood road
    ([(100, -420), (128, -404), (112, -370), (92, -330), (60, -318), (34, -330), (26, -368), (50, -410)], 17.0),   # cliff of the great waterfall
]
# Straight graded ways up: foot, top, width, height of the top (the foot takes the ground there)
RAMPS = [((-196, -108), (-252, -196), 26, 8.0), ((-14, -286), (0, -350), 26, 13.0), ((196, 318), (238, 338), 14, 20.0), ((96, 330), (150, 372), 20, 14.0), ((-520, -230), (-476, -262), 22, 8.0)]

ROADS = [
    [(-31, 46), (-44, 66), (-74, 78)] + m((404, 604), (352, 572), (302, 536), (268, 520), (276, 494), (318, 472), (338, 440)) + [(-196, -108), (-228, -158), (-252, -196), (-272, -222)],   # gate -> ford -> Mistwood
    [(-44, 66), (-60, 96)] + m((482, 662), (512, 700), (502, 742), (452, 792), (430, 842), (430, 900), (404, 950), (362, 986)),                               # -> south
    m((482, 662), (560, 690), (620, 712), (652, 737)) + [(196, 318)],                                                                                     # -> observatory
    [(-60, 96)] + m((430, 626), (384, 650), (340, 676), (318, 700)) + [(-300, 291), (-309, 298)],                                                                       # -> vault
    [(196, 318)] + m((716, 730), (764, 722), (782, 684), (764, 650), (738, 622)) + [(330, 150)],                                                            # observatory -> terraces
    m((482, 662), (540, 664), (610, 640), (690, 626), (738, 622)),                                                                                        # city -> terraces
    [(34, 48), (20, 72), (-10, 92), (-60, 96)],                                                                                                       # pad stairs -> gate road
    [(16, -72), (22, -112), (24, -140)] + m((548, 392), (590, 362), (640, 342), (680, 344)) + [(252, -216)],                                                # north gate -> lagoon
    [(24, -140), (-6, -180), (-16, -240), (-14, -286), (0, -350), (12, -404), (6, -428)],                                                               # -> monoliths
    [(300, -214)] + m((766, 380), (782, 424), (812, 462), (828, 488), (846, 516), (842, 540)) + [(430, 40), (412, 58)],                                  # lagoon -> bridge -> terraces
    m((210, 498), (160, 470), (118, 420), (96, 372), (104, 310), (118, 220), (110, 130), (96, 40)),                                                       # western trail
    [(-570, -200), (-520, -230), (-476, -262), (-420, -280), (-352, -268)],                                                                              # -> Mistwood from the west
    m((740, 36), (730, 130), (752, 220), (806, 300), (862, 380), (884, 430), (846, 470), (828, 488)),                                                      # eastern trail
    m((430, 842), (392, 868), (352, 882), (310, 896)) + [(-312, 540)],                                                                                  # lantern path -> vista
    m((210, 498), (214, 560), (232, 620), (252, 668)) + [(-380, 268)],                                                                                  # west bank -> vault
    m((620, 712), (560, 742), (530, 800), (548, 880), (520, 960), (430, 960)),                                                                          # under the southern cliffs
]
LANTERN_ROAD = 13

_POLY = {}
_ARMS = {}


def _init():
    for i, (l, *_) in enumerate(PLATEAUS):
        _POLY["p%d" % i] = outline(l, 7.0, 3.0 + i)
    for i, (l, _) in enumerate(STEPS):
        _POLY["s%d" % i] = outline(l, 1.6 if i < 2 else 4.0, 9.0 + i)
    for k, (l, _) in LAKES.items():
        _POLY[k] = chaikin(l, 2)
    base = {"source": POND + sum(d for _, d in DROPS["source"]), "west": POND, "east": POND}
    for k, line in (("source", SOURCE), ("west", WEST), ("east", EAST)):
        p = chaikin(line, 3, False)
        cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
        s = np.arange(0, cum[-1], 1.5)
        q = np.stack([np.interp(s, cum, p[:, i]) for i in (0, 1)], 1)
        y = np.full(len(s), base[k])
        for at, d in DROPS[k]:
            y -= d * np.clip((s - at) / (1.0 + d * 0.22), 0, 1)
        _ARMS[k] = (q, y, s)


_init()
_TREE = {k: cKDTree(a[0]) for k, a in _ARMS.items()}


def wrap(x, z):
    return d_wrap(np.asarray(x, float), 0.0), d_wrap(np.asarray(z, float), 0.0)


def near(x, z, c):
    return np.hypot(d_wrap(x, c[0]), d_wrap(z, c[1]))


def _arm(k, x, z):
    d, i = _TREE[k].query(np.stack([np.ravel(x), np.ravel(z)], 1))
    return d.reshape(np.shape(x)), i.reshape(np.shape(x))


def river(x, z):
    """Positive over running water (metres from its bank), and the level there."""
    x, z = wrap(x, z)
    best, lev = np.full(np.shape(x), -1e9), np.zeros(np.shape(x))
    t = math.tau / W
    wob = 1.5 * np.sin(x * t * 23 + z * t * 11) + 0.9 * np.sin(x * t * 47 - z * t * 31)
    for k in _ARMS:
        d, i = _arm(k, x, z)
        s = HALF[k] + wob * (0.4 if k == "source" else 1.0) - d
        hit = s > best
        best, lev = np.where(hit, s, best), np.where(hit, _ARMS[k][1][i], lev)
    return best, lev


def lake_sd(k, x, z):
    x, z = wrap(x, z)
    p = _POLY[k]
    s = sdf(x, z, p)
    return np.maximum(s, sdf(x - W, z, p)) if k == "sw" else s


def water_sd(x, z):
    return np.maximum.reduce([river(x, z)[0]] + [lake_sd(k, x, z) for k in LAKES] + [vault_sd(x, z), 16 - near(x, z, VISTA)])


# Sunken vault: levels from the top terrace down to the lowest floor, and the bays cut into its rock wall for the doors
VAULT = {"ledge": -6.5, "mid": -11.0, "water": -13.8, "sunk": -16.0, "floor": -19.5}
VAULT_K = 0.8  # its radii below are drawn at this scale
VAULT_FALLS = (214, 14)  # angles where water runs down over all terraces
VAULT_BAYS = [(292, 11.0, 64.5), (258, 4.8, 51.6), (232, 4.8, 51.6), (196, 4.8, 51.6), (357, 4.8, 51.6), (32, 4.8, 51.6)]  # angle, half width, how far back in metres


def vault_polar(x, z):
    dx, dz = d_wrap(x, CENTRES["sunken_vault"][0]), d_wrap(z, CENTRES["sunken_vault"][1])
    return np.hypot(dx, dz) / VAULT_K, np.arctan2(dz, dx)


def vault_wob(a):
    return 1.6 * np.sin(a * 5) + 1.0 * np.sin(a * 11 + 1)


def vault_open(a):
    """1 in the south, where the terraces have fallen into the water."""
    return 1 - smooth(34, 43, np.abs((np.degrees(a) - 92 + 180) % 360 - 180))


def vault_bay(x, z, more=0.0, soft=3.0):
    """1 inside the bays of the doors, widened by some metres."""
    r, a = vault_polar(x, z)
    o = np.zeros(np.shape(x))
    for deg, hw, back in VAULT_BAYS:
        q = a - math.radians(deg)
        u, v = r * VAULT_K * np.cos(q), np.abs(r * VAULT_K * np.sin(q))
        o = np.maximum(o, (1 - smooth(hw + more, hw + more + soft, v)) * (1 - smooth(back + more, back + more + soft, u)) * (u > 36))
    return o


def vault_sd(x, z):
    r, a = vault_polar(x, z)
    return 32.0 + 21 * vault_open(a) - r


def scree(d, rise, x, z):
    """Rubble slope at the foot of a cliff, d metres before it: thick in some places, missing in others."""
    n = np.clip(1.7 * bumps(x * 1.0 + 40, z + 25) - 0.35, 0, 1)
    return np.where(d < 1.5, 0.42 * n * np.maximum(rise, 0) * np.clip(1 - np.maximum(-d, 0) / (5 + 11 * n), 0, 1) ** 1.6, 0)


def city_r(x, z):
    """Elliptic distance from the ring wall in metres, positive inside."""
    k = np.hypot((x - CITY[0]) / CITY[2], (z - CITY[1]) / CITY[3])
    return (1 - k) * min(CITY[2:])


def city_zone(x, z):
    x, z = wrap(x, z)
    return smooth(-26, -5, city_r(x, z))


def forest_map():
    """Where the map shows tree tops: dark, cool green. 1024 x 1024, 0..1."""
    if "f" not in _POLY:
        from PIL import Image
        a = np.asarray(Image.open(MAP).convert("RGB"), float) / 255
        r, g, b = (ndimage.gaussian_filter(a[..., i], 7) for i in range(3))
        lum = 0.3 * r + 0.55 * g + 0.15 * b
        f = np.clip((0.535 - lum) * 14 + 0.5, 0, 1) * np.clip((g - r) * 18 + 0.9, 0, 1)
        f = np.maximum(f, ndimage.binary_closing(f > 0.5, iterations=11))
        e = 34  # the painted border of the paper continues what lies beside it
        f = np.pad(f[e:-e, e:-e], e, mode="reflect")
        _POLY["f"] = ndimage.gaussian_filter(f, 3)
    return _POLY["f"]


def forest(x, z):
    x, z = wrap(x, z)
    u, v = ((np.asarray(q) + W / 2) / W * 1024 - 0.5 for q in (x, z))
    return ndimage.map_coordinates(forest_map(), [np.atleast_1d(v), np.atleast_1d(u)], order=1, mode="grid-wrap").reshape(np.shape(x))


def waves(x, z):
    k = math.tau / W
    px, pz = x * k, z * k
    return 3.6 + np.cos(px + 0.5) * np.sin(pz + 0.2) * 2.6 + np.sin(px * 2 - pz + 0.6) * 1.9 + np.cos(px * 3 + pz * 2 - 0.3) * 1.5 + np.sin(px * 5 - pz * 3) * 0.9


def bumps(x, z):
    """Forest floor: soft knolls and hollows, 0..1."""
    k = math.tau / W
    a = np.sin(x * k * 17 + z * k * 9 + 2.4 * np.sin(z * k * 11 + 1)) * np.sin(z * k * 19 - x * k * 6 + 2.1 * np.sin(x * k * 13 + 2))
    b = np.sin(x * k * 47 + z * k * 21 + 2.2 * np.sin(z * k * 23)) * np.sin(z * k * 41 - x * k * 18 + 1.9 * np.sin(x * k * 27))
    return 0.5 + 0.36 * a + 0.12 * b


# Rock terraces of the terraced town: middle of the hill and level of each step, falling to the lake in the south-east
TOWN = (372.0, 62.0)
TOWN_STEPS = [(27, 13.0), (47, 7.5), (68, 2.0), (91, -3.0), (112, -6.2)]


def town_r(x, z):
    """Distance from the hill top, stretched so that the steps face the lake."""
    a = np.arctan2(z - TOWN[1], x - TOWN[0])
    return np.hypot(x - TOWN[0], z - TOWN[1]) * (1 + 0.05 * np.sin(a * 5 + 0.6) + 0.03 * np.sin(a * 9)), a


def town_side(a):
    """1 on the terraced side (south-east), 0 on the forest side."""
    return smooth(-0.35, 0.05, np.cos(a - 0.75))


def height(x, z, cuts=True):
    """Ground height. cuts=False gives the level the rims stand at, before cliffs and water are cut."""
    x, z = wrap(x, z)
    f = forest(x, z)
    h = waves(x, z) + (bumps(x, z) - 0.4) * (0.5 + 1.9 * f) + 1.2 * f

    def blend(cx, cz, y, r0, r1):
        nonlocal h
        w = 1 - smooth(r0, r1, near(x, z, (cx, cz)))
        h = h * (1 - w) + y * w

    rs, rl = river(x, z)
    w = (1 - smooth(16, 110, -rs)) * (1 - 0.75 * smooth(60, 160, -z) * (np.abs(x) < 200))   # wide valley beside the river
    h = h * (1 - w) + np.minimum(h, rl + 2.2 + 0.02 * np.maximum(-rs, 0)) * w
    w = 1 - smooth(3, 16, -rs)
    h = h * (1 - w) + (rl + 1.5 + 0.7 * bumps(x, z)) * w
    for k, up, reach in (("east", 1.3, 90), ("sw", 1.2, 60), ("lagoon", 2.0, 60)):
        s, lv = -lake_sd(k, x, z), LAKES[k][1]
        w = 1 - smooth(4, reach, s)
        h = h * (1 - w) + (lv + up + 0.03 * np.maximum(s, 0)) * w
    blend(-180, -150, 2.6, 34, 66)
    blend(-350, 330, 5.5, 64, 100)
    blend(*VISTA, 4.0, 52, 96)
    # Terraced town: a hill that comes down in steps towards the lake
    r, a = town_r(x, z)
    side = town_side(a)
    steps = np.full(np.shape(x), 13.0)
    for (r0, y0), (_, y1) in zip(TOWN_STEPS, TOWN_STEPS[1:]):
        steps = np.where(r > r0, y1, steps)
    slope = np.interp(r, [27, 125], [13.0, 1.5])
    w = 1 - smooth(100, 140, r)
    hill = np.where(side > 0.5, steps, slope)
    hill = slope * (1 - side) + steps * side
    keep = smooth(2, 10, -rs) * smooth(0, 5, -lake_sd("east", x, z))
    w = w * keep
    h = h * (1 - w) + np.where(r > 104, np.minimum(hill, h), hill) * w
    # Gorge east of the city: both banks stay high above the river
    g = (1 - smooth(46, 84, near(x, z, (106, 24)))) * (rl < -5) * smooth(-0.5, 1.5, -rs)
    h = h * (1 - g) + np.maximum(h, -0.6 + 2.0 * smooth(112, 140, x) + (bumps(x, z) - 0.5)) * g
    # City: plaza 0, back 2.6, temple terrace 5; outside the wall it falls to the water
    c = smooth(-24, -3, city_r(x, z))
    ground = np.where(z < -20, -0.35 + BACK * smooth(20, 23, -z), -0.35)
    h = h * (1 - c) + ground * c
    p = np.hypot(np.maximum(np.abs(x - 1) - 21, 0), np.maximum(np.abs(z + 32) - 17, 0))
    w = 1 - smooth(0.5, 2.5, p)
    h = h * (1 - w) + (TOP - 0.35) * w
    w = 1 - smooth(0.6, 2.4, np.hypot(np.maximum(np.abs(x) - 15, 0), np.maximum(np.abs(z - 2.5) - 6, 0)))  # sacred pool
    h = h * (1 - w) - 2.0 * w
    if not cuts:
        return h

    calm = 1 - road_mask(x, z, 7.0)
    for i, (_, top, rough) in enumerate(PLATEAUS):
        d = sdf(x, z, _POLY["p%d" % i])
        h = h + scree(d, top - h, x, z) * calm
        up = smooth(-1.5, 2.5, d + 0.5)
        h = h * (1 - up) + np.maximum(h, top + (bumps(x, z) - 0.5) * 2 * rough + 0.02 * np.clip(d, 0, 60)) * up
    for k in ("nw", "north"):  # crater lakes: raised lip, then steeply down to a beach
        s, lv = -lake_sd(k, x, z), LAKES[k][1]
        h = h + 4.5 * (1 - smooth(4, 20, np.abs(s - 24)))
        w = 1 - smooth(9, 19, s + 3 * np.sin(np.arctan2(z, x) * 40))
        h = h * (1 - w) + (lv + 0.7 + 0.12 * np.clip(s, 0, 20)) * w
    for i, (_, top) in enumerate(STEPS):
        d = sdf(x, z, _POLY["s%d" % i])
        h = h + scree(d, top - h, x, z) * calm * (0.7 if i < 2 else 1.0)
        up = smooth(-1.5, 2.5, d + 0.5)
        rough = 0 if i < 2 else (bumps(x, z) - 0.5) * 3
        h = h * (1 - up) + np.maximum(h, top + rough) * up
    d, _ = seg_dist(x, z, chaikin([(-280, -300), (-318, -360), (-352, -392)], 2, False), False)  # open view from Mistwood to its lake
    w = (1 - smooth(14, 34, d)) * smooth(-2, 8, -lake_sd("nw", x, z))
    h = h * (1 - w) + np.minimum(h, np.interp(np.hypot(x + 280, z + 300), [0, 118], [7.6, 2.6])) * w
    for a_, b_, wd, yb in RAMPS:
        a_, b_ = np.array(a_, float), np.array(b_, float)
        dd = b_ - a_
        L = np.linalg.norm(dd)
        t = ((x - a_[0]) * dd[0] + (z - a_[1]) * dd[1]) / (L * L)
        sd = np.abs((x - a_[0]) * dd[1] - (z - a_[1]) * dd[0]) / L
        ya = float(height(np.array([a_[0]]), np.array([a_[1]]), False)[0])
        g = (1 - smooth(wd * 0.30, wd * 0.62, sd)) * smooth(-0.30, -0.05, t) * (1 - smooth(1.05, 1.35, t))
        h = h * (1 - g) + (ya + (yb - ya) * np.clip(t, 0, 1)) * g
    blend(-290, -250, 7.6, 46, 74)

    # Sunken vault: a round pit with two terraces and two flooded floors, open to the water in the south
    V = VAULT
    r, a = vault_polar(x, z)
    s = vault_open(a)
    rr = r + vault_wob(a)
    fell = 1 - smooth(5, 8, np.abs((np.degrees(a) - 246 + 180) % 360 - 180))  # here the upper terrace has caved in
    pit = V["floor"] + (V["sunk"] - V["floor"]) * smooth(25.4, 28.4, r)
    pit = pit + ((V["mid"] - V["sunk"]) * smooth(34.8, 37.8, r) + (V["ledge"] - V["mid"]) * smooth(44.8 + 5 * fell, 47.8 + 7 * fell, r)) * (1 - s)
    pit = pit + 2.6 * s * smooth(42, 54, r) * bumps(x * 2, z * 2)  # rubble under the southern wall
    pit = pit + (5.5 - pit) * smooth(56.2, 59.6, rr)
    h = np.where(r < 66, pit, h)
    b = vault_bay(x, z)
    h = h * (1 - b) + np.minimum(h, V["ledge"]) * b
    # Vista: the meditation rock stands in a misty chasm; landing shelf in the east. In the west a higher shelf with the
    # old gate, and a hollow under the timber walk that leads down from it
    r = near(x, z, VISTA)
    ex, ez = d_wrap(x, VISTA[0]), d_wrap(z, VISTA[1])
    a = np.arctan2(ez, ex)
    west = (1 - smooth(16, 19.5, np.abs(ez - 3))) * (ex < 0)
    w = (1 - smooth(13, 28, np.hypot(ex + 38, (ez - 2) * 0.8))) * smooth(20, 29, -ex)
    h = h * (1 - w) + 6.5 * w
    hollow = 2.2 * np.exp(-((ex + 23) / 5.0) ** 2 - ((ez - 7) / 6.5) ** 2) * smooth(17.5, 20, r)
    pit = smooth(17.5, 20.5, r + 1.2 * np.sin(a * 5)) * (1 - smooth(33, 37, r + 2.0 * np.sin(a * 4 + 1))) * (1 - west)
    h = (h - hollow) * (1 - pit) - 13.0 * pit

    # Water: beds are shallow, a hero can wade everywhere
    for k, (_, lv) in LAKES.items():
        s = lake_sd(k, x, z)
        w = smooth(-3.0, 0.5, s)
        h = h * (1 - w) + np.minimum(h, lv - 0.5 - 0.9 * smooth(0, 14, s)) * w
    # Gorge below the great waterfall: a strip of shore between the water and the rock walls
    w = smooth(-9.5, -6.5, np.maximum(rs, lake_sd("fall", x, z))) * smooth(-352, -343, z) * (1 - smooth(-296, -282, z)) * (np.abs(x - 80) < 45)
    h = h * (1 - w) + np.minimum(h, rl + 0.35) * w
    w = smooth(-2.2, 1.0, rs)
    h = h * (1 - w) + np.minimum(h, rl - 0.5 - 0.6 * smooth(1, 6, rs)) * w
    return h


def road_mask(x, z, half=2.6):
    x, z = wrap(x, z)
    o = np.zeros(np.shape(x))
    for r in ROADS:
        d, _ = seg_dist(x, z, chaikin(r, 3, False), False)
        o = np.maximum(o, 1 - smooth(half * 0.5, half * 1.9, d))
    return o


def spread(fn, x, z):
    """fn(x, z) for a whole grid, on all cores."""
    forest_map()
    n = os.cpu_count()
    with get_context("fork").Pool(n) as pool:
        out = pool.starmap(fn, zip(np.array_split(x, n * 4), np.array_split(z, n * 4)), 1)
    return np.concatenate(out)


def _smooth_here(x, z):
    return road_mask(x, z, 6.0) * (1 - city_zone(x, z)) * (water_sd(x, z) < -6) * (town_r(x, z)[0] > 118) * smooth(54, 68, near(x, z, CENTRES["sunken_vault"])) * smooth(38, 50, near(x, z, VISTA))


def height_grid():
    x, z = grid(N)
    h = spread(height, x, z)
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None, :]) * N
    soft = np.fft.ifft2(np.fft.fft2(np.clip(h, -10, 26)) * np.exp(-(k / 26.0) ** 2)).real
    cliff = np.maximum.reduce([np.abs(np.roll(h, s, a) - h) for s in (-3, 3) for a in (0, 1)]) > 5
    w = spread(_smooth_here, x, z) * ~cliff
    return h * (1 - w) + soft * w


def ring(sd, c, value, n=72, reach=160):
    """Outline around c where sd(x, z) first falls below value on the way out."""
    out = []
    r = np.arange(1.0, reach, 0.25)
    for a in np.arange(n) * math.tau / n:
        px, pz = c[0] + np.cos(a) * r, c[1] + np.sin(a) * r
        k = int(np.argmax(sd(px, pz) < value))
        out.append((px[k], pz[k]))
    return np.array(out)


def open_ground(x, z):
    """0 where scenery must not stand: places, roads, water, city."""
    x, z = wrap(np.atleast_1d(x), np.atleast_1d(z))
    o = (1 - road_mask(x, z, 3.4)) * (water_sd(x, z) < -2.5) * (city_r(x, z) < -7) * (near(x, z, PAD) > 24)
    for (cx, cz), r in ((CENTRES["mistwood_village"], 50), (CENTRES["crystal_lagoon"], 44), (CENTRES["elder_ruins"], 36), (CENTRES["sunken_vault"], 57), (CENTRES["starlight_ridge"], 27), (VISTA, 40), ((-180, -150), 34)):
        o = o * (near(x, z, (cx, cz)) > r)
    r, a = town_r(x, z)
    return o * ((r > 116) | ((town_side(a) < 0.2) & (r > 40)))
