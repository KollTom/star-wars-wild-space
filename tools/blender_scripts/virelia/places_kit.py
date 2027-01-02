# Building parts for the places of Virelia: old temple masonry, timber houses, decks and stairs in the trees, crystals.
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(1, os.path.join(HERE, "..", "ignis"))
import virelia_land as vland

spec = importlib.util.spec_from_file_location("ignis_places_kit", os.path.join(HERE, "..", "ignis", "build_places.py"))
ip = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ip)
from build_marks import *

bm, kit, stations = ip.bm, ip.kit, ip.stations
bm.CENTRES = dict(vland.CENTRES, emerald_outpost=vland.TOWN, vista=vland.VISTA)
kit.OUT = os.path.join(kit.ROOT, "assets", "models", "worlds", "virelia")
kit.SUN = Vector((-0.52, 0.66, 0.38)).normalized()
kit.PAINTS.update({"moss": ((0.52, 0.49, 0.42), (0.36, 0.35, 0.30), (0.43, 0.50, 0.25)), "wet": ((0.38, 0.40, 0.36), (0.25, 0.28, 0.26), (0.33, 0.43, 0.22)), "ridge": ((0.60, 0.52, 0.42), (0.42, 0.355, 0.29), (0.50, 0.50, 0.30))})

GREY = (0.605, 0.585, 0.485)    # old temple stone
GREY_D = (0.49, 0.50, 0.425)
PALE_G = (0.71, 0.68, 0.555)
MOSS = (0.47, 0.53, 0.33)
OAK = (0.60, 0.43, 0.29)        # timber
OAK_D = (0.40, 0.28, 0.19)
SHINGLE = (0.50, 0.375, 0.285)
THATCH = (0.68, 0.57, 0.38)
LIME = (0.86, 0.78, 0.62)       # house plaster
UP = Vector((0, 1, 0))
ip.ROOF, ip.TIMBER, ip.DKIRON = SHINGLE, OAK, OAK_D
PLANTS = []  # [kind, x, z, yaw, scale, y or None]


def gy(x, z):
    return float(vland.sample(bm.HM, bm.C[0] + x, bm.C[1] + z))


def rot(deg, r, c=(0, 0)):
    """Point at compass-like angle deg (0 = east, 90 = south) and distance r."""
    a = math.radians(deg)
    return c[0] + math.cos(a) * r, c[1] + math.sin(a) * r


def plant(kind, x, z, s=1.0, yaw=None, y=None):
    PLANTS.append([kind, round(bm.C[0] + x, 2), round(bm.C[1] + z, 2), round(rng.uniform(0, 6.28) if yaw is None else yaw, 2), round(s, 2), -999 if y is None else round(y, 2)])


# ---------------------------------------------------------------- parts
def moss_jit(t=GREY, amt=0.10, share=0.16):
    q = rng.random()
    return jit(MOSS if q < share else (GREY_D if q < share + 0.22 else (PALE_G if q > 0.9 else t)), amt)


def wall(a, b, y0, y1, thick=1.5, course=1.15, tint=GREY, top=True, broken=0.0, col=True):
    """Coursed blocks along a-b, seen from both sides; moss on the lowest and highest rows."""
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    ax = [d, (0, 1, 0), out]
    y, k = y0, 0
    while y < y1 - 0.05:
        h = min(course * rng.uniform(0.82, 1.18), y1 - y)
        if y1 - y - h < 0.35:
            h = y1 - y
        x = -rng.uniform(0, 1.0)
        while x < L:
            w = course * rng.choice((1.0, 1.4, 1.9, 2.4))
            x0, x1 = max(x, 0), min(x + w, L)
            if L - x1 < 0.5:
                x1, w = L, L - x + 0.01
            if x1 - x0 > 0.15 and not (y > y0 + (y1 - y0) * 0.45 and rng.random() < broken):
                p = Vector((a[0], y + h / 2, a[1])) + d * ((x0 + x1) / 2) + out * rng.uniform(-0.06, 0.06)
                block("stone", p, (x1 - x0 - 0.05, h - 0.05, thick), ax, 0, moss_jit(tint, share=0.30 if k == 0 or y1 - y < course * 1.3 else 0.08))
            x += w
        y += h
        k += 1
    m = Vector((a[0], (y0 + y1) / 2, a[1])) + d * (L / 2)
    if not broken:
        block("stone", m, (L, y1 - y0 - 0.05, thick - 0.24), ax, 0, (0.30, 0.31, 0.27))
    if col:
        block(None, m, (L, y1 - y0, thick), ax, col=True)
    if top:
        n = max(1, round(L / 1.7))
        for i in range(n):
            block("stone", Vector((a[0], y1 + 0.16, a[1])) + d * (L * (i + 0.5) / n), (L / n - 0.05, 0.34, thick + 0.36), ax, 0.08, moss_jit(PALE_G, share=0.35), 0.025)


def round_tower(x, z, r, y0, y1, crenels=9):
    """Wall tower of stone rings, with battlements to stand behind."""
    y = y0
    while y < y1 - 0.1:
        h = min(1.25, y1 - y)
        n = 11
        o = rng.uniform(0, 1)
        for i in range(n):
            a = math.tau * (i + o) / n
            w = math.tau * r / n
            block("stone", (x + math.cos(a) * (r - 0.35), y + h / 2, z + math.sin(a) * (r - 0.35)), (0.8 + rng.uniform(-.08, .08), h - 0.05, w * 1.08), yaw_axes(-math.degrees(a)), 0, moss_jit(share=0.30 if y < y0 + 2 else 0.08))
        y += h
    lathe("stone", (x, y0, z), [(r - 0.5, 0), (r - 0.5, y1 - y0)], 12, (0.30, 0.31, 0.27))
    lathe(None, (x, y0, z), [(r, 0), (r, y1 - y0)], 12, col=True)
    lathe("stone", (x, y1, z), [(r + 0.05, -0.5), (r + 0.4, -0.1), (r + 0.4, 0.35), (r - 0.5, 0.35), (r - 0.5, 0.1), (0.05, 0.1)], 16, jit(GREY, 0.05))
    for i in range(crenels):
        a = math.tau * i / crenels
        block("stone", (x + math.cos(a) * (r + 0.02), y1 + 0.85, z + math.sin(a) * (r + 0.02)), (0.6, 1.1, math.tau * r / crenels * 0.6), yaw_axes(-math.degrees(a)), 0.07, moss_jit(PALE_G, share=0.3), 0.02)


def pointed(x, y, z, yaw, w, h, kind="dark", frame=0.42, sill=True):
    """Window or gate with a pointed arch in a proud frame."""
    ax = yaw_axes(yaw)
    c = np.array([x, y, z], float)
    r = w  # each side is an arc around the opposite foot
    base = h - w * 0.866
    arc = [(w / 2 - r + r * math.cos(t), base + r * math.sin(t)) for t in np.linspace(0, math.pi / 3, 6)]
    pts = [(-w / 2, 0), (w / 2, 0)] + arc[1:] + [(-px, py) for px, py in arc[::-1][1:]]
    v = [c + np.array([px, py, 0.04]) @ ax for px, py in pts] + [c + np.array([px, py, -0.5]) @ ax for px, py in pts]
    n = len(pts)
    bk({"door": "wood", "lit": "amber", "teal": "teal"}.get(kind, "dark")).add(v, [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)], OAK_D if kind == "door" else (1, 1, 1), [(py, px) for px, py in pts] * 2)
    m = max(2, round(base / 0.9))
    for s in (-1, 1):
        for i in range(m):
            block("stone", c + np.array([s * (w / 2 + frame / 2), base * (i + 0.5) / m, 0.12]) @ ax, (frame, base / m - 0.04, 0.55), ax, 0.05, moss_jit(PALE_G, 0.06))
        for (ax0, ay0), (bx0, by0) in zip(arc, arc[1:]):
            mx, my = (ax0 + bx0) / 2, (ay0 + by0) / 2
            t = math.atan2(by0 - ay0, bx0 - ax0)
            nn = np.array([math.sin(t), -math.cos(t)])
            p = np.array([mx, my]) + nn * frame / 2
            u, q = np.array([s * math.cos(t), math.sin(t), 0]), np.array([s * nn[0], nn[1], 0])
            block("stone", c + np.array([s * p[0], p[1], 0.12]) @ ax, (math.dist((ax0, ay0), (bx0, by0)) + 0.10, frame, 0.55), [u @ ax, q @ ax, np.cross(u, q) @ ax], 0.05, moss_jit(PALE_G, 0.06))
    block("stone", c + np.array([0, h + frame * 0.75, 0.16]) @ ax, (frame * 1.2, frame * 1.7, 0.7), ax, 0.08, jit(PALE_G))
    if sill:
        block("stone", c + np.array([0, -0.12, 0.2]) @ ax, (w + frame * 2.6, 0.24, 0.8), ax, 0.05, moss_jit(PALE_G))
    if kind == "door":
        for yy in (0.18, 0.48, 0.72):
            block("metal", c + np.array([0, h * yy, 0.09]) @ ax, (w * 0.94, 0.14, 0.06), ax, 0, kit.IRON)


def rune(x, y, z, yaw, s=1.0, seed=0, mat="stone", tint=GREY_D):
    """Carved angular sign, raised lines."""
    ax = yaw_axes(yaw)
    c = np.array([x, y, z], float)
    sets = [[((-.5, -.8), (-.5, .8)), ((-.5, .8), (.5, .8)), ((.5, .8), (.5, .1)), ((.5, .1), (-.1, .1)), ((-.1, .1), (-.1, .45))],
            [((0, -.9), (0, .9)), ((0, .9), (-.5, .4)), ((0, .9), (.5, .4)), ((-.5, -.2), (.5, -.2)), ((-.5, -.2), (-.5, -.7)), ((.5, -.2), (.5, -.7))],
            [((-.5, 0), (0, .8)), ((0, .8), (.5, 0)), ((.5, 0), (0, -.8)), ((0, -.8), (-.5, 0)), ((-.2, 0), (.2, 0))]]
    for a, b in sets[seed % 3]:
        p, q = c + np.array([a[0] * s, a[1] * s, 0]) @ ax, c + np.array([b[0] * s, b[1] * s, 0]) @ ax
        d = (q - p) / np.linalg.norm(q - p)
        nn = np.array([0, 0, 1.0]) @ ax
        block(mat, (p + q) / 2, (np.linalg.norm(q - p) + 0.12 * s, 0.13 * s, 0.10), [d, np.cross(nn, d), nn], 0, tint)


def steps(a, b, y0, y1, width, cheeks=True, tint=GREY, wood=False):
    """Stairs from bottom a to top b with stone cheeks; a smooth ramp to walk on."""
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    n = max(3, round(abs(y1 - y0) / 0.30))
    run, rise = L / n, (y1 - y0) / n
    for i in range(n):
        m = 1 if wood else max(1, round(width / 2.4))
        e = [-width / 2] + sorted(rng.uniform(-width / 2 + width * (k + 0.7) / m, -width / 2 + width * (k + 1.3) / m) for k in range(m - 1)) + [width / 2]
        for x0, x1 in zip(e, e[1:]):
            p = Vector((a[0], y0 + rise * (i + 1) - 0.13, a[1])) + d * (run * (i + 0.5)) + out * ((x0 + x1) / 2)
            block("wood" if wood else "stone", p, (x1 - x0 - 0.03, 0.12 if wood else 0.27, run + 0.10), [out, (0, 1, 0), -d], 0.03, jit(OAK, 0.12) if wood else moss_jit(PALE_G if rng.random() < 0.5 else tint, 0.08, 0.14))
    A, B_ = Vector((a[0], y0, a[1])), Vector((b[0], y1, b[1]))
    sl = B_ - A
    sd = sl.normalized()
    up = Vector(out).cross(sd)
    up = up if up.y > 0 else -up
    m = (A + B_) / 2
    if not wood:
        block("stone", m - up * 0.75, (sl.length, 1.2, width - 0.1), [sd, up, out], 0, GREY_D)
    block(None, m - up * 0.28, (sl.length + 0.15, 0.56, width), [sd, up, out], col=True)
    if cheeks and not wood:
        for s in (-1, 1):
            k = max(2, round(sl.length / 1.9))
            for i in range(k):
                p = A.lerp(B_, (i + 0.5) / k) + Vector(out) * s * (width / 2 + 0.38) + up * 0.12
                block("stone", p, (sl.length / k - 0.05, 1.25, 0.75), [sd, up, out], 0.09, moss_jit(PALE_G, 0.07, 0.3), 0.02)
            block(None, m + Vector(out) * s * (width / 2 + 0.38) + up * 0.1, (sl.length, 1.3, 0.75), [sd, up, out], col=True)
            for q, yy in ((A, y0), (B_, y1)):
                block("stone", q + Vector(out) * s * (width / 2 + 0.42) + UP * 0.45, (1.0, 2.1, 1.0), [d, (0, 1, 0), out], 0.10, moss_jit(PALE_G, 0.06, 0.2), 0.02, True)
    if cheeks and wood:
        for s in (-1, 1):
            o = Vector(out) * s * width / 2
            beam("wood", A + o - UP * 0.2, B_ + o - UP * 0.2, 0.14, 0.34, OAK_D)
            timber_rail([A + o, B_ + o])


def timber_rail(pts, h=1.05, gap=2.2, rope=False, col=True):
    """Posts with two rails, or with ropes. Points are 3D."""
    pts = [Vector(p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        n = max(1, round((b - a).length / gap))
        for k in range(n + 1):
            p = a.lerp(b, k / n)
            beam("wood", p - UP * 0.15, p + UP * (h + 0.12), 0.15, tint=jit(OAK_D, 0.12), bevel=0)
        for hh in (h, h * 0.55):
            if rope:
                for k in range(n):
                    p, q = a.lerp(b, k / n) + UP * hh, a.lerp(b, (k + 1) / n) + UP * hh
                    mid = (p + q) / 2 - UP * 0.12
                    beam("wood", p, mid, 0.05, tint=(0.70, 0.56, 0.38), bevel=0)
                    beam("wood", mid, q, 0.05, tint=(0.70, 0.56, 0.38), bevel=0)
            else:
                beam("wood", a + UP * hh, b + UP * hh, 0.11, tint=jit(OAK, 0.12), bevel=0)
        if col:
            d = (b - a).normalized()
            s = d.cross(UP).normalized()
            block(None, (a + b) / 2 + UP * 0.55, ((b - a).length, 1.1, 0.12), [d, s.cross(d), s], col=True)


def rail2(pts, **k):
    timber_rail([(x, gy(x, z), z) for x, z in pts], **k)


def shingles(x0, x1, z0, z1, y, rise, over=0.8, tint=SHINGLE, rows=None, end=LIME):
    """Pitched roof of overlapping boards or thatch, ridge along x, mossy in places."""
    zm, half = (z0 + z1) / 2, (z1 - z0) / 2
    pitch = Vector((0, rise, half)).normalized()
    sl = (half + over) / pitch.z
    thatch = tint is THATCH
    rows = rows or max(3, round(sl / (1.0 if thatch else 0.75)))
    for s in (-1, 1):
        d = Vector((0, -pitch.y, s * pitch.z))
        nn = Vector((0, pitch.z, s * pitch.y))
        top = Vector((0, y + rise, zm))
        for i in range(rows):
            x = x0 - over
            while x < x1 + over - 0.05:
                w = min(rng.uniform(1.6, 2.6) if thatch else rng.uniform(0.55, 1.15), x1 + over - x)
                if x1 + over - x - w < 0.35:
                    w = x1 + over - x
                t = jit(tint, 0.08) if rng.random() > (0.14 if i > rows * 0.4 else 0.06) else jit((0.46, 0.50, 0.24), 0.12)
                p = top + d * (sl * (i + 0.5) / rows) + Vector((x + w / 2, 0, 0)) + nn * ((0.16 if thatch else 0.07) + rng.uniform(0, 0.03))
                lift = 0.09 if not thatch else 0.13
                d2 = (d + nn * lift).normalized()
                n2 = Vector((1, 0, 0)).cross(d2) * -s
                block("wood", p, (w - 0.02, 0.26 if thatch else 0.075, sl / rows + 0.16), [Vector((1, 0, 0)), n2, Vector((1, 0, 0)).cross(n2)], 0.08 if thatch else 0, t, 0.02 if thatch else 0.0)
                x += w
        block(None, top + d * sl / 2 + Vector(((x0 + x1) / 2, 0, 0)), (x1 - x0 + 2 * over, 0.25, sl), [Vector((1, 0, 0)), nn, Vector((1, 0, 0)).cross(nn)], col=True)
        for x in (x0 - over + 0.05, x1 + over - 0.05):  # barge boards
            beam("wood", top + Vector((x, -0.12, 0)), top + Vector((x, -0.12, 0)) + d * sl, 0.12, 0.26, OAK_D, 0)
    beam("wood", (x0 - over, y + rise + (0.28 if thatch else 0.14), zm), (x1 + over, y + rise + (0.28 if thatch else 0.14), zm), 0.5 if thatch else 0.34, 0.24, jit(tint, 0.1), 0.05)
    for x, sg in ((x0, -1), (x1, 1)):
        v = [(x, y, z0), (x, y, z1), (x, y + rise, zm)]
        bk("plaster").add(v, [(0, 1, 2) if sg < 0 else (2, 1, 0)], end)
        beam("wood", (x + sg * 0.05, y, zm), (x + sg * 0.05, y + rise * 0.92, zm), 0.2, tint=OAK_D, bevel=0)
        for q in (-1, 1):
            beam("wood", (x + sg * 0.05, y + rise * 0.05, zm + q * half * 0.55), (x + sg * 0.05, y + rise * 0.55, zm), 0.15, tint=OAK_D, bevel=0)


def window(x, y, z, yaw, w=1.0, h=1.1, shutters=True):
    ax = yaw_axes(yaw)
    c = np.array([x, y, z], float)
    block("amber", c, (w, h, 0.05), ax, 0)
    for s in (-1, 1):
        block("wood", c + np.array([s * w / 2, 0, 0.04]) @ ax, (0.12, h + 0.16, 0.12), ax, 0, OAK_D)
        block("wood", c + np.array([0, s * h / 2, 0.04]) @ ax, (w + 0.24, 0.12, 0.14), ax, 0, OAK_D)
        if shutters:
            block("wood", c + np.array([s * (w * 0.80), 0, 0.05]) @ ax, (w * 0.46, h, 0.07), ax, 0, jit(OAK, 0.1))
    block("wood", c + np.array([0, 0, 0.03]) @ ax, (0.06, h, 0.05), ax, 0, OAK_D)
    block("wood", c + np.array([0, 0, 0.03]) @ ax, (w, 0.06, 0.05), ax, 0, OAK_D)


def cottage(x, y, z, yaw, w=8.5, d=6.5, floors=1, roof=SHINGLE, porch=True, chimney=True, rise=0.55, stone=1.0, col=True, base=1.6, room=None):
    """Timber-framed house on a stone foot. Front is +z. chimney: -1 for the left end. room: name of its interior in places_rooms.HOUSES."""
    import places_rooms  # builds on places_ruins, which needs this file
    with at((x, y, z), yaw):
        hw, hd = w / 2, d / 2
        top = 2.9 + 2.6 * (floors - 1)
        gate = (-w * 0.16, *places_rooms.GATE) if room else None  # middle, width and height of the open door
        if room:
            places_rooms.house_shell(w, d, top, base, stone, 0.15, gate, d * rise, room)
        else:
            gridbox("stone", (-hw - 0.15, -base, -hd - 0.15), (hw + 0.15, stone, hd + 0.15), 1.5, GREY)
            gridbox("plaster", (-hw, stone, -hd), (hw, top, hd), 2.0, LIME)
        for fl in range(floors):
            y0, y1 = (stone if fl == 0 else 2.9 + 2.6 * (fl - 1)), 2.9 + 2.6 * fl
            for s in (-1, 1):
                for (L, fixed, side) in ((w, s * (hd + 0.03), 0), (d, s * (hw + 0.03), 1)):
                    n = max(2, round(L / 2.1))
                    P = (lambda q, yy: (q, yy, fixed)) if side == 0 else (lambda q, yy: (fixed, yy, q))  # noqa: E731, B023
                    beam("wood", P(-L / 2 - 0.1, y1 - 0.08), P(L / 2 + 0.1, y1 - 0.08), 0.2, 0.26, OAK_D, 0)
                    beam("wood", P(-L / 2 - 0.1, y0 + 0.05), P(L / 2 + 0.1, y0 + 0.05), 0.2, 0.2, OAK_D, 0)
                    front = room and side == 0 and s > 0 and fl == 0
                    if front:
                        places_rooms.split_beam(P, L, y0 + 0.05, gate)
                    for i in range(n + 1):
                        q = -L / 2 + L * i / n
                        beam("wood", P(q, y0), P(q, y1), 0.19, tint=jit(OAK_D, 0.1), bevel=0)
                        if front and abs(q - gate[0]) < gate[1] / 2 + 0.2:
                            places_rooms.take_back("wood")
                    if side:
                        beam("wood", P(-L / 2, y0 + 0.1), P(-L / 2 + L / n, y1 - 0.2), 0.14, tint=OAK_D, bevel=0)
                        beam("wood", P(L / 2, y0 + 0.1), P(L / 2 - L / n, y1 - 0.2), 0.14, tint=OAK_D, bevel=0)
        block(None, (0, (top - base) / 2, 0), (w + 0.3, top + base, d + 0.3), col=True) if col and not room else None
        shingles(-hw, hw, -hd, hd, top, d * rise, 0.8, roof)
        if room:
            places_rooms.open_door(-w * 0.16, hd, 0.15, gate, 1.25, 2.25, porch, room)
        else:
            ip.door(-w * 0.16, 0, hd + 0.08, 0, 1.25, 2.25, porch)
        window(w * 0.24, 1.85, hd + 0.06, 0, 1.2)
        for s in (-1, 1):
            window(s * (hw + 0.06), 1.85, 0, 90 * s)
        window(0, 1.85, -hd - 0.06, 180)
        for fl in range(1, floors):
            yy = 2.9 + 2.6 * (fl - 1) + 1.35
            for q in (-0.25, 0.25):
                window(q * w, yy, hd + 0.06, 0)
                window(q * w, yy, -hd - 0.06, 180)
            for s in (-1, 1):
                window(s * (hw + 0.06), yy, 0, 90 * s)
        if porch:
            n = max(3, round(w / 1.2))
            for i in range(n):
                for k in range(2):
                    block("wood", (-hw + (i + 0.5) * w / n, 2.62 - k * 0.30, hd + 0.75 + k * 0.95), (w / n * 0.98, 0.08, 1.15), [(1, 0, 0), Vector((0, 0.95, 0.30)).normalized(), Vector((0, -0.30, 0.95)).normalized()], 0, jit(roof, 0.15))
            for q in (-hw + 0.15, w * 0.04, hw - 0.15):
                beam("wood", (q, -0.4, hd + 2.0), (q, 2.25, hd + 2.0), 0.18, tint=OAK_D, col=True)
            beam("wood", (-hw, 2.24, hd + 2.0), (hw, 2.24, hd + 2.0), 0.18, tint=OAK_D)
            for i in range(round(w / 0.8)):
                block("wood", (-hw + (i + 0.5) * w / round(w / 0.8), 0.02, hd + 1.1), (w / round(w / 0.8) * 0.96, 0.12, 2.1), None, 0, jit(OAK, 0.14))
            block(None, (0, -0.42, hd + 1.1), (w, 1.0, 2.1), col=True)
            barrel(hw - 0.5, 0.08, hd + 0.6, 0.9)
        if chimney:
            for k in range(6):
                block("stone", (chimney * (hw - 1.4), top + 0.3 + k * 0.62, -hd * 0.35), (1.0, 0.58, 1.0), yaw_axes(rng.uniform(-4, 4)), 0.06, moss_jit(GREY))
            block("stone", (chimney * (hw - 1.4), top + 4.0, -hd * 0.35), (1.25, 0.2, 1.25), None, 0.05, GREY_D)


def stall(x, y, z, yaw, cloth="cloth_teal", w=3.6):
    """Market stand under a sagging cloth. The seller stands behind (-z), the hero in front (+z)."""
    with at((x, y, z), yaw):
        for sx in (-1, 1):
            beam("wood", (sx * w / 2, 0, -1.3), (sx * w / 2, 2.9, -1.3), 0.13, tint=OAK_D, col=True)
            beam("wood", (sx * w / 2, 0, 1.2), (sx * w / 2, 2.45, 1.2), 0.13, tint=OAK_D, col=True)
        awning([(-w / 2 - 0.3, 2.95, -1.5), (w / 2 + 0.3, 2.95, -1.5), (-w / 2 - 0.3, 2.45, 1.5), (w / 2 + 0.3, 2.45, 1.5)], cloth, 0.22, 5, 4)
        block("wood", (0, 0.45, 0.35), (w - 0.3, 0.9, 0.9), None, 0.04, jit(OAK, 0.1), 0.01, True)
        for i in range(3):
            goods(-w / 2 + 0.3 + i * (w - 0.6) / 3, -w / 2 + 0.2 + (i + 1) * (w - 0.6) / 3, 0.98, 0.35, np.eye(3), np.zeros(3), kit.FRUIT)
        for i in range(3):
            crate(-w / 2 + 0.5 + i * 0.95, 0, 1.25, rng.uniform(0.45, 0.6), rng.uniform(-15, 15))


def lamp(x, z, yaw=0, y=None, light=True, h=3.6):
    lamp_post(x, gy(x, z) if y is None else y, z, yaw, light, h)


def garland(a, b, n=6, sag=0.7):
    """String of small lamps between two points."""
    a, b = Vector(a), Vector(b)
    prev = a
    for i in range(1, n + 2):
        t = i / (n + 1)
        p = a.lerp(b, t) - UP * sag * 4 * t * (1 - t)
        beam("wood", prev, p, 0.035, tint=(0.25, 0.2, 0.15), bevel=0)
        if i <= n:
            lathe("glow", p - UP * 0.30, [(0.05, 0), (0.11, 0.08), (0.11, 0.18), (0.05, 0.26)], 6)
        prev = p


def gem(a, b, r, solid=False):
    """One crystal from a to b: crooked rings of six corners, cut into flat facets that each catch the light differently."""
    d = (b - a).normalized()
    u = d.cross(Vector((0.31, 0.2, 0.93))).normalized()
    v = d.cross(u)
    L, turn = (b - a).length, rng.uniform(0, 1)
    vs = []
    for t, q in ((0, 0.74), (0.26, 0.98), (0.66, 0.90)):
        for i in range(6):
            w = math.tau * (i + turn) / 6 + rng.uniform(-.20, .20)
            vs.append(tuple(a + d * L * (t + (rng.uniform(-.10, .10) if t else 0)) + (u * math.cos(w) + v * math.sin(w)) * r * q * rng.uniform(0.86, 1.12)))
    vs.append(tuple(b + (u * rng.uniform(-.25, .25) + v * rng.uniform(-.25, .25)) * r))
    fs = []
    for j in range(2):
        for i in range(6):
            p, q, s, t = j * 6 + i, j * 6 + (i + 1) % 6, (j + 1) * 6 + (i + 1) % 6, (j + 1) * 6 + i
            fs += [(p, t, q), (q, t, s)] if (i + j) % 2 else [(p, t, s), (p, s, q)]
    fs += [(12 + i, 18, 12 + (i + 1) % 6) for i in range(6)]
    bk("crystal").add(vs, fs, jit((0.62, 1.0, 0.92), 0.12))
    if solid:
        COL.add(vs, fs, (1, 1, 1))


def crystals(x, z, s, y=None, n=7, lean=0.45, foot=True):
    """Tall faceted crystal with small ones at its foot, as in the lagoon picture."""
    y = gy(x, z) if y is None else y
    for i in range(n):
        a = math.tau * i / max(1, n - 1) + rng.uniform(-.3, .3)
        k = 0 if i == 0 else rng.uniform(0.5, 1.0) * lean
        h = s * (2.6 if i == 0 else rng.uniform(0.5, 1.25))
        r = s * (0.44 if i == 0 else rng.uniform(0.13, 0.22))
        o = Vector((math.cos(a), 0, math.sin(a))) * (0 if i == 0 else 0.62 * s)
        p = Vector((x, y - 0.25 * s, z)) + o
        gem(p, p + Vector((math.cos(a) * k * h, h, math.sin(a) * k * h)), r, i == 0)
    if foot:
        for i in range(5):
            a = i * 1.26 + 0.4
            boulder("cf%s%d%d" % (kit.GROUP[-1], int(x * 10), i), (x + math.cos(a) * s * 0.9, y, z + math.sin(a) * s * 0.9), (s * 0.42, s * 0.26, s * 0.36), int(x * 7 + z * 3 + i) % 9999, 1, False, "moss")


def rope_bridge(a, b, width=1.7, sag=1.1):
    """Hanging bridge with rope sides, solid to walk on."""
    a, b = Vector(a), Vector(b)
    L = (b - a).length
    n = max(6, round(L / 1.6))
    P = [a.lerp(b, i / n) - UP * sag * 4 * (i / n) * (1 - i / n) for i in range(n + 1)]
    flat = Vector((b.x - a.x, 0, b.z - a.z)).normalized()
    s = flat.cross(UP)
    for i in range(n):
        p, q = P[i], P[i + 1]
        d = (q - p).normalized()
        u = s.cross(d)
        for k in range(3):
            c = p.lerp(q, (k + 0.5) / 3)
            block("wood", c, ((q - p).length / 3 - 0.06, 0.08, width * rng.uniform(0.96, 1.04)), [d, u, s], 0, jit(OAK, 0.16))
        block(None, (p + q) / 2 - u * 0.12, ((q - p).length + 0.08, 0.3, width), [d, u, s], col=True)
        for sg in (-1, 1):
            o = s * sg * width / 2
            beam("wood", p + o, p + o + UP * 1.05, 0.07, tint=OAK_D, bevel=0)
            for hh in (1.02, 0.55, 0.02):
                beam("wood", p + o + UP * hh, q + o + UP * hh, 0.05, tint=(0.70, 0.56, 0.38), bevel=0)
            block(None, (p + q) / 2 + o + UP * 0.6, ((q - p).length, 1.2, 0.1), [d, u, s], col=True)


def deck(x, z, y, r0, r1, gaps=(), n=16, posts=True):
    """Round platform about a trunk: planks, beams underneath, braces to the trunk, railing with openings (degrees)."""
    for i in range(n):
        a0, a1 = math.tau * i / n, math.tau * (i + 1) / n
        for k in range(3):  # planks run round the trunk
            t0, t1 = r0 + (r1 - r0) * k / 3, r0 + (r1 - r0) * (k + 1) / 3 - 0.05
            v = [(x + math.cos(a) * r, yy, z + math.sin(a) * r) for yy in (y, y - 0.16) for r, a in ((t0, a0 + 0.004), (t1, a0 + 0.004), (t1, a1 - 0.004), (t0, a1 - 0.004))]
            bk("wood").add(v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], jit(OAK, 0.15), [(p[0] * math.sin(a0) + p[2] * math.cos(a0), p[0] * math.cos(a0) - p[2] * math.sin(a0)) for p in v])
        v = [(x + math.cos(a) * r, yy, z + math.sin(a) * r) for yy in (y, y - 0.4) for r, a in ((r0, a0), (r1, a0), (r1, a1), (r0, a1))]
        COL.add(v, [(3, 2, 1, 0), (4, 5, 6, 7), (1, 2, 6, 5)], (1, 1, 1))
        mid = math.degrees((a0 + a1) / 2)
        p, q = (Vector((x + math.cos(a) * (r1 - 0.12), y, z + math.sin(a) * (r1 - 0.12))) for a in (a0, a1))
        beam("wood", p - UP * 0.30, q - UP * 0.30, 0.22, 0.36, OAK_D, 0)
        if not any(abs((mid - g + 180) % 360 - 180) < w for g, w in gaps):
            timber_rail([p, q], gap=2.0, rope=True)
        if posts and i % 2 == 0:
            o = Vector((math.cos(a0), 0, math.sin(a0)))
            beam("wood", Vector((x, y - 0.35, z)) + o * r0 * 0.7, Vector((x, y - 0.35, z)) + o * (r1 - 0.1), 0.26, 0.3, OAK_D, 0)
            beam("wood", Vector((x, y - 3.6 - (r1 - r0) * 0.2, z)) + o * r0 * 0.75, Vector((x, y - 0.5, z)) + o * (r1 * 0.72), 0.24, tint=OAK_D, bevel=0)
    for g in range(0, n, 4):
        a = math.tau * (g + 0.5) / n
        lantern((x + math.cos(a) * (r1 - 0.2), y - 0.5, z + math.sin(a) * (r1 - 0.2)), 1.3, g % 8 == 0)


def spiral(x, z, r, y0, y1, a0, turns, width=1.7, trunk=2.0):
    """Stair winding round a trunk, from angle a0 (degrees); returns the angle at its top."""
    L = abs(turns) * math.tau * r
    n = max(8, round(max(L / 0.42, (y1 - y0) / 0.26)))
    P = []
    for i in range(n + 1):
        a = math.radians(a0) + turns * math.tau * i / n
        P.append((a, y0 + (y1 - y0) * i / n))
    for i in range(n):
        a, y = (P[i][0] + P[i + 1][0]) / 2, P[i + 1][1]
        o = Vector((math.cos(a), 0, math.sin(a)))
        t = Vector((-math.sin(a), 0, math.cos(a)))
        block("wood", Vector((x, y - 0.06, z)) + o * r, (width, 0.11, L / n * 1.12), [o, UP, o.cross(UP)], 0, jit(OAK, 0.15))
        if i % 7 == 3:
            beam("wood", Vector((x, y - 1.7, z)) + o * trunk * 0.8, Vector((x, y - 0.2, z)) + o * (r + width * 0.35), 0.16, tint=OAK_D, bevel=0)
    m = max(6, round(L / 2.2))
    for i in range(m):
        (a, y), (b, yy) = ((math.radians(a0) + turns * math.tau * q / m, y0 + (y1 - y0) * q / m) for q in (i, i + 1))
        v = [(x + math.cos(c) * q, h - dy, z + math.sin(c) * q) for dy in (0, 0.35) for q, c, h in ((r - width / 2, a, y), (r + width / 2, a, y), (r + width / 2, b, yy), (r - width / 2, b, yy))]
        COL.add(v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], (1, 1, 1))
        timber_rail([(x + math.cos(a) * (r + width / 2), y, z + math.sin(a) * (r + width / 2)), (x + math.cos(b) * (r + width / 2), yy, z + math.sin(b) * (r + width / 2))], gap=2.4, rope=True)
    return a0 + turns * 360


def bed(x, z, w, d, yaw, rows=3, kind="crop", y=None, fence_=False):
    """Vegetable bed: soil ridges in a timber frame, plants in rows."""
    ax = yaw_axes(yaw)
    y = gy(x, z) if y is None else y
    c = np.array([x, y, z])
    block("clay", c + np.array([0, 0.05, 0]) @ ax, (w, 0.3, d), ax, 0.05, (0.36, 0.26, 0.18))
    for i in range(rows):
        q = -d / 2 + d * (i + 0.5) / rows
        block("clay", c + np.array([0, 0.24, q]) @ ax, (w - 0.3, 0.22, d / rows * 0.55), ax, 0.09, jit((0.33, 0.235, 0.16), 0.1), 0.03)
        n = max(2, round(w / 0.75))
        for k in range(n):
            p = c + np.array([-w / 2 + w * (k + 0.5) / n + rng.uniform(-.08, .08), 0.3, q]) @ ax
            plant(kind, p[0], p[2], rng.uniform(0.75, 1.15), y=y + 0.28)
    for s in (-1, 1):
        block("wood", c + np.array([0, 0.12, s * d / 2]) @ ax, (w + 0.2, 0.34, 0.12), ax, 0, jit(OAK_D, 0.1))
        block("wood", c + np.array([s * w / 2, 0.12, 0]) @ ax, (0.12, 0.34, d), ax, 0, jit(OAK_D, 0.1))
    if fence_:
        q = [tuple((c + np.array([sx * (w / 2 + 0.8), 0, sz * (d / 2 + 0.8)]) @ ax)[[0, 2]]) for sx, sz in ((-1, 1), (-1, -1), (1, -1), (1, 1))]
        rail2(q, h=0.9)
