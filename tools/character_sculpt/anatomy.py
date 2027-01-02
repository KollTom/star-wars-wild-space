"""Body pieces shared by every hero: weights for the game skeleton, head, hands, boots, sleeves."""
import numpy as np
from sculpt import (F32, V, ball, both, box, cone, curve, cut, egg, metal_paint, mix, noise, paint, path, ridges, rod, smooth,
                    tube_y, union, Part)

JOINTS = ['Root', 'Hips', 'Spine', 'Chest', 'Neck', 'Head', 'Shoulder.L', 'UpperArm.L', 'Forearm.L', 'Hand.L',
          'Shoulder.R', 'UpperArm.R', 'Forearm.R', 'Hand.R', 'WeaponSocket.R', 'Thigh.L', 'Shin.L', 'Foot.L', 'Toe.L',
          'Thigh.R', 'Shin.R', 'Foot.R', 'Toe.R']
SHOULDER, ELBOW, WRIST = V(.19, 1.457, 0), V(.269, 1.177, -.01), V(.329, .928, .01)
HIP, KNEE, ANKLE, TOE = V(.1, .958, 0), V(.11, .519, .01), V(.115, .09, -.01), V(.115, .035, .11)


def side(p):
    """Mirror to the right half; returns the mirrored points and +1/-1."""
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def mirrored(w, p):
    """Weights written for the right side ('.R') applied to both by the sign of x."""
    r = (p[:, 0] >= 0).astype(F32)
    out = {}
    for n, v in w.items():
        if n.endswith('.R'):
            out[n] = out.get(n, 0) + v * r
            out[n[:-2] + '.L'] = v * (1 - r)
        else:
            out[n] = out.get(n, 0) + v
    return out


# ------------------------------------------------------------ weights

def w_trunk(p):
    y = p[:, 1]
    spine, chest, neck = smooth(1.02, 1.13, y), smooth(1.19, 1.31, y), smooth(1.49, 1.55, y)
    return {'Hips': 1 - spine, 'Spine': spine * (1 - chest), 'Chest': chest * (1 - neck), 'Neck': neck}


def _along(p, a, b):
    ab = b - a
    return (p - a) @ ab / (ab @ ab)


def w_arm(p):
    q = side(p)
    fore = smooth(-.16, .16, _along(q, ELBOW, WRIST) + 0.0)
    hand = smooth(-.10, .10, (q - WRIST) @ V(.24, -.97, .1) / .25)
    up = smooth(-.055, .045, (q - SHOULDER) @ V(.45, -.89, 0))
    w = {'Shoulder.R': 1 - up, 'UpperArm.R': up * (1 - fore), 'Forearm.R': up * fore * (1 - hand), 'Hand.R': up * fore * hand}
    return mirrored(w, p)


def w_top(p):
    """Torso with sleeves in one mesh: blend by where the shoulder starts."""
    q = side(p)
    # Outside the line from neck-shoulder point down to the armpit belongs to the arm.
    a = smooth(-.035, .035, q[:, 0] - (.150 + np.clip(1.40 - q[:, 1], 0, .5) * .16))
    out = {k: v * (1 - a) for k, v in w_trunk(p).items()}
    for k, v in w_arm(p).items():
        out[k] = out.get(k, 0) + v * a
    return out


def w_leg(p):
    q = side(p)
    shin = smooth(-.13, .13, _along(q, KNEE, ANKLE))
    foot = smooth(.12, .06, q[:, 1])
    toe = smooth(.075, .135, q[:, 2]) * foot
    leg = smooth(1.0, .84, q[:, 1])
    # Between the legs both thighs share the cloth.
    s = smooth(-.035, .035, p[:, 0])
    out = {'Hips': 1 - leg}
    for n, k in (('R', s), ('L', 1 - s)):
        out['Thigh.' + n] = leg * k * (1 - shin)
        out['Shin.' + n] = leg * k * shin * (1 - foot)
        out['Foot.' + n] = leg * k * shin * foot * (1 - toe)
        out['Toe.' + n] = leg * k * shin * foot * toe
    return out


def w_skirt(amount=.62):
    """Coat tails and tabards: hang from the hips and follow the nearer leg."""
    def fn(p):
        y = p[:, 1]
        leg = smooth(1.0, .76, y) * amount
        s = smooth(-.065, .065, p[:, 0])
        shin = smooth(.55, .15, y) * .45
        t = w_trunk(p)
        out = {k: v * (1 - leg) for k, v in t.items()}
        for n, k in (('R', s), ('L', 1 - s)):
            out['Thigh.' + n] = leg * k * (1 - shin)
            out['Shin.' + n] = leg * k * shin
        return out
    return fn


def fixed(**w):
    w = {k.replace('_', '.'): v for k, v in w.items()}
    return lambda p: mirrored({k: np.full(len(p), v, F32) for k, v in w.items()}, p)


def w_head(p):
    h = smooth(1.53, 1.60, p[:, 1])
    n = smooth(1.46, 1.52, p[:, 1]) * (1 - h)
    return {'Head': h, 'Neck': n, 'Chest': 1 - h - n}


HEAD = fixed(Head=1.0)

# ------------------------------------------------------------ head

EYE = V(.0315, 1.676, .0745)
EYE_R = .0158
LID_UP, LID_LO = .0055, .0047  # how far the lids open
MOUTH = 1.13  # mouth width; the mouth is drawn narrow and stretched sideways by this


def cranium(p, grow=0.0):
    """Skull above the hairline: identical for every hero so all hair styles and helmets fit."""
    return union(egg(p, (0, 1.722, -.010), (.0765 + grow, .083 + grow, .096 + grow)),
                 egg(p, (0, 1.675, -.022), (.068 + grow, .070 + grow, .076 + grow)), k=.03)


def face_field(jaw=1.0, chin=0.0, cheek=1.0, nose=1.0, brow=1.0, lips=1.0, neck=.052, age=0.0, nose_w=1.0):
    jaw, cheek, brow = (mix(1, v, .55) for v in (jaw, cheek, brow))  # people differ, but no one is a caricature

    def fn(p):
        q = side(p)
        m = q * V(1 / MOUTH, 1, 1)
        d = cranium(p)
        # One round oval from temples to chin; the jaw bone only shows a little in front of the ear
        d = union(d, egg(p, (0, 1.650, .022), (.0665 * mix(1, jaw, .7), .086, .068)), k=.022)
        d = union(d, path(q, [(.052 * jaw, 1.638, .000), (.043 * jaw, 1.605, .022), (.027 * jaw, 1.589 - chin * .5, .050), (.004, 1.586 - chin * .5, .064)], [.0135, .0140, .0165, .0170], k=.01), k=.026)
        d = union(d, egg(p, (0, 1.582 - chin, .072), (.018 * mix(1, jaw, .8), .0130, .014)), k=.026)
        # Full cheeks
        d = union(d, egg(q, (.035, 1.643, .055), (.022 * cheek, .021, .0165), (0, 32, 10)), k=.045)
        # Brow ridge, then eye sockets under it
        d = union(d, path(q, [(.008, 1.698, .080), (.034, 1.7015, .0765), (.057, 1.694, .057)],
                          [.0085 * brow, .0085 * brow, .0075], k=.008), k=.024)
        d = union(d, egg(q, (.053, 1.700, .032), (.022, .030, .034)), k=.03)
        d = cut(d, egg(q, (.033, 1.677, .101), (.0235, .0130, .0205), (0, 14, 0)), k=.019)
        d = cut(d, egg(q, (.0165, 1.679, .101), (.008, .012, .016)), k=.012)
        # Nose: bridge, tip, wings
        n = path(p, [(0, 1.695, .083), (0, 1.672, .0925), (0, 1.650, .1055 + .003 * nose)], [.0075, .0072, .0085 * nose], k=.006)
        n = union(n, ball(p, (0, 1.6468, .1080 + .003 * nose), .0086 * nose), k=.008)
        n = union(n, egg(q, (.0105 * nose_w, 1.6425, .0985), (.0072 * nose_w, .0066, .0092), (0, 20, 0)), k=.007)
        d = union(d, n, k=.012)
        d = cut(d, egg(q, (.0065 * nose_w, 1.6365, .1025), (.0034, .0030, .0052)), k=.003)
        # Mouth mound, lips and the line between them
        d = union(d, egg(p, (0, 1.6165, .078), (.031, .018, .022)), k=.018)
        up = path(m, [(0, 1.6205, .0985), (.0055, 1.6222, .0985), (.0215, 1.6176, .0875)], [.0040 * lips, .0046 * lips, .0018], k=.003)
        lo = path(m, [(0, 1.6115, .0975), (.010, 1.6118, .0955), (.0205, 1.6170, .0875)], [.0056 * lips, .0050 * lips, .0018], k=.003)
        d = union(d, up, k=.005)
        d = union(d, lo, k=.005)
        d = cut(d, path(m, [(0, 1.6163, .1045), (.009, 1.6168, .1030), (.0235, 1.6172, .0905)], [.0015, .0014, .0012]), k=.004)
        d = cut(d, egg(p, (0, 1.632, .1035), (.0032, .0075, .0035)), k=.004)       # philtrum
        d = cut(d, egg(p, (0, 1.5985, .0995), (.018, .0035, .007)), k=.008)         # under the lip
        if age:
            d = cut(d, path(q, [(.018, 1.643, .098), (.028, 1.628, .0895), (.032, 1.612, .078)], [.0012, .0022, .0010]), k=.007 * age)
        # Eyelids around the eyeball
        lid = ball(q, EYE, EYE_R + .0024)
        s = (q[:, 0] - EYE[0]) / .0165
        upper = EYE[1] + LID_UP * (1 - s * s) + .0010 * s
        lower = EYE[1] - LID_LO * (1 - s * s) + .0010 * s
        gap = np.maximum(q[:, 1] - upper, lower - q[:, 1])
        d = union(d, both(lid, -gap, k=.0016), k=.0045)
        d = np.where((gap < 0) & (q[:, 2] > .07), np.maximum(d, -(ball(q, EYE, EYE_R + .006))), d)
        # Ears
        e = egg(q, (.0785, 1.664, -.010), (.0085, .0300, .0185), (-8, -24, 6))
        e = cut(e, egg(q, (.0895, 1.667, -.004), (.0070, .0195, .0105), (-8, -24, 6)), k=.004)
        e = union(e, ball(q, (.0775, 1.660, .004), .0055), k=.006)
        d = union(d, e, k=.006)
        # Neck with throat and muscle lines
        nk = cone(p, (0, 1.44, -.016), (0, 1.62, -.012), neck * 1.10, neck * .92)
        nk = union(nk, path(q, [(.060, 1.625, -.012), (.018, 1.505, .036)], [.010, .010]), k=.028)
        nk = union(nk, egg(p, (0, 1.548, .040), (.008, .013, .008 + .004 * (jaw > 1))), k=.016)
        return union(d, nk, k=.026)
    return fn


def head_paint(lip=(.88, .62, .58), blush=.14, stubble=0.0, freckles=0.0, scar=False, lashes=.5, marks=None, age=0.0):
    def extra(p, n, c):
        q = side(p)
        x, y, f = q.T
        # Warm nose, cheeks, ears; cooler jaw
        def tint(mask, col):
            nonlocal c
            c = c * (1 + mask[:, None] * (V(*col) - 1))
        tint(np.exp(-(((x - .046) / .020) ** 2 + ((y - 1.646) / .015) ** 2)) * (f > .02) * blush * 2.2, (1.0, .70, .66))
        tint(np.exp(-((x / .014) ** 2 + ((y - 1.647) / .010) ** 2)) * (f > .08) * blush * 1.6, (1.0, .70, .66))
        tint(smooth(.074, .084, x) * (np.abs(y - 1.664) < .035) * .5, (1.0, .74, .68))
        # Lips
        x = x / MOUTH
        top = 1.6205 + .0032 * np.exp(-((x - .006) / .006) ** 2) + .0014 - x * .16
        bot = 1.6068 + 9.5 * x * x * 1.6
        m = smooth(.0008, -.0008, np.maximum(y - top, bot - y)) * smooth(.0245, .0215, x) * (f > .075)
        tint(m, lip)
        # Mouth line, nostrils and lash line
        tint(np.exp(-((y - 1.6165 - 1.6 * x * x) / .0010) ** 2) * smooth(.0265, .022, x) * (f > .075) * .80, (.40, .24, .23))
        x = q[:, 0]
        tint(smooth(.0045, .0025, np.linalg.norm(q - V(.0068, 1.6385, .1025), axis=1)) * .8, (.32, .18, .16))
        s = np.clip((x - EYE[0]) / .0165, -1.2, 1.2)
        up = EYE[1] + LID_UP * (1 - s * s) + .0010 * s
        lo = EYE[1] - LID_LO * (1 - s * s) + .0010 * s
        near = (np.abs(x - EYE[0]) < .0195) & (f > .06)
        tint(near * smooth(.0030, .0008, np.abs(y - up - .0004)) * lashes, (.16, .11, .10))
        tint(near * smooth(.0016, .0004, np.abs(y - lo)) * lashes * .55, (.42, .28, .26))
        tint(near * np.exp(-((y - up - .0066) / .0018) ** 2) * .35, (.62, .46, .42))   # lid crease
        tint(np.exp(-(((x - EYE[0]) / .021) ** 2 + ((y - 1.667) / .0055) ** 2)) * (f > .05) * (.08 + .25 * age), (.70, .52, .52))
        if stubble:
            b = smooth(1.634, 1.612, y + .25 * np.clip(.03 - x, 0, 1)) * smooth(1.553, 1.572, y) * (f > -.02)
            b = np.maximum(b, np.exp(-((y - 1.6295) / .0045) ** 2) * (x < .026) * (f > .08))
            tint(b * stubble * (.75 + .25 * np.clip(noise(p, 420), -1, 1)), (.52, .50, .52))
        if freckles:
            m = smooth(1.35, 1.75, noise(p, 480)) * np.exp(-((y - 1.652) / .016) ** 2) * (f > .03) * (x < .065)
            tint(m * freckles, (.62, .44, .36))
        if scar:
            t = np.abs((p[:, 0] - .047) + (p[:, 1] - 1.655) * .34)
            m = smooth(.0022, .0008, t) * smooth(.034, .026, np.abs(p[:, 1] - 1.664)) * (f > .02) * ~((np.abs(y - EYE[1]) < .008))
            tint(m * .8, (1.12, .80, .76))
        if marks:
            c = marks(p, n, c)
        return c
    return paint((.96, .905, .865), stroke=.022, edge=.03, cavity=.16, shade=.34, warm=.10, mottle=.018, extra=extra)


def brow_field(thick=1.0, arch=0.0):
    def fn(p):
        q = side(p)
        pts = curve([(.0130, 1.7012, .0920), (.029, 1.7028 + arch, .0905), (.046, 1.7022 + arch * .5, .0805), (.0590, 1.6950, .0640)], 9)
        r = np.array([.0030, .0042, .0046, .0045, .0043, .0039, .0033, .0025, .0014]) * mix(1, thick, .55) * .80
        d = path(q, pts, r, k=.002)
        return d - .0004 * np.sin(q[:, 0] * 900 + q[:, 1] * 700)
    return fn


def eyes(density=3.0):
    """Eyeballs and painted irises (own surface so the eye colour can be changed)."""
    def white(p, n, ao, bend, h):
        q = side(p)
        c = np.tile(V(.76, .745, .725), (len(p), 1))
        shade = smooth(EYE[1] + .009, EYE[1] + .001, q[:, 1])
        c *= (.58 + .42 * shade)[:, None]
        corner = smooth(.010, .016, np.abs(q[:, 0] - EYE[0]))
        return c * (1 - corner[:, None] * V(.10, .26, .26))

    def iris(p, n, ao, bend, h):
        q = side(p)
        r = np.hypot(q[:, 0] - EYE[0], q[:, 1] - EYE[1]) / .0086
        a = np.arctan2(q[:, 1] - EYE[1], q[:, 0] - EYE[0])
        lum = .62 + .30 * smooth(EYE[1] + .004, EYE[1] - .005, q[:, 1]) + .10 * np.sin(a * 13) * (r > .5)
        lum *= 1 - .75 * smooth(.84, 1.0, r)
        lum *= smooth(.40, .50, r)
        c = np.repeat(lum[:, None], 3, 1)
        glint = smooth(.0024, .0014, np.hypot(q[:, 0] - EYE[0] + .0022 * np.sign(p[:, 0]) * -1, q[:, 1] - EYE[1] - .0030))
        return c + glint[:, None]

    lo, hi = (-.05, 1.655, .055), (.05, 1.697, .096)
    return [
        Part('EyeWhite', lambda p: ball(side(p), EYE, EYE_R), lo, hi, HEAD, .0014, 700, paint=white, density=density),
        Part('EyeIris', lambda p: both(ball(side(p), EYE, EYE_R + .0005), np.hypot(side(p)[:, 0] - EYE[0], side(p)[:, 1] - EYE[1]) - .0086 + (p[:, 2] < .07) * 1.0),
             lo, hi, HEAD, .0011, 500, paint=iris, density=density * 1.6),
    ]


def head(face=None, skin=None, brow=1.0, arch=0.0, density=2.6, tris=6500, bottom=1.45):
    return [
        Part('SkinWarm', face_field(**(face or {})), (-.10, bottom, -.12), (.10, 1.815, .125), w_head, .0019, tris,
             paint=head_paint(**(skin or {})), density=density),
        Part('HairBrows', brow_field(brow, arch), (-.07, 1.686, .045), (.07, 1.716, .105), HEAD, .0013, 700,
             paint=hair_paint(), density=2.0),
    ] + eyes()


def hair_paint(scale=(150, 12, 150)):
    """Clumped strands, lighter on the crown."""
    def fn(p, n, ao, bend, h):
        s = noise(p + noise(p, 16)[:, None] * .016, scale)
        lum = (.80 + .13 * np.round(s * 1.6) / 1.6) * (1 - .55 * (1 - ao)) + .10 * np.clip(n[:, 1], 0, 1) + .12 * smooth(.1, .5, bend) + np.clip(h * 45, -.25, .1)
        return lum[:, None] * V(1.0, .97, .94)
    return fn


# ------------------------------------------------------------ hands

def _hand_local(p):
    """a: along the hand from the wrist, s: towards the back of the hand, f: towards the thumb."""
    q = side(p) - WRIST
    a = V(.2388, -.9659, .0996)
    a = a / np.linalg.norm(a)
    f = V(0, .1, .97)
    f = f - a * (f @ a)
    f = f / np.linalg.norm(f)
    s = np.cross(a, f)
    s = s if s[0] > 0 else -s
    return np.stack([q @ a, q @ s, q @ f], 1).astype(F32)


def hand_field(p, grow=0.0, slim=1.0):
    q = _hand_local(p)
    g = grow
    d = box(q, (.050, .011, -.002), (.037, .0135 * slim + g, .036 * slim + g), (0, 0, 0), r=.0125 * slim)
    d = union(d, cone(q, (-.02, 0, 0), (.022, .006, 0), .0235 * slim + g, .023 * slim + g), k=.02)
    # Fingers wrap loosely around the grip axis, which runs forward through the palm.
    for i, (f, L, r) in enumerate(((.026, .97, 1.0), (.0085, 1.06, 1.03), (-.009, 1.0, .98), (-.0255, .82, .88))):
        r = r * .0098 * slim + g
        curl = 1.0 + .10 * i
        k0 = np.array([.083 - .004 * abs(i - 1), .010, f])
        pts = [k0]
        for ang, ln in ((28, .036), (78, .025), (128, .021)):
            a = np.radians(ang * curl)
            pts.append(pts[-1] + np.array([np.cos(a), -np.sin(a), -.0015 * i]) * ln * L)
        fg = path(q, pts, [r * 1.05, r, r * .94, r * .82], k=.003)
        d = union(d, fg, k=.0075)
        d = union(d, ball(q, tuple(k0 + [-.002, .004, 0]), r * 1.02), k=.007)
    th = path(q, [(.016, .004, .022), (.043, -.006, .041), (.066, -.020, .043), (.084, -.032, .036)],
              [.0150 * slim + g, .0125 * slim + g, .0108 * slim + g, .0090 * slim + g], k=.006)
    return union(d, th, k=.012)


HAND_BOX = ((-.43, .775, -.07), (.43, .96, .10))


def glove(mat='LeatherDark', cuff=1.0, tris=5200, slim=1.0, bare=False, pt=None):
    """Both hands. bare=True gives skin with nails instead of a glove."""
    def field(p):
        return hand_field(p, 0.0 if bare else .0008, slim)

    def detail(p):
        q = _hand_local(p)
        if bare:
            return -.0006 * np.exp(-((q[:, 1] - .024) / .004) ** 2) * (np.sin(q[:, 2] * 340) > .8)
        seam = np.exp(-((np.abs(q[:, 1] - .010)) / .0011) ** 2) * (q[:, 0] < .085)
        pad = smooth(.004, .002, np.abs(np.abs(q[:, 0] - .052) - .018)) * (q[:, 1] > .015) * (np.abs(q[:, 2]) < .026)
        return -.0010 * seam - .0009 * pad + .0007 * ridges(p, 60) - .0006
    pnt = pt or (head_paint() if bare else paint(stroke=.05, edge=.20, cavity=.30))
    lo, hi = HAND_BOX
    out = []
    for sx in (1, -1):
        l = (lo[0], lo[1], lo[2]) if sx < 0 else (.25, lo[1], lo[2])
        h = (-.25, hi[1], hi[2]) if sx < 0 else (hi[0], hi[1], hi[2])
        out.append(Part('SkinWarm' if bare else mat, field, l, h, w_arm, .0025, tris // 2, detail=detail, paint=pnt, density=1.5))
    return out


def on_arm(t0, t1, r0, r1, flare=0.0):
    """Tube over the forearm between fractions of elbow->wrist."""
    a, b = ELBOW + (WRIST - ELBOW) * t0, ELBOW + (WRIST - ELBOW) * t1
    return lambda p: rod_taper(side(p), a, b, r0, r1)


def rod_taper(q, a, b, ra, rb, bevel=.003):
    a, b = V(*a), V(*b)
    ab = b - a
    L = float(np.linalg.norm(ab))
    ab = ab / L
    t = (q - a) @ ab
    rad = np.linalg.norm(q - a - t[:, None] * ab, axis=1)
    r = ra + (rb - ra) * np.clip(t / L, 0, 1)
    dx, dy = rad - r + bevel, np.abs(t - L / 2) - L / 2 + bevel
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - bevel


# ------------------------------------------------------------ clothes

def sleeve(p, r=(.068, .054, .046, .050, .036), end=.96, flare=0.0):
    """Shoulder ball, upper arm, elbow, forearm. end = fraction down the forearm where the cloth stops."""
    q = side(p)
    e = ELBOW + (WRIST - ELBOW) * end
    mid = ELBOW + (WRIST - ELBOW) * .28
    d = ball(q, SHOULDER + V(-.008, -.030, -.002), r[0] * .92)
    d = union(d, path(q, [SHOULDER + V(.004, -.045, 0), SHOULDER + (ELBOW - SHOULDER) * .5 + V(.003, 0, .004), ELBOW, mid, e],
                      [r[0] * .93, r[1], r[2], r[3], r[4] + flare], k=.02), k=.02)
    return d


def torso(p, chest=1.0, waist=1.0, belly=0.0, hips=1.0, bust=0.0, collar=.060, top=1.525):
    rows = [(.86, .150 * hips, .098, .108, -.004), (.95, .160 * hips, .104, .118, -.006), (1.05, .142 * waist, .098 + belly, .098, 0),
            (1.13, .137 * waist, .100 + belly, .092, .002), (1.24, .156 * chest, .112 + belly * .6, .104, 0), (1.33, .172 * chest, .118, .114, -.004),
            (1.41, .170 * chest, .104, .112, -.010), (1.465, .118, .076, .090, -.014), (1.50, collar + .012, collar + .008, collar + .010, -.014),
            (top, collar, collar, collar, -.012)]
    d = tube_y(p, rows, 2.25)
    q = side(p)
    # Chest and shoulder muscles, so the shoulders slope from the neck instead of poking out
    d = union(d, path(q, [(.045, 1.500, -.016), (.105, 1.466, -.014), (.165, 1.436, -.008)], [.030, .035, .042]), k=.05)
    d = union(d, egg(q, (.076, 1.355, .066 + bust * .02), (.070 * chest, .058, .046 + bust * .018)), k=.03)
    d = union(d, egg(q, (.085, 1.375, -.072), (.070, .085, .040)), k=.04)
    return d


def top_field(sleeves=None, blend=.045, **kw):
    s = sleeves or {}

    def fn(p):
        q = side(p)
        t, a = torso(p, **kw), sleeve(p, **s)
        k = mix(.012, blend, smooth(1.36, 1.46, q[:, 1]))
        h = np.maximum(k - np.abs(t - a), 0) / k
        return np.minimum(t, a) - h * h * k * .25
    return fn


def folds(strength=.0022, seams=True, pull=1.0):
    """Cloth creases that gather at the elbow, armpit, waist and knee."""
    def fn(p):
        q = side(p)
        x, y, f = q.T
        near = lambda c, r: np.exp(-(((q - V(*c)) / r) ** 2).sum(1))
        m = .30 + .9 * near(ELBOW, .07) + .8 * near((.15, 1.36, 0), .07) + .7 * np.exp(-((y - 1.10) / .06) ** 2) \
            + .9 * near(KNEE, .08) + .6 * near((.06, .90, .05), .08)
        warp = p + noise(p, 7)[:, None] * .02
        h = ridges(warp, (13, 34, 13), .4) * m * strength * pull
        h += .0005 * noise(p, 46)
        if seams:
            h -= .0014 * np.exp(-((f + .004) / .0013) ** 2) * (np.abs(x) > .05)
        return h
    return fn


def trousers(p, thigh=1.0, calf=1.0, loose=0.0, hips=1.0, end=.36):
    q = side(p)
    rows = [(.90, .148 * hips, .092, .112, -.006), (.98, .158 * hips, .102, .114, -.004), (1.07, .145, .098, .100, 0)]
    d = tube_y(p, rows, 2.2)
    d = union(d, egg(q, (.075, .925, -.052), (.075 * hips, .075, .068)), k=.04)
    leg = path(q, [(.092, .93, -.002), (.106, .74, .008), KNEE + V(0, .02, .006), (.113, .38, -.014), (.115, .24, -.018), (.115, .12, -.010)],
               [.088 * thigh, .076 * thigh + loose * .4, .056 + loose, .058 * calf + loose, .048 * calf + loose, .040 + loose], k=.03)
    d = union(d, leg, k=.035)
    return np.maximum(d, end - p[:, 1])


def boot_field(top=.40, flare=1.0, bulk=0.0):
    b = bulk

    def fn(p):
        q = side(p)
        d = path(q, [(.113, top - .02, -.012), (.114, .30, -.020), (.115, .17, -.014), (.115, .10, -.006)],
                 [.073 * flare + b, .065 + b, .050 + b, .047 + b], k=.02)
        d = np.maximum(d, q[:, 1] - top)
        ft = path(q, [(.115, .062, -.040), (.116, .066, .030), (.118, .052, .100), (.119, .044, .142)], [.046 + b, .047 + b, .045 + b, .038 + b], k=.02)
        ft = np.maximum(ft, .022 - q[:, 1])
        d = union(d, ft, k=.03)
        return d
    return fn


def sole_field(bulk=0.0, h=.028):
    def fn(p):
        q = side(p)
        x, y, f = (q - V(.118, 0, .045)).T
        w = .046 + bulk + .008 * smooth(-.06, .07, f) - .020 * smooth(.09, .145, f)
        r2 = np.hypot(np.maximum(np.abs(f) - .085 + 0 * f, 0), x * .125 / (w * 2.2) * 1.0)
        plan = np.hypot(np.maximum(np.abs(f) - (.138 - w), 0), np.abs(x)) - w
        d = np.maximum(plan, np.abs(y - h / 2) - h / 2)
        arch = box(q, (.118, 0, -.012), (.08, .009, .016), r=.003)
        return cut(d, arch, k=.004) + 0 * r2
    return fn


def boots(top=.40, flare=1.0, bulk=0.0, straps=(.34, .22, .115), tris=5200):
    def detail(p):
        q = side(p)
        y, f = q[:, 1], q[:, 2]
        h = .0014 * ridges(p, (16, 44, 16), .4) * np.exp(-((y - .14) / .06) ** 2)
        h -= .0012 * np.exp(-((q[:, 0] - .115) / .0014) ** 2) * (f < 0)
        h -= .0014 * np.exp(-(np.abs(f - .085 + (y - .06) * .5) / .0014) ** 2) * (y < .10)
        return h + .0003 * noise(p, 90)

    def strap(p):
        q = side(p)
        base = boot_field(top, flare, bulk)(p)
        d = np.maximum(base - .0055, -(base + .004))
        s = None
        for y in straps:
            w = np.abs(q[:, 1] - y - (q[:, 2]) * .12) - .0085
            s = w if s is None else np.minimum(s, w)
        return both(d, s, k=.003)

    def buckles(p):
        q = side(p)
        d = None
        for y in straps:
            x0 = .115 + (.062 if y > .3 else .058 if y > .2 else .050) + bulk
            b = box(q, (x0, y, -.012), (.005, .0125, .011), r=.003)
            b = cut(b, box(q, (x0 + .005, y, -.012), (.004, .0072, .006), r=.001))
            d = b if d is None else np.minimum(d, b)
        return d
    lo, hi = (-.20, -.005, -.13), (.20, top + .012, .20)
    parts = [
        Part('LeatherDark', boot_field(top, flare, bulk), lo, hi, w_leg, .0038, tris, detail=detail,
             paint=paint(stroke=.06, edge=.18, cavity=.35, warm=.08, extra=dusty(.16)), density=.9),
        Part('LeatherDark', sole_field(bulk), (-.20, -.004, -.12), (.20, .036, .21), w_leg, .0038, 1100,
             paint=paint((.52, .50, .48), edge=.25), density=.7),
    ]
    if straps:
        parts += [Part('LeatherDark', strap, lo, hi, w_leg, .0032, 2200, paint=paint((.62, .60, .58), edge=.25), density=.8),
                  Part('TrimBrass', buckles, (-.20, min(straps) - .02, -.04), (.20, max(straps) + .02, .02), w_leg, .0022, 900, paint=metal(), density=1.2)]
    return parts


def dusty(amount):
    """Sand on the lower legs."""
    def fn(p, n, c):
        m = smooth(.30, .0, p[:, 1]) * amount * (1 + .5 * noise(p, 22))
        return c + np.clip(m, 0, 1)[:, None] * (V(.95, .86, .72) - c)
    return fn


metal = metal_paint


def belt(y=1.045, h=.024, r=(.150, .106, .108), tilt=0.0, pouches=((.105, .1), (.150, -.02), (.110, -.085)), buckle=True, hips=1.0, both_sides=True):
    """Belt with buckle and pouches; pouches are (x, f) on the right, mirrored unless both_sides is False."""
    rows = lambda g: [(y - .10, r[0] * hips + g, r[1] + g, r[2] + g, -.002), (y + .10, r[0] * hips + g, r[1] + g, r[2] + g, -.002)]

    def band(p):
        d = tube_y(p, rows(.006), 2.25)
        return both(np.maximum(d, -(d + .012)), np.abs(p[:, 1] - y - p[:, 0] * tilt) - h, k=.004)

    def pouch(p):
        q = side(p) if both_sides else p
        d = None
        for x, f in pouches:
            ang = np.degrees(np.arctan2(x, f if abs(f) > 1e-3 else 1e-3))
            c = (x + .020 * np.sin(np.radians(ang)), y - .020 + x * tilt, f + .020 * np.cos(np.radians(ang)))
            b = box(q, c, (.026, .034, .018), (0, ang, 0), r=.009)
            flap = box(q, (c[0], c[1] + .016, c[2]), (.029, .017, .0215), (0, ang, 0), r=.006)
            b = union(b, flap, k=.002)
            d = b if d is None else np.minimum(d, b)
        return d

    def clasp(p):
        f = r[1] + .010
        b = box(p, (0, y, f), (.030, .027, .008), r=.006)
        b = cut(b, box(p, (0, y, f + .009), (.021, .018, .005), r=.004))
        b = union(b, rod(p, (0, y, f - .004), (0, y, f + .009), .011))
        q = side(p)
        for x, ff in pouches:
            ang = np.arctan2(x, ff if abs(ff) > 1e-3 else 1e-3)
            c = V(x + .040 * np.sin(ang), y - .013 + x * tilt, ff + .040 * np.cos(ang))
            b = np.minimum(b, ball(q if both_sides else p, c, .0058))
        return b
    lo, hi = (-.24, y - .085, -.20), (.24, y + .06, .19)
    out = [Part('LeatherDark', band, lo, hi, w_trunk, .0035, 1500, detail=lambda p: -.0010 * smooth(.0016, .0008, np.abs(np.abs(p[:, 1] - y - p[:, 0] * tilt) - h * .72)),
                paint=paint((.70, .68, .66), edge=.28), density=.9)]
    if pouches:
        out.append(Part('LeatherDark', pouch, lo, hi, fixed(Hips=1.0), .0032, 2600, detail=lambda p: .0004 * noise(p, 70), paint=paint(edge=.24, cavity=.42), density=.9))
    if buckle:
        out.append(Part('TrimBrass', clasp, lo, hi, w_trunk, .0024, 1300, paint=metal(), density=1.2))
    return out


def tapered(base, y0, y1, k=.003):
    """Clip a field to a height band."""
    return lambda p: both(base(p), np.maximum(y0 - p[:, 1], p[:, 1] - y1), k=k)


def shoulder_plate(layers=3, r=.082, side_sign=0, drop=.032, start=.012):
    """Overlapping curved plates sitting on the shoulder. side_sign: +1 right, -1 left, 0 both."""
    def fn(p):
        q = side(p) if side_sign == 0 else p * V(side_sign, 1, 1)
        d = None
        c = SHOULDER + V(-.010, -.026, 0)
        for i in range(layers):
            g = r + .004 * (layers - i)
            cc = c + V(.012, -.030, 0) * i
            s = egg(q, cc, (g, g, g * 1.04))
            s = np.maximum(s, -(s + .0085))
            top = (q - cc) @ V(.62, .785, 0)
            lo_edge = g * (.18 if i else .06)
            s = both(s, lo_edge - top - .10 * np.abs(q[:, 2]) * 0, k=.004)
            if i:
                s = both(s, top - g * .93, k=.004)
            d = s if d is None else np.minimum(d, s)
        return d
    lo = (.10 if side_sign > 0 else -.30, 1.32, -.115)
    hi = (-.10 if side_sign < 0 else .30, 1.565, .115)
    return fn, lo, hi


def goggles_field(p, y=1.742, tilt=0):
    q = side(p)
    c = V(.032, y, .088)
    d = rod(q, c + V(0, 0, -.018), c + V(.004, .003, .012), .0235, .004)
    d = cut(d, rod(q, c + V(.002, .002, .006), c + V(.006, .004, .03), .0180))
    return union(d, box(p, (0, y, .092), (.012, .006, .006), r=.003), k=.004)

