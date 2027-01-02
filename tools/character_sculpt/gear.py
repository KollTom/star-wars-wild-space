"""Armour and helmets worn over any hero. Sculpted on the body, then moved to the game's armour and helmet sockets."""
import os

import numpy as np
from anatomy import SHOULDER, side, torso
from heroes import line_mask, patch, poly_mask
from sculpt import (F32, Part, V, ball, both, box, cone, curve, cut, egg, metal_paint, mix, noise, paint, path, rod, smooth, tube_y, union)

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'assets', 'models', 'weapons')
STILL = lambda p: {}
MATS = {
    'Beskar': dict(color=(.70, .73, .77), rough=.34, metal=.80), 'Gunmetal': dict(color=(.30, .33, .38), rough=.48, metal=.60),
    'Leather': dict(color=(.44, .30, .20), rough=.78), 'Crimson': dict(color=(.62, .20, .16), rough=.62, metal=.10),
    'Enamel': dict(color=(.16, .30, .42), rough=.45, metal=.25), 'Brass': dict(color=(.80, .60, .32), rough=.36, metal=.78),
    'Visor': dict(color=(.05, .08, .11), rough=.10, metal=.60), 'Glow': dict(color=(.35, .85, 1.0), rough=.3, glow=True),
}
steel = metal_paint((.92, .92, .92), .20)
hide = paint((.88, .87, .85), stroke=.06, edge=.24, cavity=.42)
BIG = dict(chest=1.10, waist=1.05, belly=.010, collar=.074)
body = lambda p: torso(p, **BIG)


def P(mat, field, lo, hi, tris, cell=.0032, detail=None, pt=None, density=1.0):
    return Part(mat, field, lo, hi, STILL, cell, tris, detail=detail, paint=pt or (steel if mat in ('Beskar', 'Gunmetal', 'Enamel') else metal_paint() if mat == 'Brass' else hide), density=density)


def vest(lift, y0, y1=1.505, thick=.014):
    """Sleeveless shell with armholes and a neckline."""
    def fn(p):
        q = side(p)
        d = body(p) - lift
        d = np.maximum(d, -(d + thick))
        d = cut(d, np.maximum(ball(q, SHOULDER + V(.050, -.060, 0), .112), -q[:, 0]), k=.008)
        d = cut(d, egg(p, (0, 1.560, .030), (.104, .110, .150)), k=.008)
        return both(d, np.maximum(y0 - p[:, 1], p[:, 1] - y1), k=.005)
    return fn


def pauldron(r, layers, sgn, crest=False):
    """Broad overlapping shoulder plates, with room for the arm to swing below."""
    def fn(p):
        q = side(p) if sgn == 0 else p * V(sgn, 1, 1)
        d = None
        for i in range(layers):
            c = SHOULDER + V(-.006 + .013 * i, -.026 - .034 * i, 0)
            g = r - .003 * i
            o = egg(q, c, (g, g * .94, g * 1.08))
            s = np.maximum(o, -(o + .011))
            top = (q - c) @ V(.60, .80, 0)
            s = both(s, g * (.10 if i == 0 else .22) - top, k=.005)
            s = union(s, np.maximum(np.hypot(top - g * (.13 if i == 0 else .25), o + .003) - .0062, -1), k=.003)
            if i:
                s = both(s, top - g * .92, k=.004)
            d = s if d is None else np.minimum(d, s)
        if crest:
            o = egg(q, SHOULDER + V(-.006, -.026, 0), (r, r * .94, r * 1.08))
            d = union(d, both(np.abs(q[:, 2]) - .0065, np.maximum(np.abs(o - .002) - .006, r * .20 - (q - SHOULDER - V(-.006, -.026, 0)) @ V(.60, .80, 0)), k=.004), k=.003)
        return d
    lo, hi = ((.12, 1.28, -.14), (.34, 1.58, .14))
    if sgn < 0:
        lo, hi = (-.34, 1.28, -.14), (-.12, 1.58, .14)
    if sgn == 0:
        lo = (-.34, 1.28, -.14)
    return fn, lo, hi


BOX = ((-.28, 1.06, -.24), (.28, 1.58, .24))


def armor_frontier():
    """Patchwork survival rig: padded hide vest, one salvaged chest plate, cartridge strap, a single big pauldron."""
    base = vest(.030, 1.105)

    def quilt(p):
        ribs = np.sqrt(np.abs(np.sin(p[:, 1] * 105)))
        stitch = np.exp(-((np.abs(p[:, 0]) - .105) / .0016) ** 2)
        return .0036 * ribs - .0018 * stitch + .0004 * noise(p, 70)

    def plate(p):
        m = poly_mask([(-.105, 1.255), (.030, 1.225), (.072, 1.300), (.055, 1.415), (-.080, 1.430), (-.122, 1.340)], mirror=False, r=.012)
        o = body(p) - .050
        d = both(np.maximum(o, -(o + .020)), m(p), k=.006)
        for i in range(3):
            d = cut(d, np.maximum(np.abs(p[:, 1] - 1.268 - i * .014 - p[:, 0] * .12) - .0026, np.maximum(-(o + .004), np.abs(p[:, 0] + .035) - .040)), k=.002)
        return d

    def rivets(p):
        d = None
        for x, y in ((-.098, 1.275), (.028, 1.243), (.060, 1.305), (.045, 1.402), (-.076, 1.415), (-.110, 1.345)):
            s = both(np.hypot(p[:, 0] - x, p[:, 1] - y) - .0062, np.maximum(body(p) - .0535, .03 - p[:, 2]), k=.003)
            d = s if d is None else np.minimum(d, s)
        return d
    strap = patch(body, line_mask((.135, 1.500), (-.185, 1.135), .021), .062, .013, .004)
    a, b = np.array([.135, 1.500]), np.array([-.185, 1.135])

    def cartridges(p):
        d = None
        for i in range(7):
            c = a + (b - a) * (.14 + i * .115)
            r = np.hypot((p[:, :2] - c) @ ((b - a) / np.linalg.norm(b - a)).astype(F32), body(p) - .067) - .0082
            n = np.array([-(b - a)[1], (b - a)[0]]) / np.linalg.norm(b - a)
            h = np.abs((p[:, :2] - c) @ n.astype(F32)) - .0265
            s = both(r, np.maximum(h, .02 - p[:, 2]), k=.003)
            d = s if d is None else np.minimum(d, s)
        return d

    def belt(p):
        o = tube_y(p, [(1.05, .196, .148, .138, 0), (1.25, .196, .148, .138, 0)], 2.3)
        d = both(np.maximum(o, -(o + .014)), np.abs(p[:, 1] - 1.140) - .026, k=.004)
        q = side(p)
        for x, f, an in ((.108, .136, 32), (.178, .060, 72), (.118, -.128, 142)):
            pk = union(box(q, (x, 1.128, f), (.030, .038, .021), (0, an, 0), r=.009), box(q, (x, 1.148, f), (.033, .019, .024), (0, an, 0), r=.007), k=.002)
            d = union(d, pk, k=.003)
        return d

    def roll(p):  # bedroll across the back, where the back-pack slot sits
        d = rod(p, (-.125, 1.345, -.172), (.125, 1.345, -.172), .040, .010)
        return d - .0022 * np.sin(np.arctan2(p[:, 1] - 1.345, p[:, 2] + .172) * 3 + np.linalg.norm(p[:, 1:] - V(1.345, -.172), axis=1) * 300)

    def roll_straps(p):
        q = side(p)
        d = rod(q, (.062, 1.345, -.172), (.080, 1.345, -.172), .0445, .003)
        return union(d, box(q, (.071, 1.345, -.140), (.009, .070, .012), r=.003), k=.004)

    def buckle(p):
        d = box(p, (0, 1.140, .158), (.030, .024, .008), r=.006)
        d = cut(d, box(p, (0, 1.140, .166), (.019, .014, .006), r=.003))
        q = side(p)
        return np.minimum(d, rod(q, (.071, 1.402, -.135), (.071, 1.402, -.152), .010))

    def cloth(p):
        o = body(p) - .040
        d = both(np.maximum(o, -(o + .012)), poly_mask([(.075, 1.110), (.165, 1.110), (.172, 1.260), (.090, 1.260)], mirror=False)(p), k=.004)
        return d
    left, lo, hi = pauldron(.112, 3, -1)

    def right_pad(p):
        o = egg(p, SHOULDER + V(-.010, -.026, 0), (.098, .090, .108))
        top = (p - SHOULDER - V(-.010, -.026, 0)) @ V(.50, .86, 0)
        return both(np.maximum(o, -(o + .015)), .028 - top, k=.006)
    return [
        P('Leather', base, *BOX, 7000, .0040, quilt, density=.9), P('Gunmetal', plate, (-.16, 1.20, .05), (.12, 1.46, .22), 2600),
        P('Brass', rivets, (-.13, 1.22, .05), (.09, 1.44, .22), 700, .0018, density=1.3),
        P('Crimson', strap, (-.24, 1.10, -.23), (.20, 1.54, .24), 3000, .0034), P('Brass', cartridges, (-.20, 1.13, .04), (.16, 1.50, .26), 2400, .0022, density=1.2),
        P('Crimson', cloth, (.05, 1.09, .04), (.20, 1.28, .22), 600, detail=lambda p: .0006 * noise(p, 90)),
        P('Leather', belt, (-.25, 1.07, -.20), (.25, 1.19, .20), 4200, .0034), P('Brass', buckle, (-.09, 1.10, -.16), (.09, 1.42, .18), 900, .0020, density=1.2),
        P('Crimson', roll, (-.14, 1.29, -.23), (.14, 1.40, -.11), 1800, .0032, lambda p: .0008 * noise(p, (30, 90, 90))),
        P('Leather', roll_straps, (-.10, 1.26, -.23), (.10, 1.43, -.10), 1100, .0028),
        P('Beskar', left, lo, hi, 4200), P('Leather', right_pad, (.10, 1.36, -.13), (.32, 1.56, .13), 1700, detail=quilt),
    ]


def armor_beskar():
    """Full harness of forged bands: a keeled breastplate over stacked waist lames, gorget and ridged pauldrons."""
    def lames(p):
        d = None
        for i in range(4):
            y = 1.128 + i * .046
            o = body(p) - .040 - .006 * smooth(y + .03, y - .02, p[:, 1])
            s = both(np.maximum(o, -(o + .011)), np.abs(p[:, 1] - y - .030 * np.abs(p[:, 0]) + .10 * np.clip(.06 - np.abs(p[:, 0]), 0, .06) * (p[:, 2] > 0)) - .029, k=.004)
            d = s if d is None else np.minimum(d, s)
        return d

    def keel(p):
        """Ridge down the middle, like a ship's bow."""
        return .016 * np.exp(-np.abs(p[:, 0]) / .030) * smooth(0, .06, p[:, 2])

    def outer(p):
        return body(p) - .054 - keel(p)

    def breast(p):
        o = outer(p)
        d = np.maximum(o, -(o + .018 + keel(p)))
        m = poly_mask([(-.02, 1.262), (.055, 1.285), (.148, 1.318), (.156, 1.380), (.112, 1.462), (-.02, 1.462)], r=.012)
        d = both(d, m(p), k=.006)
        d = cut(d, egg(p, (0, 1.515, .10), (.088, .078, .16)), k=.006)
        edge = np.abs(m(p) + .016) - .0022
        return cut(d, np.maximum(edge, -(o + .0035)), k=.002)

    def back(p):
        o = body(p) - .066
        m = poly_mask([(-.02, 1.270), (.140, 1.295), (.150, 1.400), (.110, 1.485), (-.02, 1.485)], front=False, r=.014)
        d = both(np.maximum(o, -(o + .032)), m(p), k=.006)
        return union(d, box(p, (0, 1.348, -.180), (.052, .060, .016), r=.008), k=.004)

    def inlay(p):
        """Blue enamel chevrons either side of the keel."""
        q = side(p)
        d = None
        for i in range(3):
            y = 1.322 + i * .030
            s = both(np.abs(q[:, 1] - y - (q[:, 0] - .02) * .62) - .0065, np.abs(q[:, 0] - .058 - i * .004) - .034 - i * .002, k=.003)
            d = s if d is None else np.minimum(d, s)
        o = outer(p)
        return both(np.maximum(np.abs(o - .0008) - .0030, d), .04 - p[:, 2], k=.001)

    def gorget(p):
        o = tube_y(p, [(1.455, .150, .128, .128, -.010), (1.490, .112, .102, .110, -.014), (1.525, .096, .090, .102, -.016), (1.550, .098, .092, .106, -.018)], 2.1)
        d = both(np.maximum(o, -(o + .012)), np.maximum(1.462 - p[:, 1], p[:, 1] - 1.545 + .30 * np.clip(p[:, 2], 0, .12)), k=.004)
        rim = np.hypot(o + .004, p[:, 1] - 1.540 + .30 * np.clip(p[:, 2], 0, .12)) - .0072
        return union(d, rim, k=.003)

    def padding(p):
        return vest(.028, 1.100, 1.500, .012)(p)

    def straps(p):
        q = side(p)
        o = body(p) - .050
        d = both(np.maximum(o, -(o + .010)), np.maximum(np.abs(q[:, 1] - 1.350) - .012, np.abs(q[:, 2]) - .10), k=.003)
        return np.maximum(d, .10 - q[:, 0])

    def studs(p):
        q = side(p)
        d = None
        for i in range(4):
            y = 1.128 + i * .046
            c = np.hypot(q[:, 1] - y - .0045, q[:, 0] - .150) - .0062
            s = both(c, np.maximum(np.abs(body(p) - .046) - .006, .02 - p[:, 2]), k=.002)
            d = s if d is None else np.minimum(d, s)
        o = outer(p)
        gem_ring = cut(rod(p, (0, 1.418, .13), (0, 1.418, .30), .0170, .002), rod(p, (0, 1.418, .1), (0, 1.418, .32), .0110, .001))
        return np.minimum(d, np.maximum(gem_ring, np.abs(o - .001) - .006))

    def gem(p):
        return np.maximum(np.hypot(p[:, 0], p[:, 1] - 1.418) - .0112, np.maximum(np.abs(outer(p) - .001) - .004, .05 - p[:, 2]))
    pl, lo, hi = pauldron(.116, 3, 0, crest=True)
    return [
        P('Leather', padding, *BOX, 4600, .0042, lambda p: .0026 * np.sqrt(np.abs(np.sin(p[:, 1] * 150))), density=.7),
        P('Beskar', lames, *BOX, 6000, .0034), P('Beskar', breast, (-.20, 1.23, .02), (.20, 1.50, .25), 4400, .0030, density=1.2),
        P('Beskar', back, (-.20, 1.24, -.22), (.20, 1.52, -.01), 2600), P('Enamel', inlay, (-.12, 1.28, .10), (.12, 1.46, .25), 1800, .0022, density=1.2),
        P('Gunmetal', gorget, (-.17, 1.44, -.16), (.17, 1.57, .14), 2600, .0030), P('Leather', straps, (-.28, 1.32, -.12), (.28, 1.38, .12), 900),
        P('Brass', studs, (-.17, 1.11, .02), (.17, 1.45, .25), 1700, .0020, density=1.2), P('Glow', gem, (-.02, 1.39, .10), (.02, 1.44, .25), 300, .0018),
        P('Beskar', pl, lo, hi, 8400, .0034, density=1.1),
    ]


# ------------------------------------------------------------ helmets

def helm(p, g=0.0):
    """Closed shell clear of every hero's nose, ears and chin."""
    d = egg(p, (0, 1.718, -.008), (.106 + g, .118 + g, .128 + g))
    low = tube_y(p, [(1.520, .080 + g, .094 + g, .096 + g, -.004), (1.575, .089 + g, .110 + g, .102 + g, 0), (1.640, .099 + g, .121 + g, .112 + g, 0), (1.715, .105 + g, .127 + g, .124 + g, -.004)], 2.15)
    return union(d, low, k=.03)


HB = ((-.17, 1.49, -.17), (.17, 1.88, .20))


def shell_of(p, g, t=.012):
    d = helm(p, g)
    return np.maximum(d, -(d + t))


def helmet_scout():
    """Desert scout's helmet: round shell, wide goggle visor, breather mask with twin filters, padded neck roll."""
    def goggle_mask(p):
        q = side(p)
        x, y = q[:, 0], q[:, 1]
        h = .031 + .006 * smooth(.02, .06, x) - .016 * smooth(.075, .11, x)
        return np.maximum(np.abs(y - 1.684 - .012 * smooth(.02, .09, x)) - h, .012 - p[:, 2])

    def dome(p):
        d = shell_of(p, 0)
        x, y, f = p.T
        d = both(d, np.interp(f, [-.13, -.04, .02, .06, .13], [1.572, 1.590, 1.640, 1.716, 1.724]).astype(F32) - y, k=.005)
        # Short peak over the eyes
        pk = egg(p, (0, 1.724, .100), (.104, .013, .058), (12, 0, 0))
        d = union(d, both(pk, .06 - f, k=.004), k=.007)
        o = helm(p)
        d = cut(d, np.maximum(np.abs(np.abs(x) - .034) - .0018, np.maximum(-(o + .003), 1.735 - y)), k=.002)
        return d

    def stripe(p):
        o = helm(p)
        return both(np.maximum(np.abs(o - .0015) - .004, np.abs(p[:, 0]) - .020), np.maximum(1.752 - p[:, 1], -.2 - p[:, 2]), k=.002)

    def frame(p):
        o = helm(p, .006)
        g = goggle_mask(p)
        d = both(np.maximum(o, -(o + .024)), np.maximum(g - .010, -g + .001), k=.004)
        return d

    def visor(p):
        o = helm(p, .001)
        return np.maximum(np.maximum(o, -(o + .012)), goggle_mask(p) - .003)

    def mask(p):
        x, y, f = p.T
        q = side(p)
        d = shell_of(p, .001)
        d = both(d, np.maximum(y - 1.650 - .015 * smooth(.03, .09, np.abs(x)), 1.530 - y), k=.005)
        d = both(d, .010 - f, k=.005)
        snout = box(p, (0, 1.600, .118), (.034, .034, .022), (-8, 0, 0), r=.012)
        d = union(d, snout, k=.012)
        for i in range(4):
            d = cut(d, box(p, (0, 1.582 + i * .0125, .142), (.021, .0030, .010), (-8, 0, 0), r=.001), k=.001)
        return union(d, cone(q, (.050, 1.592, .092), (.066, 1.578, .108), .021, .021), k=.008)

    def filters(p):
        q = side(p)
        a, b = V(.058, 1.584, .102), V(.079, 1.565, .124)
        d = rod(q, a, b, .0245, .004)
        n = (b - a) / np.linalg.norm(b - a)
        t = (q - a) @ n
        r = np.linalg.norm(q - a - t[:, None] * n, axis=1)
        d = cut(d, np.maximum(np.abs(np.abs(t - .018) - .006) - .0016, .0215 - r), k=.001)
        return cut(d, np.maximum(np.abs(r - .012) - .0022, .030 - t), k=.001)

    def pods(p):
        q = side(p)
        d = rod(q, (.092, 1.668, -.012), (.121, 1.668, -.012), .034, .006)
        d = cut(d, rod(q, (.116, 1.668, -.012), (.13, 1.668, -.012), .0225, .003))
        d = union(d, rod(q, (.10, 1.668, -.012), (.1195, 1.668, -.012), .013, .003))
        return union(d, box(q, (.106, 1.730, -.012), (.0105, .044, .013), (0, 0, 7), r=.005), k=.006)

    def antenna(p):
        return np.minimum(cone(p, (-.112, 1.70, -.030), (-.118, 1.865, -.052), .0042, .0022), ball(p, (-.118, 1.865, -.052), .0055))

    def neck(p):
        a = np.linspace(0, 2 * np.pi, 25)
        pts = np.stack([np.sin(a) * .088, 1.548 + .010 * np.cos(a), np.cos(a) * .096 - .008], 1)
        d = path(p, pts, np.full(25, .0185), k=.003)
        return both(d, p[:, 2] - .045, k=.01)
    lamp = lambda p: np.minimum(box(p, (.071, 1.7245, .1265), (.013, .006, .006), (0, 38, 0), r=.002), rod(side(p), (.118, 1.668, -.012), (.1205, 1.668, -.012), .0065, .001))
    return [
        P('Gunmetal', dome, *HB, 5600, .0030, lambda p: .0003 * noise(p, 60), density=1.1), P('Crimson', stripe, *HB, 900, .0026),
        P('Leather', frame, (-.15, 1.62, -.01), (.15, 1.75, .16), 2200, .0024, density=1.2), P('Visor', visor, (-.14, 1.63, 0), (.14, 1.74, .15), 900, .0026),
        P('Gunmetal', mask, (-.12, 1.51, -.01), (.12, 1.68, .17), 3600, .0024, density=1.2), P('Brass', filters, (-.12, 1.53, .06), (.12, 1.62, .16), 2000, .0019, density=1.3),
        P('Beskar', pods, (-.14, 1.62, -.06), (.14, 1.79, .04), 2200, .0024, density=1.1), P('Brass', antenna, (-.13, 1.69, -.07), (-.10, 1.88, -.01), 260, .0019),
        P('Leather', neck, (-.13, 1.50, -.13), (.13, 1.60, .07), 1300, .0030, lambda p: -.0020 * smooth(.5, .9, np.sin(np.arctan2(p[:, 0], p[:, 2]) * 22))),
        P('Glow', lamp, (-.13, 1.65, -.03), (.13, 1.74, .15), 300, .0017),
    ]


def helmet_beskar():
    """Smooth forged helm: domed skull with a raised crest band, brow rim, T-shaped visor, scooped cheeks, ear housings."""
    RIM = 1.718

    def dome(p, g=0.0):
        return egg(p, (0, RIM - .004, -.004), (.115 + g, .132 + g, .140 + g))

    def flat(p):
        """The face below the rim, before the cheeks are scooped."""
        return tube_y(p, [(1.500, .089, .122, .102, -.004), (1.560, .098, .132, .111, -.004), (1.640, .107, .140, .124, -.004), (1.720, .111, .141, .130, -.004)], 2.25)

    def round_(p):  # distance round the head from the middle of the face
        return np.arctan2(np.abs(p[:, 0]), p[:, 2]) * .118

    def face_(p):
        """Each cheek is hollowed behind a long curved edge that sweeps from the temple to the chin."""
        e = 1 - np.sqrt(((round_(p) - .142) / .104) ** 2 + ((p[:, 1] - 1.512) / .160) ** 2)
        front = smooth(.138, .108, round_(p))
        crease = np.abs(round_(p) - .098 + (p[:, 1] - 1.62) * .16)
        hollow = .0125 * smooth(-.025, .05, e) * smooth(.46, .10, e) + .0016 * smooth(.010, 0, crease) * smooth(.30, .45, e)
        return flat(p) + hollow * front

    def tee(p):
        x, y = np.abs(p[:, 0]), p[:, 1]
        low = mix(1.676, 1.693, smooth(.024, .105, x))
        slot = np.maximum(np.maximum(low - y, y - 1.7075), x - .101)
        stem = np.maximum(x - np.interp(y, [1.52, 1.60, 1.68], [.0245, .0205, .0225]).astype(F32), y - 1.700)
        return np.maximum(union(slot, stem, k=.004), .02 - p[:, 2])

    def bottom(p):
        """Lower edge: longest at the front of the cheeks, higher at the back."""
        return np.interp(p[:, 2], [-.13, -.03, .03, .09, .13], [1.572, 1.560, 1.548, 1.532, 1.526]).astype(F32) - p[:, 1]

    def skull(p):
        o = dome(p)
        return both(np.maximum(o, -(o + .012)), RIM - .004 - p[:, 1], k=.002)

    def crest(p):
        """Three-step band from the brow over the top to the nape."""
        x, y, f = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        w = np.interp(f, [-.13, 0, .13], [.015, .0175, .0200]).astype(F32)
        end = np.where(f > 0, RIM - .016 + 1.0 * np.maximum(x - .009, 0), RIM - .004) - y
        wide = np.maximum(np.maximum(dome(p, .0050), -dome(p, -.006)), np.maximum(x - w, end))
        slim = np.maximum(np.maximum(dome(p, .0085), -dome(p, -.006)), np.maximum(x - w * .55, end + .004))
        return union(wide, slim, k=.0025) - .0006

    def rim(p):
        o = dome(p, .0050)
        return both(np.maximum(o, -(o + .016)), np.abs(p[:, 1] - RIM + .001) - .0098, k=.003)

    def cheeks(p):
        o = face_(p)
        d = both(np.maximum(o, -(flat(p) + .0200)), np.maximum(bottom(p), p[:, 1] - RIM), k=.003)
        d = cut(d, tee(p), k=.0025)
        # Seams beside the back plate
        seam = np.maximum(np.abs(np.abs(p[:, 0]) - .058) - .0016, np.maximum(p[:, 2], -(o + .004)))
        return cut(d, seam, k=.0015)

    def visor(p):
        o = flat(p) + .0065
        return np.maximum(np.maximum(o, -(o + .008)), np.maximum(tee(p) - .006, 1.538 - p[:, 1]))

    def ears(p):
        q = side(p)
        cap_ = union(rod(q, (.100, 1.716, -.012), (.1225, 1.716, -.012), .0215, .003), box(q, (.111, 1.690, -.012), (.0115, .026, .0215), r=.003), k=.001)
        cap_ = cut(cap_, union(rod(q, (.119, 1.714, -.012), (.135, 1.714, -.012), .0125, .002), box(q, (.127, 1.692, -.012), (.008, .022, .0125), r=.002), k=.001), k=.002)
        low = box(q, (.1085, 1.640, -.014), (.0120, .030, .0260), r=.003)
        low = cut(low, box(q, (.1215, 1.664, .004), (.005, .006, .010), r=.001), k=.001)
        strip = box(q, (.1010, 1.590, -.014), (.0100, .034, .0200), r=.003)
        return union(np.minimum(cap_, low), strip, k=.001)

    lining = lambda p: both(np.maximum(flat(p) + .021, -(flat(p) + .028)), np.maximum(np.maximum(1.575 - p[:, 1], p[:, 1] - 1.70), p[:, 2] - .05), k=.004)
    return [
        P('Beskar', skull, *HB, 2600, .0028, lambda p: .0002 * noise(p, 60), density=1.1), P('Beskar', crest, (-.03, 1.68, -.16), (.03, 1.88, .16), 4000, .0014, density=1.3),
        P('Beskar', rim, *HB, 1700, .0022, density=1.2), P('Beskar', cheeks, *HB, 14000, .0022, lambda p: .0002 * noise(p, 60), density=1.4),
        P('Visor', visor, (-.14, 1.52, 0), (.14, 1.73, .16), 1000, .0022), P('Beskar', ears, (-.15, 1.53, -.06), (.15, 1.76, .03), 2200, .0018, density=1.3),
        P('Leather', lining, *HB, 900, .0034, density=.5),
    ]


# file name -> (parts, mesh name, socket origin, socket scale) as in hero_controller._attach_modular_*_3d
GEAR = {
    'armor_frontier': (armor_frontier, 'ArmorFrontier', (0, 1.287, 0), .76), 'armor_beskar': (armor_beskar, 'ArmorBeskar', (0, 1.287, 0), .76),
    'helmet_scout': (helmet_scout, 'HelmetScout', (0, 1.696, 0), .84), 'helmet_mando': (helmet_beskar, 'HelmetMando', (0, 1.696, 0), .84),
}


def build_one(name, size, rigid):
    parts, mesh, origin, scale = GEAR[name]
    rigid(os.path.join(OUT, name + '.glb'), mesh, parts(), MATS, size // 2, origin, scale)
