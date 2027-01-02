"""Heads of the townspeople, sculpted like the heroes' heads, painted into one small atlas each.

build_townspeople.py joins them to the bodies. To look at one: python3 tools/character_sculpt/town_faces.py [names], which prints the files.
"""
import os
import sys
import tempfile

for v in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS'):
    os.environ.setdefault(v, '1')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
import hair as H  # noqa: E402
from anatomy import cranium, head, side  # noqa: E402
from build_heroes import rigid  # noqa: E402
from sculpt import F32, Part, V, both, curve, cut, egg, noise, path, smooth, union  # noqa: E402
from anatomy import HEAD, hair_paint  # noqa: E402

OUT = os.path.join(tempfile.gettempdir(), 'town_faces')


def hair(field, tris=3600, **k):
    return H.part(field, tris=tris, **k)


def fringe_of_hair(p):
    """What is left on a bald head."""
    d = H.cap(p, .007, front=1.90, temple=1.90, burn=1.676, nape=1.600)
    return both(both(d, p[:, 1] - 1.712, k=.006), p[:, 2] - .012, k=.006)


def parted(p):
    """Centre parting, combed down past the ears; meant for under a scarf."""
    d = H.cap(p, .010, .002, front=1.764, temple=1.735, burn=1.66, nape=1.585)
    for i in range(5):
        t = i / 4
        d = union(d, H.lock(p, [(.004, 1.800 - .030 * t, .070 - .110 * t), (.050, 1.778 - .02 * t, .068 - .105 * t), (.086, 1.700, .040 - .085 * t), (.084, 1.615, .020 - .080 * t)], .017, .008, .5, (1, .4, 0), mirror=True), k=.007)
    return cut(d, path(p, [(0, 1.775, .100), (0, 1.830, .02), (0, 1.80, -.08)], [.0026] * 3), k=.004)


def walrus(p):
    d = H.lock(p, [(0, 1.6330, .1010), (.020, 1.6300, .1010), (.042, 1.6130, .0880), (.054, 1.5790, .0740)], .0125, .0040, .8, (0, 0, 1), mirror=True)
    return union(d, egg(p, (0, 1.628, .098), (.024, .0095, .013)), k=.008)


def curled(p):
    return H.lock(p, [(0, 1.6310, .1010), (.018, 1.6290, .0990), (.038, 1.6200, .0860), (.052, 1.6300, .0750), (.054, 1.6420, .0740)], .0062, .0020, .85, (0, 0, 1), mirror=True)


def long_beard(p):
    """Down to the belt buckle, in strands."""
    full = H.beard('full').field
    d = full(p)
    for x, l, f in ((0, .300, .010), (.018, .270, .006), (-.018, .280, .006), (.036, .215, -.002), (-.036, .205, -.002)):
        d = union(d, H.lock(p, [(x, 1.575, .070 + f), (x * 1.15, 1.50, .098 + f), (x * .95, 1.42, .122 + f), (x * .4, 1.575 - l, .140 + f)], .027, .004, .7, (0, 0, 1)), k=.012)
    d = union(d, H.lock(p, [(0, 1.6320, .1010), (.020, 1.6290, .1000), (.040, 1.6050, .0900), (.046, 1.5400, .0980), (.034, 1.4900, .1120)], .0088, .0030, .8, (0, 0, 1), mirror=True), k=.006)
    return cut(d, egg(p, (0, 1.6155, .104), (.0215, .0065, .030)), k=.004)


def whiskers(field, lo=(-.09, 1.52, -.03), hi=(.09, 1.70, .14), tris=1700):
    return Part('Beard', field, lo, hi, HEAD, .0020, tris, detail=H.strands((170, 26, 170), .0013), paint=hair_paint((170, 30, 170)), density=1.6)


def hunter_marks(p, n, c):
    """White Togruta markings: brow wings, cheek bars, a diamond on the forehead."""
    q = side(p)
    x, y, f = q.T
    m = smooth(.0052, .0042, np.abs(y - 1.716 - .55 * (x - .034) * (x > .034) + .25 * (.034 - x) * (x < .034))) * smooth(.012, .015, x) * smooth(.062, .058, x)
    m = np.maximum(m, smooth(.0075, .0062, np.abs(x - .052 - .35 * (1.640 - y))) * smooth(.024, .020, np.abs(y - 1.630)))
    m = np.maximum(m, smooth(.011, .009, x * 1.4 + np.abs(y - 1.742) * .7))
    m = np.maximum(m, smooth(.0060, .0048, x) * smooth(.012, .010, np.abs(y - 1.592)))
    m = m * (f > .0)
    return c * (1 - m[:, None]) + V(1.15, 1.42, 1.75) * m[:, None]


def tattoos(p, n, c):
    """Zabrak lines: brow to temple, down each cheek, chin bars."""
    q = side(p)
    x, y, f = q.T
    m = smooth(.0040, .0026, np.abs(y - 1.728 + .22 * x)) * smooth(.008, .012, x)
    m = np.maximum(m, smooth(.0040, .0026, np.abs(y - 1.744 + .30 * x)) * smooth(.020, .024, x))
    m = np.maximum(m, smooth(.0036, .0024, np.abs(x - .040 - .55 * (1.640 - y) * (y < 1.640))) * smooth(1.650, 1.646, y) * smooth(1.592, 1.597, y))
    m = np.maximum(m, smooth(.0036, .0024, np.abs(x - .055 - .40 * (1.640 - y) * (y < 1.640))) * smooth(1.660, 1.656, y) * smooth(1.606, 1.611, y))
    m = np.maximum(m, smooth(.0030, .0020, np.abs(x - .008)) * smooth(1.600, 1.597, y) * smooth(1.570, 1.574, y))
    m = m * (f > -.01)
    return c * (1 - .78 * m[:, None])


def grease(p, n, c):
    m = smooth(.35, .8, noise(p, 60)) * (np.exp(-(((p[:, 0] - .045) / .022) ** 2 + ((p[:, 1] - 1.640) / .012) ** 2)) + np.exp(-(((p[:, 0] + .030) / .024) ** 2 + ((p[:, 1] - 1.728) / .010) ** 2))) * (p[:, 2] > 0)
    return c * (1 - .75 * np.clip(m * 1.6, 0, 1)[:, None])


def soot(p, n, c):
    m = smooth(.1, .9, noise(p, 38)) * smooth(-.02, .06, p[:, 2]) * smooth(1.60, 1.70, p[:, 1])
    return c * (1 - .50 * m[:, None])


LIP, BLUE_LIP = (.80, .40, .38), (.40, .50, .78)
WOMAN = dict(chin=-.003, nose=.86, nose_w=.88, brow=.60, lips=1.28, neck=.043)

# Colours are linear, like the materials of the bodies. "skin" is also the colour of the hands.
FACES = {
    'frontier': dict(skin=(.205, .105, .060), hair=(.018, .013, .011), iris=(.10, .05, .02), face=dict(nose=1.15, brow=1.05), brow=1.35, parts=lambda: [H.beard('full')]),
    'scout': dict(skin=(.035, .235, .270), hair=(.012, .085, .13), iris=(.70, .38, .03), face=dict(WOMAN, jaw=.84), paint=dict(lip=BLUE_LIP, blush=.03, lashes=.8), brow=.6, arch=.002, parts=lambda: H.STYLES['lekku']()),
    'barkeep': dict(skin=(.440, .235, .155), hair=(.230, .080, .022), iris=(.10, .20, .26), face=dict(jaw=1.20, cheek=1.22, neck=.064, brow=1.25, nose=1.30, nose_w=1.25), paint=dict(blush=.30, age=.5, stubble=.15), brow=1.5, parts=lambda: [hair(fringe_of_hair, 2400), whiskers(walrus)]),
    'grocer': dict(skin=(.300, .155, .090), hair=(.030, .016, .011), iris=(.12, .07, .02), face=dict(WOMAN, jaw=.90, cheek=1.12), paint=dict(lip=LIP, blush=.24, lashes=.8), brow=.75, arch=.002, parts=lambda: [hair(parted)]),
    'outfitter': dict(skin=(.480, .130, .045), hair=(.030, .055, .16), iris=(.08, .32, .55), face=dict(WOMAN, jaw=.84), paint=dict(lip=(.42, .40, .55), blush=.05, lashes=.8, marks=hunter_marks), brow=.45, arch=.003, parts=lambda: []),
    'gambler': dict(skin=(.440, .250, .165), hair=(.075, .035, .016), iris=(.10, .20, .28), face=dict(jaw=1.04, chin=.003), paint=dict(stubble=.60, blush=.10), brow=1.1, parts=lambda: [hair(H.swept, 4600)]),
    'noble': dict(skin=(.500, .295, .205), hair=(.270, .250, .230), iris=(.14, .10, .05), face=dict(jaw=1.18, cheek=1.25, neck=.062, nose=1.10, nose_w=1.10), paint=dict(blush=.32, age=.6), brow=.9, arch=.004, parts=lambda: [hair(H.elder, 3000), H.beard('goatee'), whiskers(curled)]),
    'farmer': dict(skin=(.370, .180, .105), hair=(.420, .380, .320), iris=(.10, .20, .28), face=dict(jaw=.98, cheek=1.05, age=1.0), paint=dict(age=1.0, blush=.22), brow=1.3, parts=lambda: [hair(lambda p: H.cap(p, .009), 2400), H.beard('trimmed')]),
    'mechanic': dict(skin=(.400, .215, .135), hair=(.310, .070, .014), iris=(.09, .28, .12), face=dict(WOMAN, jaw=.88), paint=dict(lip=LIP, blush=.22, lashes=.6, freckles=.55, marks=grease), brow=.8, arch=.002, parts=lambda: [H.part(H.style_ponytail()[0].field, tris=4600, lo=(-.12, 1.53, -.225), hi=(.12, 1.86, .12))]),
    'foreman': dict(skin=(.160, .078, .044), hair=(.030, .026, .025), iris=(.06, .03, .015), face=dict(jaw=1.16, cheek=1.12, neck=.064, nose=1.15, nose_w=1.25, brow=1.3), paint=dict(age=.4), brow=1.4, parts=lambda: [hair(lambda p: H.cap(p, .005), 2000), H.beard('trimmed')]),
    'smith': dict(skin=(.285, .145, .085), hair=(.016, .012, .010), iris=(.14, .07, .025), face=dict(jaw=1.14, neck=.066, nose=1.15, nose_w=1.1, brow=1.3), paint=dict(marks=soot), brow=1.5, parts=lambda: [hair(lambda p: H.cap(p, .005), 2000), H.beard('full')]),
    'pilot': dict(skin=(.120, .055, .032), hair=(.010, .008, .007), iris=(.05, .03, .015), face=dict(jaw=.92, nose_w=1.10, lips=1.25, brow=.8, neck=.047), paint=dict(scar=True), brow=.9, parts=lambda: [hair(H.cropped)]),
    'courier': dict(skin=(.470, .230, .120), hair=(.050, .022, .014), iris=(.62, .30, .02), face=dict(jaw=.93, cheek=1.08, neck=.047), paint=dict(marks=tattoos), brow=.6, parts=lambda: []),
    'ranger': dict(skin=(.285, .145, .088), hair=(.060, .030, .016), iris=(.10, .24, .16), face=dict(jaw=.95), paint=dict(age=.3), brow=1.1, parts=lambda: []),
    'hermit': dict(skin=(.480, .290, .205), hair=(.620, .600, .560), iris=(.18, .36, .50), face=dict(jaw=.95, age=1.0, nose=1.15), paint=dict(age=1.0, blush=.24), brow=1.7, parts=lambda: [hair(H.elder, 3400), whiskers(long_beard, (-.10, 1.255, -.03), (.10, 1.70, .18), 3400)]),
    'deserter': dict(skin=(.460, .265, .180), hair=(.150, .095, .050), iris=(.11, .23, .33), face=dict(jaw=1.02, age=.5), paint=dict(stubble=.75, age=1.0, scar=True, blush=.16), brow=1.1, parts=lambda: [hair(H.cropped)]),
    'citizen': dict(skin=(.240, .120, .072), hair=(.016, .011, .010), iris=(.11, .06, .02), face=dict(WOMAN, jaw=.86), paint=dict(lip=LIP, blush=.14, lashes=.9), brow=.7, arch=.002, parts=lambda: []),
}


def coloured(part, look):
    """Everything in one texture, so a whole head is one material."""
    key = {'SkinWarm': 'skin', 'Skin': 'skin', 'HairUmber': 'hair', 'HairBrows': 'hair', 'Beard': 'hair', 'EyeIris': 'iris'}.get(part.mat)
    col = look[key] if key else {'Leather': (.115, .060, .035), 'Brass': (.42, .27, .085)}.get(part.mat, (.80, .78, .74))
    col = np.array(col, F32) ** (1 / 2.2)
    base = part.paint
    part.paint = lambda *a: np.clip(base(*a) * col * 1.08, 0, 1)
    part.mat = 'Face'
    return part


def build(name):
    """GLB of one head, in the heroes' proportions; returns its path."""
    look = FACES[name]
    path_ = os.path.join(OUT, name + '.glb')
    here = os.path.dirname(os.path.abspath(__file__))
    if os.path.exists(path_) and os.path.getmtime(path_) > max(os.path.getmtime(os.path.join(here, f)) for f in os.listdir(here)):
        return path_
    parts = head(look['face'], look.get('paint'), look['brow'], look.get('arch', 0.0), density=2.2, tris=4600, bottom=1.43) + look['parts']()
    os.makedirs(OUT, exist_ok=True)
    rigid(path_, 'Face', [coloured(p, look) for p in parts], {'Face': dict(color=(1, 1, 1), rough=.62)}, 512)
    return path_


if __name__ == '__main__':
    for n in sys.argv[1:] or FACES:
        print(build(n))
