# The shape of Kessara: one height function for the whole 1440 m wrap-around world, laid out after
# assets/textures/maps/kessara_surface_map.png. Used by the terrain, city and landmark builders.
import math

import numpy as np

W, N = 1440.0, 480  # world size, height grid (3 m)
STEP = W / N

CENTRES = {"crimson_mesa": (-390, -410), "shrine_north": (90, -530), "dune_oasis": (370, -330), "great_gorge": (550, 250),
           "imp_bunker": (310, 470), "bone_dunes": (-360, 340), "watchtower": (-420, 75), "capital_drydock": (-190, 220)}

# Canyon from the sanctuary past the city to the south-east. West rim north to south, then the east rim back.
CANYON = [(62, -492), (34, -470), (2, -440), (-48, -418), (-62, -392), (-40, -350), (-18, -318), (14, -296), (6, -262), (-10, -234), (14, -196), (40, -172),
          (54, -150), (52, -122), (42, -96), (28, -66), (15, -46), (12.5, -38), (11.2, -24), (10.0, -9), (12.4, -4), (12.9, 5), (11.5, 11), (14.5, 17.0),
          (21, 19.5), (24.5, 26), (24.5, 38), (31, 56), (46, 92), (72, 142), (128, 196), (188, 230), (238, 252),
          (262, 244), (252, 220), (206, 196), (158, 166), (112, 122), (92, 84), (72, 46), (60, 20), (57, -8), (62, -40), (82, -72), (102, -100),
          (106, -126), (96, -150), (92, -172), (74, -204), (46, -226), (44, -250), (64, -284), (62, -316), (24, -346), (2, -372), (6, -396), (44, -420), (82, -444), (96, -470), (92, -492)]
CANYON_FLOOR = -58.0

# Great Sunken Gorge: walkable floor, open at its north end where the road runs down.
GORGE = [(478, 52), (462, 96), (482, 150), (500, 196), (492, 250), (512, 304), (556, 352), (604, 398), (650, 424),
         (676, 408), (660, 372), (624, 330), (604, 286), (612, 236), (596, 184), (560, 142), (536, 96), (532, 52)]
GORGE_FLOOR = -20.0

MESA = [(-492, -478), (-430, -506), (-356, -494), (-300, -452), (-296, -398), (-322, -352), (-372, -326), (-430, -330), (-480, -366), (-506, -420)]
MESA_TOP = 24.0
BASALT = [(212, 432), (252, 408), (300, 418), (352, 412), (404, 440), (440, 492), (430, 548), (372, 566), (300, 552), (240, 520), (208, 478)]
BASALT_TOP = 22.0
# (outlines get their notches below, once outline() exists)
# Stepped terraces of the Windsteppes: outline, top height
STEPS = [([(-590, -40), (-520, -72), (-462, -40), (-436, 10), (-386, 34), (-370, 84), (-392, 134), (-450, 160), (-530, 176), (-600, 150), (-622, 60)], 9.0),
         ([(-588, -4), (-530, -28), (-490, 6), (-462, 40), (-456, 96), (-496, 132), (-560, 140), (-596, 100)], 17.0),
         ([(-582, 34), (-540, 22), (-512, 54), (-520, 98), (-560, 108), (-586, 80)], 25.0)]

RESERVED = {"crashed_transport": (-240, 30, 28), "speeder_camp": (-130, 450, 22), "sweep_a": (-420, -150, 20), "sweep_b": (405, -115, 20),
            "sweep_c": (300, 180, 20), "beacon_a": (390, -210, 14), "beacon_b": (-570, 390, 14), "beacon_c": (600, 570, 14),
            **{"stop_%d" % i: (x, z, 6) for i, (x, z) in enumerate(((-362, -392), (338, -308), (24, -513), (548, 196), (285, 477), (-338, 324), (-384, 74), (-251, 146)))}}  # speeder stops

ROADS = [
    [(-57, 30), (-100, 14), (-160, -22), (-230, -34), (-300, -30), (-350, 20), (-384, 60)],                     # west gate -> watchtower
    [(-160, -22), (-190, -110), (-228, -190), (-262, -262), (-290, -326), (-318, -372), (-360, -398)],            # -> crimson mesa ramp
    [(-190, -110), (-120, -190), (-96, -270), (-104, -360), (-92, -450), (-30, -500), (30, -516), (66, -522)],    # -> sanctuary
    [(-34, 52), (-44, 92), (-52, 130), (-50, 210), (-58, 310), (-140, 334), (-240, 330), (-330, 334)],            # south-west gate -> bone dunes
    [(-140, 334), (-226, 316), (-316, 260), (-338, 206)],                                                         # -> drydock ramp
    [(-58, 310), (-20, 372), (70, 412), (130, 412), (196, 402), (276, 468)],                                      # -> bunker ridge
    [(-4, -32), (12, -76), (30, -118), (56, -137), (102, -137), (150, -150), (214, -196), (276, -256), (330, -302)],  # north gate, bridge -> oasis
    [(214, -196), (262, -120), (330, -56), (420, -20), (500, 6), (506, 60), (516, 120), (548, 200)],              # -> down into the gorge
    [(330, -56), (322, 60), (352, 170), (392, 290), (372, 350), (360, 372), (326, 458)],                          # east side -> bunker
]
RAMPS = [((-296, -330), (-344, -392), 34, "mesa"), ((196, 402), (276, 468), 28, "basalt"), ((360, 372), (326, 458), 28, "basalt"),
         ((-352, 24), (-404, 66), 24, "steps")]

# Free-standing rocks: x, z, radius, height, paint
BUTTES = [(-250, -470, 34, 42, "crimson"), (-560, -300, 44, 46, "crimson"), (-600, -560, 50, 44, "crimson"), (-160, -430, 30, 36, "crimson"), (-150, -600, 40, 40, "crimson"),
          (210, -440, 30, 34, "crimson"), (220, -640, 40, 36, "sand"), (560, -560, 42, 44, "sand"), (640, -300, 36, 40, "sand"), (470, -200, 22, 28, "sand"),
          (170, -60, 22, 32, "sand"), (230, 60, 26, 34, "sand"), (420, 90, 22, 30, "crimson"), (680, 60, 40, 46, "crimson"), (690, 250, 34, 42, "crimson"),
          (420, 330, 26, 36, "crimson"), (180, 330, 24, 30, "sand"), (0, 300, 20, 26, "sand"), (60, 560, 34, 38, "sand"), (-60, 640, 40, 40, "sand"),
          (480, 620, 38, 40, "basalt"), (180, 600, 28, 30, "basalt"), (520, 470, 24, 26, "basalt"), (-520, 260, 24, 30, "sand"), (-650, 180, 44, 48, "sand"),
          (-660, -80, 40, 44, "sand"), (-330, 170, 18, 26, "sand"), (-150, 110, 13, 20, "sand"), (-120, -110, 17, 26, "sand"), (-170, -60, 11, 16, "sand"),
          (-250, 480, 20, 22, "sand"), (-460, 600, 36, 34, "sand"), (-95, 70, 9, 13, "sand"), (150, -300, 24, 36, "sand"), (-40, -560, 26, 34, "crimson")]


def d_wrap(a, b):
    return (a - b + W / 2) % W - W / 2


def near(x, z, cx, cz):
    """Distance to a point, across the world seam."""
    return np.hypot(d_wrap(x, cx), d_wrap(z, cz))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * t * (t * (t * 6 - 15) + 10)


def chaikin(pts, it=2, closed=True):
    p = np.array(pts, float)
    for _ in range(it):
        if closed:
            q = np.roll(p, -1, 0)
            p = np.stack([p * 0.75 + q * 0.25, p * 0.25 + q * 0.75], 1).reshape(-1, 2)
        else:
            q = np.stack([p[:-1] * 0.75 + p[1:] * 0.25, p[:-1] * 0.25 + p[1:] * 0.75], 1).reshape(-1, 2)
            p = np.vstack([p[:1], q, p[-1:]])
    return p


def seg_dist(x, z, pts, closed):
    """Distance to a polyline and position along it (metres)."""
    p = np.array(pts, float)
    q = np.roll(p, -1, 0) if closed else p[1:]
    p = p if closed else p[:-1]
    best, along, run = np.full(x.shape, 1e9), np.zeros(x.shape), 0.0
    for a, b in zip(p, q):
        d = b - a
        ll = max(float(d @ d), 1e-9)
        t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / ll, 0, 1)
        r = np.hypot(x - a[0] - t * d[0], z - a[1] - t * d[1])
        near = r < best
        best = np.where(near, r, best)
        along = np.where(near, run + t * math.sqrt(ll), along)
        run += math.sqrt(ll)
    return best, along


def inside(x, z, poly):
    c = np.zeros(x.shape, bool)
    p = np.array(poly, float)
    for a, b in zip(p, np.roll(p, -1, 0)):
        if a[1] == b[1]:
            continue
        c ^= ((a[1] > z) != (b[1] > z)) & (x < (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) + a[0])
    return c


def outline(poly, amp=5.0, seed=1.0):
    """Smoothed loop with notches and noses; calm next to the city, where buildings stand on the rim."""
    p = chaikin(poly, 2)
    q = np.vstack([p, p[:1]])
    cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))])
    m = int(cum[-1] / 5)
    s = np.arange(m) * cum[-1] / m
    p = np.stack([np.interp(s, cum, q[:, k]) for k in (0, 1)], 1)
    t = np.roll(p, -1, 0) - np.roll(p, 1, 0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    a = s * math.tau / cum[-1]
    big = 0.35 + 0.65 * np.sin(a * 2 + seed * 1.7) ** 2  # long calm stretches between broken ones
    a = a + 0.22 * np.sin(a * 3 + seed) + 0.10 * np.sin(a * 7 + seed * 3)
    k = round(cum[-1] / 95)
    w = np.sin(a * k + seed) + 0.7 * np.sin(a * round(k * 1.9) + seed * 2.3) + 0.4 * np.sin(a * round(k * 3.7) + seed * 5.1)
    calm = smooth(60, 130, np.hypot(p[:, 0] - 25, p[:, 1]))
    return p + np.stack([t[:, 1], -t[:, 0]], 1) * (w * amp * big * calm)[:, None]


def sdf(x, z, loop):
    """Positive inside the outline."""
    d, _ = seg_dist(x, z, loop, True)
    return np.where(inside(x, z, loop), d, -d)


CANYON, GORGE = outline(CANYON, 2.6, 1.0), outline(GORGE, 5.0, 2.0)
MESA, BASALT = outline(MESA, 9.0, 3.0), outline(BASALT, 9.0, 4.4)
STEPS = [(outline(l, 5.0, 5.0 + i), t) for i, (l, t) in enumerate(STEPS)]


def waves(x, z):
    k = math.tau / W
    px, pz = x * k, z * k
    h = np.sin(px + 0.4) * np.cos(pz - 0.3) * 4.6 + np.sin(px * 2 - pz + 1.1) * 3.4 + np.cos(px * 3 + pz * 2 - 0.6) * 2.4
    return h + np.sin(px * 5 - pz * 4 + 2.2) * 1.2 + np.cos(px * 7 + pz * 6) * 0.5


def dunes(x, z, kx, kz, warp):
    """Asymmetric wind ridges, 0..1; kx and kz are whole waves around the world."""
    k = math.tau / W
    ph = (x * kx + z * kz) * k + warp * np.sin(x * k * 5 + 1.0) * np.cos(z * k * 6) + warp * 0.8 * np.sin(z * k * 11 - x * k * 3 + 2.0)
    f = (ph / math.tau) % 1.0
    ridge = np.where(f < 0.72, (f / 0.72) ** 1.6, ((1 - f) / 0.28) ** 1.25)
    return ridge


def dune_mask(x, z):
    """1 where sand has drifted into real dunes."""
    m = np.zeros(x.shape)
    for cx, cz, r0, r1 in ((-360, 380, 120, 330), (-600, 560, 120, 260), (420, -430, 90, 260), (560, -330, 90, 230), (640, 640, 60, 200)):
        m = np.maximum(m, 1 - smooth(r0, r1, np.hypot(d_wrap(x, cx), d_wrap(z, cz))))
    return m


def city_zone(x, z):
    """0 outside, 1 in the city's own graded ground."""
    d = np.hypot(np.maximum(np.abs(x + 18) - 46, 0), np.maximum(np.abs(z - 2) - 60, 0))
    return 1 - smooth(4, 62, d)


def city_ground(x, z):
    """Lower town at 0, north yard at 5, both a little below their paving."""
    north = 1 - smooth(-24, -13, z + np.where(x < -46, (x + 46) * 0.55 + 26 * smooth(-46, -74, x), 0))
    h = -0.35 + 5.05 * north
    shelf = smooth(-3.0, 1.4, x) * smooth(10.5, 14.0, z) * (1 - smooth(37.0, 41.0, z))
    return h * (1 - shelf) - 3.35 * shelf


def height(x, z, cuts=True):
    """Ground height. cuts=False gives the level the rims stand at, before canyons and cliffs are cut."""
    x, z = np.asarray(x, float), np.asarray(z, float)
    h = waves(x, z)
    m = dune_mask(x, z)
    big = dunes(x, z, 17, 11, 1.5)
    small = dunes(x, z, 41, 23, 2.4)
    keep = np.ones(x.shape)
    for cx, cz, r in RESERVED.values():
        keep = np.minimum(keep, smooth(r + 4, r + 46, np.hypot(d_wrap(x, cx), d_wrap(z, cz))))
    camp = np.hypot(d_wrap(x, -130), d_wrap(z, 450))
    keep = np.minimum(keep, 0.45 + 0.55 * smooth(120, 200, camp))
    h = h * (1 - 0.35 * m) + m * keep * (big * 8.5 + small * 1.6) + (1 - m) * small * 0.45 * (0.5 + 0.5 * np.sin(x * math.tau / W * 6) * np.cos(z * math.tau / W * 5))

    def blend(cx, cz, y, r0, r1):
        nonlocal h
        w = 1 - smooth(r0, r1, np.hypot(d_wrap(x, cx), d_wrap(z, cz)))
        h = h * (1 - w) + y * w

    blend(-190, 220, 2.0, 92, 160)       # drydock apron
    blend(-360, 340, 2.4, 26, 70)
    blend(370, -330, 0.6, 40, 96)        # oasis
    blend(390, -346, 0.4, 44, 90)
    h = h - 2.6 * (1 - smooth(9, 27, np.hypot(d_wrap(x, 392), d_wrap(z, -348))))  # oasis pool; its water stands at 0.05
    blend(90, -530, 14.0, 70, 170)       # rim of the sanctuary
    blend(-240, 30, -2.0, 30, 80)
    blend(-130, 450, 0.0, 26, 90)
    blend(-420, -150, 1.0, 24, 60)
    blend(405, -115, 0.5, 24, 60)
    blend(300, 180, 3.0, 24, 60)
    blend(390, -210, 0.5, 18, 50)
    blend(-570, 390, 3.4, 18, 50)
    blend(600, 570, 3.0, 20, 60)
    e = (1 - smooth(40, 120, np.hypot(np.maximum(np.abs(x - 78) - 14, 0), np.maximum(np.abs(z + 8) - 40, 0)))) * smooth(40, 60, x)
    h = h * (1 - e) + 13.0 * e            # tall bank across from the landing pad
    b = 1 - smooth(18, 60, np.hypot(x - 78, z + 137))
    h = h * (1 - b) + 5.0 * b             # both ends of the north-east bridge
    h = h - 0.7 * (1 - smooth(4.0, 7.0, np.abs(z + 137))) * (1 - smooth(26, 30, np.abs(x - 79)))  # clear of its paving
    c = city_zone(x, z)
    h = h * (1 - c) + city_ground(x, z) * c
    if not cuts:
        return h

    for loop, top, tag in ((MESA, MESA_TOP, "mesa"), (BASALT, BASALT_TOP, "basalt")):
        d = sdf(x, z, loop)
        cx, cz = CENTRES["imp_bunker" if tag == "basalt" else "crimson_mesa"]
        rough = (small - 0.5) * (1.6 if tag == "basalt" else 0.8) * smooth(8, 40, d) * smooth(34, 60, np.hypot(x - cx, z - cz))
        up = smooth(-1.5, 2.5, d + 0.5)  # the climb hides behind the cliff face
        h = h * (1 - up) + (top + rough) * up
    for loop, top in STEPS:
        up = smooth(-1.5, 2.5, sdf(x, z, loop) + 0.5)
        h = h * (1 - up) + top * up
    for a, b2, w, tag in RAMPS:  # straight graded roads up the plateaus
        a, b2 = np.array(a, float), np.array(b2, float)
        dd = b2 - a
        L = np.linalg.norm(dd)
        t = ((x - a[0]) * dd[0] + (z - a[1]) * dd[1]) / (L * L)
        side = np.abs((x - a[0]) * dd[1] - (z - a[1]) * dd[0]) / L
        ya = float(height(np.array([a[0]]), np.array([a[1]]), False)[0])
        yb = {"mesa": MESA_TOP, "basalt": BASALT_TOP, "steps": 9.0}[tag]
        wgt = (1 - smooth(w * 0.30, w * 0.62, side)) * smooth(-0.35, -0.05, t) * (1 - smooth(1.05, 1.35, t))
        h = h * (1 - wgt) + (ya + (yb - ya) * np.clip(t, 0, 1)) * wgt

    # Amphitheatre bowl around the sanctuary: stepped seats down to the stage.
    r = np.hypot(d_wrap(x, 90), d_wrap(z, -530))
    seat = np.ceil(np.clip((r - 21) / 7.0, 0, 5))
    bowl = np.where(r < 21, -1.0, -1.6 + seat * 3.0)  # just below the stone treads
    w = 1 - smooth(54, 60, r)
    h = h * (1 - w) + bowl * w

    gd = sdf(x, z, GORGE)
    mouth = smooth(40, 150, z)  # the road slides from the desert to the floor
    floor = 0 + (GORGE_FLOOR + small * 1.4) * mouth + (1 - mouth) * height(x, z, False)
    cut = smooth(-2.5, 1.5, gd)
    h = h * (1 - cut) + floor * cut

    cd = sdf(x, z, CANYON)
    cut = smooth(-3.0, 0.8, cd) * smooth(-498, -470, z)
    return h * (1 - cut) + (CANYON_FLOOR + small * 4 + np.maximum(0, 10 - cd) * 0.8) * cut


def road_mask(x, z, half=3.4):
    m = np.zeros(x.shape)
    for r in ROADS:
        d, _ = seg_dist(x, z, chaikin(r, 3, False), False)
        m = np.maximum(m, 1 - smooth(half * 0.5, half * 1.9, d))
    return m


def grid(n):
    a = (np.arange(n) + (0 if n == N else 0.5)) * W / n - W / 2
    return np.meshgrid(a, a)


def height_grid():
    x, z = grid(N)
    h = height(x, z)
    # Roads: take the bumps out so speeders and boots run smoothly. City and cliff roads are graded already.
    f = np.fft.fft2(np.where(h < -25, 0, h))
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None, :]) * N
    soft = np.fft.ifft2(f * np.exp(-(k / 26.0) ** 2)).real
    cliff = np.maximum.reduce([np.abs(np.roll(h, s, a) - h) for s in (-4, 4) for a in (0, 1)]) > 5
    m = road_mask(x, z, 6.0) * (1 - city_zone(x, z)) * ~cliff
    m = m * (np.hypot(x - 90, z + 530) > 60)  # the sanctuary's stairs are stone
    return h * (1 - m) + soft * m


# Mountain ranges where the painted map draws them: spine, rock radius, height in the middle, paint
RANGES = [([(-245, -585), (-190, -640), (-110, -655), (-45, -640), (-10, -600)], 36, 58, "crimson"),     # beside the sanctuary
          ([(-190, -520), (-215, -560)], 26, 38, "crimson"),
          ([(-540, -170), (-600, -160), (-655, -120), (-670, -40)], 34, 44, "sand"),                         # Windsteppes, stepping up to the west
          ([(-655, 60), (-668, 130), (-650, 215), (-660, 300), (-630, 345)], 36, 48, "sand"),
          ([(-500, 215), (-560, 225), (-600, 270)], 26, 32, "sand"),
          ([(85, 470), (120, 520), (95, 580), (150, 610), (165, 545), (150, 480)], 32, 52, "basalt"),        # black massif round the bunker
          ([(215, 610), (290, 625), (370, 632), (445, 610), (485, 560), (500, 500)], 34, 50, "basalt"),
          ([(465, 660), (530, 640)], 30, 34, "basalt"),
          ([(585, -200), (640, -165), (672, -100), (650, -30), (600, 10)], 32, 46, "crimson"),               # wall of the eastern canyon
          ([(445, 175), (425, 215), (430, 265)], 20, 32, "crimson")]


def _mountains():
    r = np.random.default_rng(12)
    out = []
    for spine, rad, top, paint in RANGES:
        p = np.array(spine, float)
        cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
        n = max(2, round(cum[-1] / (rad * 1.05)))
        for i in range(n):
            t = i / (n - 1)
            mid = math.sin(math.pi * (0.12 + 0.76 * t))
            x, z = (float(np.interp(t * cum[-1], cum, p[:, k])) + r.uniform(-0.22, 0.22) * rad for k in (0, 1))
            for k in range(2):  # a peak and its lower shoulder
                q = rad * r.uniform(0.85, 1.1) * (0.62 if k else 1.0)
                a = r.uniform(0, math.tau)
                cx, cz = x + math.cos(a) * rad * 0.95 * k, z + math.sin(a) * rad * 0.95 * k
                xx, zz = np.array([cx]), np.array([cz])
                clear = min(float(seg_dist(xx, zz, chaikin(road, 3, False), False)[0][0]) for road in ROADS) > q * 1.25 + 9
                clear &= all(math.hypot(cx - a_, cz - b_) > q * 1.25 + c_ + 6 for a_, b_, c_ in RESERVED.values())
                clear &= all(math.hypot(cx - a_, cz - b_) > q * 1.25 + 62 for a_, b_ in CENTRES.values())
                clear &= max(abs(cx), abs(cz)) + q * 1.4 < W / 2 and abs(sdf(xx, zz, GORGE)[0]) > q * 1.25 + 8 and sdf(xx, zz, CANYON)[0] < -q * 1.25 - 8
                clear &= math.hypot(cx + 130, cz - 450) > 170  # test-ride track
                up = top * mid * r.uniform(0.8, 1.15) * (0.55 if k else 1.0)
                if clear and up > 12:
                    out.append((round(cx, 1), round(cz, 1), round(q, 1), round(up, 1), paint))
    return out


MOUNTAINS = _mountains()
BUTTES = [b for b in BUTTES if all(math.hypot(b[0] - m[0], b[1] - m[1]) > b[2] + m[2] * 0.5 for m in MOUNTAINS)] + MOUNTAINS


def sample(h, x, z):
    """Bilinear, same as KessaraTerrainBuilder.sample_height."""
    u = ((np.asarray(x, float) + W / 2) / STEP) % N
    v = ((np.asarray(z, float) + W / 2) / STEP) % N
    i, j = np.floor(u).astype(int) % N, np.floor(v).astype(int) % N
    a, b = u - np.floor(u), v - np.floor(v)
    i1, j1 = (i + 1) % N, (j + 1) % N
    return (h[j, i] * (1 - a) + h[j, i1] * a) * (1 - b) + (h[j1, i] * (1 - a) + h[j1, i1] * a) * b
