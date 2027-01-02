# The shape of Ignis Prime: one height function for the whole 1440 m wrap-around world, laid out after
# assets/textures/maps/ignis_surface_map.png. Outlines are given in pixels of that 1024 px map.
# The helpers and the grid come from Kessara, so both planets are read by the same code.
import math
import os
import re
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "kessara"))
from land import N, STEP, W, chaikin, d_wrap, dunes, grid, inside, outline, sample, sdf, seg_dist, smooth  # noqa: F401  (sample, inside: for the builders)


def m(*px):
    return [(a * W / 1024 - W / 2, b * W / 1024 - W / 2) for a, b in px]


MINE = (348, -231)  # back wall of the mine gallery; it opens to the south
LAVA = -6.0  # surface of the river and its bays
BED = -10.5
# Cinderforge hangs on the walls of a deep lava basin: the river falls into it from both sides, the forge stands on a rock in its middle
DEEP = -10.5  # lava in the basin
DEEP_BED = -15.0
CITY_TOP = 6.0  # house terrace, forge rock, landing shelf and the gate in the north; the market lies at 0
FRONT = -3.5  # its lower half towards the lava, so that the lava shows from the square
GORGE = [(-24, -15.6), (0, -15.6), (18, -15.6), (20.4, -12), (20.8, 0.5), (25, 12.4), (38, 15), (49.4, 7), (52, -14), (52, -36), (60, -52), (58, -74), (46, -92), (33, -103), (18, -103), (-8, -104), (-30, -98), (-48, -84), (-50, -68), (-43, -56), (-37.6, -44), (-31.5, -33), (-29.5, -22), (-28.5, -17)]
ISLE = (4.0, -57.5, 22.0, 15.5)  # forge rock: middle, half axes
TERRACE = [(-29.5, 3), (-29.5, -16), (-22, -24), (-30, -44), (-36, -60), (-66, -61), (-71, -30), (-66, 3)]
SHELF = [(46, 8), (46, -52), (84, -50), (90, -16), (84, 10)]
GATE = [(12, -98), (40, -98), (46, -128), (6, -128)]
CENTRES = {"cinderforge": (0, 0), "slag_harbor": (-280, -260), "obsidian_citadel": (320, -280), "caldera_spire": (-40, -490),
           "ash_refinery": (400, 120), "cinder_canyon": (-340, 320), "sulfur_watch": (260, 360)}
DOCK = (10, 292)  # big shipyard, deck 180 x 120 m at height 0

# River from the west seam to the east seam (y from north), and its half width there
RIVER = m((-30, 503), (0, 505), (90, 492), (190, 450), (260, 418), (330, 413)) + [(-157, -101), (-100, -86), (-62, -76), (-20, -84), (28, -80), (58, -56), (84, -48), (112, -12)] + m(
    (620, 552), (660, 554), (720, 540), (780, 517), (860, 500), (940, 493), (1024, 505), (1054, 503))
BAYS = [m((735, 530), (738, 480), (768, 436), (800, 438), (810, 512)), m((928, 505), (934, 425), (968, 388), (1000, 396), (1016, 480), (1012, 515)),
        [(-338, -118), (-334, -176), (-306, -206), (-262, -204), (-238, -178), (-232, -110)]]  # the last one is the harbour of Slag Harbor

VOLCANO = [(q[0], q[1]) for q in m((664, -72), (626, -34), (612, 12), (622, 64), (668, 96), (704, 126), (734, 142), (750, 116), (738, 80), (730, 40), (734, 0), (724, -34), (700, -62))]
VOLCANO_MID = (215, -650)
VOLCANO_RIM, VOLCANO_LAVA = 74.0, 62.0
RIFT_RIM = 72.0
RIFT_POOL = (-300, 346, 27)
RIFT_FLOOR = -9.0

# Plateaus: outline, top height, paint
PLATEAUS = [(m((226, 116), (300, 98), (318, 150), (372, 192), (382, 250), (350, 272), (300, 262), (252, 246), (206, 192)), 27.0, "rust"),
            (m((62, 236), (130, 226), (152, 262), (196, 312), (188, 342), (150, 352), (96, 366), (44, 402), (12, 374), (6, 330), (30, 280)), 23.0, "rust"),
            (m((700, 292), (735, 272), (778, 274), (800, 300), (794, 340), (756, 358), (712, 348), (690, 322)), 22.0, "basalt"),   # Magma Bastion
            (m((668, 752), (700, 738), (735, 748), (752, 778), (736, 806), (694, 812), (664, 786)), 26.0, "sulfur"),              # Sulfur Ridge
            (m((405, 49), (432, 58), (443, 85), (432, 113), (405, 121), (378, 112), (367, 85), (378, 58)), 24.0, "basalt"),       # rock of the Obsidian Sanctum
            ([(-56, -90), (-36, -103), (-10, -108), (2, -110), (0, -126), (-34, -130), (-66, -122), (-82, -104), (-74, -92)], 24.0, "scoria"),  # cliffs over Cinderforge, west and east of the gate
            ([(65, -76), (52, -95), (44, -108), (56, -124), (84, -118), (100, -92), (96, -72), (78, -68)], 26.0, "scoria")]
STEPS = [(m((690, 262), (740, 250), (800, 258), (832, 300), (826, 352), (770, 384), (700, 376), (664, 330)), 11.0, "basalt"),   # foot of the Bastion rock
         (m((640, 740), (700, 712), (760, 728), (790, 780), (764, 832), (690, 846), (636, 806)), 12.0, "sulfur"),
         (m((274, 268), (358, 268), (362, 290), (350, 300), (284, 300), (270, 288)), 10.0, "rust"),                          # house terraces of Slag Harbor
         ([(-326, -326), (-290, -325), (-250, -326), (-226, -329), (-222, -356), (-330, -356)], 17.0, "rust"),
         ([(278 + 13 * math.cos(i * math.tau / 10), 372 + 13 * math.sin(i * math.tau / 10)) for i in range(10)], 33.0, "sulfur")]  # knoll of the lookout tower
_RING = [math.radians(a) for a in range(132, 409, 12)]  # high cliffs round the seats of the Caldera Crucible, open towards the road
PLATEAUS.insert(5, ([(-40 + 98 * math.cos(a), -490 + 98 * math.sin(a)) for a in _RING] + [(-40 + 73 * math.cos(a), -490 + 73 * math.sin(a)) for a in _RING[::-1]], 24.0, "obsidian"))
RAMPS = [((206, -166), (292, -262), 24, 22.0), ((176, 268), (252, 346), 22, 26.0), ((-128, -352), (-196, -388), 24, 27.0), ((-440, -206), (-486, -262), 24, 23.0), ((-166, -508), (-152, -560), 16, 24.0)]

RESERVED = {"sanctum": (-150, -600, 46), "forge": (150, -390, 26), "ore_a": (-300, 0, 22), "ore_b": (480, 390, 22), "ore_c": (-540, -150, 22)}

# Roads; the river is crossed on the city bridge and on natural stone bridges
ROADS = [
    [(27, -104), (22, -122), (4, -140), (-40, -146), (-100, -158), (-160, -196), (-222, -236), (-262, -252)],                  # city gate -> Slag Harbor
    [(27, -104), (22, -122), (4, -140), (-14, -170), (-24, -220), (-34, -330), (-40, -424)],                                 # -> Caldera Crucible
    [(-34, -330), (-96, -372), (-150, -410), (-176, -480), (-166, -512), (-152, -572)],                                  # -> Obsidian Sanctum
    [(-34, -330), (40, -350), (100, -366), (130, -380)],                                                   # -> old forge
    [(27, -104), (26, -122), (50, -136), (130, -140), (206, -166), (300, -270)],                                          # -> Magma Bastion
    [(8, 16), (60, 60), (130, 112), (230, 124), (320, 118), (372, 118)],                                   # -> Ashfall Refinery
    [(8, 16), (60, 100), (120, 190), (176, 268), (260, 356)],                                              # -> Sulfur Ridge
    [(-8, 16), (-60, 90), (-130, 160), (-210, 220), (-268, 262), (-316, 300)],                             # -> Cinder Rift
    [(60, 100), (24, 160), (12, 214)],                                                                     # -> shipyard
    [(-130, 160), (-190, 90), (-260, 34), (-300, 14), (-400, 20), (-470, 0), (-486, -44), (-500, -96), (-530, -140)],  # west: ore, stone bridge
    [(-262, -252), (-360, -250), (-440, -206), (-490, -170), (-530, -150)],                                # Slag Harbor -> west
    [(400, 146), (430, 220), (452, 300), (474, 376)],                                                      # refinery -> south-east ore
    [(474, 376), (446, 450), (350, 500), (220, 490), (110, 410)],                                          # round the back of Sulfur Ridge
    [(404, 96), (436, 50), (438, -50), (410, -130), (340, -200), (314, -250)],                             # refinery -> stone bridge -> Bastion
    [(-362, 352), (-352, 410), (-250, 440), (-120, 470), (0, 440), (110, 410), (176, 330)],                             # southern loop
    [(116, -392), (92, -430), (112, -515), (92, -618), (72, -703), (100, -702), (112, -622), (190, -560), (172, -588), (142, -627), (126, -703)],  # up the volcano, twice across its west side
]
TRAIL = 15  # the road that is cut into the volcano
# Lava streams: middle line, half width, level (None: just under the ground it runs over)
FLOWS = [([(232, -566), (226, -530), (206, -490), (196, -450), (172, -414)], 4.5, None),              # volcano -> old forge
         ([(322, -572), (366, -560), (398, -528), (408, -484), (446, -462)], 5.0, None),              # volcano -> east
         ([(-126, 52), (-158, 22), (-150, -14), (-172, -48), (-160, -92)], 4.0, None),                # wild land -> river
         ([(150, -70), (172, -32), (164, 4), (182, 40)], 4.0, None),
         ([(520, 170), (548, 210), (536, 262), (572, 300), (610, 300)], 4.5, None),
         ([(-520, 330), (-486, 352), (-470, 392), (-420, 440)], 4.0, None),
         ([(-44, 224), (-26, 256), (-34, 300), (-14, 336), (-30, 362)], 5.0, -7.0), ([(66, 224), (52, 262), (64, 306), (48, 362)], 4.5, -7.0),  # under the shipyard
         ([(-30, -124), (-21, -117), (-13, -101)], 3.2, 23.2), ([(-65, -110), (-62, -101), (-58, -88)], 4.0, 23.2),  # over the cliffs of Cinderforge
         ([(88, -102), (72, -91), (54, -84)], 5.0, 25.2)]
CITY_FALLS = range(8, 11)  # these end at the edge of their cliff
CRAGS = [(-44, -117, 10, 22), (-79, -102, 7, 18), (-5, -119, 7, 13), (80, -78, 11, 26), (64, -105, 7.5, 20), (92, -110, 9, 18), (78, -115, 8, 14), (-86, -48, 13, 30), (-90, -18, 10, 20), (75, -43, 6.5, 15), (80, -6, 8, 13),
         (-346, -388, 15, 24, "rust"), (-318, -392, 17, 40, "rust"), (-288, -384, 13, 26, "rust"), (-262, -394, 17, 46, "rust"), (-232, -388, 14, 30, "rust"), (-300, -412, 16, 34, "rust"),  # high rock behind Slag Harbor
         (290, 353, 7, 9, "sulfur"), (226, 350, 7, 8, "sulfur")]
BRIDGES = [((-480, -12), (-491, -74), 13.0), ((437, 30), (438, -44), 13.0)]  # natural stone bridges: ends, width
ARCHES = [((-124, 148), (-150, 172), 16), ((-16, -196), (-30, -208), 18), ((128, 212), (146, 196), 15), ((-430, 10), (-428, 32), 15), ((430, 262), (456, 252), 16),
          ((-206, 452), (-196, 474), 17), ((-388, -262), (-392, -238), 15), ((560, -330), (596, -310), 22), ((-560, 470), (-530, 500), 24), ((600, 560), (640, 540), 22)]

# Mountain chains between the places: spine, rock radius, height in the middle, paint
RANGES = [(m((880, 60), (930, 110), (962, 170), (958, 240), (914, 290)), 40, 62, "basalt"),
          (m((860, 160), (884, 214)), 28, 40, "rust"),
          (m((40, 60), (96, 40), (160, 70), (186, 112)), 34, 46, "basalt"),
          (m((60, 600), (112, 640), (104, 712), (60, 760)), 34, 46, "rust"),
          (m((60, 880), (150, 930), (240, 960), (330, 940)), 36, 48, "basalt"),
          (m((420, 960), (500, 930), (574, 906), (620, 930)), 30, 40, "basalt"),
          (m((800, 870), (870, 910), (950, 880), (990, 800)), 36, 50, "rust"),
          (m((900, 610), (960, 650), (990, 710)), 30, 40, "sulfur"),
          (m((410, 372), (444, 330), (450, 290)), 18, 26, "rust"),
          (m((560, 300), (590, 350), (576, 390)), 22, 32, "basalt"),
          (m((840, 390), (872, 350)), 24, 34, "basalt")]
LONE = [(-368, 84, 20, 26, "rust"), (-120, 330, 17, 24, "basalt"), (190, 40 + 160, 16, 22, "rust"), (330, 230, 18, 28, "sulfur"), (520, 250, 20, 30, "rust"), (-470, 180, 22, 30, "basalt"),
        (-210, 330 + 60, 15, 20, "basalt"), (100, -210, 18, 28, "basalt"), (-90, -270, 14, 20, "rust"), (560, -120, 24, 34, "basalt"), (-620, 120, 26, 36, "rust"), (420, 540, 22, 30, "sulfur"),
        (-60, 600, 24, 30, "basalt"), (300, 90, 11, 16, "basalt"), (-140, 70, 12, 18, "basalt"), (640, 330, 26, 36, "rust"), (-430, 560, 24, 32, "rust"), (120, 600, 20, 28, "basalt")]

# Basins of the painted map (its dark ovals) with sulfur springs or lava
HOLLOWS = [(-207, 173, 46, 34), (471, 408 - 90, 30, 40), (66, -292, 34, 52), (-408, 430, 26, 30), (-130, 612, 26, 24), (560, 30 - 420, 36, 30)]
POOLS = [(-228, 176, 11), (74, -306, 10), (66, -256, 7), (-250, 110, 7), (240, -60, 8), (300, -40, 10), (-560, 60, 12), (-420, 440, 10), (560, -396, 13), (510, 110, 9),
         (110, 330 + 120, 8), (-70, 520, 9), (-600, -420, 11), (620, 460, 10), (-190, -60, 7), (150, -70, 9), (350, 300, 8), (-640, 330, 9),
         (178, 306, 3.5), (315, 382, 3.5), (285, 393, 3.5)]  # the last three: small glowing cracks beside the gauges at the lookout


def river_line():
    return chaikin(RIVER, 3, False)


_LINE = river_line()
PLATEAUS = [(outline(l, 3.0 if i == 5 else 7.0, 3.0 + i), t, p) for i, (l, t, p) in enumerate(PLATEAUS)]
STEPS = [(outline(l, 5.0 if i < 3 else 1.5, 8.0 + i), t, p) for i, (l, t, p) in enumerate(STEPS)]
BAYS = [outline(b, 3.5, 2.0 + i) for i, b in enumerate(BAYS)]
VOLCANO = outline(VOLCANO, 4.0, 5.0)
GORGE = outline(GORGE, 0.9, 6.0)
TERRACE, SHELF, GATE = (np.array(q, float) for q in (TERRACE, SHELF, GATE))


def wrap(x, z):
    return d_wrap(np.asarray(x, float), 0.0), d_wrap(np.asarray(z, float), 0.0)


def near(x, z, c):
    return np.hypot(d_wrap(x, c[0]), d_wrap(z, c[1]))


def isle_sd(x, z):
    a = np.arctan2(z - ISLE[1], x - ISLE[0])
    k = np.hypot((x - ISLE[0]) / ISLE[2], (z - ISLE[1]) / ISLE[3])
    return (1 - k) * min(ISLE[2:]) + 0.9 * np.sin(a * 5 + 1) + 0.5 * np.sin(a * 11)


def gorge_sd(x, z):
    """Positive over the lava of the city basin."""
    x, z = wrap(x, z)
    return np.minimum(sdf(x, z, GORGE), -isle_sd(x, z))


def river_sd(x, z):
    """Positive over the lava river, metres from its bank."""
    x, z = wrap(x, z)
    d, _ = seg_dist(x, z, _LINE, False)
    k = math.tau / W
    half = 18.0 + 3.5 * np.sin(x * k * 5 + 0.6) + 2.5 * np.sin(x * k * 13 + 2.0) + 1.4 * np.sin(x * k * 29)
    city = 1 - smooth(50, 110, np.abs(x))
    return half * (1 - city) + 9.0 * city - d  # narrow under the bridge


def lava_sd(x, z):
    x, z = wrap(x, z)
    s = river_sd(x, z)
    for b in BAYS:
        s = np.maximum(s, sdf(x, z, b))
    return np.where(isle_sd(x, z) > -4, gorge_sd(x, z), np.maximum(s, gorge_sd(x, z)))


def volcano_sd(x, z):
    """Positive over the lava lake at the top; the mountain lies across the north seam."""
    return sdf(VOLCANO_MID[0] + d_wrap(x, VOLCANO_MID[0]), VOLCANO_MID[1] + d_wrap(z, VOLCANO_MID[1]), VOLCANO)


def waves(x, z):
    """Same hills as the ones the map was painted from: its pale ground is high, its grey ground low."""
    k = math.tau / W
    px, pz = x * k, z * k
    h = 5.8 + np.sin(px + 0.7) * np.cos(pz - 0.5) * 6.2 + np.sin(px * 2 + pz - 0.9) * 3.8 + np.cos(px * 3 - pz * 2 + 0.4) * 2.4
    return h + np.sin(px * 5 + pz * 4) * 1.2


def ash(x, z):
    """1 on the pale ash uplands of the map, 0 on its grey lava plains."""
    return smooth(4.0, 9.0, waves(x, z) + (dunes(x, z, 13, 9, 2.0) - 0.5) * 2.0)


def dune_mask(x, z):
    o = np.zeros(np.shape(x))
    for cx, cz, r0, r1 in ((-115, 350, 40, 120), (517, 588, 50, 150), (-560, 560, 60, 170), (640, -200, 40, 120), (-560, -330, 0, 1), (60, -150, 30, 90)):
        o = np.maximum(o, 1 - smooth(r0, r1, near(x, z, (cx, cz))))
    return o * (0.4 + 0.6 * ash(x, z))


def sulfur_mask(x, z):
    o = 0.9 * (1 - smooth(45, 120, near(x, z, (262, 372))))
    for cx, cz, r, _ in HOLLOWS:
        o = np.maximum(o, 1 - smooth(r * 0.7, r * 1.7, near(x, z, (cx, cz))))
    return np.maximum(o, 1 - smooth(30, 90, near(x, z, (610, 170))))


def _profile(line, down):
    """Points every 2 m along a line with the ground height there, smoothed; down: it never climbs."""
    p = chaikin(line, 3, False)
    cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    s = np.arange(0, cum[-1], 2.0)
    p = np.stack([np.interp(s, cum, p[:, k]) for k in (0, 1)], 1)
    y = height(p[:, 0], p[:, 1], False)
    q = np.pad(y, 9, mode="edge")
    y = np.convolve(q, np.ones(19) / 19, "valid")
    return p, np.minimum.accumulate(y) if down else y


def flows():
    """Lava streams as (points, levels, half width)."""
    if not _CACHE:
        for i, (line, half, y) in enumerate(FLOWS):
            p, g = _profile(line, True)
            if i in CITY_FALLS:
                on = np.max([sdf(p[:, 0], p[:, 1], l) for l, _, _ in PLATEAUS[-2:]], 0) > 0.3
                p, g = p[on], g[on]
            if y is not None:
                g = np.full(len(p), y)
            else:
                g = np.minimum(g - 1.0, VOLCANO_LAVA)
                end = lava_sd(p[:, 0], p[:, 1])
                g = np.where(end > -4, LAVA + 0.2, g)  # falls over the bank into the river
            _CACHE.append((p, g, half))
    return _CACHE


def falls():
    """Lavafalls round Cinderforge: lip, direction, half width, height of the lip, how far out it lands, height there."""
    out = [((-46.5, -76.5), (1.0, -0.1), 8.0, LAVA, 5.0, DEEP), ((56.8, -56.0), (-1.0, 0.2), 8.0, LAVA, 5.0, DEEP)]
    for i in CITY_FALLS:
        p, y, half = flows()[i]
        d = p[-1] - p[-4]
        d = d / np.linalg.norm(d)
        t = np.arange(2.0, 30.0, 0.5)
        q = p[-1] + d * t[:, None]
        over = lava_sd(q[:, 0], q[:, 1]) > 0.5
        reach = float(t[np.argmax(over)]) + 5.0
        k = p[-1] + d * reach
        out.append((tuple(p[-1]), tuple(d), half, float(y[-1]), reach, DEEP if gorge_sd(k[:1], k[1:])[0] > 0 else LAVA))
    return out


def ledges():
    """Three level resting places on the path up the volcano and one at its rim: x, z, height."""
    p, y = _TRAIL
    k = [int(len(p) * t) for t in (0.34, 0.55, 0.76)] + [len(p) - 3]
    return [(float(p[i][0]), float(p[i][1]), float(y[i]) + 0.3) for i in k]


_CACHE = []
_TRAIL = []


def _beside(x, z, p, y):
    """Distance to a line and its level at the nearest point; only near it, far away is 1e3."""
    d, lev = np.full(np.shape(x), 1e3), np.zeros(np.shape(x))
    lo, hi = p.min(0) - 40, p.max(0) + 40
    k = np.nonzero((x > lo[0]) & (x < hi[0]) & (z > lo[1]) & (z < hi[1]))
    if len(k[0]):
        a = np.hypot(x[k][:, None] - p[None, :, 0], z[k][:, None] - p[None, :, 1])
        i = a.argmin(1)
        d[k], lev[k] = a[np.arange(len(i)), i], y[i]
    return d, lev


def pool_sd(x, z):
    """Positive over the small lava pools and streams."""
    x, z = wrap(np.atleast_1d(x), np.atleast_1d(z))
    o = round_sd(x, z)
    for p, y, half in flows():
        o = np.maximum(o, half - _beside(x, z, p, y)[0])
    return o


def round_sd(x, z):
    o = np.full(np.shape(x), -1e9)
    for i, (cx, cz, r) in enumerate(POOLS):
        a = np.arctan2(d_wrap(z, cz), d_wrap(x, cx))
        o = np.maximum(o, r * (1 + 0.18 * np.sin(a * 3 + i) + 0.10 * np.sin(a * 5 + i * 2)) - near(x, z, (cx, cz)))
    return o


def city_zone(x, z):
    d = np.hypot(np.maximum(np.abs(x - 8) - 34, 0), np.maximum(np.abs(z + 40) - 74, 0))
    return 1 - smooth(6, 60, d)


def base(x, z):
    """Open land before any cut or plateau."""
    h = waves(x, z)
    dm, am = dune_mask(x, z), ash(x, z)
    big, small = dunes(x, z, 19, 13, 1.6), dunes(x, z, 43, 27, 2.6)
    keep = np.ones(np.shape(x))
    for cx, cz, r in RESERVED.values():
        keep = np.minimum(keep, smooth(r, r + 40, near(x, z, (cx, cz))))
    # Old lava flows cooled in low steps on the grey plains
    f = (waves(x, z) * 1.1 + 3.0 * np.sin(x * math.tau / W * 9 + 2 * np.sin(z * math.tau / W * 7)) + 2.4 * np.sin(z * math.tau / W * 11 + x * math.tau / W * 4)) / 1.7
    st = np.floor(f) + smooth(0.80, 1.0, f - np.floor(f))
    h = h + (1 - am) * keep * (st * 1.7 - f * 1.7) * 0.9
    return h + dm * keep * (big * 6.5 + small * 1.3) + (1 - dm) * keep * am * small * 0.7


def height(x, z, cuts=True):
    """Ground height. cuts=False gives the level the rims stand at, before lava and cliffs are cut."""
    x, z = wrap(x, z)
    h = base(x, z)

    def blend(cx, cz, y, r0, r1):
        nonlocal h
        w = 1 - smooth(r0, r1, near(x, z, (cx, cz)))
        h = h * (1 - w) + y * w

    for cx, cz, r, deep in HOLLOWS:
        w = 1 - smooth(r * 0.35, r * 1.5, near(x, z, (cx, cz)))
        h = h * (1 - w) + (h - deep * 0.16) * w
    # Volcano: a concave cone up to the rim
    vd = -volcano_sd(x, z)
    cone = np.clip(1 - (vd - 6) / 128, 0, 1)
    ang = np.arctan2(d_wrap(z, VOLCANO_MID[1]), d_wrap(x, VOLCANO_MID[0]))
    ribs = 1 + 0.30 * np.abs(np.sin(ang * 7 + vd * 0.03)) * smooth(0, 0.35, cone) * (1 - smooth(0.80, 0.97, cone)) - 0.10
    top = VOLCANO_RIM + 6.0 * np.sin(ang * 3 + 1.0) + 4.5 * np.sin(ang * 8)  # broken rim
    h = h + (top - h) * cone ** 1.75 * np.where(cone < 0.97, ribs, 1.0) + (dunes(x, z, 43, 27, 2.6) - 0.4) * 9 * cone * (1 - cone)
    blend(-280, -260, 2.0, 46, 84)
    blend(400, 120, 2.0, 54, 92)
    blend(-40, -490, 11.0, 66, 130)
    blend(-150, -600, 13.0, 44, 90)
    blend(150, -390, 9.0, 26, 70)
    blend(-300, 0, 2.5, 22, 60)
    blend(480, 390, 1.5, 22, 60)
    blend(-540, -150, 5.0, 22, 60)
    r = near(x, z, (-340, 320))  # Cinder Rift: raised lip round a crater
    h = h + 4.5 * (1 - smooth(8, 46, np.abs(r - RIFT_RIM - 14)))
    d = np.hypot(np.maximum(np.abs(x - DOCK[0]) - 92, 0), np.maximum(np.abs(z - DOCK[1]) - 62, 0))
    w = 1 - smooth(4, 60, d)
    h = h * (1 - w) - 0.35 * w
    w = 1 - smooth(8, 16, d)  # the deck stands on trusses over a hollow
    h = h * (1 - w) - 5.5 * w
    bank = 1 - smooth(8, 70, np.abs(lava_sd(x, z)))  # land beside the lava stands well above it
    h = h * (1 - bank) + np.maximum(h, 2.0) * bank
    blend(-430, -42, 2.5, 28, 56)  # fighting ground behind the prison pier
    for a, b, _ in BRIDGES:
        for e in (a, b):
            blend(e[0], e[1], 4.0, 14, 46)
    c = city_zone(x, z)
    h = h * (1 - c) - 0.35 * c
    west = smooth(-22, 0, sdf(x, z, TERRACE)) * np.where(z < 24, 1 - smooth(-30.6, -28.6, np.where(z > -18, x, -40)), 1)  # a wall towards the market, slopes elsewhere
    up = np.maximum.reduce([west, smooth(-24, 0, sdf(x, z, SHELF)) * smooth(24, 40, x), smooth(-26, 0, sdf(x, z, GATE)), smooth(-3, 0, isle_sd(x, z))])
    low = (1 - smooth(-8.0, -5.2, z)) * smooth(-24.5, -23.5, x) * (1 - smooth(20.5, 25, x)) * (z > -26)
    h = h * (1 - low) + (FRONT - 0.35) * low
    h = h * (1 - up) + CITY_TOP * up
    if not cuts:
        return h

    for loop, top, _ in STEPS + PLATEAUS:
        up = smooth(-1.5, 2.5, sdf(x, z, loop) + 0.5)
        calm = min(near(np.array(loop[:, 0].mean()), np.array(loop[:, 1].mean()), q) for q in [*CENTRES.values(), *RESERVED.values()])
        rough = 0.0 if calm < 60 or len(loop) and loop is PLATEAUS[5][0] or top == 26.0 or loop is PLATEAUS[-2][0] else (dunes(x, z, 43, 27, 2.6) - 0.5) * 3.0 * smooth(30, 46, near(x, z, (356, -198)))  # level yard of the mine
        h = h * (1 - up) + np.maximum(h, top + rough) * up
    # Slot for the gallery of the lava mine, cut into the Bastion rock from the south
    w = (1 - smooth(5.0, 8.5, np.abs(x - MINE[0]))) * smooth(-5, -1, z - MINE[1]) * (1 - smooth(24, 34, z - MINE[1]))
    h = h * (1 - w) + 11.8 * w
    for a, b, wd, yb in RAMPS:
        a, b = np.array(a, float), np.array(b, float)
        dd = b - a
        L = np.linalg.norm(dd)
        t = ((x - a[0]) * dd[0] + (z - a[1]) * dd[1]) / (L * L)
        side = np.abs((x - a[0]) * dd[1] - (z - a[1]) * dd[0]) / L
        ya = float(height(np.array([a[0]]), np.array([a[1]]), False)[0])
        wgt = (1 - smooth(wd * 0.30, wd * 0.62, side)) * smooth(-0.35, -0.05, t) * (1 - smooth(1.05, 1.35, t))
        h = h * (1 - wgt) + (ya + (yb - ya) * np.clip(t, 0, 1)) * wgt

    # Caldera Crucible: stepped obsidian seats down to the shrine, open to the road in the south
    r = near(x, z, (-40, -490))
    seat = np.ceil(np.clip((r - 24) / 6.5, 0, 6))
    bowl = np.where(r < 24, -1.0 - 2.4 * smooth(9.5, 12.5, r) * (1 - smooth(21.5, 23.8, r)), -1.0 + seat * 2.0)  # spring water round the shrine
    w = 1 - smooth(63, 68, r)
    path = (1 - smooth(4.0, 7.0, np.abs(d_wrap(x, -40)))) * (d_wrap(z, -490) > 0)
    bowl = bowl * (1 - path) + np.clip((r - 24) / 40, 0, 1) * 12 * path - path * np.where(r < 24, 1.0, 1.0 - np.clip((r - 24) / 40, 0, 1))
    h = h * (1 - w) + bowl * w

    r = near(x, z, (-340, 320)) + 5 * np.sin(np.arctan2(z - 320, x + 340) * 5) + 3 * np.sin(np.arctan2(z - 320, x + 340) * 9 + 1)
    road = 1 - smooth(5, 16, seg_dist(x, z, chaikin(ROADS[7], 3, False), False)[0])
    way = 1 - smooth(5, 16, seg_dist(x, z, chaikin(ROADS[14], 3, False), False)[0])
    road = np.maximum(road, way)
    w = (1 - smooth(RIFT_RIM - 14, RIFT_RIM + 2, r)) * (1 - road) + (1 - smooth(RIFT_RIM - 50, RIFT_RIM + 14, r)) * road
    h = h * (1 - w) + (RIFT_FLOOR + dunes(x, z, 43, 27, 2.6) * 0.8) * w
    pd = RIFT_POOL[2] - near(x, z, RIFT_POOL) + 2 * np.sin(np.arctan2(z - RIFT_POOL[1], x - RIFT_POOL[0]) * 4)
    h = h - 5.0 * smooth(-1.5, 4, pd)

    h = h - 4.0 * smooth(-2.0, 3.0, round_sd(x, z))
    x2, z2 = np.atleast_1d(x), np.atleast_1d(z)
    if not _TRAIL:
        _TRAIL.extend(_profile(ROADS[TRAIL], False))
    d, lev = _beside(x2, z2, *_TRAIL)
    w = 1 - smooth(2.6, 7.5, d)
    h = h * (1 - w) + (lev + 0.3) * w
    for px, pz, y in ledges():
        w = 1 - smooth(5.5, 9.5, near(x, z, (px, pz)))
        h = h * (1 - w) + y * w
    for p, y, half in flows():
        d, lev = _beside(x2, z2, p, y)
        h = np.maximum(h, np.where((d < half + 9) & (h > lev - 6), lev + 1.2 - 3.0 * smooth(half + 3, half + 9, d), -99))
        w = 1 - smooth(half - 1.0, half + 2.2, d)
        h = h * (1 - w) + (lev - 2.4) * w
    vs = volcano_sd(x, z)
    h = h * (1 - smooth(-3, 1.5, vs)) + (VOLCANO_LAVA - 5) * smooth(-3, 1.5, vs)
    cut = smooth(-3.0, 0.8, np.where(gorge_sd(x, z) > -6, -9, lava_sd(x, z)))
    h = h * (1 - cut) + BED * cut
    cut = smooth(-6.0, -4.0, gorge_sd(x, z)) * smooth(-2.0, 0.8, river_sd(x, z)) * (isle_sd(x, z) < -8)  # mouths of the river
    h = h * (1 - cut) + BED * cut
    cut = smooth(-2.0, 0.8, gorge_sd(x, z))
    return h * (1 - cut) + DEEP_BED * cut


def road_mask(x, z, half=3.2):
    o = np.zeros(np.shape(x))
    for r in ROADS:
        d, _ = seg_dist(x, z, chaikin(r, 3, False), False)
        o = np.maximum(o, 1 - smooth(half * 0.5, half * 1.9, d))
    return o


def level_spots():
    """Places where missions play or speeders stand, read from the game: x, z, free radius."""
    s = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts/worlds/ignis_places.gd")).read()
    n = r"Vector2\(([-\d.]+), ([-\d.]+)\)"
    out = [tuple(map(float, q)) for q in re.findall(r"\[" + n + r", ([\d.]+)\]", s)]
    return out + [(float(a), float(b), 6.0) for a, b in re.findall(n, s[s.index("const SPEEDER_STOPS"):s.index("const CAPITAL_DOCK")])]


def open_land(x, z):
    """1 on open land, 0 at places, roads, lava and level spots."""
    w = smooth(6, 15, np.min([seg_dist(x, z, chaikin(r, 3, False), False)[0] for r in ROADS], 0))
    w = w * (1 - smooth(-26, -12, lava_sd(x, z))) * (1 - smooth(-14, -6, pool_sd(x, z))) * (1 - smooth(-160, -125, volcano_sd(x, z))) * (1 - city_zone(x, z))
    for cx, cz in CENTRES.values():
        w = w * smooth(56, 84, near(x, z, (cx, cz)))
    for cx, cz, r in [*RESERVED.values(), *level_spots(), (-40, -490, 98), (-340, 320, 96), (356, -198, 34), (-430, -50, 36)]:
        w = w * smooth(r + 2, r + 15, near(x, z, (cx, cz)))
    d = np.hypot(np.maximum(np.abs(x - DOCK[0]) - 92, 0), np.maximum(np.abs(z - DOCK[1]) - 62, 0))
    w = w * smooth(16, 40, d)
    for a, b, wd, _ in RAMPS:
        w = w * smooth(wd * 0.7, wd * 1.2, seg_dist(x, z, np.array([a, b], float), False)[0])
    return w


def wild(x, z):
    """Open land without cliffs and mountains."""
    w = open_land(x, z)
    for loop, _, _ in STEPS + PLATEAUS:
        w = w * smooth(12, 22, np.abs(sdf(x, z, loop)))
    for c in BUTTES:
        w = w * (0.35 + 0.65 * smooth(c[2] * 1.0, c[2] * 1.5, near(x, z, c)))
    return w


def noise(seed, size):
    """Smooth random field on the wrap-around grid with bumps of about size metres; mean 0, spread 1."""
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None, :]) * N
    k0 = W / size / 2
    f = np.fft.fft2(np.random.default_rng(seed).normal(size=(N, N))) * np.exp(-((k - k0) / (k0 * 0.45)) ** 2)
    f[0, 0] = 0
    q = np.fft.ifft2(f).real
    return q / q.std()


def relief(x, z):
    """Broken ground of the open land: pressure ridges, low lava steps, hummocks and dry channels."""
    ridge = np.clip(1 - np.abs(noise(31, 38)) * 1.5, 0, 1) ** 2 * smooth(-0.4, 0.8, noise(32, 120))
    s = noise(33, 62) * 1.35
    steps = np.floor(s) + smooth(0.72, 1.0, s - np.floor(s))
    dry = np.exp(-(noise(34, 130) / 0.13) ** 2)
    pale = ash(x, z)
    return wild(x, z) * (ridge * 2.6 * (1 - 0.6 * pale) + (steps * 1.5) * (1 - 0.7 * pale) + noise(35, 17) * 0.34 + noise(36, 45) * 0.8 * pale - dry * 2.4)


def height_grid():
    x, z = grid(N)
    h = height(x, z) + relief(x, z)
    f = np.fft.fft2(np.where(h < -8, 2, np.minimum(h, 30)))
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None, :]) * N
    soft = np.fft.ifft2(f * np.exp(-(k / 26.0) ** 2)).real
    cliff = np.maximum.reduce([np.abs(np.roll(h, s, a) - h) for s in (-3, 3) for a in (0, 1)]) > 5
    w = road_mask(x, z, 6.0) * (1 - city_zone(x, z)) * ~cliff * (near(x, z, (-40, -490)) > 66) * (near(x, z, (-340, 320)) > 90) * (lava_sd(x, z) < -4) * (volcano_sd(x, z) < -125) * (pool_sd(x, z) < -8)
    return h * (1 - w) + soft * w


def pool_level(h, i):
    """Lava in a small pool stands just under its lowest bank."""
    cx, cz, r = POOLS[i]
    a = np.arange(24) * math.tau / 24
    return float(np.min(sample(h, cx + np.cos(a) * (r + 5), cz + np.sin(a) * (r + 5)))) - 0.9


def rock_free(x, z, q):
    """True where a rock of radius q blocks no place, road, lava or cliff."""
    a, b = np.array([float(x)]), np.array([float(z)])
    return (min(float(seg_dist(a, b, chaikin(r, 3, False), False)[0][0]) for r in ROADS) > q * 1.25 + 8
            and all(near(a, b, c)[0] > q * 1.25 + r + 6 for c, r in [((cx, cz), rr) for cx, cz, rr in RESERVED.values()])
            and all(near(a, b, c)[0] > q * 1.25 + 50 for c in CENTRES.values()) and near(a, b, (-40, -490))[0] > q * 1.25 + 74 and near(a, b, (-340, 320))[0] > q * 1.25 + 90
            and abs(a[0] - DOCK[0]) + 0 > (q * 1.25 + 130 if abs(b[0] - DOCK[1]) < q * 1.25 + 100 else -1)
            and lava_sd(a, b)[0] < -q * 1.25 - 8 and volcano_sd(a, b)[0] < -q * 1.25 - 40 and pool_sd(a, b)[0] < -q * 1.25 - 3 and city_zone(a, b)[0] < 0.02
            and max(abs(a[0]), abs(b[0])) + q * 1.4 < W / 2 and all(sdf(a, b, l)[0] < -q * 1.1 - 6 for l, _, _ in PLATEAUS + STEPS))


def _rocks():
    r = np.random.default_rng(21)
    out = []
    for spine, rad, top, paint in RANGES:
        p = np.array(spine, float)
        cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
        n = max(2, round(cum[-1] / (rad * 1.05)))
        for i in range(n):
            mid = math.sin(math.pi * (0.12 + 0.76 * i / (n - 1)))
            x, z = (float(np.interp(i / (n - 1) * cum[-1], cum, p[:, k])) + r.uniform(-0.22, 0.22) * rad for k in (0, 1))
            for k in range(2):  # a peak and its lower shoulder
                q = rad * r.uniform(0.85, 1.1) * (0.62 if k else 1.0)
                a = r.uniform(0, math.tau)
                cx, cz = x + math.cos(a) * rad * 0.95 * k, z + math.sin(a) * rad * 0.95 * k
                up = top * mid * r.uniform(0.8, 1.15) * (0.55 if k else 1.0)
                if up > 10 and rock_free(cx, cz, q):
                    out.append((round(cx, 1), round(cz, 1), round(q, 1), round(up, 1), paint, True))
    return out + [(*b, False) for b in LONE if rock_free(*b[:3]) and all(math.hypot(b[0] - o[0], b[1] - o[1]) > b[2] + o[2] * 0.5 for o in out)]


BUTTES = _rocks()
