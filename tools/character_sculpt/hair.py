"""Hair: each hero's own cut, and the shared styles the hero creator offers (written as separate small GLBs)."""
import numpy as np
from anatomy import HEAD, cranium, hair_paint, side
from sculpt import (F32, Part, V, ball, both, box, cone, curve, cut, egg, metal_paint, mix, noise, paint, path, ridges, rod, shell,
                    smooth, tube_y, union)

LO, HI = (-.17, 1.52, -.21), (.17, 1.90, .16)


def hairline(p, front=1.757, temple=1.738, burn=1.672, nape=1.592):
    """Height below which there is no hair, by how far forward the point is."""
    f = p[:, 2]
    return np.interp(f, [-.10, -.045, -.022, .010, .036, .057, .071, .082, .095], [nape, nape + .022, 1.640, burn, burn + .004, 1.712, temple - .006, front - .012, front - .009]).astype(F32)


def cap(p, grow=.012, crown=0.0, **line):
    d = cranium(p, grow)
    if crown:
        d = union(d, egg(p, (0, 1.765, -.012), (.070, .050 + crown, .085)), k=.03)
    return both(d, hairline(p, **line) - p[:, 1] + .003 * np.sin(p[:, 0] * 260), k=.010)


def strands(scale=(150, 9, 150), depth=.0016):
    def fn(p):
        q = p + noise(p, 13)[:, None] * .018
        return depth * (noise(q, scale) * .5 + noise(q + 9, np.array(scale) * 2.1) * .28)
    return fn


def lock(p, pts, r0, r1=.002, flat=.55, up=(0, 0, 1), n=9, mirror=False):
    q = side(p) if mirror else p
    c = curve(pts, n)
    t = np.linspace(0, 1, n)
    r = mix(r0, r1, t ** 1.5) * (1 + .12 * np.sin(t * np.pi))
    return path(q, c, r, flat=flat, up=up, k=.002)


def part(field, mat='HairUmber', tris=5200, lo=LO, hi=HI, w=HEAD, detail=None, pt=None, density=1.6, cell=.0026):
    return Part(mat, field, lo, hi, w, cell, tris, detail=detail if detail else strands(), paint=pt or hair_paint(), density=density)


# ------------------------------------------------------------ each hero's own cut

def long_tail(p):
    """Swept back and half tied, falling between the shoulder blades."""
    d = cap(p, .012, .004, front=1.760, nape=1.60)
    for i, x in enumerate(np.linspace(-.062, .062, 8)):
        d = union(d, lock(p, [(x * .72, 1.768 - abs(x) * .22, .080 - abs(x) * .45), (x * 1.02, 1.812 - abs(x) * .3, .030), (x * .85, 1.798, -.055), (x * .3, 1.752, -.104)],
                          .0150, .009, .6, (0, 1, .2)), k=.008)
    d = union(d, ball(p, (0, 1.744, -.114), .021), k=.012)
    for x, l, b in ((0, .215, .0), (.026, .19, .006), (-.026, .19, .006), (.046, .165, .016), (-.046, .165, .016)):
        d = union(d, lock(p, [(x * .5, 1.745, -.114), (x, 1.69, -.122 + b), (x * 1.12, 1.62, -.108 + b), (x * 1.0, 1.735 - l, -.112 + b)], .022, .006, .6, (0, 0, 1)), k=.012)
    return d


def braid(p):
    """Side-swept fringe and one thick braid over the back."""
    d = cap(p, .012, .004, front=1.756, nape=1.600)
    for i, (x0, x1, y1) in enumerate(((.050, -.030, 1.752), (.046, -.052, 1.735), (.040, -.068, 1.716))):
        d = union(d, lock(p, [(x0, 1.788, .040), (.012 - i * .012, 1.795 - i * .004, .072), (x1, y1 + .02, .078 - i * .012), (x1 - .012, y1 - .012, .062 - i * .016)],
                          .0165, .005, .55, (0, .4, 1)), k=.007)
    for x in (-.05, -.02, .02, .05):
        d = union(d, lock(p, [(x, 1.795, .035), (x * 1.2, 1.808, -.02), (x * .9, 1.765, -.085), (0, 1.69, -.108)], .016, .009, .6, (0, 1, 0)), k=.008)
    d = union(d, lock(p, [(.066, 1.735, .050), (.078, 1.70, .040), (.074, 1.655, .038), (.066, 1.618, .042)], .008, .0015, .6, (1, 0, 0)), k=.004)
    # Braid: two strands of beads leaning in turn
    for i in range(9):
        t = i / 8
        y, f = 1.678 - t * .20, -.108 - .028 * np.sin(t * 2.6) + t * .010
        s = 1 - t * .42
        for sx in (1, -1):
            d = union(d, egg(p, (sx * .0115 * s, y + (.006 if sx > 0 else -.006), f), (.0165 * s, .0165 * s, .0150 * s), (0, 0, -sx * 38)), k=.004)
    return union(d, lock(p, [(0, 1.478, -.094), (0, 1.455, -.090), (0, 1.430, -.086)], .012, .002, .7), k=.004)


def braid_tie(p):
    return union(rod(p, (0, 1.488, -.099), (0, 1.474, -.094), .0125), rod(p, (0, 1.690, -.110), (0, 1.677, -.116), .021))


def cropped(p):
    """Short sides, textured top pushed forward."""
    d = cap(p, .0065, front=1.754, nape=1.605)
    r = np.random.default_rng(4)
    for i in range(26):
        x, f = r.uniform(-.058, .058), r.uniform(-.070, .056)
        y = 1.800 - (x / .078) ** 2 * .040 - (f / .1) ** 2 * .030
        d = union(d, lock(p, [(x, y - .004, f - .012), (x * 1.02 + r.uniform(-.006, .006), y + .015, f + .006), (x + r.uniform(-.01, .01), y + .010, f + .034)], .0125, .003, .6, (0, 1, 0), 5), k=.007)
    return d


def shaggy(p):
    """Thick, tousled curls."""
    d = cap(p, .014, .006, front=1.762, nape=1.598)
    r = np.random.default_rng(11)
    for i in range(46):
        a, e = r.uniform(0, 2 * np.pi), r.uniform(.05, 1.45)
        n = np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)])
        c = np.array([0, 1.722, -.012]) + n * np.array([.082, .092, .103])
        if c[1] < hairline(np.array([c], F32))[0] + .004:
            continue
        t = np.cross(n, r.normal(size=3))
        t /= np.linalg.norm(t)
        b = np.cross(n, t)
        s = r.uniform(.012, .019)
        ang = np.linspace(0, 4.4, 6)
        pts = [c + n * .003 + (t * np.cos(x) + b * np.sin(x)) * s * .8 + n * .004 * k for k, x in enumerate(ang)]
        d = union(d, path(p, pts, np.linspace(.0088, .0040, 6), k=.002), k=.005)
    return d


def swept(p):
    """Pilot's quiff: short sides, tall swept top."""
    d = cap(p, .0070, front=1.756, nape=1.606)
    d = union(d, egg(p, (0, 1.785, -.020), (.060, .040, .078)), k=.02)
    for i, x in enumerate(np.linspace(-.054, .054, 9)):
        h = 1 - (x / .085) ** 2
        lean = .010 * np.sin(i * 2.4)
        d = union(d, lock(p, [(x * .95, 1.765, .068 - abs(x) * .3), (x + .004, 1.792 + .022 * h, .074 - abs(x) * .3 + lean), (x * 1.05 + .012, 1.812 + .030 * h, .040 + lean), (x * 1.05 + .018, 1.806 + .020 * h, -.010 + lean)],
                          .0165, .004, .62, (0, 1, .5)), k=.006)
    for i, x in enumerate(np.linspace(-.050, .050, 7)):
        d = union(d, lock(p, [(x, 1.800, .010), (x * 1.05, 1.820, -.020), (x * 1.1 + .004, 1.798, -.062), (x * 1.0 + .003, 1.750, -.098)], .0155, .004, .62, (0, 1, 0)), k=.006)
    return d


def elder(p):
    """Neat, combed back, a little longer at the neck."""
    d = cap(p, .0105, front=1.768, temple=1.744, nape=1.585)
    for x in np.linspace(-.062, .062, 9):
        d = union(d, lock(p, [(x * .85, 1.772 - abs(x) * .3, .074 - abs(x) * .5), (x, 1.808 - abs(x) * .32, .030), (x * 1.04, 1.792 - abs(x) * .2, -.060), (x * .95, 1.700, -.102), (x * .8, 1.610 + .01 * np.sin(x * 90), -.086)],
                          .0140, .005, .55, (0, 1, -.3), 11), k=.007)
    return d


def topknot(p):
    """Shaved sides, long hair drawn up into a knot."""
    d = cap(p, .0045, front=1.770, temple=1.752, burn=1.690, nape=1.612)
    d = union(d, egg(p, (0, 1.785, -.040), (.052, .046, .058)), k=.02)
    for x in np.linspace(-.050, .050, 8):
        d = union(d, lock(p, [(x, 1.770 - abs(x) * .2, .082 - abs(x) * .5), (x * 1.05, 1.808 - abs(x) * .3, .040), (x * .55, 1.826 - abs(x) * .2, -.012), (0, 1.836, -.036)], .0145, .010, .6, (0, 1, 0)), k=.006)
        d = union(d, lock(p, [(x * 1.1, 1.690, -.092), (x * 1.1, 1.745, -.098), (x * .8, 1.790, -.070), (0, 1.826, -.044)], .0130, .010, .6, (0, 0, 1)), k=.006)
    for i in range(3):
        a = np.linspace(0, 2 * np.pi, 13)
        w = .021 - i * .004
        d = union(d, path(p, np.stack([np.sin(a) * w, 1.848 + i * .013 + .004 * np.sin(a + i * 2), -.042 + np.cos(a) * w], 1), np.full(13, .0125 - i * .001), k=.003), k=.004)
    return d


BURN = ((.0730, 1.678, .014), (.0625, 1.652, .014), (.0555, 1.627, .016))  # sideburns, so a beard grows out of the hair instead of ending on the cheek


def braided_beard():
    """Close along the jaw, gathered into one braid under the chin."""
    def fn(p):
        q = side(p)
        d = path(q, [*BURN, (.0465, 1.606, .020), (.018, 1.581, .064), (0, 1.574, .071)], [.0075, .0130, .0185, .0230, .0240, .0260], k=.01)
        d = union(d, lock(p, [(0, 1.6305, .1015), (.012, 1.6305, .1000), (.031, 1.6200, .0870), (.038, 1.5900, .0790), (.037, 1.5550, .0830)], .0062, .0030, .85, (0, 0, 1), mirror=True), k=.008)
        for i in range(6):
            s = 1 - i * .09
            for sx in (1, -1):
                d = union(d, egg(p, (sx * .0085 * s, 1.556 - i * .0165 + (.004 if sx > 0 else -.004), .083 + i * .0060), (.0125 * s, .0125 * s, .0115 * s), (0, 0, -sx * 38)), k=.004)
        d = cut(d, egg(p, (0, 1.6155, .104), (.0285, .0088, .030)), k=.004)
        return np.maximum(d, p[:, 1] - np.interp(p[:, 2], [0, .03, .06, .085, .1], [1.70, 1.648, 1.632, 1.636, 1.637]))
    return Part('HairBrows', fn, (-.09, 1.44, -.03), (.09, 1.70, .14), HEAD, .0019, 3000, detail=strands((170, 26, 170), .0013), paint=hair_paint((170, 30, 170)), density=1.7)


def beard_rings(p):
    d = rod(p, (0, 1.476, .1130), (0, 1.464, .1165), .0105)
    d = np.minimum(d, rod(p, (0, 1.531, .0915), (0, 1.522, .0950), .0165))
    return np.minimum(d, rod(p, (0, 1.832, -.041), (0, 1.842, -.042), .0255))


def beard(kind):
    """goatee | full | trimmed; grows out of the jaw, clear of the lips."""
    def fn(p):
        q = side(p)
        x, y, f = q.T
        jl = path(q, [*BURN, (.0455, 1.604, .020), (.017, 1.579, .064), (0, 1.573, .070)], {'full': [.0075, .0140, .0205, .026, .029, .031], 'trimmed': [.0075, .0135, .0190, .0245, .0240, .0245], 'goatee': [.001, .001, .001, .001, .0160, .0210]}[kind], k=.01)
        mous = lock(p, [(0, 1.6300, .1010), (.012, 1.6300, .0995), (.029, 1.6215, .0870), (.028, 1.6040, .0640) if kind == 'goatee' else (.031, 1.5980, .0760)], *{'full': (.0062, .0050), 'trimmed': (.0050, .0040), 'goatee': (.0034, .0022)}[kind], .8, (0, 0, 1), mirror=True)
        d = union(jl, mous, k=.010)
        if kind == 'full':
            d = union(d, egg(p, (0, 1.560, .068), (.034, .034, .026)), k=.02)
            d = union(d, egg(q, (.043, 1.615, .036), (.020, .030, .030)), k=.02)
        mouth = egg(p, (0, 1.6155, .104), (.0285, .0088, .030))
        d = cut(d, mouth, k=.004)
        return np.maximum(d, y - np.interp(f, [0, .03, .06, .085, .1], [1.70, 1.648, 1.632, 1.636, 1.637]))
    return Part('HairBrows', fn, (-.09, 1.515, -.03), (.09, 1.70, .13), HEAD, .0019, 1800, detail=strands((170, 26, 170), .0013), paint=hair_paint((170, 30, 170)), density=1.7)


# ------------------------------------------------------------ styles offered in the hero creator

def style_ponytail():
    def f(p):
        d = cap(p, .0105, .002, front=1.760, nape=1.606)
        for x in np.linspace(-.066, .066, 10):
            d = union(d, lock(p, [(x * .8, 1.768 - abs(x) * .34, .080 - abs(x) * .55), (x * 1.08, 1.806 - abs(x) * .42, .024), (x * .9, 1.812 - abs(x) * .2, -.050), (0, 1.798, -.098)], .0140, .010, .55, (0, 1, 0)), k=.007)
            d = union(d, lock(p, [(x * 1.1, 1.640, -.070), (x * 1.12, 1.69, -.090), (x * .6, 1.75, -.108), (0, 1.795, -.104)], .012, .010, .55, (0, 0, 1)), k=.007)
        for i in range(7):
            a = i / 7 * 2 * np.pi
            ox, of = np.cos(a) * .017, np.sin(a) * .015
            d = union(d, lock(p, [(ox * .6, 1.806, -.116 + of * .5), (ox * 1.3, 1.822, -.150 + of), (ox * 1.5, 1.775, -.182 + of), (ox * 1.2, 1.69, -.178 + of), (ox * .7 + .008 * np.sin(i), 1.565 + .012 * np.cos(i * 2), -.158 + of)], .0165, .003, .75, (0, 0, 1), 11), k=.006)
        return d
    return [part(f, lo=(-.12, 1.53, -.225), hi=(.12, 1.86, .12)),
            Part('Accent', lambda p: union(rod(p, (0, 1.793, -.104), (0, 1.818, -.130), .0215), *[rod(p, (0, 1.796 + i * .008, -.107 - i * .0086), (0, 1.800 + i * .008, -.111 - i * .0086), .0235) for i in range(3)], k=.002),
                 (-.04, 1.76, -.16), (.04, 1.85, -.08), HEAD, .0018, 900, paint=paint(edge=.2), density=1.4)]


def style_crest():
    def f(p):
        d = cap(p, .0045, front=1.752, nape=1.612)
        d = union(d, path(p, curve([(0, 1.785, .062), (0, 1.812, .015), (0, 1.803, -.045), (0, 1.755, -.092), (0, 1.690, -.108)], 9), np.linspace(.034, .020, 9), k=.004), k=.02)
        for i, x in enumerate(np.linspace(-.036, .036, 7)):
            h = 1 - (x / .055) ** 2 * .7
            wob = .006 * np.sin(i * 2.1)
            d = union(d, lock(p, [(x * .9, 1.768, .078), (x * .8, 1.812 + .026 * h, .072 + wob), (x * .8, 1.838 + .026 * h, .018), (x * .8, 1.826 + .018 * h, -.052 + wob), (x * .9, 1.776 + .006 * h, -.112 - .010 * h)], .0175, .005, .72, (1, 0, 0), 11), k=.007)
        for i, x in enumerate(np.linspace(-.026, .026, 5)):
            d = union(d, lock(p, [(x, 1.80, -.05), (x, 1.775, -.10), (x * .9, 1.715, -.122), (x * .7, 1.640 - .006 * (i % 2), -.108)], .0155, .003, .7, (0, 0, 1)), k=.006)
        return d
    return [part(f, lo=(-.11, 1.58, -.15), hi=(.11, 1.885, .12))]


def _cloth(p):
    q = p + noise(p, 9)[:, None] * .02
    return .0018 * ridges(q, (12, 26, 12), .4) + .0006 * noise(p, 60)


def style_hood():
    """Deep travelling hood with a folded rim, resting on a loose collar."""
    def hood(p):
        x, y, f = p.T
        out = union(egg(p, (0, 1.722, -.020), (.112, .122, .132)), egg(p, (0, 1.640, -.034), (.108, .115, .112)),
                    egg(p, (0, 1.760, -.105), (.045, .050, .060), (38, 0, 0)), k=.05)
        out = union(out, tube_y(p, [(1.500, .128, .100, .118, -.012), (1.56, .104, .084, .104, -.016), (1.62, .100, .080, .104, -.018)]), k=.03)
        out = out - .0035 * np.sin(np.arctan2(x, -f - .02) * 7 + y * 26) * smooth(1.80, 1.60, y)
        d = np.maximum(out, -(out + .011))
        opening = np.maximum(egg(p, (0, 1.676, .115), (.079, .118, .115)), 1.548 - y)
        d = cut(d, opening, k=.006)
        rim = np.hypot(egg(p, (0, 1.676, .115), (.079, .118, .115)), out + .004) - .0085
        return union(d, np.maximum(rim, 1.553 - y), k=.004)

    def fringe(p):
        d = cap(p, .006, front=1.752, nape=1.62)
        for x0, x1 in ((.02, .052), (-.004, .030), (-.03, -.050), (-.012, -.028)):
            d = union(d, lock(p, [(x0, 1.780, .064), (x0 * .6 + x1 * .4, 1.774, .084), (x1, 1.752, .092 - abs(x1) * .3), (x1 * 1.15, 1.728, .086 - abs(x1) * .5)], .0105, .002, .6, (0, .3, 1)), k=.005)
        return both(d, p[:, 1] - 1.786, k=.006)

    def pin(p):
        d = rod(p, (0, 1.520, .082), (0, 1.522, .102), .015)
        return cut(d, rod(p, (0, 1.522, .099), (0, 1.522, .11), .010))
    return [Part('Accent', hood, (-.17, 1.485, -.20), (.17, 1.875, .13), HEAD, .0030, 5200, detail=_cloth, paint=paint(stroke=.06, edge=.12, cavity=.34), density=1.0),
            part(fringe, tris=2200, lo=(-.10, 1.60, -.12), hi=(.10, 1.82, .11)),
            Part('Brass', pin, (-.03, 1.49, .07), (.03, 1.55, .115), HEAD, .0014, 500, paint=metal_paint(), density=1.8)]


def style_lekku():
    """Two heavy head-tails in the hero's own skin tone, held by a leather headband."""
    def tails(p):
        d = union(cranium(p, .0075), egg(p, (0, 1.745, -.045), (.082, .068, .075)), k=.03)
        d = both(d, hairline(p, front=1.765, temple=1.745, burn=1.70, nape=1.60) - p[:, 1], k=.010)
        q = side(p)
        d = union(d, lock(p, [(.040, 1.772, -.060), (.066, 1.752, -.108), (.080, 1.680, -.142), (.088, 1.580, -.150), (.090, 1.470, -.158), (.082, 1.375, -.150), (.074, 1.300, -.132)], .043, .008, .86, (0, 0, 1), 15, True), k=.03)
        d = union(d, egg(q, (.082, 1.690, -.018), (.014, .030, .022)), k=.014)
        return d

    def skin_marks(p, n, c):
        q = side(p)
        t = np.clip((1.76 - q[:, 1]) / .46, 0, 1)
        m = smooth(.35, .75, np.sin(q[:, 1] * 120 + noise(p, 20) * 1.1)) * smooth(.16, .35, t) * smooth(-.10, -.135, q[:, 2])
        return c * (1 - .17 * m[:, None])

    def band(p):
        b = cranium(p, .0145)
        yy = p[:, 1] - 1.752 - p[:, 2] * .10
        return both(np.maximum(b, -(b + .008)), np.abs(yy) - .011, k=.003)

    def studs(p):
        q = side(p)
        d = None
        for a in np.radians([0, 32, 64, 96]):
            c = V(np.sin(a) * .0925, 1.752 + np.cos(a) * .0105, np.cos(a) * .113 - .010)
            s = egg(q, c, (.0068, .0068, .0068)) if a else box(q, c, (.013, .012, .005), (0, 0, 45), r=.003)
            d = s if d is None else np.minimum(d, s)
        rings = [rod(q, (.0805, 1.660, -.146), (.0830, 1.638, -.1485), .0455), rod(q, (.0890, 1.500, -.156), (.0895, 1.482, -.1572), .0345)]
        return np.minimum(d, np.minimum(*rings))
    return [Part('Skin', tails, (-.16, 1.27, -.22), (.16, 1.83, .11), HEAD, .0030, 4200, detail=lambda p: .0009 * ridges(p, (24, 60, 24)),
                 paint=paint((.92, .90, .88), stroke=.03, edge=.04, cavity=.2, extra=skin_marks), density=1.0),
            Part('Leather', band, (-.11, 1.72, -.13), (.11, 1.785, .12), HEAD, .0018, 1300, paint=paint(edge=.25), density=1.3),
            Part('Brass', studs, (-.15, 1.46, -.22), (.15, 1.79, .125), HEAD, .0021, 2000, paint=metal_paint(), density=1.2)]


STYLES = {'ponytail': style_ponytail, 'crest': style_crest, 'hood': style_hood, 'lekku': style_lekku}
