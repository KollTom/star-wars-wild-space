"""The heroes. Each function returns the parts of one hero; colours the player picks are applied by the game."""
import numpy as np
import hair as H
from anatomy import (ELBOW, HEAD, KNEE, SHOULDER, WRIST, belt, boots, cranium, fixed, folds, glove, goggles_field, head, on_arm, rod_taper,
                     shoulder_plate, side, sleeve, top_field, torso, trousers, w_arm, w_leg, w_skirt, w_top, w_trunk)
from sculpt import (F32, Part, V, ball, both, box, cone, curve, cut, egg, metal_paint, mix, noise, paint, path, ridges, rod, smooth,
                    tube_y, union)

FULL = ((-.40, .80, -.24), (.40, 1.60, .22))
cloth = lambda base=(.86, .86, .86), **k: paint(base, **{**dict(stroke=.055, edge=.12, cavity=.30, warm=.07), **k})
plate_paint = metal_paint((.90, .90, .90), .20)


# ------------------------------------------------------------ garment helpers

def skin_of(base, lift, thick):
    """Layer lying on another field."""
    def fn(p):
        d = base(p) - lift
        return np.maximum(d, -(d + thick))
    return fn


def patch(base, mask, lift=.008, thick=.012, k=.004):
    """Piece of a layer: mask is a field in the front/side/back plane."""
    s = skin_of(base, lift, thick)
    return lambda p: both(s(p), mask(p), k=k)


def line_mask(a, b, w, front=None, taper=0.0):
    """Band between two points in the x-y plane. front: True, False or None for both sides."""
    a, b = np.array(a, F32), np.array(b, F32)
    ab = b - a
    L = float(np.linalg.norm(ab))
    ab = ab / L
    nrm = np.array([-ab[1], ab[0]], F32)

    def fn(p):
        q = p[:, :2] - a
        t = q @ ab
        d = np.maximum(np.abs(q @ nrm) - (w - taper * np.clip(t / L, 0, 1)), np.maximum(-t, t - L))
        if front is not None:
            d = np.maximum(d, -p[:, 2] - .005 if front else p[:, 2] + .005)
        return d
    return fn


def poly_mask(pts, front=True, mirror=True, r=.006):
    """Rounded polygon in the x-y plane (convex, counter-clockwise)."""
    pts = np.array(pts, F32)
    e = np.roll(pts, -1, 0) - pts
    n = np.stack([e[:, 1], -e[:, 0]], 1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    off = (n * pts).sum(1)

    def fn(p):
        q = side(p) if mirror else p
        s = q[:, :2] @ n.T - off + r
        d = np.minimum(s.max(1), 0) + np.linalg.norm(np.maximum(s, 0), axis=1) - r
        return np.maximum(d, (-p[:, 2] if front else p[:, 2]) + .0)
    return fn


def w_coat(amount=.62):
    sk = w_skirt(amount)

    def fn(p):
        up = smooth(1.12, 1.22, p[:, 1])
        a, b = sk(p), w_top(p)
        return {k: a.get(k, 0) * (1 - up) + b.get(k, 0) * up for k in {*a, *b}}
    return fn


def coat(base, hem=.42, opening=((.40, .13), (1.0, .055), (1.25, .045), (1.45, .050)), lift=.014, thick=.012, flare=1.0, sleeves=None,
         armhole=.072, tail=1.0, top=1.535, waves=9, back_hem=None):
    """Open-fronted coat. sleeves = args of sleeve() for sleeved coats, else it stops at an armhole."""
    ys, xs = zip(*opening)

    def fn(p):
        x, y, f = p.T
        q = side(p)
        up = base(p) - lift
        rows = [(min(hem, back_hem or hem) - .06, .266 * flare, .182 * flare, .235 * flare * tail, -.02), (.70, .230 * flare, .164, .194 * tail, -.012), (.95, .188, .136, .146, -.006),
                (1.10, .164, .118, .120, 0), (1.24, .150, .105, .105, 0)]
        sk = tube_y(p, rows, 2.15)
        a = np.arctan2(x, f)
        amt = smooth(1.02, .45, y)
        sk = sk - amt * (.0085 * np.sin(a * waves + 1.3 * np.sin(a * 2 + 1)) + .004 * np.sin(a * (waves * 2 + 1) + y * 6))
        d = union(up, sk, k=.05)
        if sleeves is not None:
            s = sleeve(p, **sleeves)
            k = mix(.012, .045, smooth(1.36, 1.46, y))
            h = np.maximum(k - np.abs(d - s), 0) / k
            d = np.minimum(d, s) - h * h * k * .25
        d = np.maximum(d, -(d + thick))
        if sleeves is None:
            hole = np.maximum(ball(q, SHOULDER + V(.045, -.045, 0), armhole), 0 - q[:, 0])
            d = cut(d, hole, k=.006)
        op = np.interp(y, ys, xs).astype(F32)
        d = both(d, -np.maximum(np.abs(x) - op, -f), k=.005)
        hh = hem if back_hem is None else mix(back_hem, hem, smooth(-.05, .10, f))
        d = both(d, hh + .010 * np.sin(a * 5) - y, k=.004)
        return both(d, y - top - .02 * smooth(.0, -.08, f), k=.004)
    return fn


def hem_paint(edge_fn, trim=(1.10, 1.02, .82), w=.012, **k):
    """Paint a stitched border where edge_fn is near 0..w."""
    base = cloth(**k)

    def fn(p, n, ao, bend, h):
        c = base(p, n, ao, bend, h)
        e = edge_fn(p)
        m = smooth(w + .0015, w, e) * .85
        c = c * (1 - m[:, None]) + c * V(*trim) * 1.12 * m[:, None]
        s = smooth(.0016, .0006, np.abs(e - w - .004)) * (np.sin(p[:, 1] * 700 + p[:, 0] * 700) > -.2)
        return c * (1 - .28 * s[:, None])
    return fn


def wrap(rows, r=.021, seed=0, tris=2600, mat='PonchoOchre', w=None, tail=None, knit=70):
    """Scarf wound round the neck. rows: (y, half_width, half_front, tilt, centre_f)."""
    def fn(p):
        d = None
        for i, (y, w_, f_, tilt, cf) in enumerate(rows):
            a = np.linspace(0, 2 * np.pi, 21)
            pts = np.stack([np.sin(a) * w_, y + tilt * np.cos(a) + .004 * np.sin(a * 3 + i + seed), np.cos(a) * f_ + cf], 1)
            rr = r * (1 + .13 * np.sin(a * 2 + i * 2 + seed))
            s = path(p, pts, rr, flat=.8, up=(0, 1, 0), k=.004)
            d = s if d is None else union(d, s, k=.008)
        if tail:
            for pts, r0, r1 in tail:
                d = union(d, path(p, curve(pts, 10), np.linspace(r0, r1, 10), flat=.42, up=(0, 0, 1), k=.004), k=.010)
        return d

    def det(p):
        return .0034 * ridges(p + noise(p, 9)[:, None] * .02, (14, 52, 14), .5) + .0005 * np.sin(p[:, 1] * 6.28 * knit * 2)
    lo = (-.18, 1.05 if tail else 1.40, -.17)
    return Part(mat, fn, lo, (.18, 1.62, .20), w or w_scarf, .0034, tris, detail=det, paint=cloth(edge=.16), density=1.2)


def w_scarf(p):
    t = w_trunk(np.stack([p[:, 0], np.minimum(p[:, 1], 1.535), p[:, 2]], 1))
    return t


def gauntlet(t0=.36, t1=.90, r=(.0520, .0400), only=0, mat='ArmorDurasteel', ribs=2, tris=1700):
    a, b = ELBOW + (WRIST - ELBOW) * t0, ELBOW + (WRIST - ELBOW) * t1

    def fn(p):
        q = side(p)
        d = rod_taper(q, a, b, *r)
        for i in range(ribs):
            c = a + (b - a) * ((i + .5) / ribs)
            d = cut(d, rod_taper(q, c - (b - a) * .012, c + (b - a) * .012, .2, .2, .0005) if False else np.maximum(np.abs((q - c) @ ((b - a) / np.linalg.norm(b - a))) - .0022, -(d + .0030)), k=.002)
        out = q - (a + b) / 2
        d = union(d, box(q, (a + b) / 2 + V(r[0] * .92, 0, .002), (.0075, .050, .017), (0, 0, 13.6), r=.004), k=.003)
        return d if not only else np.maximum(d, -p[:, 0] * only + .02)
    return Part(mat, fn, (-.40, .90, -.09), (.40, 1.22, .09), w_arm, .0030, tris, paint=plate_paint if mat == 'ArmorDurasteel' else paint(edge=.24), density=1.2)


def knees(mat='ArmorDurasteel', tris=1200, big=1.0):
    def fn(p):
        q = side(p)
        o = egg(q, (.111, .510, .030), (.055 * big, .074 * big, .056 * big))
        d = np.maximum(o, -(o + .010))
        d = both(d, .052 - q[:, 2], k=.005)
        groove = np.abs(np.hypot((q[:, 0] - .111) / .72, q[:, 1] - .512) - .040 * big) - .0016
        return cut(d, np.maximum(groove, -(o + .003)), k=.002)
    return Part(mat, fn, (-.20, .40, .02), (.20, .60, .12), w_leg, .0030, tris, paint=plate_paint if mat == 'ArmorDurasteel' else paint(edge=.24), density=1.2)


def pants(mat='TunicSand', tris=4200, end=.30, pockets=False, stripe=False, detail=None, **kw):
    def fn(p):
        d = trousers(p, end=end, **kw)
        if pockets:
            q = side(p)
            pk = box(q, (.183, .70, .006), (.012, .070, .052), (0, 0, 4), r=.010)
            pk = union(pk, box(q, (.186, .756, .006), (.014, .020, .056), (0, 0, 4), r=.006), k=.002)
            d = union(d, pk, k=.008)
        return d
    fd = folds(.0030)

    def det(p):
        return fd(p) - .0013 * np.exp(-((p[:, 0]) / .0016) ** 2) * (p[:, 1] > .86) * (p[:, 2] > 0)

    def striped(p, n, c):
        m = smooth(.0175, .0160, np.abs(p[:, 2])) * (np.abs(p[:, 0]) > .12) if stripe else 0 * p[:, 0]
        return c * (1 - .42 * m[:, None])
    return Part(mat, fn, (-.24, end - .01, -.18), (.24, 1.09, .16), w_leg, .0045, tris, detail=detail or det, paint=cloth(extra=striped), density=.9)


def shirt(tris=6500, sleeves=None, extra=None, mat='TunicSand', strength=.0026, **kw):
    f = top_field(sleeves, **kw)
    return Part(mat, f, (-.40, .965, -.17), (.40, 1.56, .18), w_top, .0042, tris, detail=folds(strength), paint=cloth(extra=extra), density=1.1), f


def drape(p, low_rows, grow=0.0, waves=9, wave=.010):
    """Cloth lying over both shoulders and hanging straight down from them."""
    x, y, f = p.T
    a = np.arctan2(x, f)
    g = grow
    d = tube_y(p, low_rows + [(1.36, .294 + g, .150 + g, .156 + g, -.008), (1.42, .286 + g, .142 + g, .148 + g, -.010), (1.465, .256 + g, .128 + g, .134 + g, -.012),
                              (1.500, .186 + g, .108 + g, .116 + g, -.014), (1.525, .112 + g, .092 + g, .098 + g, -.014), (1.56, .078 + g, .076 + g, .080 + g, -.014)], 2.2)
    return d - smooth(1.46, 1.0, y) * wave * (np.sin(a * waves + 1.2 * np.sin(a * 2)) + .45 * np.sin(a * (waves * 2 - 1) + y * 9))


def mantle(front, back, thick=.016, waves=1, wave=0.0, ragged=0.0):
    """Short cloth over both shoulders. front and back: hem height at |x| = 0, .10, .21, .30."""
    def fn(p):
        x, y, f = p.T
        o = drape(p, [(1.12, .310, .182, .202, -.008), (1.28, .302, .170, .180, -.008)], .004, waves, wave)
        d = np.maximum(o, -(o + thick + .018 * smooth(1.40, 1.49, y)))
        hem = np.where(f > 0, np.interp(np.abs(x), [0, .10, .21, .30], front), np.interp(np.abs(x), [0, .12, .22, .30], back)).astype(F32)
        d = both(d, hem + ragged * np.sin(np.arctan2(x, f) * 13) - y, k=.006)
        return both(d, y - 1.530, k=.005)
    return fn


def back_cape(hem, left=-.40, right=.40):
    """Long cloth hanging behind the body. It stays with the back, so raised arms never tear it."""
    def fn(p):
        x, y, f = p.T
        rows = [(hem - .02, .262, .120, .262, -.01), (1.0, .240, .120, .222, -.01), (1.22, .214, .120, .188, -.008), (1.36, .196, .120, .166, -.008), (1.46, .160, .100, .142, -.010), (1.52, .104, .080, .104, -.012)]
        a = np.arctan2(x, -f)
        d = tube_y(p, rows, 2.2) - smooth(1.44, .9, y) * .0085 * np.sin(a * 11 + 1.2 * np.sin(a * 2))
        d = np.maximum(d, -(d + .011))
        d = both(d, np.maximum(f + .020, np.maximum(x - right - .12 * np.clip(1.45 - y, 0, .8), left - x)), k=.005)
        d = both(d, hem + .10 * np.clip(np.abs(x) - .06, 0, .3) + .007 * np.sin(a * 13) - y, k=.004)
        return both(d, y - 1.515, k=.004)
    return fn


# ------------------------------------------------------------ heroes

def ilan():
    """Force exile: wrapped tunic, long sleeveless coat, layered plate on the left shoulder."""
    sl = dict(r=(.066, .053, .047, .054, .044), end=.66)
    body, bf = shirt(sleeves=sl)
    lapel = lambda sx, lift: patch(bf, line_mask((sx * .082, 1.51), (-sx * .070, 1.075), .036, True), lift, .012)
    coat_f = coat(torso, hem=.27, back_hem=.22, opening=((.2, .150), (.6, .105), (1.0, .078), (1.25, .088), (1.50, .080)))

    def collar(p):
        d = tube_y(p, [(1.445, .128, .092, .104, -.016), (1.49, .088, .080, .084, -.014), (1.53, .078, .072, .076, -.016), (1.575, .092, .078, .092, -.022)], 2.1)
        d = np.maximum(d, -(d + .010))
        d = both(d, -np.maximum(np.abs(p[:, 0]) - .022 - (p[:, 1] - 1.45) * .35, -p[:, 2]), k=.006)
        return both(d, p[:, 1] - 1.570 + .5 * np.clip(p[:, 2], 0, .1), k=.004)

    def clasp(p):
        d = rod(p, (0, 1.43, .100), (0, 1.43, .122), .017)
        d = cut(d, rod(p, (0, 1.43, .117), (0, 1.43, .13), .0105))
        return union(d, np.maximum(path(p, [(-.075, 1.435, .098), (0, 1.428, .114), (.075, 1.435, .098)], [.004, .005, .004]), 0 * p[:, 0] - 1), k=.002)
    sp, lo, hi = shoulder_plate(3, .086, -1)
    def coat_edge(p):
        op = np.interp(p[:, 1], [.2, .6, 1.0, 1.25, 1.5], [.150, .105, .078, .088, .080])
        return np.minimum(np.where(p[:, 2] > 0, np.abs(p[:, 0]) - op, 1), p[:, 1] - .27)
    parts = head(dict(jaw=.97, cheek=1.0, brow=1.0, nose=1.0), dict(stubble=.55, blush=.10)) + [
        H.part(H.long_tail, tris=6000, lo=(-.12, 1.50, -.17), hi=(.12, 1.84, .12)), H.beard('goatee'),
        body,
        Part('TunicSand', lapel(-1, .0100), *FULL, w_trunk, .0035, 1100, paint=cloth((.80, .78, .75)), density=1.1),
        Part('TunicSand', lapel(1, .0165), *FULL, w_trunk, .0035, 1100, paint=cloth((.94, .93, .91)), density=1.1),
        Part('TunicSand', lambda p: skirt_panel(p, .40), (-.24, .38, -.22), (.24, 1.06, .20), w_skirt(.90), .0045, 2600, detail=folds(.0030, False), paint=cloth((.82, .80, .77)), density=.8),
        pants(tris=3000),
        Part('PonchoOchre', coat_f, (-.33, .18, -.34), (.33, 1.54, .23), w_coat(.90), .0048, 7000, detail=folds(.0028), paint=hem_paint(coat_edge), density=.9),
        Part('PonchoOchre', collar, (-.15, 1.43, -.15), (.15, 1.59, .10), w_scarf, .0032, 1500, detail=folds(.002, False), paint=cloth((.80, .78, .76)), density=1.1),
        Part('TrimVest', clasp, (-.10, 1.40, .07), (.10, 1.46, .13), fixed(Chest=1), .0019, 700, paint=metal_paint(), density=1.4),
        Part('JetpackVest', lambda p: ball(p, (0, 1.43, .1165), .0100), (-.02, 1.41, .10), (.02, 1.45, .13), fixed(Chest=1), .0017, 160),
        Part('ArmorVest', sp, lo, hi, lambda p: w_plate(p), .0030, 2400, paint=plate_paint, density=1.2),
        gauntlet(.40, .92, (.0545, .0420), mat='LeatherDark', ribs=3),
    ]
    return parts + belt(1.055, .028, pouches=((.120, .075), (.140, -.045))) + glove() + boots(.43)


def skirt_panel(p, hem, w=.095, split=.030):
    """Tunic skirt below the belt, split at the sides."""
    x, y, f = p.T
    rows = [(hem - .02, .205, .135, .150, -.004), (.75, .180, .124, .138, -.004), (1.0, .160, .112, .122, -.004), (1.06, .154, .108, .114, -.002)]
    a = np.arctan2(x, f)
    d = tube_y(p, rows, 2.1) - smooth(.98, .5, y) * .0055 * np.sin(a * 11 + 2 * np.sin(a * 3))
    d = np.maximum(d, -(d + .0095))
    d = cut(d, np.maximum(np.abs(f + .004) - split * smooth(1.0, .5, y) * 1.6, y - .92), k=.006)
    return both(d, hem + .008 * np.sin(a * 6) - y, k=.004)


def w_plate(p):
    """Shoulder plates ride mostly on the shoulder, a little on the arm."""
    q = side(p)
    t = smooth(1.50, 1.36, q[:, 1]) * .55 + .15
    r = (p[:, 0] >= 0).astype(F32)
    return {'Shoulder.R': (1 - t) * r, 'UpperArm.R': t * r, 'Shoulder.L': (1 - t) * (1 - r), 'UpperArm.L': t * (1 - r)}


def nia():
    """Engineer: quilted flight suit, tool harness, half-cape over one shoulder."""
    sl = dict(r=(.060, .047, .042, .045, .035), end=.90)
    kw = dict(chest=.92, waist=.88, hips=1.0, bust=1.0, collar=.054)
    body, bf = shirt(sleeves=sl, **kw)

    def quilt(p):
        q = side(p)
        b = np.exp(-((q - V(.12, 1.44, 0)) ** 2).sum(1) / .010) * (p[:, 1] > 1.30)
        s = np.abs(np.sin(p[:, 1] * 150 + np.abs(p[:, 0]) * 60))
        zip_ = np.exp(-(p[:, 0] / .0022) ** 2) * (p[:, 2] > 0) * (p[:, 1] < 1.50)
        return folds(.0022)(p) * (1 - b) + b * .0032 * np.sqrt(s) + zip_ * .0016 * np.sign(np.sin(p[:, 1] * 1700))
    body.detail = quilt
    # Half-cape over the left shoulder
    over = mantle((1.30, 1.27, 1.26, 1.28), (1.20, 1.20, 1.24, 1.28), .012, 9, .006)
    shoulder = lambda p: both(over(p), p[:, 0] + .062 + .28 * np.clip(1.47 - p[:, 1], 0, .3), k=.005)

    def harness(p):
        q = side(p)
        d = None
        for m in (line_mask((.092, 1.52), (.070, 1.06), .0125),):
            s = patch(bf, lambda z: m(side(z)), .0055, .009, .002)(p)
            d = s if d is None else np.minimum(d, s)
        c = patch(bf, lambda z: np.abs(z[:, 1] - 1.275) - .011, .0060, .009, .002)(p)
        return np.minimum(d, c)

    def tools(p):
        d = box(p, (.072, 1.35, .125), (.020, .030, .011), (4, 14, 0), r=.004)
        d = np.minimum(d, rod(p, (.060, 1.375, .128), (.060, 1.405, .126), .0040))
        d = np.minimum(d, rod(p, (.074, 1.375, .126), (.074, 1.412, .122), .0050))
        return np.minimum(d, box(p, (0, 1.275, .118), (.016, .014, .008), r=.003))
    sp, lo, hi = shoulder_plate(2, .076, 1)
    band = lambda p: both(np.maximum(cranium(p, .0215), -(cranium(p, .0215) + .012)), np.abs(p[:, 1] - 1.757 - p[:, 2] * .06) - .0085, k=.003)
    face = dict(jaw=.86, chin=-.004, cheek=1.02, nose=.86, nose_w=.90, brow=.62, lips=1.28, neck=.044)
    return head(face, dict(lip=(.80, .42, .42), blush=.20, lashes=.80, freckles=.35), brow=.72, arch=.0018) + [
        H.part(H.braid, tris=6200, lo=(-.12, 1.42, -.17), hi=(.12, 1.83, .13)),
        Part('HairTieBrass', H.braid_tie, (-.03, 1.46, -.15), (.03, 1.70, -.07), HEAD, .0018, 400, paint=metal_paint(), density=1.2),
        Part('HairBandBrass', band, (-.12, 1.72, -.13), (.12, 1.79, .13), HEAD, .0020, 1200, paint=metal_paint(), density=1.2),
        Part('HairBandGlow', lambda p: egg(p, (0, 1.763, .1105), (.0085, .0062, .0050)), (-.02, 1.74, .09), (.02, 1.79, .125), HEAD, .0014, 160),
        body, pants(tris=3800, hips=.98, thigh=.93, calf=.90, stripe=True),
        Part('PonchoVest', shoulder, (-.39, 1.10, -.26), (.02, 1.55, .23), w_mantle, .0042, 2200, detail=folds(.0022, False), paint=cloth(), density=1.0),
        Part('PonchoOchre', back_cape(.82, right=.02), (-.33, .80, -.31), (.14, 1.54, .02), w_coat(.35), .0045, 2600, detail=folds(.0026, False), paint=cloth(), density=.9),
        Part('LeatherVest', harness, (-.16, 1.04, -.16), (.16, 1.55, .17), w_trunk, .0030, 2600, paint=paint((.66, .64, .62), edge=.28), density=1.0),
        Part('TrimVest', tools, (-.03, 1.24, .09), (.11, 1.43, .15), fixed(Chest=1), .0020, 900, paint=metal_paint(), density=1.4),
        Part('ArmorVest', sp, lo, hi, w_plate, .0030, 1700, paint=plate_paint, density=1.2),
        gauntlet(.42, .88, (.0500, .0395)), knees(),
        Part('TunicSand', lambda p: collar_ring(p, 1.555, .060), (-.10, 1.46, -.10), (.10, 1.57, .08), w_scarf, .0028, 900, paint=cloth((.72, .70, .68)), density=1.1),
    ] + belt(1.045, .021, (.137, .102, .102), pouches=((.098, .080), (.142, .012), (.108, -.080)), hips=1.02) + glove(slim=.90) + boots(.41, .94, straps=(.35, .115))


def collar_ring(p, top, r):
    d = tube_y(p, [(1.47, r + .040, r + .018, r + .030, -.014), (1.51, r + .004, r + .003, r + .004, -.012), (top, r + .003, r + .002, r + .006, -.012)], 2.1)
    d = np.maximum(d, -(d + .009))
    return both(d, p[:, 1] - top + .30 * np.clip(p[:, 2], 0, .1), k=.004)


def ranger():
    """Hunter: heavy travelling poncho, chest plate, bandolier, cloth head wrap."""
    sl = dict(r=(.070, .057, .050, .052, .040), end=.86)
    kw = dict(chest=1.04, waist=1.04, collar=.062)
    body, bf = shirt(sleeves=sl, **kw)

    def chest(p):
        m = poly_mask([(-.01, 1.255), (.085, 1.27), (.118, 1.36), (.098, 1.425), (-.01, 1.405)], r=.012)
        d = patch(bf, m, .017, .020, .005)(p)
        return cut(d, np.maximum(np.abs(p[:, 0]) - .0022, .10 - p[:, 2]), k=.004)
    band = patch(bf, line_mask((-.115, 1.505), (.150, 1.075), .021, True), .0245, .012, .003)

    def shells(p):
        d = None
        for i in range(3, 7):  # the poncho covers the rest
            t = .16 + i * .125
            x, y = -.115 + .265 * t, 1.505 - .43 * t
            f = float(np.interp(y, [1.07, 1.24, 1.33, 1.43], [.128, .141, .147, .128])) - abs(x) * .30
            s = rod(p, (x - .015, y - .010, f + .010), (x + .015, y + .010, f + .010), .0072, .002)
            d = s if d is None else np.minimum(d, s)
        return d

    def head_wrap(p):
        d = cranium(p, .017) - .0045 * np.sin(p[:, 1] * 210 + p[:, 0] * 46 + 1.1 * noise(p, 13)) * .8
        d = both(d, np.interp(p[:, 2], [-.10, -.04, .02, .09], [1.648, 1.668, 1.722, 1.744]).astype(F32) - p[:, 1], k=.012)
        knot = union(egg(p, (.030, 1.690, -.108), (.022, .017, .016)), path(p, curve([(.030, 1.690, -.115), (.042, 1.650, -.128), (.040, 1.600, -.118), (.050, 1.555, -.122)], 8), np.linspace(.012, .009, 8), flat=.45, up=(0, .2, 1)), k=.008)
        return union(d, knot, k=.008)

    def under_hair(p):
        return H.cap(p, .0105, front=1.752, nape=1.592)
    sp, lo, hi = shoulder_plate(2, .092, 1)
    face = dict(jaw=1.05, cheek=1.08, brow=1.15, nose=1.06, nose_w=1.10, age=.5, neck=.055)
    return head(face, dict(stubble=.45, blush=.07, age=.6, scar=True), brow=1.15) + [
        Part('HairTieWrap', head_wrap, (-.13, 1.53, -.16), (.13, 1.86, .13), HEAD, .0028, 3600, detail=folds(.002, False), paint=paint((.92, .88, .82), stroke=.06, edge=.12, cavity=.35), density=1.3),
        H.part(under_hair, tris=1800, lo=(-.11, 1.57, -.13), hi=(.11, 1.74, .11)), H.beard('trimmed'),
        body, pants(tris=3600, thigh=1.02, loose=.004, pockets=True),
        Part('PonchoVest', mantle((1.262, 1.285, 1.265, 1.250), (1.160, 1.190, 1.225, 1.245), .013, 9, .006, .006), (-.36, 1.08, -.26), (.36, 1.55, .23), w_mantle, .0044, 5000, detail=folds(.0030, False), paint=cloth(edge=.16), density=1.0),
        Part('PonchoOchre', back_cape(.66), (-.33, .62, -.31), (.33, 1.54, .02), w_coat(.35), .0046, 3600, detail=folds(.0030, False), paint=cloth((.80, .78, .76)), density=.9),
        wrap([(1.500, .098, .092, -.010, -.010), (1.530, .084, .082, .008, -.012)], .023),
        Part('ArmorVest', chest, (-.14, 1.23, .04), (.14, 1.45, .19), w_trunk, .0030, 1500, paint=plate_paint, density=1.3),
        Part('LeatherVest', band, (-.20, 1.05, -.19), (.20, 1.54, .20), w_trunk, .0032, 2200, paint=paint((.66, .62, .58), edge=.28), density=1.0),
        Part('TrimVest', shells, (-.13, 1.08, .06), (.14, 1.48, .18), w_trunk, .0019, 1100, paint=metal_paint(), density=1.3),
        gauntlet(.34, .92, (.0560, .0440), ribs=3), knees(big=1.08),
    ] + belt(1.040, .030, (.152, .110, .110), pouches=((.075, .105), (.140, .055), (.150, -.040), (.085, -.105))) + glove() + boots(.42, 1.03, .003)


def dax():
    """Veteran brawler: broad build, rolled sleeves, load-bearing vest, goggles, full beard."""
    sl = dict(r=(.078, .064, .056, .060, .060), end=.02)
    kw = dict(chest=1.12, waist=1.16, belly=.012, hips=1.06, collar=.068)
    body, _ = shirt(sleeves=sl, extra=None, strength=.0030, **kw)

    tf = lambda p: torso(p, **kw)

    def forearms(p):
        q = side(p)
        d = path(q, [ELBOW + (ELBOW - WRIST) * .10, ELBOW, ELBOW + (WRIST - ELBOW) * .28 + V(.003, 0, .003), ELBOW + (WRIST - ELBOW) * .7, WRIST + V(.002, -.012, 0)], [.050, .0485, .0530, .0400, .0300], k=.015)
        return d

    def roll(p):
        q = side(p)
        n = V(.2310, -.9594, .077)
        d = None
        for i in range(3):
            c = ELBOW + n * (-.030 + i * .017)
            t = (q - c) @ n
            r = np.linalg.norm(q - c - t[:, None] * n, axis=1)
            s = np.hypot(r - .0530 - .001 * i, t * .85) - .0115
            d = s if d is None else union(d, s, k=.003)
        return d

    def vest(p):
        d = tf(p) - .014
        d = np.maximum(d, -(d + .013))
        q = side(p)
        d = cut(d, np.maximum(ball(q, SHOULDER + V(.052, -.050, 0), .100), 0 - q[:, 0]), k=.006)
        d = both(d, np.maximum(1.075 - p[:, 1], p[:, 1] - 1.500), k=.004)
        neckline = np.maximum(egg(p, (0, 1.53, .06), (.074, .115, .12)), -p[:, 2] - .02)
        d = cut(d, neckline, k=.006)
        d = cut(d, np.maximum(np.abs(p[:, 0]) - .0030, -p[:, 2]), k=.004)
        for x, y, w, h in ((.082, 1.150, .040, .034), (.088, 1.315, .034, .030)):
            f = .158 if y < 1.2 else .162
            pk = box(q, (x, y, f - x * .22), (w, h, .016), (0, 16, 0), r=.007)
            pk = union(pk, box(q, (x, y + h * .62, f + .003 - x * .22), (w + .003, h * .42, .0165), (0, 16, 0), r=.005), k=.002)
            d = union(d, pk, k=.004)
        return d
    band = patch(tf, line_mask((.125, 1.515), (-.165, 1.080), .022), .031, .014, .003)

    def shells(p):
        d = None
        for i in range(6):
            t = .12 + i * .135
            x, y = .125 - .29 * t, 1.515 - .435 * t
            f = float(np.interp(y, [1.07, 1.18, 1.30, 1.40, 1.5], [.150, .162, .166, .158, .125])) - abs(x) * .27 + .012
            s = rod(p, (x + .017, y - .011, f), (x - .017, y + .011, f), .0085, .003)
            d = s if d is None else np.minimum(d, s)
        return d
    strap = lambda p: both(np.maximum(cranium(p, .0215), -(cranium(p, .0215) + .011)), np.abs(p[:, 1] - 1.752) - .0095, k=.003)

    def lens(p):
        q = side(p)
        return rod(q, V(.032, 1.752, .104), V(.0335, 1.7535, .1105), .0185, .002)
    goggles = lambda p: goggles_field(p - V(0, 0, .012), 1.752)
    sp, lo, hi = shoulder_plate(2, .100, 1)
    face = dict(jaw=1.13, chin=.002, cheek=1.12, brow=1.35, nose=1.16, nose_w=1.22, age=.8, neck=.062)
    return head(face, dict(stubble=.3, blush=.20, age=.7), brow=1.45) + [
        H.part(H.shaggy, tris=7000, lo=(-.12, 1.58, -.14), hi=(.12, 1.85, .12)), H.beard('full'),
        Part('HairBandStrap', strap, (-.13, 1.72, -.14), (.13, 1.79, .13), HEAD, .0024, 1100, paint=paint((.7, .66, .62), edge=.25), density=1.2),
        Part('HairBandBrass', goggles, (-.07, 1.71, .075), (.07, 1.79, .13), HEAD, .0017, 1500, paint=metal_paint(), density=1.6),
        Part('HairBandGlow', lens, (-.06, 1.72, .095), (.06, 1.78, .125), HEAD, .0016, 400),
        body,
        Part('SkinWarm', forearms, (-.41, .90, -.08), (.41, 1.24, .08), w_arm, .0032, 1800, detail=lambda p: .0006 * noise(p, 40), paint=paint((.92, .90, .885), stroke=.03, edge=.03, cavity=.15, warm=.1), density=1.1),
        Part('TunicSand', roll, (-.36, 1.10, -.09), (.36, 1.26, .08), w_arm, .0030, 1500, detail=folds(.002, False), paint=cloth((.80, .78, .75)), density=1.0),
        Part('LeatherVest', vest, (-.24, 1.06, -.19), (.24, 1.53, .20), w_trunk, .0036, 5200, detail=lambda p: .0005 * noise(p, 60), paint=paint((.92, .88, .84), edge=.22, cavity=.4), density=1.1),
        Part('LeatherVest', band, (-.22, 1.05, -.20), (.22, 1.55, .22), w_trunk, .0032, 2000, paint=paint((.52, .48, .45), edge=.3), density=1.0),
        Part('TrimVest', shells, (-.16, 1.08, .06), (.14, 1.50, .20), w_trunk, .0020, 1300, paint=metal_paint((.95, .62, .52)), density=1.3),
        wrap([(1.505, .104, .096, -.018, -.010), (1.530, .088, .086, -.006, -.012)], .022, 3, tail=[([(.01, 1.50, .088), (-.02, 1.455, .128), (-.030, 1.40, .150), (-.028, 1.345, .164)], .026, .010)]),
        Part('ArmorVest', sp, lo, hi, w_plate, .0032, 1800, paint=plate_paint, density=1.2),
        pants(tris=4400, thigh=1.08, calf=1.05, hips=1.06, loose=.008, pockets=True), knees('LeatherDark', big=1.12),
        gauntlet(.62, .97, (.0530, .0420), mat='LeatherDark', ribs=2, tris=1100),
    ] + belt(1.050, .030, (.166, .124, .112), pouches=((.075, .112), (.145, .065), (.162, -.035), (.090, -.105)), hips=1.02) + glove(slim=1.08) + boots(.40, 1.06, .005)


def teo():
    """Pilot: padded flight jacket with a tall collar, life-support pack, swept hair."""
    sl = dict(r=(.074, .060, .055, .056, .044), end=.90)
    kw = dict(chest=1.02, waist=.98, collar=.058)
    under, uf = shirt(sleeves=dict(r=(.060, .048, .042, .046, .034), end=.4), tris=2500, **kw)

    def jacket(p):
        d = top_field(sl, **kw)(p) - .010
        d = union(d, tube_y(p, [(.93, .178, .124, .136, -.004), (1.0, .172, .120, .128, -.004), (1.10, .158, .118, .114, 0)], 2.15), k=.04)
        x, y, f = p.T
        d = np.maximum(d, -(d + .016))
        d = cut(d, np.maximum(np.abs(x) - np.interp(y, [.9, 1.10, 1.30, 1.50], [.030, .018, .030, .064]).astype(F32), -f), k=.008)
        d = both(d, np.maximum(.945 - y, y - 1.500), k=.006)
        return d

    def puff(p):
        q = side(p)
        x, y, f = q.T
        t = (q - SHOULDER) @ V(.271, -.960, -.03)
        arm = smooth(.150, .185, x - np.clip(1.40 - y, 0, .5) * .16)
        s_arm = np.sqrt(np.abs(np.sin(t * 95)))
        s_body = np.sqrt(np.abs(np.sin((y - .02 * np.cos(x * 20)) * 70)))
        pad = mix(s_body * (y < 1.33) + (y >= 1.33) * .8, s_arm * (t < .42) + (t >= .42) * .8, arm)
        return .0052 * pad + folds(.0010)(p)

    def yoke(p, n, c):
        m = smooth(1.335, 1.345, p[:, 1]) * smooth(.20, .19, np.abs(p[:, 0]))
        q = side(p)
        t = (q - SHOULDER) @ V(.271, -.960, -.03)
        cuffm = smooth(.43, .435, t) * (q[:, 0] > .2)
        return c * (1 - .24 * np.maximum(m, cuffm)[:, None])

    def collar(p):
        d = tube_y(p, [(1.44, .124, .096, .100, -.012), (1.49, .096, .088, .092, -.012), (1.54, .088, .082, .088, -.016), (1.60, .098, .090, .100, -.024)], 2.1)
        d = d - .0030 * np.sqrt(np.abs(np.sin(p[:, 1] * 105)))
        d = np.maximum(d, -(d + .015))
        d = cut(d, np.maximum(np.abs(p[:, 0]) - .024 - .5 * np.clip(p[:, 1] - 1.47, 0, .2), -p[:, 2]), k=.008)
        return both(d, p[:, 1] - 1.590 + .55 * np.clip(p[:, 2] + .02, 0, .12), k=.006)

    def straps(p):
        jf = lambda z: jacket_outer(z)
        a = patch(jf, lambda z: line_mask((.090, 1.53), (.112, 1.0), .015)(side(z)), .0055, .010, .003)(p)
        b = patch(jf, lambda z: np.abs(z[:, 1] - 1.215) - .013, .0060, .010, .003)(p)
        return np.minimum(a, np.where(np.abs(p[:, 0]) < .19, b, 1))

    def jacket_outer(p):
        return torso(p, **kw) - .012

    def pack(p):
        d = box(p, (0, 1.325, -.165), (.098, .120, .036), r=.022)
        d = union(d, box(p, (0, 1.415, -.176), (.075, .020, .036), r=.010), k=.006)
        for sx in (-1, 1):
            d = union(d, cone(p, (sx * .108, 1.40, -.160), (sx * .108, 1.24, -.160), .024, .024), k=.004)
        return union(d, box(p, (0, 1.300, -.204), (.050, .050, .008), r=.005), k=.003)

    def box_chest(p):
        d = box(p, (0, 1.215, .136), (.044, .032, .015), r=.006)
        d = union(d, *[rod(p, (x, 1.226, .145), (x, 1.226, .156), .0060) for x in (-.026, -.008)], k=.001)
        hose = path(p, curve([(.040, 1.205, .140), (.105, 1.180, .125), (.165, 1.215, .040), (.150, 1.27, -.090), (.105, 1.29, -.150)], 24), np.full(24, .0085), k=.002)
        return np.minimum(d, hose - .0014 * np.sin(p[:, 0] * 700 + p[:, 2] * 700 + p[:, 1] * 300))
    face = dict(jaw=.98, cheek=.96, brow=.92, nose=.98, neck=.050)
    return head(face, dict(stubble=.12, blush=.14, freckles=.2), brow=1.10) + [
        H.part(H.swept, tris=6000), under,
        Part('TunicSand', jacket, (-.41, .91, -.19), (.41, 1.53, .19), w_top_jacket, .0042, 8500, detail=puff, paint=cloth(extra=yoke), density=1.1),
        Part('TunicSand', collar, (-.15, 1.42, -.15), (.15, 1.62, .12), w_scarf, .0032, 2200, detail=lambda p: .0006 * noise(p, 60), paint=cloth((.80, .78, .76)), density=1.2),
        wrap([(1.515, .076, .076, -.010, -.006), (1.540, .070, .070, .006, -.008)], .017, 5, tris=2000),
        Part('LeatherVest', straps, (-.21, .98, -.19), (.21, 1.56, .19), w_trunk, .0032, 3000, paint=paint((.66, .63, .60), edge=.28), density=1.0),
        Part('LeatherVest', pack, (-.15, 1.18, -.225), (.15, 1.45, -.10), fixed(Chest=1), .0034, 2400, detail=lambda p: .0004 * noise(p, 60), paint=paint((.82, .80, .78), edge=.26, cavity=.42), density=1.0),
        Part('ArmorVest', box_chest, (-.05, 1.16, -.17), (.19, 1.32, .17), w_trunk, .0026, 2400, paint=plate_paint, density=1.3),
        Part('JetpackVest', lambda p: np.minimum(box(p, (.018, 1.225, .1515), (.015, .009, .003), r=.001), box(p, (0, 1.300, -.2125), (.030, .010, .0025), r=.001)),
             (-.05, 1.19, -.23), (.05, 1.32, .17), fixed(Chest=1), .0021, 260),
        pants(tris=3600, thigh=.98, calf=.95, stripe=True), knees(), gauntlet(.70, .96, (.0480, .0425), mat='LeatherDark', ribs=2, tris=1100),
    ] + belt(1.030, .024, (.172, .124, .126), pouches=((.140, .070), (.158, -.030))) + glove() + boots(.42, 1.0, straps=(.36, .25, .115))


def w_top_jacket(p):
    return w_top(p)


def oren():
    """Guardian: quilted mantle and long stole over a split coat, topknot, beard braided and ringed with brass."""
    sl = dict(r=(.070, .056, .050, .054, .042), end=.90)
    body, bf = shirt(sleeves=sl, tris=5200, chest=1.05, waist=1.03, collar=.060)
    kw = dict(chest=1.05, waist=1.03, collar=.060)
    tf = lambda p: torso(p, **kw)
    skirts = lambda p: skirt_panel(p, .47, split=.040)

    whole = mantle((1.205, 1.285, 1.325, 1.300), (1.140, 1.240, 1.310, 1.300))
    split = lambda p: cut(whole(p), np.maximum(np.abs(p[:, 0]) - .034 - .30 * np.clip(p[:, 1] - 1.42, 0, .2), -p[:, 2]), k=.006)

    def quilting(p):
        u, v = p[:, 0] * 38 + p[:, 1] * 38, p[:, 0] * 38 - p[:, 1] * 38
        return .0042 * np.sqrt(np.abs(np.sin(u * 1.0) * np.sin(v * 1.0)))

    def stole(p):
        x, y, f = p.T
        rows = [(.34, .215, .176, .200, -.004), (.80, .190, .146, .160, -.004), (1.0, .174, .132, .138, -.004), (1.10, .166, .128, .128, 0), (1.24, .172, .136, .126, 0), (1.36, .182, .142, .130, -.004), (1.44, .17, .120, .120, -.01)]
        o = tube_y(p, rows, 2.2)
        d = np.maximum(o, -(o + .011 + .022 * smooth(1.40, 1.49, y)))
        tip = np.where(f > 0, .40, .46) - .10 * (.050 - np.abs(np.abs(x) - .062)) * 6
        d = both(d, np.abs(np.abs(x) - .062) - .040, k=.004)
        return both(d, np.maximum(tip - y, y - 1.43), k=.004)

    def pattern(p, n, c):
        q = side(p)
        y = p[:, 1]
        u = (q[:, 0] - .062) / .040
        rung = np.abs(((y * 9) % 1) - .5) * 2
        dia = np.abs(u) + np.abs(rung - .5) * 2.2
        m = smooth(.12, .04, np.abs(dia - .72)) + smooth(.06, .02, np.abs(np.abs(u) - .86))
        m = np.clip(m, 0, 1) * (y < 1.0)
        return c * (1 - m[:, None]) + c * V(1.30, 1.22, .92) * m[:, None]

    def neck(p):
        d = tube_y(p, [(1.47, .108, .088, .096, -.014), (1.50, .074, .072, .076, -.014), (1.560, .070, .066, .072, -.016)], 2.1)
        return both(np.maximum(d, -(d + .010)), p[:, 1] - 1.556 + .3 * np.clip(p[:, 2], 0, .1), k=.004)

    def brooches(p):
        q = side(p)
        d = rod(q, (.048, 1.420, .118), (.052, 1.424, .146), .0165)
        d = cut(d, rod(q, (.051, 1.4235, .1405), (.053, 1.426, .16), .0105))
        return np.minimum(d, np.maximum(path(p, curve([(-.050, 1.415, .143), (0, 1.392, .156), (.050, 1.415, .143)], 13), np.full(13, .0036)), -1) + .0008 * np.sin(p[:, 0] * 800))
    face = dict(jaw=1.04, cheek=1.12, brow=1.12, nose=1.12, nose_w=1.0, age=.9, neck=.053)
    return head(face, dict(blush=.09, age=1.0, marks=temple_marks), brow=1.25, arch=.001) + [
        H.part(H.topknot, tris=6000, lo=(-.12, 1.56, -.16), hi=(.12, 1.90, .12)), H.braided_beard(),
        Part('HairTieBrass', H.beard_rings, (-.05, 1.42, .04), (.05, 1.92, .16), HEAD, .0018, 700, paint=metal_paint(), density=1.3),
        body, pants(tris=2800),
        Part('TunicSand', skirts, (-.25, .44, -.22), (.25, 1.06, .20), w_skirt(.90), .0045, 3200, detail=folds(.0032, False), paint=cloth((.84, .82, .80)), density=.9),
        Part('PonchoVest', split, (-.35, 1.10, -.25), (.35, 1.55, .23), w_mantle, .0042, 5600, detail=quilting, paint=cloth(edge=.18, cavity=.40), density=1.1),
        Part('PonchoOchre', stole, (-.14, .30, -.23), (.14, 1.45, .20), w_coat(.90), .0040, 4200, detail=folds(.0020, False), paint=cloth((.70, .68, .66), extra=pattern), density=1.2),
        Part('TunicSand', neck, (-.12, 1.46, -.12), (.12, 1.58, .09), w_scarf, .0028, 1000, detail=folds(.0012, False), paint=cloth((.74, .72, .70)), density=1.1),
        Part('TrimVest', brooches, (-.08, 1.37, .10), (.08, 1.45, .17), fixed(Chest=1), .0018, 1100, paint=metal_paint(), density=1.3),
        Part('JetpackVest', lambda p: ball(side(p), (.0522, 1.4245, .1415), .0100), (-.07, 1.40, .12), (.07, 1.45, .16), fixed(Chest=1), .0018, 240),
        gauntlet(.36, .94, (.0600, .0490), ribs=4),
    ] + belt(1.055, .030, (.178, .137, .143), pouches=()) + glove() + boots(.42)


def temple_marks(p, n, c):
    """Three short painted bars on each temple."""
    q = side(p)
    m = 0
    for i in range(3):
        y0 = 1.703 - i * .0105
        m = np.maximum(m, smooth(.0030, .0020, np.abs(q[:, 1] - y0)) * smooth(.052, .055, q[:, 0]) * (q[:, 2] > .030) * (q[:, 2] < .058))
    return c * (1 - m[:, None] * V(.55, .35, .25))


def w_mantle(p):
    """Bends exactly like the sleeve underneath, so arms do not poke through; long hems stay with the body."""
    t, trunk = w_top(p), w_trunk(np.stack([p[:, 0], np.clip(p[:, 1], 1.12, 1.48), p[:, 2]], 1))
    k = smooth(.92, 1.20, p[:, 1])
    for n in 'LR':
        t['UpperArm.' + n] = t['UpperArm.' + n] + t.pop('Forearm.' + n) + t.pop('Hand.' + n)
    return {j: t.get(j, 0) * k + trunk.get(j, 0) * (1 - k) for j in {*t, *trunk}}


def exile():
    """The nameless exile (used when a save has no hero of its own): plain traveller, scarf and short cloak."""
    sl = dict(r=(.066, .053, .047, .050, .038), end=.92)
    body, bf = shirt(sleeves=sl)

    return head(dict(), dict(stubble=.35)) + [
        H.part(H.cropped, tris=5600, lo=(-.12, 1.56, -.14), hi=(.12, 1.85, .12)),
        body, pants(tris=3400),
        Part('TunicSand', lambda p: skirt_panel(p, .66), (-.24, .64, -.22), (.24, 1.06, .20), w_skirt(.90), .0045, 2200, detail=folds(.0030, False), paint=cloth((.82, .80, .77)), density=.8),
        Part('PonchoVest', mantle((1.265, 1.255, 1.235, 1.235), (1.140, 1.160, 1.200, 1.230), .012, 10, .008, .005), (-.35, 1.08, -.26), (.35, 1.55, .23), w_mantle, .0046, 4600, detail=folds(.0032, False), paint=cloth(), density=1.0),
        wrap([(1.500, .094, .090, -.012, -.010), (1.530, .080, .080, .008, -.012)], .022),
        gauntlet(.38, .92, (.0530, .0410)), knees(),
    ] + belt() + glove() + boots()


# file name -> (builder, colours used where the game does not recolour the model)
HEROES = {
    'luke_skywalker': (ilan, {'TunicSand': (.86, .78, .66), 'PonchoOchre': (.56, .26, .46), 'HairUmber': (.20, .16, .15), 'HairBrows': (.20, .16, .15)}),
    'sabine_wren': (nia, {'TunicSand': (.26, .32, .50), 'PonchoOchre': (.82, .60, .22), 'HairUmber': (.36, .20, .14), 'HairBrows': (.30, .17, .12)}),
    'din_djarin': (ranger, {'TunicSand': (.42, .42, .44), 'PonchoOchre': (.62, .36, .22)}),
    'boba_fett': (dax, {'TunicSand': (.42, .50, .32), 'PonchoOchre': (.62, .22, .18), 'HairUmber': (.62, .28, .12), 'HairBrows': (.60, .27, .12)}),
    'han_solo': (teo, {'TunicSand': (.24, .58, .56), 'PonchoOchre': (.80, .78, .72)}),
    'obi_wan_kenobi': (oren, {'TunicSand': (.30, .38, .44), 'PonchoOchre': (.66, .26, .20), 'HairUmber': (.80, .79, .77), 'HairBrows': (.78, .77, .75)}),
    'exile': (exile, {}),
}
