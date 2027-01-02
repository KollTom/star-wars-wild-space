# The rooms of Virelia's buildings. Every floor is a group of its own, mark_<region>_in_<building><floor>, that
# scripts/worlds/virelia_insides.gd draws only while somebody is near its door or inside. At most 6 lamps per floor:
# the mobile renderer lights a mesh with 8 lamps, and two may come from outside.
# lamp() and spot() note points that travel with at(); flush() turns them into lamps of the floor and a list of places for people.
import json

from places_kit import *
from places_ruins import prism, strip, key_frieze, curl

NOTES = []  # [index in LANTERNS, what]
SPOTS = []  # what people may use, in metres of the world
BOOKS = [(0.42, 0.16, 0.13), (0.20, 0.32, 0.31), (0.46, 0.34, 0.16), (0.24, 0.20, 0.30), (0.50, 0.42, 0.30), (0.18, 0.26, 0.17), (0.34, 0.24, 0.18)]
CREAM = (0.90, 0.84, 0.68)
DARK_S = (0.40, 0.42, 0.37)
BRASS = (0.95, 0.76, 0.42)


# ---------------------------------------------------------------- notes
def lamp_at(x, y, z, kind="warm"):
    """Lamp of the floor that is being built. Kinds are in virelia_insides.gd."""
    NOTES.append((len(LANTERNS), ("lamp", kit.GROUP[-1], kind)))
    LANTERNS.append(Vector((x, y, z)))


def spot(x, y, z, yaw, name, kind="stand", room=None):
    """A place for a person: stand, sit, lie, work, or door. yaw: where they look (0 = +z of the building)."""
    a = math.radians(yaw)
    NOTES.append((len(LANTERNS), ("spot", room or kit.GROUP[-1], name, kind)))
    LANTERNS.append(Vector((x, y, z)))
    NOTES.append((len(LANTERNS), None))
    LANTERNS.append(Vector((x + math.sin(a), y, z + math.cos(a))))


def flush():
    """Call at the end of a region: its LANTERNS keep only the lamps of the open air."""
    clear()
    n = {}
    for k, (i, what) in enumerate(NOTES):
        if what and what[0] == "lamp":
            p = LANTERNS[i]
            n[what[1]] = n.get(what[1], -1) + 1
            e = bpy.data.objects.new("%s__lamp_%s_%d" % (what[1], what[2], n[what[1]]), None)
            e.location = (p.x, -p.z, p.y)
            bpy.context.scene.collection.objects.link(e)
        elif what:
            p, q = LANTERNS[i], LANTERNS[i + 1]
            SPOTS.append({"room": what[1].split("_in_")[-1], "name": what[2], "kind": what[3], "pos": [round(bm.C[0] + p.x, 2), round(p.y, 2), round(bm.C[1] + p.z, 2)], "yaw": round(math.degrees(math.atan2(q.x - p.x, q.z - p.z)), 1)})
    for i, _ in reversed(NOTES):
        del LANTERNS[i]
    NOTES.clear()


def write_spots(path):
    with open(path, "w") as f:
        json.dump(SPOTS, f, indent=0)


# ---------------------------------------------------------------- nothing of the outside may reach into a room
ROOMS = []  # [group of the region, bucket with the corners, planes as corner triples, collision pieces of the house itself]


class hollow:
    """with hollow([convex volume, ...]): what is built inside is the house itself. clear() cuts everything else of the
    region out of the volumes, given as (corners, faces as corner indices)."""
    def __init__(self, volumes):
        self.volumes = volumes

    def __enter__(self):
        b = B.setdefault(("volume%d" % len(ROOMS), "dark"), kit.Bucket())  # at() turns and moves it with the house
        for v, _ in self.volumes:
            b.add(v, [], (1, 1, 1))
        self.n = len(kit.COLS[kit.GROUP[-1]].v) if kit.GROUP[-1] in kit.COLS else 0
        ROOMS.append([kit.GROUP[-1], b, [f for _, f in self.volumes], None])
        self.room = ROOMS[-1]

    def __exit__(self, *_):
        self.room[3] = range(self.n, len(kit.COLS[kit.GROUP[-1]].v))


def _cut(poly, planes):
    """Parts of a polygon (rows x, y, z, u, v) outside of a convex volume."""
    out, whole = [], poly
    for n, d in planes:
        h = poly[:, :3] @ n - d
        if (h > -1e-6).all():
            return [whole]  # no part of it is inside
        if (h < 1e-6).all():
            continue
        a, b = [], []
        for i in range(len(poly)):
            j = (i + 1) % len(poly)
            (a if h[i] > 0 else b).append(poly[i])
            if (h[i] > 0) != (h[j] > 0):
                q = poly[i] + (poly[j] - poly[i]) * (h[i] / (h[i] - h[j]))
                a.append(q)
                b.append(q)
        out.append(np.array(a))
        poly = np.array(b)
    return out


def clear():
    for grp, vol, faces, own in ROOMS:
        del B[next(k for k, b in B.items() if b is vol)]
        for v, fs in zip(vol.v, faces):
            mid, planes = v.mean(0), []
            for f in fs:
                n = np.cross(v[f[1]] - v[f[0]], v[f[2]] - v[f[0]])
                n /= np.linalg.norm(n)
                d = n @ v[f[0]]
                planes.append((-n, -d) if n @ mid > d else (n, d))
            lo, hi = v.min(0), v.max(0)
            for key, b in [*B.items(), ("col", kit.COLS[grp])]:
                if key != "col" and (not key[0].startswith(grp) or any(t in key[0] for t in ("_in_", "_door_", "_shade_"))):
                    continue
                ends, touched = np.cumsum([len(a) for a in b.v]), {}
                for i, a in enumerate(b.v):
                    if (a.max(0) > lo).all() and (a.min(0) < hi).all() and not (key == "col" and i in own):
                        touched[i] = []
                if not touched:
                    continue
                keep, sheets, n = [], set(), 0
                for k, f in enumerate(b.f):
                    i = int(np.searchsorted(ends, f[0], side="right"))
                    if i in touched:
                        o = int(ends[i]) - len(b.v[i])
                        q = [j - o for j in f]
                        whole = np.hstack([b.v[i][q], b.uv[i][q]])
                        rest = _cut(whole, planes)
                        if len(rest) != 1 or rest[0] is not whole:
                            touched[i] += [(r, b.tint[i][q[0]]) for r in rest if len(r) > 2]
                            n += 1
                            continue
                    if k in b.sheets:
                        sheets.add(len(keep))
                    keep.append(f)
                b.f, b.sheets = keep, sheets
                for cuts in touched.values():
                    for r, t in cuts:
                        b.sheets.add(len(b.f))
                        b.add(r[:, :3], [range(len(r))], t, r[:, 3:])
                if n:
                    print("CUT", key, n, flush=True)
    ROOMS.clear()


# ---------------------------------------------------------------- walls with holes
def take_back(mat):
    """Removes the piece that was added to this group last and returns it."""
    b = bk(mat)
    v, uv, t = b.v.pop(), b.uv.pop(), b.tint.pop()
    b.n -= len(v)
    fs = []
    while b.f and max(b.f[-1]) >= b.n:
        b.sheets.discard(len(b.f) - 1)
        fs.append(tuple(i - b.n for i in b.f.pop()))
    if not b.v:
        del B[(kit.GROUP[-1], mat)]
    return v, fs, t, uv


def arch_pts(w, h, x=0.0, y=0.0, n=6):
    """Outline of a pointed opening as pointed() draws it, from the left foot round to the right foot and back."""
    base = h - w * 0.866
    arc = [(-w / 2 + w * math.cos(t), base + w * math.sin(t)) for t in np.linspace(0, math.pi / 3, n)]
    return [(x + px, y + py) for px, py in [(-w / 2, 0), (w / 2, 0)] + arc[1 if h > w else 0:] + [(-px, py) for px, py in arc[::-1][1:]]]


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def within(p, poly):
    c = False
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        if (z0 > p[1]) != (z1 > p[1]) and p[0] < (x1 - x0) * (p[1] - z0) / (z1 - z0) + x0:
            c = not c
    return c


def plate(mat, outline, holes, fn, normal, step=1.2, tint=(1, 1, 1), col=False, tone=0.0):
    """Flat piece with holes. fn(u, v) gives the point in the room, normal the side it is seen from."""
    pts, edges = [], []
    for k, loop in enumerate([outline] + list(holes)):
        first = len(pts)
        for a, b in zip(loop, loop[1:] + loop[:1]):
            m = max(1, round(math.dist(a, b) / step))
            pts += [Vector((a[0] + (b[0] - a[0]) * i / m, a[1] + (b[1] - a[1]) * i / m)) for i in range(m)]
        edges += [(i, i + 1) for i in range(first, len(pts) - 1)] + [(len(pts) - 1, first)]
    us, vs_ = [p[0] for p in outline], [p[1] for p in outline]
    nu, nv = max(1, round((max(us) - min(us)) / step)), max(1, round((max(vs_) - min(vs_)) / step))
    rims = list(pts)
    for i in range(nu):
        for j in range(nv):
            p = (min(us) + (max(us) - min(us)) * (i + 0.5) / nu, min(vs_) + (max(vs_) - min(vs_)) * (j + 0.5) / nv)
            if within(p, outline) and not any(within(p, h) for h in holes) and all((Vector(p) - r).length > step * 0.3 for r in rims):
                pts.append(Vector(p))
    from mathutils.geometry import delaunay_2d_cdt
    res = delaunay_2d_cdt(pts, edges, [], 1, 1e-5)
    co = [(p.x, p.y) for p in res[0]]
    P = [np.array(fn(*c), float) for c in co]
    fs = []
    for f in res[2]:
        mid = (sum(co[i][0] for i in f) / 3, sum(co[i][1] for i in f) / 3)
        if any(within(mid, h) for h in holes) or not within(mid, outline):
            continue
        up = np.dot(np.cross(P[f[1]] - P[f[0]], P[f[2]] - P[f[0]]), normal)
        fs.append(tuple(f) if up > 0 else tuple(reversed(f)))
    if mat:
        b = bk(mat)
        b.sheets.update(range(len(b.f), len(b.f) + len(fs)))
        b.add(P, fs, [tint(*c) for c in co] if callable(tint) else [jit(tint, tone) for _ in P] if tone else tint, co)
    if col:
        COL.add(P, fs, (1, 1, 1))


def reveal(pts, fn0, fn1, tint=GREY, col=True, closed=False, mat="stone"):
    """Thickness of a wall round an opening, between its outlines fn0 and fn1, seen from within the opening."""
    c = np.mean([fn0(*p) for p in pts], 0)
    loop = list(zip(pts, pts[1:])) + ([(pts[-1], pts[0])] if closed else [])
    for a, b in loop:
        m = max(1, round(math.dist(a, b) / 0.9))
        for i in range(m):
            p, q = ((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in (i / m, (i + 1) / m))
            v = np.array([fn0(*p), fn0(*q), fn1(*q), fn1(*p)], float)
            f = (0, 1, 2, 3)
            if np.dot(np.cross(v[1] - v[0], v[2] - v[0]), c - v.mean(0)) < 0:
                f = f[::-1]
            k = bk(mat)
            k.sheets.add(len(k.f))
            k.add(v, [f], moss_jit(tint, 0.05, 0.05), [(0, 0), (1, 0), (1, 1), (0, 1)])
            if col:
                COL.add(v, [f], (1, 1, 1))


def box_col(x0, y0, z0, x1, y1, z1):
    block(None, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), col=True)


def ring_col(x0, z0, x1, z1, y0, y1, hole=None):
    """Solid plate, with or without a hole."""
    if hole is None:
        return box_col(x0, y0, z0, x1, y1, z1)
    a, b, c, d = hole
    for q in ((x0, z0, a, z1), (c, z0, x1, z1), (a, z0, c, b), (a, d, c, z1)):
        if q[2] - q[0] > 0.01 and q[3] - q[1] > 0.01:
            box_col(q[0], y0, q[1], q[2], y1, q[3])


def slab(mat, x0, z0, x1, z1, y, thick, holes=(), tint=GREY, step=1.3, under=None, col=True, tone=0.06):
    """Floor with its underside and rim. holes: (x0, z0, x1, z1). under: material and tint of the ceiling below it."""
    H = [rect(*h) for h in holes]
    if col:
        ring_col(x0, z0, x1, z1, y - thick, y, *holes)
    plate(mat, rect(x0, z0, x1, z1), H, lambda u, v: (u, y, v), (0, 1, 0), step, tint, False, tone)
    plate(under[0] if under else None, rect(x0, z0, x1, z1), H, lambda u, v: (u, y - thick, v), (0, -1, 0), step * 1.3, under[1] if under else tint, False, tone)
    for h in H:
        reveal(h, lambda u, v: (u, y, v), lambda u, v: (u, y - thick, v), tint, False, True)


def balus(a, b, h=1.0, tint=PALE_G, ends=True, col=True):
    """Stone rail on turned balusters, level or climbing. a, b: points on the floor or on the steps."""
    a, b = Vector(a), Vector(b)
    flat = Vector((b.x - a.x, 0, b.z - a.z))
    L, d = flat.length, (b - a).normalized()
    out = flat.normalized().cross(UP)
    up = out.cross(d)
    n = max(1, round(L / 0.42))
    for i in range(n):
        p = a.lerp(b, (i + 0.5) / n)
        lathe("stone", p, [(0.11, 0), (0.06, 0.12), (0.115, 0.34), (0.055, 0.62), (0.10, h - 0.14)], 6, jit(tint, 0.06))
    block("stone", (a + b) / 2 + UP * (h - 0.07), ((b - a).length + 0.06, 0.16, 0.30), [d, up, out], 0.04, jit(tint, 0.04))
    block("stone", (a + b) / 2 + UP * 0.06, ((b - a).length + 0.06, 0.14, 0.26), [d, up, out], 0.03, jit(GREY, 0.05))
    if col:
        block(None, (a + b) / 2 + UP * h / 2, ((b - a).length, h, 0.26), [d, up, out], col=True)
    for p in (a, b) if ends else ():
        block("stone", p + UP * 0.55, (0.36, 1.25, 0.36), [flat.normalized(), UP, out], 0.05, jit(tint, 0.05), 0.0, col)
        lathe("stone", p + UP * 1.17, [(0.20, 0), (0.10, 0.06), (0.15, 0.16), (0.10, 0.27), (0.01, 0.32)], 8, jit(tint, 0.05))


def under_stair(a, b, width, y0, tint=GREY):
    """Solid masonry below a flight that runs along x or z, so that nobody gets caught under it."""
    d, out = seg_axes((a[0], a[2]), (b[0], b[2]))
    L = math.dist((a[0], a[2]), (b[0], b[2]))
    low = 0.34
    for s in (-1, 1):
        o = Vector((a[0], 0, a[2])) + out * s * (width / 2 - 0.02)
        slope = (b[1] - a[1]) / L
        plate("flag", [(low / slope, y0), (L, y0), (L, b[1] - low)], [], lambda u, v, o=o: tuple(o + d * u + UP * v), tuple(out * s), 1.0, tint, True)
    v = [Vector((b[0], yy, b[2])) + out * q * width / 2 for yy in (y0, b[1] - low) for q in (-1, 1)]
    k = bk("flag")
    for f in ((0, 1, 3, 2),):
        if (v[f[1]] - v[f[0]]).cross(v[f[2]] - v[f[0]]).dot(d) < 0:
            f = f[::-1]
        k.sheets.add(len(k.f))
        k.add(v, [f], tint, [(0, 0), (width, 0), (0, 4), (width, 4)])
        COL.add(v, [f], (1, 1, 1))


def column(x, y0, y1, z, r=0.42, tint=PALE_G):
    """Round pillar on a square foot, with a leaf capital."""
    block("stone", (x, y0 + 0.16, z), (r * 2.9, 0.34, r * 2.9), None, 0.05, moss_jit(GREY, 0.05, 0.1), 0.0, True)
    H = y1 - y0
    prof = [(r * 1.35, 0.30), (r * 1.38, 0.42), (r * 1.08, 0.52), (r, 0.62)] + [(r * (1 - 0.06 * t), 0.62 + (H - 1.62) * t) for t in (0.25, 0.5, 0.75, 1.0)] + [(r * 1.12, H - 0.96), (r * 0.98, H - 0.86), (r * 1.05, H - 0.62), (r * 1.55, H - 0.26)]
    lathe("stone", (x, y0, z), prof, 14, jit(tint, 0.05))
    for i in range(8):
        a = math.tau * i / 8
        o = Vector((math.cos(a), 0, math.sin(a)))
        beam("stone", Vector((x, y1 - 0.85, z)) + o * r * 0.98, Vector((x, y1 - 0.30, z)) + o * r * 1.52, 0.17, 0.08, jit(tint, 0.06), 0.02)
    block("stone", (x, y1 - 0.13, z), (r * 3.3, 0.26, r * 3.3), None, 0.05, jit(GREY, 0.05), 0.0)
    block(None, (x, (y0 + y1) / 2, z), (r * 1.7, H, r * 1.7), col=True)


def glass(x, y, z, yaw, w, h, seed=0):
    """Pointed window from inside: a picture of coloured panes in lead, in a stone frame, with daylight behind it."""
    pointed(x, y, z, yaw, w, h, "teal", 0.30)
    take_back("teal")
    ax = yaw_axes(yaw)
    c = np.array([x, y, z], float)
    out = arch_pts(w, h)
    P = lambda u, v, q=0.0: tuple(c + np.array([u, v, 0.05 + q]) @ ax)  # noqa: E731
    nn = np.array([0, 0, 1.0]) @ ax
    mid = h * 0.60
    R = w * 0.33
    star = [(R * (1.0 if i % 2 == 0 else 0.46) * math.cos(math.tau * i / 16 + math.pi / 2), mid + R * 1.15 * (1.0 if i % 2 == 0 else 0.46) * math.sin(math.tau * i / 16 + math.pi / 2)) for i in range(16)]
    ring = [(R * 1.28 * math.cos(math.tau * i / 16 + math.pi / 2), mid + R * 1.28 * 1.15 * math.sin(math.tau * i / 16 + math.pi / 2)) for i in range(16)]
    plate("pane", ring, [star], P, nn, 0.6, lambda u, v: tuple(c * (0.45 + 0.6 * v / h) for c in (0.10, 0.44, 0.42)))
    plate("pane", star, [], lambda u, v: P(u, v, 0.005), nn, 0.6, (1.0, 0.72, 0.28))
    hills = [(-w / 2, 0), (w / 2, 0), (w / 2, h * 0.20), (w * 0.22, h * 0.27), (0, h * 0.20), (-w * 0.24, h * 0.30), (-w / 2, h * 0.22)]
    plate("pane", hills, [], lambda u, v: P(u, v, 0.004), nn, 0.7, (0.14, 0.34, 0.18))
    plate("pane", out, [ring], P, nn, 0.5, lambda u, v: tuple(c * (0.50 + 0.55 * v / h) for c in (0.56, 0.78, 0.54)))
    lead = lambda a, b, t=0.045: block("metal", (np.array(P(*a, 0.02)) + np.array(P(*b, 0.02))) / 2, (math.dist(a, b) + t, t, 0.05), [(np.array(P(*b)) - np.array(P(*a))) / max(1e-6, math.dist(a, b)), np.cross(nn, (np.array(P(*b)) - np.array(P(*a))) / max(1e-6, math.dist(a, b))), nn], 0, (0.16, 0.15, 0.15))  # noqa: E731
    for loop in (star, ring, hills[2:]):
        for a, b in zip(loop, loop[1:] + (loop[:1] if loop is not hills[2:] else [])):
            if loop is hills[2:] or len(loop) == 16:
                lead(a, b)
    for i in range(8):  # rays from the star to the frame
        a = math.tau * i / 8 + math.pi / 2
        p = ring[i * 2]
        q, t = p, 0.0
        while within(q, out) and not within(q, hills) and t < h:
            t += 0.08
            q = (p[0] + math.cos(a) * t, p[1] + math.sin(a) * t)
        lead(p, q)
    for s in (-1, 1):
        lead((s * w * 0.17, 0), (s * w * 0.17, h * 0.21))


# ---------------------------------------------------------------- things
def chain(p, y1, r=0.02):
    beam("metal", p, (p[0], y1, p[2]), r * 2, tint=(0.34, 0.30, 0.28), bevel=0)


def hang(x, y, z, top, s=1.3, kind=None, lit=True):
    """Lantern on a chain from the ceiling. kind: also a lamp."""
    chain((x, y, z), top)
    if lit:
        lantern((x, y, z), s)
    else:
        n = len(bk("glow").v)
        lantern((x, y, z), s)
        unlit(n)
    if kind:
        lamp_at(x, y - 0.75 * s, z, kind)


def unlit(n):
    """Whatever glass was added after the first n pieces stays dark: a lantern for somebody who is not here yet."""
    while len(bk("glow").v) > n:
        bk("dark").add(*take_back("glow"))


def niche(x, y, z, w, h):
    """Pointed recess with light rising from its foot. Front +z."""
    pointed(x, y, z, 0, w, h, "teal", 0.24, False)
    take_back("teal")
    plate("pane", arch_pts(w, h), [], lambda u, v: (x + u, y + v, z + 0.03), (0, 0, 1), 0.45, lambda u, v: tuple(c * (0.05 + 0.95 * max(0, 1 - v / h * 1.15) ** 2.4) for c in (0.06, 0.27, 0.23)))


def small_lantern(x, y, z, lit=True, s=1.0):
    """Lantern that stands: one for a traveller."""
    dark = (0.34, 0.27, 0.20)
    lathe("metal", (x, y, z), [(0.085 * s, 0), (0.095 * s, 0.03 * s), (0.06 * s, 0.05 * s)], 6, dark)
    lathe("glow" if lit else "dark", (x, y + 0.045 * s, z), [(0.048 * s, 0), (0.058 * s, 0.17 * s)], 6)
    lathe("metal", (x, y + 0.21 * s, z), [(0.095 * s, 0), (0.035 * s, 0.08 * s), (0.02 * s, 0.12 * s)], 6, dark)
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        o = np.array([math.cos(a), 0, math.sin(a)]) * s
        beam("metal", np.array([x, y + 0.04 * s, z]) + o * 0.062, np.array([x, y + 0.22 * s, z]) + o * 0.072, 0.014 * s, tint=dark, bevel=0)


def candle(x, y, z, h=0.18, lit=True):
    lathe("clay", (x, y, z), [(0.035, 0), (0.032, h)], 6, CREAM)
    if lit:
        lathe("glow", (x, y + h, z), [(0.012, 0), (0.022, 0.03), (0.002, 0.10)], 5)


def books(x0, x1, y, z, depth=0.24, h=0.30, share=0.9):
    """A row of spines along x, some leaning, with gaps, scrolls and crystals."""
    x = x0
    while x < x1 - 0.04:
        q = rng.random()
        if q > share:
            k = rng.random()
            if k < 0.4:
                gem(Vector((x + 0.10, y, z)), Vector((x + 0.10 + rng.uniform(-.03, .03), y + h * 0.8, z)), 0.055)
            elif k < 0.75:
                for i in range(3):
                    lathe("clay", (x + 0.06 + i * 0.07, y, z + rng.uniform(-.04, .04)), [(0.03, 0), (0.03, h * rng.uniform(0.7, 1.0))], 6, jit(CREAM, 0.1))
            x += 0.26
            continue
        w = rng.uniform(0.045, 0.095)
        hh = h * rng.uniform(0.72, 1.0)
        block("clay", (x + w / 2, y + hh / 2, z + rng.uniform(-.015, .015)), (w - 0.006, hh, depth), None, 0, jit(rng.choice(BOOKS), 0.16))
        x += w


def shelf(x, y, z, yaw, w=1.8, h=3.2, rows=7, d=0.42, share=0.9):
    """Bookcase with its back at z, front +z."""
    with at((x, y, z), yaw):
        for s in (-1, 1):
            block("wood", (s * (w / 2 - 0.05), h / 2, d / 2), (0.10, h, d), None, 0.01, jit(OAK_D, 0.08))
        block("wood", (0, h / 2, 0.03), (w, h, 0.05), None, 0, (0.24, 0.17, 0.12))
        block("wood", (0, h + 0.05, d / 2 + 0.02), (w + 0.14, 0.12, d + 0.12), None, 0.03, jit(OAK, 0.08))
        block("wood", (0, 0.06, d / 2), (w, 0.14, d + 0.04), None, 0.02, OAK_D)
        step = (h - 0.14) / rows
        for i in range(rows):
            yy = 0.13 + i * step
            if i:
                block("wood", (0, yy - 0.02, d / 2), (w - 0.18, 0.04, d - 0.04), None, 0, jit(OAK, 0.1))
            books(-w / 2 + 0.12, w / 2 - 0.12, yy, d / 2 + 0.02, d * 0.62, step - 0.08, share)
        block(None, (0, h / 2, d / 2), (w, h, d), col=True)


def rug(x, y, z, yaw, w, d, mat="cloth_teal", border="cloth_ochre"):
    """Woven carpet with a border and fringe."""
    with at((x, y, z), yaw):
        # the canvas shader sways where v is above 0.15, and a rug must lie still
        whole, field = (rect(-w / 2 + e, -d / 2 + e + 20, w / 2 - e, d / 2 - e + 20) for e in (0, 0.22))
        plate(border, whole, [field], lambda u, v: (u, 0.025, v - 20), (0, 1, 0), 0.5)
        plate(mat, field, [], lambda u, v: (u, 0.025, v - 20), (0, 1, 0), 0.5)
        for s in (-1, 1):
            n = int(w / 0.14)
            for i in range(n):
                block("clay", (-w / 2 + (i + 0.5) * w / n, 0.012, s * (d / 2 + 0.06)), (0.05, 0.024, 0.14), None, 0, CREAM)


def cushion_seat(x, y, z, r=0.34, tint=(0.34, 0.50, 0.48)):
    lathe("clay", (x, y, z), [(r * 0.8, 0), (r, 0.06), (r * 1.02, 0.12), (r * 0.82, 0.19), (r * 0.12, 0.17)], 12, jit(tint, 0.1))


def stool(x, y, z, s=1.0):
    lathe("wood", (x, y, z), [(0.15 * s, 0.42), (0.21 * s, 0.44), (0.21 * s, 0.50), (0.18 * s, 0.52)], 10, jit(OAK, 0.12))
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        beam("wood", (x + math.cos(a) * 0.20 * s, y, z + math.sin(a) * 0.20 * s), (x + math.cos(a) * 0.10 * s, y + 0.45, z + math.sin(a) * 0.10 * s), 0.05, tint=OAK_D, bevel=0)
    block(None, (x, y + 0.25, z), (0.36, 0.5, 0.36), col=True)


def long_table(x, y, z, yaw, w=3.0, d=0.95, benches=True):
    """Trestle table with benches on both long sides."""
    with at((x, y, z), yaw):
        for i in range(4):
            block("wood", (0, 0.77, -d / 2 + d * (i + 0.5) / 4), (w, 0.07, d / 4 - 0.01), None, 0.01, jit(OAK, 0.12))
        for s in (-1, 1):
            xx = s * (w / 2 - 0.45)
            beam("wood", (xx, 0.0, -d * 0.36), (xx, 0.74, -d * 0.16), 0.10, tint=OAK_D, bevel=0.01)
            beam("wood", (xx, 0.0, d * 0.36), (xx, 0.74, d * 0.16), 0.10, tint=OAK_D, bevel=0.01)
            beam("wood", (xx, 0.70, -d * 0.44), (xx, 0.70, d * 0.44), 0.10, tint=OAK_D, bevel=0.01)
        beam("wood", (-w / 2 + 0.45, 0.28, 0), (w / 2 - 0.45, 0.28, 0), 0.09, tint=OAK_D, bevel=0.01)
        block(None, (0, 0.41, 0), (w, 0.82, d), col=True)
        if benches:
            for s in (-1, 1):
                q = s * (d / 2 + 0.38)
                block("wood", (0, 0.44, q), (w - 0.2, 0.07, 0.34), None, 0.01, jit(OAK, 0.12))
                for e in (-1, 1):
                    block("wood", (e * (w / 2 - 0.4), 0.21, q), (0.08, 0.42, 0.30), None, 0.01, OAK_D)
                block(None, (0, 0.24, q), (w - 0.2, 0.48, 0.34), col=True)


def setting(x, y, z, cup=True, food=True):
    """Bowl, spoon and cup of somebody who eats here."""
    lathe("clay", (x, y, z), [(0.05, 0), (0.11, 0.05), (0.13, 0.075), (0.11, 0.06)], 10, jit((0.52, 0.50, 0.44), 0.15))
    if food:
        lathe("clay", (x, y + 0.045, z), [(0.095, 0), (0.05, 0.02)], 8, jit((0.58, 0.38, 0.18), 0.2))
    beam("wood", (x + 0.16, y + 0.01, z - 0.08), (x + 0.17, y + 0.01, z + 0.10), 0.022, tint=OAK, bevel=0)
    if cup:
        lathe("clay", (x - 0.17, y, z - 0.05), [(0.032, 0), (0.042, 0.10), (0.035, 0.09)], 8, jit((0.28, 0.46, 0.43), 0.15))


def chest(x, y, z, yaw, s=1.0, open_=False):
    """Travelling chest with brass bands."""
    with at((x, y, z), yaw):
        w, h, d = 1.05 * s, 0.46 * s, 0.62 * s
        block("wood", (0, h / 2, 0), (w, h, d), None, 0.02, jit((0.42, 0.27, 0.17), 0.06))
        t = math.radians(-62 if open_ else 0)
        lid = [(1, 0, 0), (0, math.cos(t), math.sin(t)), (0, -math.sin(t), math.cos(t))]
        hinge = np.array([0, h, -d / 2])
        P = lambda u, v, q: tuple(hinge + np.array([u, v, q]) @ np.array(lid))  # noqa: E731
        for i in range(4):  # round lid
            a = math.pi * (i + 0.5) / 4
            q = np.array([0, math.sin(a) * 0.20 * s, d / 2 - math.cos(a) * d / 2 * 0.92])
            tan = np.array([0, math.cos(a) * 0.20 * s, math.sin(a) * d / 2 * 0.92])
            ln = np.linalg.norm(tan)
            tan /= ln
            A = np.array([(1, 0, 0), np.cross(tan, (1, 0, 0)), tan])
            block("wood", P(*q), (w, 0.05, ln * 0.80), A @ np.array(lid), 0.01, jit((0.42, 0.27, 0.17), 0.08))
            for e in (-0.36, 0, 0.36):
                block("copper", P(e * w, *(q[1:])), (0.07, 0.07, ln * 0.82), A @ np.array(lid), 0, BRASS)
        for e in (-0.36, 0, 0.36):
            block("copper", (e * w, h / 2, 0), (0.07, h + 0.02, d + 0.03), None, 0, BRASS)
        block("copper", (0, h - 0.04, d / 2 + 0.02), (0.16, 0.18, 0.05), None, 0.01, BRASS)
        block(None, (0, 0.34 * s, 0), (w, 0.68 * s, d), col=True)


def sleeper(x, y, z, yaw, tint=(0.42, 0.52, 0.48), two=False, messy=True):
    """Timber bed along z, pillow at -z; two = a bunk above it."""
    with at((x, y, z), yaw):
        for lv in ((0.0, 1.35) if two else (0.0,)):
            block("wood", (0, lv + 0.30, 0), (0.98, 0.14, 2.05), None, 0.02, jit(OAK, 0.08))
            block("clay", (0, lv + 0.43, 0), (0.88, 0.17, 1.92), None, 0.06, jit(CREAM, 0.05), 0.01)
            block("clay", (0, lv + 0.56, -0.72), (0.66, 0.15, 0.34), None, 0.06, jit((0.86, 0.84, 0.76), 0.05), 0.015)
            # blanket that hangs over the sides
            vs, fs, n, m = [], [], 8, 7
            t = jit(tint if lv == 0 else (0.60, 0.44, 0.30), 0.1)
            for j in range(m + 1):
                for i in range(n + 1):
                    u = -1 + 2 * i / n
                    px = max(-0.50, min(0.50, u * 0.66))
                    drop = max(0.0, abs(u * 0.66) - 0.48) * 1.5
                    vs.append((px, lv + 0.545 - drop + (rng.uniform(-.012, .018) if messy else 0), -0.42 + 1.42 * j / m + (0.10 * u if messy and j == 0 else 0)))
            for j in range(m):
                for i in range(n):
                    fs.append((j * (n + 1) + i, (j + 1) * (n + 1) + i, (j + 1) * (n + 1) + i + 1, j * (n + 1) + i + 1))
            k = bk("clay")
            k.add(vs + [(v[0], v[1] - 0.03, v[2]) for v in vs], fs + [tuple(i + len(vs) for i in f[::-1]) for f in fs], t)
        h = 2.25 if two else 0.72
        for sx in (-1, 1):
            for sz, hh in ((-1, h if two else 0.95), (1, h)):
                block("wood", (sx * 0.48, hh / 2, sz * 1.0), (0.09, hh, 0.09), None, 0.01, OAK_D)
        for sz in (-1, 1):
            block("wood", (0, 0.62 if sz > 0 else 0.74, sz * 1.0), (0.94, 0.09, 0.05), None, 0, OAK)
            if two:
                block("wood", (0, 1.95, sz * 1.0), (0.94, 0.09, 0.05), None, 0, OAK)
        if two:
            for i in range(5):
                block("wood", (0.50, 0.35 + i * 0.28, 0.72), (0.05, 0.05, 0.40), None, 0, OAK)
        block(None, (0, (1.95 if two else 0.56) / 2, 0), (1.0, 1.95 if two else 0.56, 2.08), col=True)


def hearth(x, y, z, yaw, w=2.4, pot_=True, hood=3.2):
    """Cooking fire in the wall: stone cheeks, a hood, embers, a cauldron on its crane. Front +z."""
    with at((x, y, z), yaw):
        for s in (-1, 1):
            for k in range(4):
                block("stone", (s * (w / 2 - 0.22), 0.19 + k * 0.38, 0.42), (0.44 + (0.05 if k % 2 else 0), 0.36, 0.88), None, 0.05, moss_jit(GREY, 0.08, 0.0), 0.015)
        block("stone", (0, 1.66, 0.46), (w + 0.25, 0.28, 1.02), None, 0.06, jit(PALE_G, 0.04))
        vs = [(sx * ww, yy, zz) for ww, yy, zb, zf in ((w / 2, 1.78, 0.0, 0.88), (w * 0.27, hood, 0.0, 0.46)) for sx, zz in ((-1, zb), (1, zb), (1, zf), (-1, zf))]
        bk("stone").add(vs, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], GREY_D)
        block("stone", (0, 0.07, 0.62), (w + 0.1, 0.16, 1.28), None, 0.04, moss_jit(GREY_D, 0.05, 0))
        block("dark", (0, 0.85, 0.02), (w - 0.8, 1.5, 0.04), None, 0)
        for i in range(5):  # logs and embers
            a = rng.uniform(-0.5, 0.5)
            beam("wood", (-0.45 + i * 0.16, 0.22, 0.28), (-0.25 + i * 0.13 + a * 0.2, 0.30 + rng.uniform(0, 0.1), 0.72), 0.11, tint=(0.16, 0.11, 0.09), bevel=0.02)
        for i in range(9):
            lathe("glow" if i % 3 else "red", (rng.uniform(-.45, .45), 0.15, rng.uniform(0.3, 0.7)), [(0.07, 0), (0.05, 0.07), (0.01, 0.10)], 5)
        for i in range(5):
            xx, hh = -0.34 + i * 0.17, rng.uniform(0.28, 0.55)
            lathe("glow", (xx, 0.24, 0.5 + rng.uniform(-.1, .1)), [(0.05, 0), (0.095, hh * 0.3), (0.05, hh * 0.7), (0.004, hh)], 6)
        if pot_:
            beam("metal", (-0.75, 1.42, 0.5), (0.75, 1.42, 0.5), 0.05, tint=kit.IRON, bevel=0)
            beam("metal", (0, 1.42, 0.5), (0, 1.12, 0.5), 0.03, tint=kit.IRON, bevel=0)
            lathe("metal", (0, 0.66, 0.5), [(0.12, 0), (0.28, 0.08), (0.33, 0.25), (0.28, 0.40), (0.32, 0.45), (0.25, 0.42)], 12, (0.28, 0.25, 0.25))
            lathe("clay", (0, 1.03, 0.5), [(0.25, 0), (0.12, 0.015)], 10, (0.62, 0.42, 0.20))
        box_col(-w / 2, 0, 0, w / 2, hood, 0.9)
        box_col(-w / 2 - 0.05, 0, 0.8, w / 2 + 0.05, 0.16, 1.24)
        lamp_at(0, 1.0, 1.25, "fire")


def wall_shelf(x, y, z, yaw, w=1.6, what="jars"):
    """Board on brackets with pots, bottles, herbs or lanterns."""
    with at((x, y, z), yaw):
        block("wood", (0, 0, 0.17), (w, 0.05, 0.32), None, 0.01, jit(OAK, 0.1))
        for s in (-1, 1):
            beam("wood", (s * w * 0.38, -0.26, 0.02), (s * w * 0.38, -0.03, 0.28), 0.05, tint=OAK_D, bevel=0)
        q = -w / 2 + 0.14
        while q < w / 2 - 0.08:
            k = rng.random()
            if what == "jars":
                if k < 0.45:
                    lathe("clay", (q, 0.025, 0.17), [(0.06, 0), (0.095, 0.08), (0.085, 0.17), (0.05, 0.21), (0.065, 0.24)], 8, jit(rng.choice(((0.62, 0.40, 0.26), (0.40, 0.50, 0.46), (0.72, 0.62, 0.46))), 0.12))
                elif k < 0.75:
                    lathe("teal" if k < 0.58 else "clay", (q, 0.025, 0.17), [(0.05, 0), (0.055, 0.15), (0.022, 0.20), (0.022, 0.27)], 7, jit((0.30, 0.36, 0.26), 0.1))
                else:
                    lathe("clay", (q, 0.025, 0.17), [(0.05, 0), (0.12, 0.05), (0.14, 0.09), (0.12, 0.07)], 9, jit((0.66, 0.52, 0.36), 0.12))
                q += rng.uniform(0.20, 0.30)
            else:
                small_lantern(q, 0.025, 0.17, True, 1.0)
                q += 0.28


def herbs(a, b, n=7):
    """Bundles hung up to dry on a string."""
    a, b = Vector(a), Vector(b)
    beam("wood", a, b, 0.025, tint=(0.62, 0.50, 0.34), bevel=0)
    for i in range(n):
        p = a.lerp(b, (i + 0.5) / n)
        t = jit(rng.choice(((0.40, 0.46, 0.22), (0.54, 0.44, 0.24), (0.46, 0.34, 0.46))), 0.15)
        L = rng.uniform(0.28, 0.46)
        for k in range(5):
            o = Vector((rng.uniform(-.07, .07), -L * rng.uniform(0.8, 1.0), rng.uniform(-.07, .07)))
            beam("clay", p, p + o, 0.035, 0.02, jit(t, 0.1), 0)


def teacher(x, y, z, yaw, seed):
    """Robed figure of one of the nine, hood up, a lantern in both hands."""
    with at((x, y, z), yaw):
        t = moss_jit(PALE_G, 0.05, 0.0)
        block("stone", (0, 0.22, 0), (1.05, 0.46, 0.95), None, 0.06, moss_jit(GREY_D, 0.05, 0.1))
        rune(0, 0.23, 0.50, 0, 0.16, seed, tint=PALE_G)
        n, ph = 18, seed * 1.7
        turn = math.sin(seed * 2.3) * 0.25
        R = [(0.44, 0.0, 0.10), (0.42, 0.25, 0.10), (0.36, 0.7, 0.08), (0.31, 1.05, 0.055), (0.335, 1.32, 0.035), (0.34, 1.50, 0.02), (0.20, 1.64, 0.0), (0.12, 1.68, 0.0)]
        vs, fs = [], []
        for r, yy, fold in R:
            for i in range(n):
                a = math.tau * i / n
                q = r * (1 + fold * math.cos(6 * a + ph + yy * 0.6))
                vs.append((math.cos(a) * q * 1.05, 0.45 + yy, math.sin(a) * q * 0.82))
        for j in range(len(R) - 1):
            for i in range(n):
                k = (i + 1) % n
                fs.append((j * n + i, (j + 1) * n + i, (j + 1) * n + k, j * n + k))
        fs += [tuple(range(n)), tuple((len(R) - 1) * n + i for i in reversed(range(n)))]
        bk("stone").add(vs, fs, t)
        c = np.array([0, 2.24, 0.03])  # hood, hollow in front
        for dx, dy, dz, sx, sy, sz in ((0, 0, -0.04, 0.20, 0.26, 0.20),):
            lathe("stone", c + (dx, dy - 0.26, dz), [(0.17, 0), (0.215, 0.14), (0.22, 0.28), (0.17, 0.43), (0.06, 0.53), (0.0, 0.55)], 12, t)
        block("dark", c + (turn * 0.3, -0.01, 0.14), (0.20, 0.27, 0.07), yaw_axes(turn * 40), 0.03)
        for s in (-1, 1):
            tube("stone", Vector((s * 0.33, 1.86, 0.0)), Vector((s * 0.10, 1.48, 0.38)), [(0.12, 0), (0.13, 0.5), (0.15, 0.92), (0.10, 1.0)], 8, t)
        small_lantern(0, 1.44, 0.46, True, 1.25)
        block(None, (0, 1.2, 0), (1.05, 2.4, 0.95), col=True)


def rack(x, y, z, yaw, w, kind="clothes"):
    """Pegs with cloaks and bags."""
    with at((x, y, z), yaw):
        block("wood", (0, 0, 0.04), (w, 0.14, 0.05), None, 0.01, OAK_D)
        n = round(w / 0.42)
        for i in range(n):
            q = -w / 2 + (i + 0.5) * w / n
            beam("wood", (q, 0.0, 0.05), (q, 0.06, 0.17), 0.035, tint=OAK, bevel=0)
            if rng.random() < 0.75:
                banner(q, -0.02, 0.15, rng.uniform(-8, 8), rng.uniform(0.8, 1.25), 0.34, rng.choice(("cloth_teal", "cloth_ochre", "cloth_rust", "cloth_plum")))
