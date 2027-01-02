# The places of Ignis Prime after Tom's reference images. Every group is modelled around its region's centre
# (x, z local, y = world height). Spots other systems use are in scripts/worlds/ignis_places.gd; keep them clear.
# Run: python build_places.py [draft] [only=<region>]
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ignis_land
import land as kessara_land

kessara_land.height_grid = lambda: None  # build_marks would read Kessara's heights; it gets those of Ignis below
import build_marks as bm
import kit
import stations
from build_marks import *

EXR = os.path.join(kit.ROOT, "assets", "models", "worlds", "ignis", "ignis_height.exr")


def read_heights():
    img = bpy.data.images.load(EXR)
    n = img.size[0]
    px = np.empty(n * n * 4, "f")
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape(n, n, 4)[::-1, :, 0]


bm.CENTRES = dict(ignis_land.CENTRES, sanctum=(-150, -600), forge=(150, -390), drydock=(10, 292), prison_pier=(-430, -42), wilds=(0, 0))
kit.OUT = os.path.join(kit.ROOT, "assets", "models", "worlds", "ignis")
kit.SUN = Vector((-0.60, 0.52, 0.52)).normalized()

BAS = (0.47, 0.42, 0.42)       # basalt masonry
BAS_D = (0.33, 0.29, 0.30)
STEEL = (0.42, 0.39, 0.40)
DKIRON = (0.27, 0.245, 0.255)
RUST = (0.47, 0.30, 0.245)
ROOF = (0.47, 0.265, 0.21)
TIMBER = (0.46, 0.35, 0.29)
IMP = (0.44, 0.445, 0.49)
IMP_D = (0.30, 0.30, 0.34)
PLATE = (0.55, 0.51, 0.50)
UP = Vector((0, 1, 0))


# ---------------------------------------------------------------- parts
def gable(x0, x1, z0, z1, y, rise, over=0.7, tint=ROOF, mat="metal"):
    """Pitched roof of corrugated sheets, ridge along x."""
    zm, half = (z0 + z1) / 2, (z1 - z0) / 2
    sl = math.hypot(half + over, rise * (half + over) / half)
    drop = rise * over / half
    n = max(3, round((x1 - x0 + 2 * over) / 1.1))
    for s in (-1, 1):
        d = Vector((0, -(rise + drop), s * (half + over))).normalized()
        nn = Vector((1, 0, 0)).cross(d) * -s
        mid = Vector((0, y + rise - (rise + drop) / 2, zm + s * (half + over) / 2))
        ax = [Vector((1, 0, 0)), nn, Vector((1, 0, 0)).cross(nn)]
        w = (x1 - x0 + 2 * over) / n
        for i in range(n):
            for k in range(2):
                t = jit(tint if rng.random() > 0.2 else rng.choice(((0.62, 0.36, 0.24), (0.36, 0.25, 0.23), (0.45, 0.36, 0.34))), 0.12)
                c = mid + d * (sl / 4) * (1 if k else -1) + Vector((x0 - over + w * (i + 0.5), 0, 0)) + nn * (0.10 + 0.05 * (1 - k))
                block(mat, c, (w * 0.98, 0.10, sl / 2 + 0.15), ax, 0.03, t, 0.012)
            beam(mat, mid + Vector((x0 - over + w * i, 0, 0)) - d * sl / 2 + nn * 0.2, mid + Vector((x0 - over + w * i, 0, 0)) + d * sl / 2 + nn * 0.2, 0.09, tint=jit(tint, 0.1), bevel=0)
        block(None, mid + Vector(((x0 + x1) / 2, 0, 0)), (x1 - x0 + 2 * over, 0.25, sl), ax, col=True)
    beam(mat, (x0 - over, y + rise + 0.16, zm), (x1 + over, y + rise + 0.16, zm), 0.4, 0.2, jit(RUST), 0.05)
    for x in (x0, x1):  # gable ends
        bk("wood").add([(x, y, z0), (x, y, z1), (x, y + rise, zm)], [(0, 1, 2), (2, 1, 0)] if x == x0 else [(2, 1, 0), (0, 1, 2)], TIMBER, [(z0, 0), (z1, 0), (zm, rise)])


def pane(x, y, z, yaw, w=1.1, h=1.3, mat="amber"):
    ax = yaw_axes(yaw)
    c = np.array([x, y, z])
    block(mat, c, (w, h, 0.05), ax, 0)
    for s in (-1, 1):
        block("wood", c + np.array([s * w / 2, 0, 0.04]) @ ax, (0.14, h + 0.2, 0.14), ax, 0.02, DKIRON)
        block("wood", c + np.array([0, s * h / 2, 0.04]) @ ax, (w + 0.3, 0.14, 0.16), ax, 0.02, DKIRON)
    block("metal", c + np.array([0, 0, 0.03]) @ ax, (0.06, h, 0.05), ax, 0, DKIRON)


def door(x, y, z, yaw, w=1.4, h=2.4, light=True):
    ax = yaw_axes(yaw)
    c = np.array([x, y + h / 2, z])
    block("wood", c, (w, h, 0.10), ax, 0.02, TIMBER)
    for s in (-1, 1):
        block("metal", c + np.array([s * (w / 2 + 0.1), 0, 0.03]) @ ax, (0.22, h + 0.1, 0.24), ax, 0.03, DKIRON)
    block("metal", c + np.array([0, h / 2 + 0.12, 0.05]) @ ax, (w + 0.6, 0.24, 0.3), ax, 0.03, DKIRON)
    for yy in (-0.6, 0.5):
        block("metal", c + np.array([0, yy, 0.06]) @ ax, (w * 0.92, 0.10, 0.05), ax, 0, IRON)
    if light:
        lantern(tuple(c + np.array([w / 2 + 0.45, 0.95, 0.42]) @ ax), 1.0, True)


def house(x, y, z, yaw, w=9.0, d=7.0, floors=2, porch=True, chimney=True, roof=ROOF):
    """Workers' house: basalt ground floor, plank and sheet upper floor, rusty roof. Front is +z."""
    with at((x, y, z), yaw):
        hw, hd, h1 = w / 2, d / 2, 3.1
        gridbox("stone", (-hw, -1.4, -hd), (hw, h1, hd), 1.6, BAS)
        for sx in (-1, 1):
            for sz in (-1, 1):
                for k in range(6):  # corner stones
                    block("stone", (sx * hw, 0.15 + k * 0.55, sz * hd), (0.9 if k % 2 else 0.6, 0.5, 0.6 if k % 2 else 0.9), None, 0.06, jit(BAS_D, 0.12), 0.02)
        top = h1
        if floors > 1:
            top = h1 + 2.9
            gridbox("wood", (-hw - 0.25, h1, -hd - 0.25), (hw + 0.25, top, hd + 0.25), 1.6, TIMBER)
            for i in range(int(w / 1.5) + 1):
                xx = -hw - 0.25 + i * (w + 0.5) / int(w / 1.5)
                for s in (-1, 1):
                    beam("wood", (xx, h1 - 0.15, s * (hd + 0.28)), (xx, top, s * (hd + 0.28)), 0.2, tint=DKIRON, bevel=0.03)
            for s in (-1, 1):
                beam("wood", (-hw - 0.4, h1, s * (hd + 0.3)), (hw + 0.4, h1, s * (hd + 0.3)), 0.28, tint=DKIRON)
                for i in range(2):
                    pane((i - 0.5) * w * 0.46, h1 + 1.45, s * (hd + 0.28), 0 if s > 0 else 180)
                pane(s * (hw + 0.28), h1 + 1.45, 0, 90 * s)
        block(None, (0, top / 2 - 0.7, 0), (w + 0.4, top + 1.4, d + 0.4), col=True)
        gable(-hw, hw, -hd, hd, top, d * 0.36, 0.8, roof)
        door(-w * 0.18, 0, hd + 0.06, 0)
        for xx in (w * 0.24,):
            pane(xx, 1.6, hd + 0.05, 0, 1.6, 1.3)
        pane(-hw - 0.05, 1.6, 0, -90)
        pane(hw + 0.05, 1.6, 0, 90)
        if porch:
            for i in range(max(3, int(w / 1.3))):
                n = max(3, int(w / 1.3))
                xx = -hw + (i + 0.5) * w / n
                block("metal", (xx, h1 - 0.35, hd + 1.35), (w / n * 0.98, 0.08, 2.9), [(1, 0, 0), Vector((0, 0.97, 0.22)).normalized(), Vector((0, -0.22, 0.97)).normalized()], 0.02, jit(roof, 0.18), 0.012)
            for xx in (-hw + 0.2, 0.3, hw - 0.2):
                beam("wood", (xx, -0.2, hd + 2.5), (xx, h1 - 0.6, hd + 2.5), 0.2, tint=TIMBER, col=True)
            beam("wood", (-hw, h1 - 0.62, hd + 2.5), (hw, h1 - 0.62, hd + 2.5), 0.2, tint=DKIRON)
        if chimney:
            pipe([(hw - 1.4, top - 0.5, -hd * 0.4), (hw - 1.4, top + d * 0.36 + 2.0, -hd * 0.4)], 0.32, DKIRON)
            lathe("metal", (hw - 1.4, top + d * 0.36 + 2.0, -hd * 0.4), [(0.45, 0), (0.45, 0.3), (0.2, 0.6)], 10, RUST)


def pipe(pts, r=0.3, tint=RUST, flange=4.0, col=False):
    pts = [Vector(p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        L = (b - a).length
        tube("metal", a, b, [(r, 0), (r, 1)], 10, jit(tint, 0.08), col)
        for k in range(max(2, int(L / flange) + 1)):
            t = k / max(1, int(L / flange)) if L > flange else k
            p = a.lerp(b, min(t, 1))
            dd = (b - a).normalized() * 0.12
            tube("metal", p - dd, p + dd, [(r * 1.28, 0), (r * 1.28, 1)], 10, DKIRON)
    for p in pts[1:-1]:
        lathe("metal", p - Vector((0, r * 1.2, 0)), [(r * 0.6, 0), (r * 1.25, r * 0.5), (r * 1.25, r * 1.9), (r * 0.6, r * 2.4)], 10, tint)


def stack(x, y, z, r, h, tint=(0.36, 0.30, 0.30)):
    """Tall chimney with rings and a glowing mouth."""
    lathe("metal", (x, y, z), [(r * 1.5, -1), (r * 1.45, h * 0.06), (r * 1.1, h * 0.10), (r * 0.8, h), (r * 1.0, h + 0.15), (r * 1.0, h + 0.7), (r * 0.7, h + 0.7), (r * 0.7, h + 0.2)], 16, tint, True)
    for k in range(1, 6):
        rr = r * (1.1 - 0.3 * k / 6)
        lathe("metal", (x, y + h * k / 6, z), [(rr + 0.02, 0), (rr + 0.12, 0.05), (rr + 0.12, 0.25), (rr + 0.02, 0.3)], 16, RUST if k % 2 else DKIRON)
    lathe("glow", (x, y + h + 0.3, z), [(r * 0.68, 0), (r * 0.68, 0.05)], 12)


def silo(x, y, z, r, h):
    lathe("metal", (x, y, z), [(r, -1), (r, h), (r * 0.92, h + r * 0.35), (r * 0.5, h + r * 0.75), (r * 0.15, h + r * 0.85)], 20, jit((0.50, 0.40, 0.37), 0.08), True)
    n = int(h / 2)
    for k in range(n + 1):
        lathe("metal", (x, y + k * h / n, z), [(r + 0.02, -0.08), (r + 0.10, -0.05), (r + 0.10, 0.08), (r + 0.02, 0.1)], 20, RUST if k % 3 else DKIRON)
    for i in range(6):
        a = math.tau * i / 6
        beam("metal", (x + math.cos(a) * (r + 0.05), y, z + math.sin(a) * (r + 0.05)), (x + math.cos(a) * (r + 0.05), y + h, z + math.sin(a) * (r + 0.05)), 0.16, tint=DKIRON, bevel=0)
    for k in range(int(h / 0.5)):  # ladder
        beam("metal", (x - 0.25, y + k * 0.5, z + r + 0.2), (x + 0.25, y + k * 0.5, z + r + 0.2), 0.05, tint=DKIRON, bevel=0)
    for s in (-1, 1):
        beam("metal", (x + s * 0.27, y, z + r + 0.2), (x + s * 0.27, y + h, z + r + 0.2), 0.06, tint=DKIRON, bevel=0)


def lattice(a, b, w0, w1, bays, tint=DKIRON, t=0.16, col=True):
    """Square lattice mast or boom from a to b, w0 wide at a and w1 at b."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.cross(Vector((0, 0, 1)) if abs(d.y) > 0.9 else UP).normalized()
    v = d.cross(u)

    def corner(i, k):
        s = k / bays
        w = (w0 + (w1 - w0) * s) / 2
        sx, sy = ((-1, -1), (1, -1), (1, 1), (-1, 1))[i % 4]
        return a.lerp(b, s) + u * sx * w + v * sy * w
    for i in range(4):
        for k in range(bays):
            beam("metal", corner(i, k), corner(i, k + 1), t * 1.4, tint=jit(tint, 0.08), bevel=0)
            beam("metal", corner(i + 1 - k % 2, k), corner(i + k % 2, k + 1), t, tint=tint, bevel=0)
            beam("metal", corner(i, k), corner(i + 1, k), t, tint=tint, bevel=0)
    if col:
        block(None, (a + b) / 2, ((b - a).length, max(w0, w1) * 0.9, max(w0, w1) * 0.9), [d, u, v], col=True)


def tower_crane(x, y, z, yaw, h=26.0, arm=24.0, hook=9.0):
    with at((x, y, z), yaw):
        block("metal", (0, 0.3, 0), (4.2, 1.2, 4.2), None, 0.12, STEEL, 0, True)
        lattice((0, 0.8, 0), (0, h, 0), 2.0, 1.8, 10)
        block("metal", (0, h + 0.5, 0), (2.8, 1.0, 2.8), None, 0.1, RUST)
        block("metal", (1.9, h + 1.0, 1.6), (2.2, 2.2, 1.8), None, 0.12, STEEL)  # cab
        block("amber", (3.02, h + 1.2, 1.6), (0.05, 1.0, 1.4), None, 0)
        lattice((0, h + 1.7, 0), (arm, h + 1.7, 0), 1.4, 0.8, 10, RUST, 0.12, False)
        lattice((0, h + 1.7, 0), (-arm * 0.4, h + 1.7, 0), 1.4, 1.2, 4, RUST, 0.12, False)
        block("stone", (-arm * 0.38, h + 0.6, 0), (2.4, 2.6, 1.8), None, 0.08, BAS)
        for s in (arm * 0.8, -arm * 0.36):
            beam("metal", (0, h + 6, 0), (s, h + 2.3, 0), 0.10, tint=DKIRON, bevel=0)
        lattice((0, h + 1, 0), (0, h + 6, 0), 1.2, 0.3, 3, RUST, 0.12, False)
        lathe("red", (0, h + 6, 0), [(0.18, 0), (0.18, 0.3), (0.05, 0.45)], 8)
        t = arm * 0.62
        for s in (-0.25, 0.25):
            beam("metal", (t + s, h + 1.2, 0), (t + s, hook + 1.0, 0), 0.05, tint=DKIRON, bevel=0)
        block("metal", (t, hook + 0.6, 0), (0.9, 0.9, 0.5), None, 0.08, (0.72, 0.50, 0.22))
        tube("metal", (t, hook + 0.2, 0), (t, hook - 0.7, 0), [(0.10, 0), (0.18, 0.6), (0.06, 1)], 8, DKIRON)


def rail(pts, ys, tint=DKIRON, h=1.1, posts=2.4):
    """Iron railing."""
    ys = ys if isinstance(ys, (list, tuple)) else [ys] * len(pts)
    for i in range(len(pts) - 1):
        a, b = Vector((pts[i][0], ys[i], pts[i][1])), Vector((pts[i + 1][0], ys[i + 1], pts[i + 1][1]))
        n = max(1, round((b - a).length / posts))
        for k in range(n + 1):
            p = a.lerp(b, k / n)
            beam("metal", p - UP * 0.1, p + UP * h, 0.10, tint=tint, bevel=0)
        for hh in (h, h * 0.55):
            beam("metal", a + UP * hh, b + UP * hh, 0.08, tint=jit(RUST, 0.1), bevel=0)
        d = (b - a).normalized()
        s = d.cross(UP).normalized()
        block(None, (a + b) / 2 + UP * 0.55, ((b - a).length, 1.1, 0.14), [d, s.cross(d), s], col=True)


def deck(x0, x1, z0, z1, y, step=2.0, tint=PLATE, thick=0.4, rim=True):
    """Plated steel floor with an iron rim."""
    nx, nz = max(1, round((x1 - x0) / step)), max(1, round((z1 - z0) / step))
    for i in range(nx):
        for k in range(nz):
            cx, cz = x0 + (i + 0.5) * (x1 - x0) / nx, z0 + (k + 0.5) * (z1 - z0) / nz
            block("metal", (cx, y - thick / 2, cz), ((x1 - x0) / nx - 0.03, thick, (z1 - z0) / nz - 0.03), None, 0.03, jit(tint if rng.random() > 0.25 else rng.choice(((0.50, 0.42, 0.38), (0.46, 0.44, 0.46))), 0.08))
    if rim:
        for a, b in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
            beam("metal", (a[0], y - 0.25, a[1]), (b[0], y - 0.25, b[1]), 0.35, 0.7, DKIRON, 0.04)
    block(None, ((x0 + x1) / 2, y - thick / 2, (z0 + z1) / 2), (x1 - x0, thick, z1 - z0), col=True)


def pillars(xs, zs, y0, y1, w=0.6):
    for x in xs:
        for z in zs:
            lathe("metal", (x, y0, z), [(w * 1.3, 0), (w * 1.3, 0.8), (w * 0.8, 1.2), (w * 0.8, y1 - y0 - 0.8), (w * 1.2, y1 - y0)], 10, jit(DKIRON, 0.1), True)


def paving(pts, y, tint=(0.44, 0.45, 0.53)):
    floor("flag", pts, y, 1.6, tint, 0.8, 0.9)


def basalt_wall(a, b, y0, y1, thick=0.9):
    stone_wall(a, b, y0, y1, thick, 0.8, BAS)
    coping(a, b, y1, thick + 0.3, 0.3)


def stall(x, y, z, yaw, cloth, w=4.2):
    with at((x, y, z), yaw):
        for sx in (-1, 1):
            beam("wood", (sx * w / 2, -0.3, -1.3), (sx * w / 2, 2.9, -1.3), 0.15, tint=TIMBER, warp=0.02, col=True)
            beam("wood", (sx * w / 2, -0.3, 1.5), (sx * w / 2, 2.3, 1.5), 0.13, tint=TIMBER, warp=0.02, col=True)
        awning([(-w / 2, 2.9, -1.3), (w / 2, 2.9, -1.3), (-w / 2 - 0.2, 2.3, 1.7), (w / 2 + 0.2, 2.3, 1.7)], cloth, 0.22, 8, 5)
        block("wood", (0, 0.95, 0.9), (w * 0.94, 0.12, 0.9), None, 0.03, TIMBER)
        block("wood", (0, 0.45, 0.9), (w * 0.88, 0.9, 0.7), None, 0.03, (0.36, 0.28, 0.25), 0, True)
        for i in range(7):  # ingots, tools and ore
            k = -w * 0.4 + i * w * 0.8 / 6
            if i % 2:
                block("metal", (k, 1.08, 0.9 + rng.uniform(-.2, .2)), (0.36, 0.14, 0.2), yaw_axes(rng.uniform(-40, 40)), 0.03, (0.72, 0.68, 0.70) if i % 4 == 1 else RUST)
            else:
                lathe("stone", (k, 1.0, 0.9), [(0.16, 0), (0.22, 0.12), (0.10, 0.28)], 6, (0.46, 0.33, 0.28))
        crate(-w * 0.3, 0, -0.7, 0.8, 12)
        barrel(w * 0.33, 0, -0.7, 1.0)
        lantern((0, 2.55, 0.6), 1.0, True)


def brazier(x, y, z, s=1.0, light=True):
    lathe("metal", (x, y, z), [(0.5 * s, 0), (0.18 * s, 0.2 * s), (0.14 * s, 0.9 * s), (0.65 * s, 1.35 * s), (0.72 * s, 1.5 * s), (0.6 * s, 1.5 * s), (0.5 * s, 1.35 * s)], 10, DKIRON, True)
    lathe("glow", (x, y + 1.38 * s, z), [(0.55 * s, 0), (0.36 * s, 0.2 * s), (0.08 * s, 0.8 * s)], 7)
    if light:
        LANTERNS.append(Vector((x, y + 2.0 * s, z)))


def lava_lamp(x, y, z, yaw=0, light=True):
    """Street lamp of Cinderforge: iron post with a caged lantern."""
    lathe("stone", (x, y, z), [(0.4, -0.3), (0.38, 0.25), (0.24, 0.35)], 8, BAS_D)
    beam("metal", (x, y, z), (x, y + 3.6, z), 0.16, tint=DKIRON, bevel=0.04, col=True)
    d = Vector((math.cos(math.radians(yaw)), 0, -math.sin(math.radians(yaw))))
    p = Vector((x, y + 3.5, z))
    beam("metal", p, p + d * 0.9, 0.11, tint=DKIRON)
    beam("metal", p - UP * 0.6, p + d * 0.6, 0.07, tint=DKIRON)
    lantern(p + d * 0.8, 1.35, light)


def ore_heap(x, y, z, r, tint=(0.42, 0.30, 0.27), n=14):
    lathe("stone", (x, y, z), [(r, -0.3), (r * 0.72, r * 0.35), (r * 0.36, r * 0.62), (r * 0.08, r * 0.78)], 11, tint, True, 0.12)
    for i in range(n):
        a, q = rng.uniform(0, math.tau), r * rng.uniform(0.3, 1.05)
        block("stone", (x + math.cos(a) * q, y + max(0.05, r * 0.62 * (1 - q / r)), z + math.sin(a) * q), (rng.uniform(.3, .8),) * 3, yaw_axes(rng.uniform(0, 90)), 0.12, jit(tint, 0.2), 0.06)


def rails(a, b):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    s = d.cross(UP).normalized()
    for k in range(int((b - a).length / 0.9)):
        p = a + d * (0.45 + 0.9 * k)
        block("wood", p + UP * 0.04, (0.28, 0.14, 2.0), [d, s.cross(d), s], 0.02, jit(TIMBER, 0.12), 0.01)
    for q in (-0.6, 0.6):
        beam("metal", a + s * q + UP * 0.16, b + s * q + UP * 0.16, 0.10, 0.12, DKIRON, 0)


def ore_cart(x, y, z, yaw, full=True):
    with at((x, y, z), yaw):
        for sx in (-0.55, 0.55):
            for sz in (-0.6, 0.6):
                tube("metal", (sx, 0.42, sz - 0.06), (sx, 0.42, sz + 0.06), [(0.26, 0), (0.26, 1)], 10, DKIRON)
        gridbox("metal", (-1.0, 0.55, -0.7), (1.0, 1.5, 0.7), 0.8, RUST, -0.14, True)
        beam("metal", (-1.2, 0.6, 0), (1.2, 0.6, 0), 0.18, tint=DKIRON)
        if full:
            for i in range(8):
                block("stone", (rng.uniform(-.7, .7), 1.55, rng.uniform(-.45, .45)), (0.5, 0.4, 0.5), yaw_axes(rng.uniform(0, 90)), 0.1, jit((0.42, 0.30, 0.27), 0.2), 0.05)


def hazard(a, b, y, w=0.6):
    a, b = Vector((a[0], y, a[1])), Vector((b[0], y, b[1]))
    n = max(1, int((b - a).length / 1.6))
    d = (b - a).normalized()
    s = d.cross(UP).normalized()
    for i in range(n):
        block("metal", a.lerp(b, (i + 0.5) / n), (0.8, 0.03, w), [d, UP, s], 0, (0.92, 0.60, 0.20))


# ---------------------------------------------------------------- Cinderforge
def truss_bridge(a, b, y, deep):
    """Arched iron bridge with riveted trusses from a to b, on tall stone piers that stand in the lava."""
    a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
    L, d = (b - a).length, (b - a).normalized()
    with at((a.x, y, a.z), math.degrees(math.atan2(-d.x, -d.z))):
        deck(-3.4, 3.4, -L, 0, 0.06, 1.7, (0.46, 0.43, 0.44), 0.5)
        for s in (-1, 1):
            rail([(s * 3.3, 0), (s * 3.3, -L)], 0.06, DKIRON, 1.1, 1.9)
            block("metal", (s * 3.35, -0.35, -L / 2), (0.5, 0.9, L), None, 0.05, RUST)
            n = 14
            f = lambda t: Vector((s * 3.2, -deep * abs(2 * t - 1) ** 2.0 - 1.6, -L * t))  # noqa: E731
            for i in range(n):
                p, q = f(i / n), f((i + 1) / n)
                beam("metal", p, q, 0.75, 1.0, RUST, 0.06)
                beam("metal", q, (q.x, -0.4, q.z), 0.3, tint=DKIRON)
                if abs(i - n / 2 + 0.5) > 2:
                    lo, hi = (p, q) if i < n / 2 else (q, p)
                    beam("metal", lo, (hi.x, -0.5, hi.z), 0.2, tint=DKIRON, bevel=0)
            for z in (0.8, -L - 0.8):  # gate posts on tall piers
                gridbox("stone", (s * 4.6 - 1.4, -25, z - 1.7), (s * 4.6 + 1.4, 2.6, z + 1.7), 1.8, BAS, 0.3, True)
                block("stone", (s * 4.6, 2.8, z), (3.1, 0.45, 3.7), None, 0.1, BAS_D, 0.03)
                block("stone", (s * 4.6, -deep - 1.0, z), (3.3, 0.8, 4.0), None, 0.1, BAS_D, 0.03)
                lava_lamp(s * 4.6, 3.0, z, 90 * s, s > 0)
        for i in range(1, 7):  # cross beams under the deck
            z = -L * i / 7
            beam("metal", (-3.2, -0.6, z), (3.2, -0.6, z), 0.35, tint=DKIRON)


def wall_on(pts, up=0.95, thick=0.8, ys=None):
    """Parapet of stone that follows the ground, cut into short pieces."""
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        a, b = Vector((*a, 0)), Vector((*b, 0))
        n = max(1, round((b - a).length / 3.2))
        for i in range(n):
            p, q = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
            y = ys if ys is not None else max(gy(p.x, p.y), gy(q.x, q.y))
            basalt_wall((p.x, p.y), (q.x, q.y), y - 8.0, y + up, thick)
        y = ys if ys is not None else gy(a.x, a.y)
        gridbox("stone", (a.x - 0.75, y - 10, a.y - 0.75), (a.x + 0.75, y + up + 0.55, a.y + 0.75), 0.9, BAS_D, 0.05, True)


def lava_pipe(x, z, dx, dz, r=0.9):
    """Iron main that comes out of the ground at the wall, crosses it and runs down the rock into the lava."""
    pipe([(x - dx * 0.6, T - 1.0, z - dz * 0.6), (x - dx * 0.6, T + 2.2, z - dz * 0.6), (x + dx * 1.5, T + 2.2, z + dz * 1.5), (x + dx * 3.2, -6, z + dz * 3.2), (x + dx * 4.4, -20, z + dz * 4.4)], r)


T = 6.0  # house terrace, forge rock and landing shelf; the market lies at 0 and the lava at -10.5


def cinderforge():
    # Market square with a parapet high above the lava, and an iron lookout that hangs out over it
    F = ignis_land.FRONT
    paving([(-28, -5.0), (22, -5.0), (22, 0.3), (24, 7), (22, 22), (-24, 22), (-28, 14)], 0.0)
    for x0, x1 in ((-24.5, -7.4), (-0.6, 13.6), (17.4, 22)):  # upper half, over the retaining wall
        paving([(x0, -7.7), (x1, -7.7), (x1, -5.0), (x0, -5.0)], 0.0)
        basalt_wall((x0, -7.7), (x1, -7.7), F - 1.0, 0.12, 0.9)
        rail([(x0, -7.7), (x1, -7.7)], 0.15)
        for x in (x0 + 0.4, x1 - 0.4):
            gridbox("stone", (x - 0.65, F - 1, -8.5), (x + 0.65, 1.35, -7.1), 0.9, BAS_D, 0.08, True)
    for x, w in ((-4.0, 6.6), (15.5, 3.7)):
        stairs((x, -9.6), (x, -5.0), F, 0.0, w, 11)
        for s in (-1, 1):
            gridbox("stone", (x + s * (w / 2 + 0.05) - 0.3, F - 1, -7.8), (x + s * (w / 2 + 0.05) + 0.3, -0.05, -4.9), 1.2, BAS_D, 0, True)
    gridbox("stone", (-28.4, F - 2.0, -17.2), (-23.9, -0.02, -7.4), 1.5, BAS, 0.1, True)
    paving([(-24.2, -16.8), (18, -16.8), (21.6, -12.4), (22, -7.4), (-24.2, -7.4)], F)
    with at((0, F, 0), 0):
        for x0, x1 in ((-23.9, 2.6), (9.4, 18)):
            parapet_iron(x0, x1, -16.9)
        rail([(18, -16.8), (21.6, -12.4), (21.9, -7.6)], 0.25)
        for p, q in (((18, -16.8), (21.6, -12.4)), ((21.6, -12.4), (21.9, -7.6))):
            basalt_wall(p, q, -7.0, 0.25, 0.8)
        for x, z in ((18, -16.8), (21.6, -12.4), (21.9, -7.6)):
            gridbox("stone", (x - 0.75, -8, z - 0.75), (x + 0.75, 1.5, z + 0.75), 0.9, BAS_D, 0.05, True)
        deck(2.6, 9.4, -22.4, -16.0, 0.05, 1.7, STEEL)
        rail([(2.7, -16.2), (2.7, -22.3), (9.3, -22.3), (9.3, -16.2)], 0.05)
        for x in (3.2, 6, 8.8):
            beam("metal", (x, -0.4, -22), (x, -6.5, -17.2), 0.4, tint=RUST)
            beam("metal", (x, -0.4, -19), (x, -4.0, -17.4), 0.3, tint=DKIRON)
        beam("metal", (2.8, -0.5, -22.2), (9.2, -0.5, -22.2), 0.45, 0.7, RUST)
        for x, z, yaw in ((-20, -15.4, 0), (-12, -15.4, 0), (-3, -15.4, 0), (15, -15.4, 180)):
            lava_lamp(x, 0, z, yaw)
        for x, z, yaw in ((-13.5, -15.7, 0), (0.6, -15.7, 0), (13.4, -15.7, 0), (-20, -8.9, 0)):  # benches
            with at((x, 0, z), yaw):
                block("wood", (0, 0.46, 0), (2.4, 0.1, 0.5), None, 0.03, TIMBER, 0.02, True)
                for q in (-0.9, 0.9):
                    block("stone", (q, 0.2, 0), (0.3, 0.42, 0.45), None, 0.03, BAS_D)
    for p, q in (((22, 0.3), (22, -7.7)), ((22, 0.3), (25.8, 11.2))):
        basalt_wall(p, q, -8.0, 0.25, 0.8)
        rail([p, q], 0.25)
        gridbox("stone", (q[0] - 0.75, -8, q[1] - 0.75), (q[0] + 0.75, 1.5, q[1] + 0.75), 0.9, BAS_D, 0.05, True)
    wall_on([(25.8, 11.2), (38, 13.8), (48.6, 6.0)])
    for x, z, yaw in ((-21.5, 9.5, 0), (18.5, 20, 180), (2, 20.6, 90), (-9.2, -6.4, 0), (10.5, -6.4, 180), (19.6, 6, 180)):
        lava_lamp(x, 0, z, yaw)
    # High terrace of the smelters: retaining wall, stairs, workers' hall
    paving([(-31, 2), (-31, -17.4), (-27.8, -17.6), (-28.4, -23), (-30.2, -33.6), (-36.4, -44.4), (-41.8, -55.6), (-48, -62), (-62, -60), (-65, -28), (-62, 2)], T + 0.05)
    basalt_wall((-29, 3), (-29, -11.6), -1.5, T + 0.95, 1.0)
    for z0, z1, y in ((3, 7, 6.3), (7, 11, 5.2), (11, 15, 3.9), (15, 19, 2.3), (19, 22, 1.2)):
        basalt_wall((-29, z1), (-29, z0), -1.5, y, 1.0)
    for z in (3, -4, -11.4):
        gridbox("stone", (-29.9, -1.5, z - 1.0), (-27.9, T + 1.6, z + 1.0), 1.2, BAS_D, 0.25, True)
    stairs((-26.3, 1.5), (-26.3, -11.8), 0.0, T + 0.05, 3.6, 22)
    for i in range(8):
        gridbox("stone", (-28.4, -1.2, -11.8 + i * 1.66), (-24.5, T - 0.95 - i * 0.75, -11.8 + (i + 1) * 1.66), 1.4, BAS, 0, True)
    gridbox("stone", (-31, -3.0, -17.2), (-24.2, T + 0.03, -11.95), 1.4, BAS, 0, True)
    rail([(-24.6, 1.5), (-24.6, -11.8)], [0.0, T + 0.05])
    rail([(-24.6, -11.8), (-24.6, -17.0), (-29.6, -17.0)], T + 0.05)
    lava_lamp(-25.2, T, -16.4, 0)
    wall_on([(-27.6, -17.6), (-28.2, -23), (-30.0, -33.6), (-33.6, -40.4)], ys=T)
    wall_on([(-39.6, -52.6), (-42, -56.6), (-48.4, -67)], ys=T)
    with at((-47, T + 0.05, -27), -35), at((21.25, 0, 1.5), 0):
        foundry_hall()
    silo(-62, T, -40, 3.4, 13)
    silo(-65, T, -31, 2.6, 9)
    pipe([(-62, 17, -36.8), (-62, 17, -33), (-56, 14, -31)], 0.6)
    pipe([(-60, 7.5, -40), (-55, 7.5, -44), (-46, 7.2, -52), (-43.4, 3.0, -50.8), (-38.0, -19, -47)], 0.55)
    for x, z, yaw in ((-33, -20, 0), (-36, -38, 0), (-33, -4, 180), (-45, -10, 180)):
        lava_lamp(x, T, z, yaw)
    for x, z in ((-34, -8), (-40, -40), (-56, -14)):
        crate(x, T, z, 1.2, rng.uniform(0, 80), "wood")
        barrel(x + 1.4, T, z + 0.4)
        barrel(x + 0.7, T, z + 1.5)
    for x, z in ((-36, -15), (-40, -11)):
        table(x, T, z)
    # Low workshops against the retaining wall
    for z0, z1, h in ((3.5, 8.6, 3.4), (18.8, 23.5, 3.0)):
        gridbox("stone", (-28.4, -0.5, z0), (-23.6, h, z1), 1.4, BAS, 0, True)
        n = 5
        for i in range(n):
            z = z0 - 0.4 + (z1 - z0 + 0.8) * (i + 0.5) / n
            block("metal", (-25.2, h + 0.35, z), (7.4, 0.12, (z1 - z0 + 0.8) / n), [Vector((0.98, -0.18, 0)).normalized(), Vector((0.18, 0.98, 0)).normalized(), (0, 0, 1)], 0.02, jit(rng.choice((ROOF, RUST, STEEL)), 0.12), 0, True)
        pane(-23.55, 1.8, (z0 + z1) / 2 - 1.2, 90, 1.5, 1.2)
        door(-23.5, 0, (z0 + z1) / 2 + 1.0, 90)
        for zz in (z0, z1):
            beam("wood", (-21.8, -0.2, zz), (-21.8, h - 0.4, zz), 0.2, tint=TIMBER, col=True)
        pipe([(-27, h, z0 + 0.8), (-27, h + 5.2, z0 + 0.8)], 0.35, DKIRON)
    pipe([(-28.2, 4.6, 8), (-28.2, 4.6, 2.0)], 0.3)
    # The forge on its rock
    ring = [(land_isle(math.tau * i / 28, -0.6)) for i in range(28)]
    paving(ring, T + 0.05)
    edge = [land_isle(math.tau * i / 28, -0.9) for i in range(29)]
    gates = ((-17.4, -52.2), (15.6, -70.8))
    for p, q in zip(edge, edge[1:]):
        m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        if all(math.dist(m, g) > 7.0 for g in gates):
            basalt_wall(p, q, -2.5, T + 1.0, 1.0)
            gridbox("stone", (p[0] - 0.9, -7, p[1] - 0.9), (p[0] + 0.8, T + 1.6, p[1] + 0.8), 1.5, BAS_D, 0.2, True)
    truss_bridge((-36.0, -46.6), (-16.4, -52.4), T, 9.5)
    truss_bridge((15.0, -69.6), (26.4, -105.0), T, 10.0)
    spire(1, -57, T)
    for x, z, dx, dz in ((-6, -42.6, -0.1, 1), (14, -43.4, 0.15, 1), (25.0, -59, 1, 0.1), (-1, -73.0, 0, -1)):
        lava_pipe(x, z, dx, dz)
    # Workshops that hang on the side of the rock
    for x, z, yaw, y, w in ((24.2, -44.6, 50, 0.6, 7.0), (31.0, -53.4, 82, 2.0, 6.0), (4.8, -36.6, 4, -0.6, 6.4)):
        with at((x, y, z), yaw):
            deck(-w / 2 - 0.8, w / 2 + 0.8, -2.0, 5.2, 0, 1.6, STEEL)
            rail([(-w / 2 - 0.8, 0.5), (-w / 2 - 0.8, 5.1), (w / 2 + 0.8, 5.1), (w / 2 + 0.8, 0.5)], 0)
            gridbox("metal", (-w / 2, 0, -2.0), (w / 2, 3.2, 3.2), 1.6, (0.44, 0.35, 0.32), 0, True)
            gable(-w / 2, w / 2, -2.0, 3.2, 3.2, 1.7, 0.6)
            pane(-1.4, 1.8, 3.26, 0, 1.3, 1.2)
            pane(1.4, 1.8, 3.26, 0, 1.3, 1.2)
            stack(w * 0.3, 3, -0.6, 0.55, 5)
            for sx in (-w / 2, 0, w / 2):
                beam("metal", (sx, -0.4, 4.8), (sx, -6.5, -0.8), 0.35, tint=RUST)
                beam("metal", (sx, -0.4, 2.0), (sx, -3.4, -0.6), 0.25, tint=DKIRON)
    # Smelters on the terrace and on the landing shelf
    for x, z, w, d, yaw in ((-57, -49, 11, 9, 35), (63, -38, 11, 9, -60)):
        with at((x, T, z), yaw):
            gridbox("stone", (-w / 2, -2.5, -d / 2), (w / 2, 5.5, d / 2), 1.8, BAS, 0.2, True)
            gable(-w / 2, w / 2, -d / 2, d / 2, 5.5, 3.0, 0.8)
            block("dark", (0, 1.9, d / 2 + 0.02), (3.4, 3.8, 0.3), None, 0)
            block("glow", (0, 0.35, d / 2 + 0.02), (3.0, 0.6, 0.5), None, 0)
            pane(w * 0.34, 3.4, d / 2 + 0.05, 0, 1.4, 1.1)
            stack(-w * 0.3, 5, -d * 0.2, 1.0, 14)
            pipe([(w * 0.35, 6, 0), (w * 0.35, 9.6, 0), (w * 0.62, 9.6, 0), (w * 0.62, 0, 0)], 0.32)
    # Market
    stall(-17, 0, 11.5, 90, "cloth_rust")
    stall(-17, 0, 17.0, 90, "cloth_ochre")
    stall(-10, 0, 19.5, 180, "cloth_plum")
    stall(13.2, 0, 15.5, -90, "cloth_teal", 3.6)
    stall(-17.6, 0, -2.5, 78, "cloth_rust", 5.0)
    stall(-21.6, F, -11.6, 90, "cloth_ochre", 4.4)
    for x, z, yaw in ((-13.4, 1.6, 20), (8.6, 19.0, 85)):
        ore_cart(x, 0, z, yaw)
    for x, z in ((-18.4, 1.6), (-21.8, -4.0), (17.2, 11.6)):
        for k in range(3):
            (barrel if rng.random() < 0.5 else lambda a, b, c: crate(a, b, c, rng.uniform(0.7, 1.2), rng.uniform(0, 80), rng.choice(("metal", "wood"))))(x + rng.uniform(-1.2, 1.2), 0, z + rng.uniform(-1, 1))
    for x, z in ((8.8, -1.0), (-7.5, 14.5)):
        table(x, 0, z)
    for x, z in ((-20.5, 14.2), (-13.6, 20), (15.6, 18.2), (-6.4, 20.6)):
        crate(x, 0, z, rng.uniform(0.8, 1.2), rng.uniform(0, 80), rng.choice(("metal", "wood")))
        barrel(x + 1.2, 0, z + 0.3)
    market()
    # Notice board; the mirror and the mission table come from scripts/worlds/town_stations.gd
    with at((-9.5, F, -11.2), 0):
        with stations.apart(41, 75):
            stations.bounty_board(TIMBER, (0.62, 0.47, 0.38), DKIRON)
        gable(-1.3, 1.3, -0.4, 0.4, 2.6, 0.3, 0.15)
    with stations.apart(0, 111):  # keeps every later random place as it was
        pass
    # Landing platform: steel octagon that hangs out over the lava on trusses, with crane and hangar
    cx, cz, R = PAD
    ring = [(cx + R * math.cos(math.tau * (i + 0.5) / 8), cz + R * math.sin(math.tau * (i + 0.5) / 8)) for i in range(8)]
    floor("metal", ring, T + 0.12, 1.6, (0.50, 0.48, 0.50), 1.0)
    for i in range(8):
        a, b = ring[i], ring[(i + 1) % 8]
        beam("metal", (a[0], T - 0.45, a[1]), (b[0], T - 0.45, b[1]), 0.6, 1.3, RUST, 0.05)
        lathe("amber", (a[0] * 0.96 + cx * 0.04, T + 0.12, a[1] * 0.96 + cz * 0.04), [(0.24, 0), (0.2, 0.14), (0.05, 0.22)], 8)
        if (a[0] + b[0]) / 2 < cx + 4:
            rail([(a[0] * 0.985 + cx * 0.015, a[1] * 0.985 + cz * 0.015), (b[0] * 0.985 + cx * 0.015, b[1] * 0.985 + cz * 0.015)], T + 0.12)
    for r in (8.6, 4.4):
        for i in range(36):
            if i % 9 < 7:
                a = math.tau * i / 36
                block("metal", (cx + math.cos(a) * r, T + 0.14, cz + math.sin(a) * r), (r * math.tau / 36, 0.02, 0.3), yaw_axes(math.degrees(-a) + 90), 0, (0.92, 0.60, 0.20))
    for dz in (-8.4, -2.8, 2.8, 8.4):  # trusses under the platform, down to the cliff
        tip = cx - (9.5 if abs(dz) > 5 else 11.6)
        beam("metal", (tip, T - 1.0, cz + dz), (55, T - 1.0, cz + dz), 0.7, 0.9, DKIRON, 0.05)
        beam("metal", (tip + 1, T - 1.2, cz + dz), (54.5, -7.5, cz + dz * 0.8), 0.7, 0.9, RUST, 0.05)
        for t in (0.25, 0.5, 0.75):
            p = Vector((tip + 1, T - 1.2, cz + dz)).lerp(Vector((54.5, -7.5, cz + dz * 0.8)), t)
            beam("metal", p, (p.x, T - 1.2, cz + dz), 0.3, tint=DKIRON)
            beam("metal", p, (p.x + 3.4, T - 1.2, cz + dz), 0.22, tint=DKIRON, bevel=0)
        gridbox("stone", (51.4, -11.5, cz + dz * 0.8 - 1.0), (54, -6.4, cz + dz * 0.8 + 1.0), 1.4, BAS_D, 0.2)
    for t in (0.3, 0.65):
        beam("metal", (cx - 9 + t * 17, T - 1.8 - t * 6.5, cz - 7.8), (cx - 9 + t * 17, T - 1.8 - t * 6.5, cz + 7.8), 0.3, tint=DKIRON)
    paving([(51.5, -28), (74, -28), (76, 2), (60, 8), (51, 1)], T + 0.05)
    tower_crane(57.5, T, -30.5, 150, 17, 17, 9)
    with at((64, T + 0.05, -14), -90):  # hangar
        for x in (-8.5, 8.5):
            gridbox("metal", (x - 0.6, -1.2, -7), (x + 0.6, 5.5, 5), 1.8, STEEL, 0, True)
        gridbox("metal", (-8.5, -1.2, -7.4), (8.5, 5.5, -6.6), 1.8, STEEL, 0, True)
        n = 9
        for i in range(n):
            a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
            p, q = Vector((math.cos(a0) * 9.4, 5.2 + math.sin(a0) * 3.6, -1)), Vector((math.cos(a1) * 9.4, 5.2 + math.sin(a1) * 3.6, -1))
            d = (q - p).normalized()
            for k in range(4):
                block("metal", (p + q) / 2 + Vector((0, 0, -5.2 + k * 3.4)), ((q - p).length + 0.08, 0.25, 3.36), [d, Vector((0, 0, 1)).cross(d), (0, 0, 1)], 0.04, jit(rng.choice((STEEL, STEEL, RUST)), 0.08), 0, True)
        bk("metal").add([(math.cos(math.pi * i / 9) * 9.2, 5.2 + math.sin(math.pi * i / 9) * 3.5, -7) for i in range(10)], [tuple(range(10)), tuple(reversed(range(10)))], STEEL)
        for x in (-5, 0, 5):
            block("amber", (x, 5.1, -3), (2.4, 0.12, 0.5), None, 0)
        LANTERNS.append(Vector((0, 4.4, 2)))
        crate(-6.4, 0, -4, 1.5, 6, "metal")
        crate(-4.6, 0, -5, 1.1, 30, "metal")
        silo(12.2, -0.5, -2, 2.2, 6)
    wall_on([(52.5, -28.6), (54.4, -36), (57.5, -45)], ys=T)
    for x, z, yaw in ((53, -1, 0), (55, -29, 0), (70, 4, 180)):
        lava_lamp(x, T, z, yaw)
    for x, z in ((55.5, -4.5), (57.4, -3.6), (56, -25.4)):
        crate(x, T, z, 1.6, rng.uniform(0, 80), "metal")
    # Houses, on every level
    for x, z, yaw, w, d, f in ((-58, -4, 75, 9, 7, 2), (-44, 1, 165, 10, 7.5, 2), (-36, 24, 118, 9, 7, 2), (3, 36, 180, 11, 8, 2), (-13, 42, 165, 8, 7, 1), (20, 38, -165, 9, 7, 2), (37, 27, -140, 9, 7, 2), (72, 7, -110, 9, 7, 1), (-50, 14, 150, 8, 7, 1)):
        g = min(gy(x + a, z + b) for a in (-w / 2, w / 2) for b in (-d / 2, d / 2)) + 0.45
        house(x, g, z, yaw, w, d, f, f > 1)
    for x, z, r in ((-70, -12, 2.6), (30, 22, 2.2), (-24, 36, 2.0), (70, -30, 2.4)):
        if abs(ignis_land.road_mask(np.array([float(x)]), np.array([float(z)]), 5)[0]) < 0.01:
            ore_heap(x, gy(x, z), z, r)


def lamp_string(a, b, g, up=4.5):
    """Small lamps on a wire between two posts that stand on height g."""
    for x, z in (a, b):
        lathe("stone", (x, g, z), [(0.32, -0.2), (0.3, 0.3), (0.18, 0.4)], 8, BAS_D)
        beam("wood", (x, g, z), (x, g + up + 0.2, z), 0.15, tint=TIMBER, col=True)
    p, q = Vector((a[0], g + up, a[1])), Vector((b[0], g + up, b[1]))
    n = max(6, 2 * round((q - p).length / 3))
    f = lambda t: p.lerp(q, t) - UP * 3.6 * t * (1 - t)  # noqa: E731
    for i in range(n):
        beam("metal", f(i / n), f((i + 1) / n), 0.035, tint=(0.12, 0.10, 0.10), bevel=0)
        if i % 2:
            c = f(i / n)
            lathe("amber", (c.x, c.y - 0.36, c.z), [(0.03, 0), (0.13, 0.08), (0.13, 0.22), (0.04, 0.32)], 7)
    LANTERNS.append(f(0.5) - UP * 0.5)


def market():
    """What fills the market: a second row of stalls, goods, lantern strings, banners, a grill and a water pump."""
    F = ignis_land.FRONT
    stall(-13.0, F, -9.4, 180, "cloth_rust", 4.2)
    stall(4.6, F, -9.4, 180, "cloth_teal", 4.6)
    stall(10.4, F, -9.4, 180, "cloth_ochre", 4.2)
    stall(-17.6, 0, 5.2, 90, "cloth_teal", 4.6)
    stall(-1.8, 0, 9.6, 0, "cloth_ochre", 4.4)
    stall(3.6, 0, 9.6, 0, "cloth_rust", 4.4)
    stall(-1.8, 0, 14.6, 180, "cloth_plum", 4.4)
    stall(3.6, 0, 14.6, 180, "cloth_teal", 4.4)
    # Goods spread out beside the stalls
    for x, y, z, r in ((-16.6, F, -11.6, 0.9), (-14.6, 0, 8.6, 0.9), (7.2, 0, 12.0, 1.0), (-14.8, 0, -4.9, 0.7), (17.6, 0, -3.0, 0.8), (7.7, F, -11.0, 0.6)):
        for i in range(9):
            a, q = i * 2.4, r * math.sqrt(i / 9) * 1.5
            k = i % 4
            p = (x + math.cos(a) * q, y, z + math.sin(a) * q)
            if k == 0:
                lathe("wood", p, [(0.26, 0), (0.36, 0.3), (0.32, 0.34)], 9, (0.50, 0.38, 0.26))
                lathe("stone", (p[0], p[1] + 0.26, p[2]), [(0.30, 0), (0.20, 0.16), (0.04, 0.22)], 7, rng.choice(((0.60, 0.26, 0.18), (0.62, 0.46, 0.20), (0.36, 0.42, 0.30))))
            elif k == 1:
                crate(*p, rng.uniform(0.45, 0.7), rng.uniform(0, 80), "wood")
            elif k == 2:
                lathe("copper", p, [(0.12, 0), (0.24, 0.12), (0.26, 0.34), (0.12, 0.5), (0.15, 0.58)], 10)
            else:
                lathe("cloth_ochre", p, [(0.30, 0), (0.36, 0.2), (0.26, 0.48), (0.08, 0.56), (0.14, 0.66)], 8)
    for x, y, z, yaw in ((-15.2, F, -7.9, 0), (19.6, 0, -1.2, -90), (-22.6, 0, 7.6, 90)):  # tool racks with cogs
        with at((x, y, z), yaw):
            for q in (-1.1, 1.1):
                beam("wood", (q, 0, 0), (q, 2.1, 0), 0.13, tint=TIMBER, col=True)
            for h in (0.7, 1.4, 2.0):
                block("wood", (0, h, 0), (2.4, 0.1, 0.3), None, 0.02, TIMBER)
            for i in range(6):
                q = -0.85 + i * 0.34
                block("metal", (q, 1.02 + 0.68 * (i % 2), 0.05), (0.09, 0.5, 0.06), None, 0, jit(STEEL, 0.15))
                block("metal", (q, 1.26 + 0.68 * (i % 2), 0.05), (0.26, 0.12, 0.12), None, 0, jit(RUST, 0.15))
            for q, r in ((-0.6, 0.42), (0.5, 0.55)):
                with at((q, r, 0.45), 0):
                    tube("metal", (0, 0, -0.05), (0, 0.02, 0.05), [(r * 0.8, 0), (r * 0.8, 1)], 14, RUST)
                    for i in range(8):
                        a = math.tau * i / 8
                        block("metal", (math.cos(a) * r * 0.86, math.sin(a) * r * 0.86, 0), (r * 0.26, r * 0.26, 0.1), [(math.cos(a), math.sin(a), 0), (-math.sin(a), math.cos(a), 0), (0, 0, 1)], 0, RUST)
    for a, b, g in (((-12, 5.6), (13, 5.6), 0), ((-12, 12.1), (13, 12.1), 0), ((-20.5, -12.6), (-1, -12.6), F)):
        lamp_string(a, b, g)
    # Banners of the smelters' guild at the retaining wall
    for x in (-21.5, -8.6, 0.9, 12.6):
        beam("metal", (x - 0.75, -0.3, -8.3), (x + 0.75, -0.3, -8.3), 0.07, tint=DKIRON, bevel=0)
        block("cloth_rust", (x, -1.4, -8.32), (1.2, 2.1, 0.04), None, 0, (0.62, 0.20, 0.12))
        block("amber", (x, -1.2, -8.36), (0.42, 0.42, 0.03), [Vector((1, 1, 0)).normalized(), Vector((-1, 1, 0)).normalized(), (0, 0, 1)], 0)
    # Grill with seats
    brazier(-9.4, 0, -1.6, 1.0)
    for i in range(6):
        a = math.tau * i / 6 + 0.4
        lathe("wood", (-9.4 + math.cos(a) * 1.9, 0, -1.6 + math.sin(a) * 1.9), [(0.26, 0), (0.24, 0.42), (0.3, 0.46), (0.02, 0.47)], 8, TIMBER, True)
    with at((14.6, 0, 0.8), 0):  # pump and trough
        lathe("metal", (0, 0, 0), [(0.34, 0), (0.3, 0.2), (0.16, 0.3), (0.16, 1.5), (0.24, 1.55), (0.05, 1.8)], 10, DKIRON, True)
        beam("metal", (0, 1.3, 0), (0.7, 1.15, 0), 0.12, tint=DKIRON)
        beam("metal", (-0.8, 1.9, 0), (0.1, 1.55, 0), 0.08, tint=RUST)
        gridbox("stone", (0.45, 0, -0.9), (1.5, 0.6, 0.9), 0.8, BAS_D, 0.03, True)
        block("cyan", (0.97, 0.55, 0), (0.7, 0.12, 1.4), None, 0, (0.4, 0.6, 0.6))


PAD = (41.0, -15.0, 12.6)


def land_isle(a, inset):
    """Edge of the forge rock in direction a, moved in by inset metres."""
    r = np.arange(8, 32, 0.1)
    x, z = ignis_land.ISLE[0] + math.cos(a) * r, ignis_land.ISLE[1] + math.sin(a) * r
    k = r[int(np.argmax(ignis_land.isle_sd(x, z) < 0))] - inset
    return ignis_land.ISLE[0] + math.cos(a) * k, ignis_land.ISLE[1] + math.sin(a) * k


def parapet_iron(x0, x1, z):
    """Low kerb with an iron railing: the lava shows between the bars."""
    basalt_wall((x0, z), (x1, z), -7.0, 0.25, 0.9)
    rail([(x0, z), (x1, z)], 0.25)
    n = max(1, round((x1 - x0) / 5))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        gridbox("stone", (x - 0.65, -9.0, z - 0.75), (x + 0.65, 1.45, z + 0.65), 0.9, BAS_D, 0.05, True)


def spire(x, z, y):
    """Blast furnace of Cinderforge: a leaning-in tower with two blue plasma vents."""
    B, D = (0.40, 0.385, 0.42), (0.29, 0.275, 0.31)
    with at((x, y, z), 0):
        gridbox("stone", (-11, -4, -9), (11, 1.2, 9), 2.0, BAS, 0.6, True)
        stairs((0, 11.5), (0, 9.0), 0.0, 1.2, 7, 5)
        levels = [(1.2, 8.0, 7.0), (12, 6.6, 5.8), (26, 4.6, 4.2), (27, 5.6, 5.2), (28, 4.8, 4.4), (42, 2.9, 2.7)]
        for (h0, w0, d0), (h1, w1, d1) in zip(levels, levels[1:]):
            n = max(1, round((h1 - h0) / 3.4))
            for k in range(n):
                t0, t1 = k / n, (k + 1) / n
                wa, wb = w0 + (w1 - w0) * t0, w0 + (w1 - w0) * t1
                da, db = d0 + (d1 - d0) * t0, d0 + (d1 - d0) * t1
                ya, yb = h0 + (h1 - h0) * t0, h0 + (h1 - h0) * t1
                c = 0.72  # cut corners
                loop = [(1, c), (c, 1), (-c, 1), (-1, c), (-1, -c), (-c, -1), (c, -1), (1, -c)]
                lo = [(a * wa, ya + 0.04, b * da) for a, b in loop]
                hi = [(a * wb, yb - 0.04, b * db) for a, b in loop]
                for i in range(8):
                    j = (i + 1) % 8
                    bk("metal").add([lo[i], lo[j], hi[j], hi[i]], [(0, 1, 2, 3)], jit(B if (i + k) % 3 else D, 0.07), [(0, ya), (math.dist(lo[i], lo[j]), ya), (math.dist(lo[i], lo[j]), yb), (0, yb)])
                COL.add(lo + hi, [(i, (i + 1) % 8, (i + 1) % 8 + 8, i + 8) for i in range(8)], (1, 1, 1))
        bk("metal").add([(a * 2.9, 42, b * 2.7) for a, b in loop], [tuple(reversed(range(8)))], D)
        for sx in (-1, 1):  # four blades that carry the crown
            for sz in (-1, 1):
                a, b = Vector((sx * 7.8, 0.5, sz * 6.8)), Vector((sx * 2.5, 48, sz * 2.4))
                beam("metal", a, b, 1.5, 1.9, D, 0.2, True)
                beam("metal", a.lerp(b, 0.05) + Vector((sx * 0.8, 0, 0)), a.lerp(b, 0.93) + Vector((sx * 0.8, 0, 0)), 0.3, tint=RUST)
        for s in (-1, 1):  # plasma vents, front and back
            for f in (-1, 1):
                for h0, h1, w, off in ((13.5, 24.5, 0.9, 1.35), (29.5, 38, 0.6, 0.85)):
                    def front(h):
                        k = next(i for i in range(len(levels) - 1) if levels[i][0] <= h <= levels[i + 1][0])
                        (ha, _, da), (hb, _, db) = levels[k], levels[k + 1]
                        return da + (db - da) * (h - ha) / (hb - ha)
                    a, b = Vector((s * off, h0, f * (front(h0) + 0.35))), Vector((s * off, h1, f * (front(h1) + 0.35)))
                    d = (b - a).normalized()
                    r = Vector((1, 0, 0))
                    block("cyan", (a + b) / 2, (w, (b - a).length, 0.12), [r, d, r.cross(d)], 0)
                    for q in (-1, 1):
                        block("metal", (a + b) / 2 + r * q * (w / 2 + 0.16), (0.3, (b - a).length + 0.6, 0.6), [r, d, r.cross(d)], 0.05, D)
        # Furnace mouth towards the bridge
        block("dark", (0, 3.6, 7.0), (5.4, 5.0, 0.7), None, 0)
        block("glow", (0, 1.9, 7.3), (4.6, 1.3, 0.4), None, 0)
        for s in (-1, 1):
            gridbox("metal", (s * 3.5 - 0.8, 1.0, 6.2), (s * 3.5 + 0.8, 7.0, 8.2), 1.4, D, 0.1, True)
        block("metal", (0, 7.0, 7.2), (9.4, 1.4, 2.4), None, 0.15, RUST)
        LANTERNS.append(Vector((0, 3.2, 9.5)))
        # Catwalk
        for i in range(8):
            a0, a1 = math.tau * (i + 0.5) / 8, math.tau * (i + 1.5) / 8
            p, q = Vector((math.cos(a0) * 8.4, 26.6, math.sin(a0) * 7.9)), Vector((math.cos(a1) * 8.4, 26.6, math.sin(a1) * 7.9))
            d = (q - p).normalized()
            o = Vector((((p + q) / 2).x, 0, ((p + q) / 2).z)).normalized()
            block("metal", (p + q) / 2 - o * 1.2, ((q - p).length, 0.25, 2.6), [d, UP, d.cross(UP)], 0.03, STEEL)
            rail([(p.x, p.z), (q.x, q.z)], 26.7)
            beam("metal", p - o * 0.4, p * 0.62 + UP * (26.6 - 3.4 - 26.6 * 0.62), 0.3, tint=DKIRON)
        for sx, h, r in ((-1, 34, 1.6), (1, 38, 1.8), (-1.45, 24, 1.2), (1.5, 26, 1.3)):
            stack(sx * 10.5, 0.8, -4.5 if abs(sx) == 1 else 2.0, r, h)
            pipe([(sx * 10.5, h * 0.45, -4.5 if abs(sx) == 1 else 2.0), (sx * 4.5, h * 0.52, -2 if abs(sx) == 1 else 1)], 0.6)
        for s in (-1, 1):  # side houses that lean on the tower
            with at((s * 9.6, 1.0, 5.0), 0):
                gridbox("metal", (-2.6, 0, -3), (2.6, 5.6, 3), 1.6, (0.42, 0.34, 0.32), 0, True)
                gable(-2.6, 2.6, -3, 3, 5.6, 1.8, 0.5)
                pane(-0.9, 3.4, 3.05, 0, 1.1, 1.4)
                pane(0.9, 3.4, 3.05, 0, 1.1, 1.4)
        for px, pz in ((-2.2, 2.0), (2.2, -2.0)):
            beam("metal", (px, 46, pz), (px, 54, pz), 0.2, tint=DKIRON)
            lathe("red", (px, 54, pz), [(0.2, 0), (0.24, 0.3), (0.05, 0.5)], 8)


def foundry_hall():
    """The cantina of the smelters: x -28..-14.5, open to the square on the east side."""
    x0, x1, z0, z1, H = -28.0, -14.5, -10.0, 7.0, 4.6
    for a, b in (((x0, z0), (x1, z0)), ((x0, z1), (x1, z1)), ((x0, z0), (x0, z1))):
        horiz = a[1] == b[1]
        lo = (min(a[0], b[0]) - (0 if horiz else 0.4), -1.0, min(a[1], b[1]) - (0.4 if horiz else 0))
        hi = (max(a[0], b[0]) + (0 if horiz else 0.4), H, max(a[1], b[1]) + (0.4 if horiz else 0))
        gridbox("stone", lo, hi, 1.4, BAS, 0, True)
    for za, zb in ((z0, -3.4), (0.4, z1)):  # front with the wide door
        gridbox("stone", (x1 - 0.4, -1, za), (x1 + 0.4, H, zb), 1.4, BAS, 0, True)
        m = (za + zb) / 2
        for q in (-1.5, 1.5):
            pane(x1 + 0.43, 2.1, m + q, 90, 1.7, 1.8)
            pane(x1 - 0.43, 2.1, m + q, -90, 1.7, 1.8)
    block("wood", (x1, H - 0.5, -1.5), (1.1, 1.0, 4.4), None, 0.06, DKIRON, 0, True)
    for z in (-3.4, 0.4):
        block("wood", (x1, 1.8, z), (1.1, 3.8, 0.5), None, 0.06, DKIRON, 0, True)
        lantern((x1 + 1.0, 3.2, z), 1.3, True)
    # Upper floor, a little wider, with a balcony
    with at(((x0 + x1) / 2, H, (z0 + z1) / 2), 90):  # ridge along z
        w, d = z1 - z0 + 0.8, x1 - x0 + 0.8
        for lo, hi in (((-w / 2, 0, -d / 2), (w / 2, 3.2, -d / 2 + 0.4)), ((-w / 2, 0, d / 2 - 0.4), (w / 2, 3.2, d / 2)), ((-w / 2, 0, -d / 2), (-w / 2 + 0.4, 3.2, d / 2)), ((w / 2 - 0.4, 0, -d / 2), (w / 2, 3.2, d / 2))):
            gridbox("wood", lo, hi, 1.6, TIMBER, 0, True)
        gridbox("wood", (-w / 2, -0.2, -d / 2), (w / 2, 0.05, d / 2), 1.6, (0.38, 0.30, 0.26), 0, True)
        for i in range(8):
            beam("wood", (-w / 2 + i * w / 7, -0.1, d / 2 + 0.04), (-w / 2 + i * w / 7, 3.2, d / 2 + 0.04), 0.22, tint=DKIRON, bevel=0.03)
        for i in range(7):
            pane(-w / 2 + (i + 0.5) * w / 7, 1.6, d / 2 + 0.03, 0, 1.2, 1.5) if i != 3 else door(0, 0, d / 2 + 0.03, 0, 1.3, 2.4, False)
        gable(-w / 2, w / 2, -d / 2, d / 2, 3.2, 4.6, 1.2)
        deck(-4, 4, d / 2, d / 2 + 1.8, 0.05, 1.0, STEEL, 0.15, False)
        rail([(-4, d / 2), (-4, d / 2 + 1.75), (4, d / 2 + 1.75), (4, d / 2)], 0.05)
        for s in (-3.8, 3.8):
            beam("wood", (s, 0, d / 2 + 1.7), (s, -1.6, d / 2 + 0.1), 0.2, tint=DKIRON)
        stack(-w * 0.32, 2, -d * 0.25, 0.9, 11)
        stack(w * 0.30, 2, -d * 0.28, 0.7, 9)
        with at((0, 5.0, d * 0.30), 0):  # dormer
            gridbox("wood", (-2, -1.6, -1), (2, 0.7, 1.4), 1.0, TIMBER)
            pane(-0.9, -0.3, 1.45, 0, 1.2, 1.0)
            pane(0.9, -0.3, 1.45, 0, 1.2, 1.0)
            block("metal", (0, 0.85, 0.1), (4.8, 0.2, 3.2), [(1, 0, 0), Vector((0, 0.97, 0.22)).normalized(), Vector((0, -0.22, 0.97)).normalized()], 0.03, ROOF)
    # Inside: long bar, hearth, tables
    block("wood", (-25.0, 0.55, -1.5), (0.9, 1.1, 9.0), None, 0.05, TIMBER, 0, True)
    block("copper", (-25.0, 1.14, -1.5), (1.2, 0.10, 9.3), None, 0.03, (0.9, 0.8, 0.7))
    for k in range(3):
        block("wood", (-27.3, 1.2 + k * 0.75, -1.5), (0.5, 0.08, 9.0), None, 0.01, TIMBER)
        for i in range(12):
            lathe(rng.choice(("amber", "clay", "copper", "teal")), (-27.3, 1.24 + k * 0.75, -5.6 + i * 0.75), [(0.08, 0), (0.10, 0.18), (0.04, 0.3), (0.04, 0.4)], 7)
    for i in range(6):
        lathe("wood", (-23.8, 0, -5.2 + i * 1.5), [(0.24, 0), (0.08, 0.1), (0.08, 0.6), (0.24, 0.66), (0.24, 0.74)], 9, TIMBER)
    gridbox("stone", (-23.5, 0, -9.7), (-18.5, 2.8, -8.2), 1.0, BAS_D, 0.2, True)
    block("dark", (-21, 0.9, -8.2), (2.8, 1.5, 0.2), None, 0)
    block("glow", (-21, 0.5, -8.05), (2.4, 0.5, 0.3), None, 0)
    LANTERNS.append(Vector((-21, 1.3, -7.2)))
    with stations.apart(42, 2), at((-20.5, 0, -1.5)):
        stations.sabacc_table(1.4, 0.84, (0.60, 0.42, 0.33), STEEL)
    for i in range(5):
        a = math.tau * i / 5 + 0.5
        lathe("wood", (-20.5 + math.cos(a) * 1.95, 0, -1.5 + math.sin(a) * 1.95), [(0.24, 0), (0.12, 0.2), (0.12, 0.4), (0.26, 0.46)], 8, TIMBER)
    table(-17.6, 0, 4.4)
    table(-21.5, 0, 4.6)
    table(-17.4, 0, -6.4)
    for x, z in ((-20.5, -1.5), (-24.6, 3), (-17.4, 4.4)):
        lantern((x, 3.9, z), 1.4, True)
    for z in (-6.5, -1.5, 3.5):
        beam("wood", (x0, 4.2, z), (x1, 4.2, z), 0.35, tint=DKIRON)


# ---------------------------------------------------------------- Slag Harbor
def slag_harbor():
    Y = 2.0
    paving([(-21, -17), (22, -17), (25, 20), (14, 48), (-14, 48), (-24, 22)], Y + 0.06)
    for a, b in (((25, 22), (15, 47)), ((-15, 47), (-25, 22))):
        basalt_wall(a, b, Y - 1.5, Y + 0.95, 0.8)
    for x, z in ((-13, 45), (13, 45), (-20, 20), (21, 20), (-17, -13), (18, -13)):
        lava_lamp(x, Y, z, 0 if x < 0 else 180)
    # Up to the houses
    stairs((0, -23), (0, -42), Y, gy(0, -44), 6.0, 26)
    for s in (-1, 1):
        basalt_wall((s * 3.7, -23), (s * 3.7, -42), Y - 1, Y + 3.0, 0.9)
        brazier(s * 5.0, Y, -21.5, 1.1, s > 0)
    for x, z, yaw, w, d, f in ((-30, -56, 8, 10, 7.5, 2), (-13, -61, -5, 8, 7, 1), (17, -60, 6, 11, 8, 2), (34, -62, -14, 8.5, 7, 2), (50, -56, -24, 9, 7, 1)):
        g = min(gy(x + a, z + b) for a in (-w / 2, w / 2) for b in (-d / 2, d / 2)) + 0.5
        house(x, g, z, yaw, w, d, f, True, x != -13)
    rail([(-38, -42), (-20, -41), (-5, -43)], [gy(-38, -42), gy(-20, -41) + 0.3, gy(-5, -43)])
    rail([(5, -43), (24, -42), (38, -44)], [gy(5, -43), gy(24, -42), gy(38, -44)])
    # Third row, high on the cliff
    stairs((-1, -52), (-1, -65), gy(-1, -51), 17.15, 4.0, 24)
    gridbox("stone", (-3.2, 13.0, -71), (1.2, 17.13, -65.05), 1.2, BAS, 0, True)
    for x, z, yaw, w, d, f in ((-34, -75, 6, 9, 7, 2), (-20, -78, -4, 8, 6.5, 1), (13, -77, 4, 10, 7, 2), (28, -76, -8, 8, 6.5, 2), (42, -76, -14, 8, 6.5, 1)):
        g = min(gy(x + a, z + b) for a in (-w / 2, w / 2) for b in (-d / 2, d / 2)) + 0.5
        house(x, g, z, yaw, w, d, f, True, x != 13)
    for a, b in ((-44, -4), (3, 50)):
        rail([(a, -68), (b, -68)], [gy(a, -69), gy(b, -69)])
    house(-15.5, Y, -20, 14, 10, 8, 2)
    house(18, Y, -21, -10, 12, 8, 2)
    stall(5.5, Y + 0.06, 2.0, -155, "cloth_rust")
    stall(-3.5, Y + 0.06, 6.5, 20, "cloth_ochre")
    stall(-13, Y + 0.06, 30, 70, "cloth_plum")
    stall(12, Y + 0.06, 31, -75, "cloth_rust")
    stall(-13.5, Y + 0.06, 23, 80, "cloth_teal")
    stall(13.5, Y + 0.06, 24, -80, "cloth_ochre")
    stall(-9, Y + 0.06, 38, 60, "cloth_rust")
    stall(8.6, Y + 0.06, 38, -60, "cloth_plum")
    for a, b in (((-16, 19), (16, 19)), ((-14, 28), (14, 28)), ((-11, 42), (11, 42))):
        lamp_string(a, b, Y)
    for x, z in ((-14.5, 26.5), (13.6, 27.6), (-11.4, 34.6), (11.6, 34.8)):
        barrel(x, Y + 0.06, z)
        crate(x * 0.93, Y + 0.06, z + 0.9, rng.uniform(0.6, 0.9), rng.uniform(0, 80), "wood")
    # Foundry against the left cliff, its spout pours into the bay
    with at((-41, Y, 0), 90):
        gridbox("stone", (-13, -1, -9), (13, 7, 8), 2.0, BAS, 0.4, True)
        gridbox("metal", (-12.4, 7, -8.4), (12.4, 11.5, 7.4), 2.0, (0.44, 0.34, 0.32), 0, True)
        gable(-12.4, 12.4, -8.4, 7.4, 11.5, 5.0, 1.0)
        for x in (-10, -5, 0, 5, 10):
            block("metal", (x, 5.2, 7.9), (0.9, 12.5, 0.9), None, 0.08, DKIRON)
            if x < 10 and x != 0:
                pane(x + 2.5, 9.3, 7.5, 0, 2.6, 2.2)
        block("dark", (2.5, 2.2, 7.98), (5.0, 5.2, 0.12), None, 0)
        block("glow", (2.5, 0.35, 7.7), (4.4, 0.9, 0.9), None, 0)
        block("metal", (2.5, 5.0, 8.2), (6.0, 0.7, 0.9), None, 0.06, RUST)
        for i in range(5):  # shutter half open
            block("metal", (2.5, 4.5 - i * 0.42, 8.1), (5.0, 0.38, 0.16), None, 0.03, jit(STEEL, 0.1))
        stack(-9, 9, -5, 1.7, 21)
        stack(-3.5, 9, -6, 1.1, 15)
        pipe([(8, 13, -3), (8, 18, -3), (13.6, 18, -3), (13.6, 1.0, -3)], 0.55)
        LANTERNS.append(Vector((2.5, 2.5, 10)))
        silo(16.5, 0, -4, 2.6, 9)
    # Raised lava channel from the foundry to the quay
    pts = [Vector((-44, 5.8, 12)), Vector((-43, 5.0, 34)), Vector((-31, 4.2, 55)), Vector((-28, 3.8, 63))]
    for a, b in zip(pts, pts[1:]):
        d = (b - a).normalized()
        s = d.cross(UP).normalized()
        u = s.cross(d)
        m = (a + b) / 2
        L = (b - a).length + 0.6
        block("metal", m - u * 0.6, (L, 0.4, 3.0), [d, u, s], 0.04, DKIRON, 0, True)
        block("lava", m - u * 0.1, (L, 0.1, 2.2), [d, u, s], 0)
        for q in (-1, 1):
            block("metal", m + s * q * 1.35, (L, 1.3, 0.4), [d, u, s], 0.05, jit(RUST), 0.01, True)
        for k in range(int(L / 6) + 1):
            p = a + d * (2 + k * 6)
            if p.z < 58:
                g = gy(p.x, p.z)
                lathe("stone", (p.x, g - 0.6, p.z), [(1.2, 0), (0.8, 0.7), (0.8, p.y - g)], 8, BAS, True)
    p = pts[-1]
    tube("lava", p + Vector((0.3, -0.1, 0.8)), (p.x + 0.8, -6.5, p.z + 3.0), [(1.0, 0), (0.8, 0.3), (1.2, 1)], 10)
    # Pier with crane, barges and moorings
    deck(-3.5, 3.5, 46, 98, Y + 0.1, 2.0)
    deck(-14, 14, 72, 80, Y + 0.1, 2.0)
    pillars((-3, 3), (58, 66, 74, 82, 90, 97), -11, Y - 0.2)
    pillars((-13, 13), (73, 79), -11, Y - 0.2)
    rail([(-3.4, 50), (-3.4, 72)], Y + 0.1)
    rail([(3.4, 50), (3.4, 72)], Y + 0.1)
    rail([(-3.4, 80), (-3.4, 97.8), (3.4, 97.8)], Y + 0.1)
    hazard((-13.5, 72.4), (13.5, 72.4), Y + 0.12)
    for s in (-1, 1):
        lava_lamp(s * 2.9, Y + 0.1, 96, 0)
    tower_crane(-20, gy(-20, 50), 50, -52, 20, 24, 8)
    for x, z in ((-1.8, 60), (1.9, 86), (-11, 77), (11.5, 75.5)):
        crate(x, Y + 0.1, z, 1.1, rng.uniform(0, 80), "metal" if x > 0 else "wood")
        barrel(x + 0.2, Y + 0.1, z + 1.3)
    with at((17.5, -5.6, 88), 84):
        barge()
    with at((-19, -5.6, 86), 97):
        barge(1)
    for x, z in ((-8, -13), (9, -13), (22, 8), (-20, 12), (22, 4)):
        crate(x, Y + 0.06, z, rng.uniform(0.8, 1.3), rng.uniform(0, 80), rng.choice(("metal", "wood")))
    ore_heap(33, gy(33, 14), 14, 3.4)
    ore_heap(38, gy(38, 4), 4, 2.6, (0.36, 0.33, 0.36))
    silo(35, gy(35, -9), -9, 3.0, 10)
    pipe([(35, 11, -9), (35, 14, -9), (22, 14, -19), (22, 9, -19)], 0.4)


def barge(seed=0):
    """Ore barge, 17 x 6.4 m along x, deck at 1.5 above the lava."""
    gridbox("metal", (-8.5, -0.8, -3.2), (7.5, 1.1, 3.2), 1.6, (0.34, 0.28, 0.28), -0.3)
    block("metal", (8.3, 0.4, 0), (2.6, 1.7, 5.0), [Vector((0.95, 0.3, 0)).normalized(), Vector((-0.3, 0.95, 0)).normalized(), (0, 0, 1)], 0.15, DKIRON)
    deck(-8.5, 8.5, -3.2, 3.2, 1.5, 1.6)
    for a, b in (((-8.5, -3.2), (8.5, -3.2)), ((-8.5, 3.2), (-2.0, 3.2)), ((2.0, 3.2), (8.5, 3.2))):
        block("metal", ((a[0] + b[0]) / 2, 1.95, a[1]), (abs(b[0] - a[0]), 0.9, 0.18), None, 0.04, jit(RUST), 0, True)
    gridbox("metal", (-8.2, 1.5, -2.2), (-5.2, 4.2, 2.2), 1.2, STEEL, 0.1, True)  # wheelhouse
    block("amber", (-5.12, 3.4, 0), (0.05, 0.8, 3.2), None, 0)
    block("metal", (-6.7, 4.35, 0), (3.8, 0.25, 5.0), None, 0.05, ROOF)
    pipe([(-7.6, 4, 1.6), (-7.6, 6.4, 1.6)], 0.28, DKIRON)
    lantern((-4.7, 4.2, 0), 1.2, True)
    if seed:
        ore_heap(1.5, 1.5, 0, 2.6, n=9)
        ore_heap(5.4, 1.5, 0.3, 1.8, n=5)
    for i in range(7):  # molten crust on the waterline
        block("glow", (-7.5 + i * 2.5, -0.02, 3.42), (1.4, 0.12, 0.1), None, 0)


def prison_pier():
    """Imperial pier at the far end of the barge route."""
    Y = gy(0, -14)
    deck(-6, 6, -34, -14, Y + 0.1, 2.0, IMP)
    pillars((-5, 5), (-33, -26, -19), -11, Y - 0.2)
    for s in (-1, 1):
        rail([(s * 5.9, -33.8), (s * 5.9, -15)], Y + 0.1, IMP_D)
        imp_light(s * 5.2, Y + 0.1, -32.6)
    hazard((-5.6, -33.2), (5.6, -33.2), Y + 0.12)
    with at((-16, gy(-16, 8), 8), 30):
        guard_house()
    for x, z in ((14, -4), (16.5, -2.5), (13, 4), (-10, -6)):
        crate(x, gy(x, z), z, 1.5, rng.uniform(0, 30), "metal")
    for x0, z0, x1, z1 in ((10, 9, 18, 6), (-6, 12, 3, 14)):
        wall_panels((x0, z0), (x1, z1), 1.5)


# ---------------------------------------------------------------- Imperial parts
def imp_light(x, y, z, h=4.0):
    beam("metal", (x, y - 0.3, z), (x, y + h, z), 0.22, tint=IMP_D, col=True)
    block("metal", (x, y + h, z), (0.9, 0.2, 0.5), None, 0.04, IMP_D)
    block("red", (x, y + h - 0.12, z), (0.7, 0.06, 0.34), None, 0)


def wall_panels(a, b, h, base=None, thick=0.7):
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    n = max(1, round(L / 3.2))
    for i in range(n):
        p = Vector((a[0], 0, a[1])) + d * (L * (i + 0.5) / n)
        y = gy(p.x, p.z) - 0.8 if base is None else base
        block("metal", p + UP * (y + h / 2 + 0.4), (L / n - 0.08, h + 0.8, thick), [d, UP, out], 0.08, jit(IMP, 0.06), 0, True)
        block("metal", p + UP * (y + 0.6 + h * 0.25) + out * thick * 0.5, (L / n * 0.7, h * 0.4, 0.2), [d, UP, out], 0.06, jit(IMP_D, 0.06))
        if i % 2 == 0:
            block("red", p + UP * (y + h * 0.86) + out * (thick / 2 + 0.03), (L / n * 0.5, 0.10, 0.05), [d, UP, out], 0)


def guard_house():
    gridbox("metal", (-3.4, -1, -3), (3.4, 3.4, 3), 1.6, IMP, 0.3, True)
    block("metal", (0, 3.6, 0), (7.4, 0.4, 6.6), None, 0.1, IMP_D)
    block("dark", (0, 1.3, 2.9), (1.6, 2.5, 0.3), None, 0)
    block("red", (0, 2.85, 3.05), (2.0, 0.12, 0.1), None, 0)
    beam("metal", (2.4, 3.6, -2), (2.4, 7.5, -2), 0.14, tint=IMP_D)
    lathe("metal", (2.4, 6.6, -2), [(0.1, 0), (0.9, 0.35), (1.0, 0.5), (0.2, 0.2)], 12, IMP)


def imp_tower(x, y, z, h, r=4.2):
    """Eight-sided corner tower with a turret."""
    lathe("metal", (x, y, z), [(r * 1.35, -3), (r * 1.2, 1.0), (r, 2.0), (r * 0.86, h), (r * 1.12, h + 0.6), (r * 1.12, h + 1.8), (r * 0.98, h + 1.9)], 8, IMP, True)
    for i in range(8):
        a = math.tau * i / 8
        o = Vector((math.cos(a), 0, math.sin(a)))
        beam("metal", Vector((x, y - 1, z)) + o * r * 1.28, Vector((x, y + h, z)) + o * r * 0.92, 0.6, 0.5, IMP_D, 0.06)
        a += math.tau / 16
        o = Vector((math.cos(a), 0, math.sin(a)))
        block("red", Vector((x, y + h * 0.72, z)) + o * r * 0.87, (0.08, 1.8, 0.30), [o, UP, o.cross(UP)], 0)
        block("dark", Vector((x, y + h + 1.2, z)) + o * r * 1.045, (0.1, 0.5, 1.8), [o, UP, o.cross(UP)], 0)
    lathe("metal", (x, y + h + 1.9, z), [(1.9, 0), (1.8, 0.7), (1.2, 1.4), (0.3, 1.6)], 10, IMP_D)
    o = Vector((x, 0, z)).normalized()
    s = o.cross(UP)
    for q in (-0.5, 0.5):
        tube("metal", Vector((x, y + h + 2.7, z)) + s * q, Vector((x, y + h + 3.3, z)) + s * q + o * 4.6, [(0.24, 0), (0.2, 0.5), (0.14, 0.55), (0.14, 0.93), (0.2, 0.95), (0.2, 1)], 8, IMP_D)


def bastion():
    Y = 22.0
    with at((-8, 0, -2), -42):
        H = 20.0
        for a, b in (((-H, H), (-5, H)), ((5, H), (H, H)), ((H, H), (H, -H)), ((H, -H), (-H, -H)), ((-H, -H), (-H, H))):
            d, out = seg_axes(a, b)
            L = math.dist(a, b)
            m = Vector((a[0], 0, a[1])) + d * L / 2
            if out.dot(Vector((m.x, 0, m.z))) < 0:
                a, b = b, a
                d, out = seg_axes(a, b)
            block("metal", m + UP * (Y + 3.2), (L, 10.4, 2.6), [d, UP, out], 0.3, IMP, 0, True)
            block("metal", m + UP * (Y + 8.8), (L, 0.8, 3.6), [d, UP, out], 0.12, IMP_D, 0, True)
            n = max(2, round(L / 4.5))
            for i in range(n):
                p = m + d * (L * ((i + 0.5) / n - 0.5))
                block("metal", p + UP * (Y + 3) + out * 1.4, (1.5, 11, 1.4), [d, UP * 0.985 - out * 0.17, out * 0.985 + UP * 0.17], 0.12, jit(IMP, 0.06))
                block("metal", p + UP * (Y + 5.4) + out * 1.32 + d * L / n / 2, (L / n * 0.55, 2.8, 0.2), [d, UP, out], 0.06, IMP_D) if i < n - 1 else None
                block("red", p + UP * (Y + 7.7) + out * 1.36 + d * L / n / 2, (L / n * 0.5, 0.12, 0.08), [d, UP, out], 0) if i < n - 1 else None
        for sx in (-1, 1):
            for sz in (-1, 1):
                imp_tower(sx * H, Y, sz * H, 13)
        # Gate, held open for visitors who can deal with the guards
        for s in (-1, 1):
            gridbox("metal", (s * 6.4 - 1.8, Y - 2, H - 2.6), (s * 6.4 + 1.8, Y + 12, H + 3.0), 2.0, IMP, 0.3, True)
            block("red", (s * 6.4, Y + 6, H + 2.8), (0.4, 7, 0.2), None, 0)
            block("metal", (s * 4.3, Y + 4, H), (1.6, 8.4, 0.8), None, 0.1, IMP_D, 0, True)
        block("metal", (0, Y + 10.4, H + 0.2), (16, 3.2, 5.0), None, 0.3, IMP, 0, True)
        block("dark", (0, Y + 10.4, H + 2.75), (6, 0.9, 0.1), None, 0)
        block("red", (0, Y + 8.7, H + 2.6), (8.2, 0.14, 0.2), None, 0)
        deck(-17.6, 17.6, -17.6, 17.6, Y + 0.12, 2.5, (0.50, 0.49, 0.52), 0.5, False)
        # Bunker with the relay tower
        gridbox("metal", (-8, Y, -15.5), (8, Y + 6, -5.5), 2.0, IMP, 0.8, True)
        gridbox("metal", (-5.5, Y + 6, -14), (5.5, Y + 9.5, -7), 2.0, IMP_D, 0.6, True)
        block("dark", (0, Y + 1.7, -5.7), (3.4, 3.2, 0.5), None, 0)
        block("red", (0, Y + 3.6, -5.5), (4.0, 0.14, 0.3), None, 0)
        for s in (-1, 1):
            block("amber", (s * 4.8, Y + 7.8, -7.1), (1.0, 0.5, 0.5), None, 0)
            block("cyan", (s * 5.4, Y + 3.4, -5.8), (2.6, 0.5, 0.3), None, 0)
        lattice((0, Y + 9.5, -10.5), (0, Y + 30, -10.5), 3.2, 0.9, 10, IMP_D, 0.18, False)
        for h, r in ((20, 2.4), (25, 1.7)):
            tube("metal", (0.9, Y + h, -9.9), (2.0, Y + h + 0.4, -8.2), [(0.2, 0), (r, 0.75), (r * 1.05, 1.0)], 16, IMP)
        lathe("red", (0, Y + 30, -10.5), [(0.3, 0), (0.3, 0.5), (0.05, 0.8)], 8)
        for x, z in ((-13, -12), (13, -12), (-14, 6), (14, 6)):
            imp_light(x, Y + 0.12, z)
            crate(x * 0.9, Y + 0.12, z + 2.2, 1.4, 8, "metal")
        # Walled ramp road
        for s in (-1, 1):
            for i in range(5):
                z = H + 6 + i * 5.2
                block("metal", (s * 8.2, Y + 0.2 - i * 0.7, z), (1.4, 4.5, 5.0), [(1, 0, 0), Vector((0, 0.99, 0.13)).normalized(), Vector((0, -0.13, 0.99)).normalized()], 0.15, jit(IMP), 0, True)
            imp_light(s * 8.2, Y + 2, H + 8)
    # Landing pad for TIEs on struts over the eastern edge
    deck(60, 90, -14, 14, Y + 0.6, 3.0, (0.46, 0.46, 0.50))
    for z in (-12, 0, 12):
        for x in (80, 89):
            beam("metal", (x, Y, z), (66, 9.5, z), 0.8, tint=IMP_D, col=True)
        beam("metal", (74, Y, z), (74, 9.5, z), 0.7, tint=IMP_D, col=True)
    for i in range(28):
        a = math.tau * i / 28
        block("red" if i % 7 == 0 else "metal", (75 + math.cos(a) * 9, Y + 0.63, math.sin(a) * 9), (2.02, 0.05, 0.5), yaw_axes(math.degrees(-a) + 90), 0, (0.80, 0.78, 0.76))
    rail([(60.5, -13.8), (89.8, -13.8), (89.8, 13.8), (60.5, 13.8)], Y + 0.6, IMP_D)
    for x, z in ((61, -13), (89, -13), (89, 13), (61, 13)):
        imp_light(x, Y + 0.6, z, 2.4)
    mine()


def mine():
    Y = gy(28, 72)
    # Gallery cut into the rock with an open gateway to the south; its roof closes the plateau above
    with at((28, Y, 0), 0):
        for s in (-1, 1):
            gridbox("stone", (s * 6.4 - 2.4, -2, 47), (s * 6.4 + 2.4, 7.4, 66), 2.0, BAS, 0.0, True)
            block("metal", (s * 3.6, 2.5, 66.2), (0.7, 5.6, 0.9), None, 0.08, IMP_D, 0, True)
            imp_light(s * 7.4, 0, 68.5, 3.6)
        gridbox("stone", (-8.8, 6.0, 46), (8.8, 10.25, 66.2), 2.0, BAS_D, 0.0, True)
        block("metal", (0, 5.7, 66.4), (9.4, 1.0, 1.2), None, 0.1, IMP_D, 0, True)
        block("red", (0, 5.7, 67.05), (6.4, 0.16, 0.1), None, 0)
        gridbox("stone", (-4.2, -1, 47), (4.2, 6.2, 47.9), 1.4, BAS_D, 0, True)
        floor("stone", [(-4.2, 47), (4.2, 47), (4.2, 66), (-4.2, 66)], 0.06, 2.0, (0.34, 0.30, 0.31), 0.6)
        for i in range(5):  # hot vein in the back wall
            block("glow", (-2.4 + i * 1.2, 1.2 + (i * 7 % 4) * 0.9, 47.95), (1.0, 0.16, 0.06), [Vector((0.8, 0.6 * (-1) ** i, 0)), Vector((-0.6 * (-1) ** i, 0.8, 0)), (0, 0, 1)], 0)
        for z in (50, 54, 58, 62):
            for s in (-1, 1):
                beam("wood", (s * 3.75, -0.3, z), (s * 3.6, 5.6, z), 0.5, tint=TIMBER)
            beam("wood", (-4.2, 5.7, z), (4.2, 5.7, z), 0.55, tint=TIMBER)
            lantern((1.8, 5.4, z), 1.2, z in (50, 58))
        rails((-2.2, 0.08, 48.5), (-2.2, 0.03, 73))
        ore_cart(-2.2, 0.08, 71, 90, False)
    # Drill rig
    with at((8, gy(8, 80), 80), 25):
        for sx in (-1, 1):
            for sz in (-1, 1):
                beam("metal", (sx * 3.4, -0.6, sz * 3.4), (sx * 0.9, 13, sz * 0.9), 0.4, tint=RUST, col=True)
        for h in (4, 8):
            k = 3.4 - 2.5 * h / 13
            for a, b in (((-k, -k), (k, -k)), ((k, -k), (k, k)), ((k, k), (-k, k)), ((-k, k), (-k, -k))):
                beam("metal", (a[0], h, a[1]), (b[0], h, b[1]), 0.25, tint=DKIRON)
        block("metal", (0, 13.2, 0), (2.6, 1.0, 2.6), None, 0.1, DKIRON)
        tube("metal", (0, 12.8, 0), (0, 3.0, 0), [(0.5, 0), (0.5, 0.35), (0.3, 0.36), (0.3, 1)], 10, STEEL)
        tube("metal", (0, 3.6, 0), (0, -0.4, 0), [(0.7, 0), (1.3, 0.12), (1.0, 0.5), (0.1, 1)], 10, (0.60, 0.56, 0.56), True)
        for k in range(5):
            lathe("metal", (0, 0.4 + k * 0.6, 0), [(0.35 + k * 0.2, 0), (0.55 + k * 0.2, 0.1), (0.35 + k * 0.2, 0.2)], 10, DKIRON)
        lathe("glow", (0, -0.1, 0), [(1.6, 0), (1.2, 0.12)], 11)
        gridbox("metal", (3.6, -0.5, -2), (7.0, 2.6, 2), 1.4, RUST, 0.1, True)
        pipe([(5, 2.4, 0), (5, 5.0, 0), (1.4, 6.5, 0)], 0.25)
    ore_heap(-4, gy(-4, 88), 88, 3.6)
    ore_heap(44, gy(44, 88), 88, 2.8, (0.40, 0.38, 0.42))
    for a, b in (((60, 66), (66, 84)), ((66, 84), (56, 98)), ((-10, 74), (-8, 96))):
        wall_panels(a, b, 3.0)
    with at((60, gy(60, 74), 74), -60):
        guard_house()


# ---------------------------------------------------------------- Old Forge
def forge():
    Y = 9.0
    n = 14
    for i in range(n):
        deg = 360 * i / n + 6
        if abs(deg - 41) < 14 or abs(deg - 152) < 14 or abs(deg - 313) < 10:  # room for the skiff, the way in and the lava
            continue
        a = math.radians(deg)
        x, z = math.cos(a) * 20.5, math.sin(a) * 20.5
        broken = i in (4, 9)
        with at((x, Y, z), 90 - deg + 180):  # front faces the crucible
            h = 5.5 if broken else 11.0
            gridbox("stone", (-1.7, -1.5, -1.5), (1.7, 1.2, 1.5), 1.2, BAS_D, 0.15, True)
            gridbox("stone", (-1.15, 1.2, -1.0), (1.15, h, 1.0), 1.0, BAS, 0.18, True)
            if not broken:
                block("stone", (0, h + 0.3, 0), (2.8, 0.7, 2.6), None, 0.12, BAS_D, 0.03)
                # Mandalorian skull and iron-heart lines
                block("stone", (0, 7.6, 1.0), (1.5, 2.2, 0.16), None, 0.05, (0.58, 0.52, 0.52))
                block("glow", (0, 8.0, 1.11), (1.0, 0.16, 0.06), None, 0)
                block("glow", (0, 7.4, 1.11), (0.16, 1.2, 0.06), None, 0)
                for s in (-1, 1):
                    block("glow", (s * 0.42, 5.2, 1.03), (0.09, 1.6, 0.05), [Vector((0.9, 0.42 * s, 0)).normalized(), Vector((-0.42 * s, 0.9, 0)).normalized(), (0, 0, 1)], 0)
            else:
                for k in range(3):
                    block("stone", (rng.uniform(-3, 3), 0.3, 2.5 + k * 1.2), (1.6, 1.2, 1.4), yaw_axes(rng.uniform(0, 90)), 0.2, BAS, 0.08, True)
    for d0, d1 in ((186, 212), (212, 237), (83, 109), (263, 289)):  # iron beams from pillar to pillar
        p, q = ((math.cos(math.radians(d)) * 20.5, Y + 11.9, math.sin(math.radians(d)) * 20.5) for d in (d0, d1))
        beam("metal", p, q, 0.8, 0.9, DKIRON, 0.08)
        for k in range(3):
            c = Vector(p).lerp(Vector(q), (k + 1) / 4)
            beam("metal", c, c - UP * rng.uniform(1.4, 3.2), 0.09, tint=IRON, bevel=0)
    # Lava runs from the stream to the forge
    a, b = Vector((22, 8.2, -24)), Vector((10.6, 9.35, -11.6))
    d = (b - a).normalized()
    s = d.cross(UP).normalized()
    u = s.cross(d)
    L = (b - a).length
    block("lava", (a + b) / 2, (L, 0.12, 1.8), [d, u, s], 0)
    for q in (-1, 1):
        block("stone", (a + b) / 2 + s * q * 1.35, (L, 1.6, 0.8), [d, u, s], 0.12, BAS_D, 0.05, True)
    for x, z in ((-17, 4), (-14, 13), (4, 17.5), (15.5, -4)):
        brazier(x, gy(x, z), z, 1.3, x < 0)
    stairs((-29, 14), (-20.5, 9.8), gy(-30, 14.5), Y + 0.1, 6, 8)
    tower_crane(-9, Y - 0.3, -24, 40, 12, 13, 14)
    for x, z, t in ((-20, -6, 0), (-21, -4, 0), (6, 21, 1), (8, 20.5, 1)):
        crate(x, gy(x, z), z, 1.0, rng.uniform(0, 60), "metal" if t else "wood")
    for k in range(3):  # stacked ingots
        for i in range(3 - k):
            block("metal", (-17.5, Y + 0.15 + k * 0.28, -9 + i * 0.7 + k * 0.35), (1.6, 0.26, 0.6), None, 0.05, (0.72, 0.70, 0.74))


# ---------------------------------------------------------------- Caldera Crucible and the Obsidian Sanctum
def caldera():
    OB = (0.26, 0.23, 0.30)
    lathe("water", (0, -1.5, 0), [(22.5, 0), (22.5, 0.12)], 40)
    lathe("stone", (0, -1.4, 0), [(8.8, -1.5), (8.6, 0.3), (8.2, 0.45)], 24, OB, True)
    lathe("stone", (0, -0.95, 0), [(5.6, 0), (5.5, 0.28), (5.3, 0.34)], 20, (0.38, 0.33, 0.40), True)
    # Bridge to the island
    for i in range(11):
        block("stone", (0, -0.85 + 0.55 * math.sin(math.pi * (i + 0.5) / 11), 8.4 + i * 1.45), (4.0, 0.5, 1.42), None, 0.08, jit(OB, 0.12), 0.02, True)
    for s in (-1, 1):
        for i in range(4):
            z = 8.6 + i * 4.8
            block("stone", (s * 2.2, -0.1, z), (0.6, 2.2, 0.6), None, 0.08, OB, 0.02, True)
            lathe("glow" if i in (0, 3) else "stone", (s * 2.2, 1.0, z), [(0.2, 0), (0.26, 0.18), (0.06, 0.45)], 7, OB)
    # Worn seats on every step of the bowl
    for k in range(6):
        r0, y0 = 24.4 + k * 6.5, -1.0 + k * 2.0
        n = 30 + 7 * k
        for i in range(n):
            deg = 360 * (i + 0.5) / n
            if abs((deg - 90 + 180) % 360 - 180) < 640 / r0 or min(abs((deg - q + 180) % 360 - 180) for q in (205, 238, 285, 318)) < 200 / r0 or rng.random() < 0.10:
                continue
            a = math.radians(deg)
            o = Vector((math.cos(a), 0, math.sin(a)))
            L = r0 * math.tau / n
            t = jit(rng.choice(((0.44, 0.39, 0.42), (0.38, 0.33, 0.39), (0.50, 0.45, 0.45))), 0.1)
            block("stone", o * (r0 + 0.7) + UP * (y0 + 0.95 + rng.uniform(-.06, .06)), (1.7, 2.3, L - 0.08), [o, UP, o.cross(UP)], 0.14, t, 0.05, True)
    # Obsidian blades that lean over the pool
    for i in range(13):
        a = math.tau * (i + 0.5) / 13
        if abs(((math.degrees(a) - 90) + 180) % 360 - 180) < 16:
            continue
        r, h = 23.6 + (i % 3) * 0.8, 6.0 + (i * 5 % 7)
        p = Vector((math.cos(a) * r, -2.2, math.sin(a) * r))
        tube("stone", p, p + Vector((-math.cos(a) * h * 0.22, h, -math.sin(a) * h * 0.22)), [(1.3, 0), (1.1, 0.35), (0.8, 0.7), (0.05, 1)], 6, jit(OB, 0.15), True)
        block("cyan", p + Vector((-math.cos(a) * 1.25, 2.6, -math.sin(a) * 1.25)), (0.05, 1.8, 0.16), yaw_axes(-math.degrees(a)), 0)
    # Hot springs fall over the seats into the pool
    for deg in (205, 238, 285, 318):
        a = math.radians(deg)
        o = Vector((math.cos(a), 0, math.sin(a)))
        s = o.cross(UP)
        for k in range(6):
            r0, y0 = 24 + k * 6.5, -1.0 + (k + 1) * 2.0
            block("water", o * (r0 + 3.3) + UP * (y0 + 0.10), (6.6, 0.08, 3.4 - k * 0.25), [o, UP, s], 0)
            block("water", o * (r0 - 0.05) + UP * (y0 - 0.95), (0.14, 2.1, 3.4 - k * 0.25), [o, UP, s], 0)
            for q in (-1, 1):
                block("stone", o * (r0 + 0.4) + s * q * (2.1 - k * 0.2) + UP * (y0 + 0.1), (1.6, 0.8, 0.9), [o, UP, s], 0.2, jit((0.62, 0.55, 0.42), 0.1), 0.08)
        # From the hot lakes above over the cliff
        pts = [o * 88 + UP * 24.25, o * 72.5 + UP * 24.2, o * 69.0 + UP * 22.6, o * 66.6 + UP * 18.0, o * 65.4 + UP * 11.4]
        for k, (p, q) in enumerate(zip(pts, pts[1:])):
            d = (q - p).normalized()
            block("water", (p + q) / 2, ((q - p).length + 0.15, 0.12, 3.0 + 0.3 * (k > 0)), [d, s.cross(d) if s.cross(d).dot(UP) >= 0 else -s.cross(d), s], 0)
        lathe("water", o * 86 + UP * 24.2, [(5.5, 0), (5.5, 0.08)], 18)
        for i in range(12):
            c = math.tau * i / 12
            boulder_at = o * 86 + Vector((math.cos(c), 0, math.sin(c))) * 5.8
            block("stone", boulder_at + UP * 24.1, (2.2, 1.1, 1.6), yaw_axes(rng.uniform(0, 90)), 0.35, jit(OB, 0.2), 0.12)
    # Gate where the road comes in
    with at((0, 0, 66), 0):
        g = gy(0, 0)
        for s in (-1, 1):
            tube("stone", (s * 6.5, g - 1.5, 0), (s * 4.4, g + 12, 0), [(1.9, 0), (1.5, 0.5), (0.9, 0.85), (0.1, 1)], 6, OB, True)
            tube("stone", (s * 9.2, g - 1.5, 1), (s * 8.4, g + 6.5, 0.6), [(1.2, 0), (0.9, 0.6), (0.06, 1)], 6, OB, True)
            block("cyan", (s * 4.3, g + 4, 1.05), (0.14, 3.0, 0.05), None, 0)
        block("stone", (0, g + 9.2, 0), (8.6, 1.0, 1.4), None, 0.2, OB, 0.05)


def sanctum():
    OB = (0.24, 0.215, 0.255)
    # Long straight stair up from the crater
    a, b = (-16.5, 95.0), (-3.0, 37.0)
    ya, yb = gy(*a), 24.0
    stairs(a, b, ya, yb, 10.0, 58)
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    for s in (-1, 1):
        for i in range(7):
            p = Vector((a[0], 0, a[1])) + d * (L * (i + 0.5) / 7) + out * s * 6.2
            y = ya + (yb - ya) * (i + 0.5) / 7
            block("stone", p + UP * (y - 0.8), (L / 7 + 0.1, 3.4, 1.5), [Vector((d.x, (yb - ya) / L, d.z)).normalized(), UP, out], 0.15, jit(OB, 0.1), 0.03, True)
            if i % 2 == 0:
                tube("stone", p + UP * (y - 0.5), p + UP * (y + 6.0), [(1.0, 0), (0.75, 0.8), (0.04, 1)], 4, OB, True)
                block("red", p + UP * (y + 2.6) - out * s * 0.72, (0.12, 2.6, 0.06), [d, UP, out], 0)
            else:
                brazier(p.x, y + 0.85, p.z, 0.9, i == 3)
    for s in (-1, 1):  # colonnade and lava basins in front of the gate
        for k in range(3):
            z = 27.5 + k * 3.8
            x = s * (17.5 + k * 1.2)
            tube("stone", (x, 23, z), (x - s * 0.7, 35 - k * 2, z), [(1.4, 0), (1.0, 0.8), (0.05, 1)], 4, OB, True)
        gridbox("stone", (s * 11 - 2.2, 22.5, 29), (s * 11 + 2.2, 24.7, 38), 1.5, OB, 0.1, True)
        block("lava", (s * 11, 24.74, 33.5), (3.4, 0.08, 7.8), None, 0)
        for x, z, h in ((26, 4, 15), (24, -18, 19), (29, -8, 11), (17, -31, 16)):
            tube("stone", (s * x, 22.5, z), (s * (x - 3), 22.5 + h, z), [(2.6, 0), (2.0, 0.4), (1.2, 0.75), (0.05, 1)], 6, jit(OB, 0.15), True)


# ---------------------------------------------------------------- Cinder Rift
def rift():
    # Crashed wedge cruiser: tail on the crater rim, nose in the lava pool
    tail, nose = Vector((-66, 9.5, -40)), Vector((19, -10.5, 13))
    d = (nose - tail).normalized()
    s = d.cross(UP).normalized()
    roll = 0.16
    s, u = (s * math.cos(roll) + s.cross(d) * math.sin(roll)).normalized(), None
    u = s.cross(d).normalized()
    L, W2, H2 = (nose - tail).length, 21.0, 7.0
    GREY = (0.50, 0.47, 0.48)

    def pt(t, q, side):  # t along the ship, q across -1..1, side: +1 top, -1 belly
        w = W2 * (1 - t) + 0.8
        h = H2 * (1 - t) * (1 - abs(q)) * (1.0 if side > 0 else 0.75) + 0.35
        return tail + d * (L * t) + s * (w * q) + u * h * side
    nt, nq = 20, 10
    for side in (1, -1):
        for i in range(nt):
            for j in range(nq):
                t0, t1, q0, q1 = i / nt, (i + 1) / nt, -1 + 2 * j / nq, -1 + 2 * (j + 1) / nq
                mid = pt((t0 + t1) / 2, (q0 + q1) / 2, side)
                hole = (3 < i < 12 and rng.random() < 0.20) or (i in (7, 8, 9) and j in (2, 3) and side > 0)
                if hole or (side < 0 and mid.y < gy(mid.x, mid.z) - 1.5):
                    continue
                vs = [pt(t0, q0, side), pt(t1, q0, side), pt(t1, q1, side), pt(t0, q1, side)]
                off = u * side * rng.uniform(0.0, 0.22)
                shrink = [v.lerp(mid, 0.02) + off for v in vs]
                f = [(0, 1, 2, 3)] if side < 0 else [(3, 2, 1, 0)]
                low = [v - u * side * 0.35 for v in shrink]
                t = jit(rng.choice((GREY, GREY, (0.58, 0.55, 0.55), (0.40, 0.34, 0.34), RUST)), 0.08)
                q = [(0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0), (7, 6, 5, 4)]
                bk("metal").add(shrink + low, f + (q if side > 0 else [k[::-1] for k in q]), t, [(L * a, W2 * b) for a, b in ((t0, q0), (t1, q0), (t1, q1), (t0, q1))] * 2)
                COL.add(vs, f, (1, 1, 1))
    for i in range(1, nt, 2):  # ribs behind the holes
        for j in range(nq):
            for side in (1, -1):
                beam("metal", pt(i / nt, -1 + 2 * j / nq, side) - u * side * 0.6, pt(i / nt, -1 + 2 * (j + 1) / nq, side) - u * side * 0.6, 0.4, tint=DKIRON)
    for side in (1, -1):  # torn stern, decks and engines
        for k in range(3):
            c = tail + s * (-9 + 9 * k) + u * (1.6 * side if k != 1 else 0)
            if side > 0 or k != 1:
                tube("metal", c + d * 3, c - d * 5.5, [(2.0, 0), (2.4, 0.3), (2.9, 0.75), (2.5, 1)], 14, DKIRON, True)
                tube("dark", c - d * 5.45, c - d * 5.6, [(2.2, 0), (2.2, 1)], 14)
    m = pt(0.22, 0.0, 1)
    with at((0, 0, 0), 0):  # bridge tower, knocked over a little
        k = u + s * 0.25
        k.normalize()
        sd = k.cross(d).normalized()
        for a, b, w, hh in ((0, 4, 11, 9), (4, 7, 8, 6), (7, 10.5, 17, 4.5)):
            block("metal", m + k * ((a + b) / 2 - 0.6), (hh, b - a, w), [d, k, sd], 0.4, jit(GREY, 0.06), 0.08, True)
        block("dark", m + k * 8.8 + d * 2.3, (0.2, 0.9, 13), [d, k, sd], 0)
        for q in (-5, 5):
            lathe("metal", m + k * 9.6 + sd * q, [(1.4, 0), (1.9, 1.0), (1.4, 2.0), (0.3, 2.3)], 12, GREY)
    for t in np.linspace(0.1, 0.9, 10):  # trench along the edge
        for q in (-0.98, 0.98):
            c = pt(t, q, 1)
            block("metal", c, (rng.uniform(2, 4.5), 0.8, 1.2), [d, u, s], 0.1, jit(DKIRON, 0.1), 0.05)
    # Hull plates as walkways over the hot ground
    for (x0, z0), (x1, z1) in (((-6, 34), (4, 24)), ((4, 24), (13, 19)), ((24, 6), (33, -6))):
        n = int(math.dist((x0, z0), (x1, z1)) / 2.6)
        for i in range(n):
            x, z = x0 + (x1 - x0) * i / n, z0 + (z1 - z0) * i / n
            block("metal", (x, gy(x, z) + 0.35, z), (2.6, 0.18, 3.0), yaw_axes(-math.degrees(math.atan2(z1 - z0, x1 - x0)) + rng.uniform(-9, 9)), 0.04, jit(GREY, 0.14), 0.05, True)
    # Camp
    for x, z, yaw, c in ((24, -30, 20, "cloth_rust"), (33, -24, -50, "cloth_ochre"), (12, -34, 60, "cloth_plum")):
        with at((x, gy(x, z), z), yaw):
            tent(c)
    fire(24, -22)
    tower_crane(-2, gy(-2, 40), 40, 55, 15, 18, 10)
    for x, z, r in ((14, 42, 3.4), (-14, 44, 2.8), (40, -34, 2.6), (-26, 36, 3.0), (2, -48, 3.2)):
        scrap(x, z, r)
    for x, z, h in ((-30, 14, 8), (-38, 26, 5), (10, -50, 7), (48, -20, 5)):  # wreck pieces stuck in the floor
        y = gy(x, z)
        dd = Vector((rng.uniform(-.5, .5), 1, rng.uniform(-.5, .5))).normalized()
        sd = dd.cross(Vector((rng.uniform(-1, 1), 0, rng.uniform(-1, 1)))).normalized()
        block("metal", (x, y + h * 0.35, z), (0.5, h, h * 0.8), [sd.cross(dd), dd, sd], 0.1, jit(GREY), 0.12, True)
        for k in range(3):
            beam("metal", Vector((x, y + h * 0.5, z)) + sd * (k - 1) * h * 0.25, Vector((x, y + h * 1.0, z)) + sd * (k - 1) * h * 0.25 + dd, 0.25, tint=DKIRON)


def tent(cloth):
    awning([(-2.4, 2.8, 0), (2.4, 2.8, 0), (-2.8, 0.3, 2.6), (2.8, 0.3, 2.6)], cloth, 0.25, 8, 6, 0.1)
    awning([(2.4, 2.8, 0), (-2.4, 2.8, 0), (2.8, 0.3, -2.6), (-2.8, 0.3, -2.6)], cloth, 0.25, 8, 6, 0.1)
    for s in (-1, 1):
        beam("wood", (s * 2.4, -0.4, 0), (s * 2.4, 3.1, 0), 0.14, tint=TIMBER, warp=0.02, col=True)
    crate(1.4, 0, -0.5, 0.7, 20)
    barrel(-1.5, 0, 0.6, 0.9)


def scrap(x, z, r):
    y = gy(x, z)
    lathe("stone", (x, y, z), [(r, -0.4), (r * 0.7, r * 0.3), (r * 0.2, r * 0.55)], 9, DKIRON, True, 0.12)
    for i in range(16):
        a, q = rng.uniform(0, math.tau), r * rng.uniform(0, 0.95)
        c = (x + math.cos(a) * q, y + r * 0.55 * (1 - q / r) + 0.3, z + math.sin(a) * q)
        t = jit(rng.choice((RUST, STEEL, (0.52, 0.46, 0.44), DKIRON)), 0.15)
        ax = [Vector((1, rng.uniform(-.6, .6), rng.uniform(-.6, .6))).normalized()]
        ax.append(ax[0].cross(Vector((rng.uniform(-1, 1), 0.2, 1))).normalized())
        ax.append(ax[0].cross(ax[1]))
        if i % 3:
            block("metal", c, (rng.uniform(0.8, 2.4), rng.uniform(0.1, 0.5), rng.uniform(0.6, 1.4)), ax, 0.05, t, 0.05)
        else:
            tube("metal", Vector(c) - ax[0], Vector(c) + ax[0] * 1.2, [(0.3, 0), (0.3, 1)], 8, t)


# ---------------------------------------------------------------- Ashfall Refinery
def refinery():
    Y = 2.0
    paving([(-20, -18), (20, -18), (22, 18), (-22, 18)], Y + 0.06)
    for x, z in ((-19, 16), (19, 16), (-18, -16), (18, -16)):
        lava_lamp(x, Y, z, 0 if x < 0 else 180)
    for i, (x, z, r, h) in enumerate(((31, -24, 4.4, 17), (42, -20, 4.4, 17), (31, -36, 3.6, 13), (42, -33, 3.6, 13))):
        silo(x, Y, z, r, h)
        if i:
            px, pz, pr_, ph = ((31, -24, 4.4, 17), (42, -20, 4.4, 17), (31, -36, 3.6, 13))[i - 1]
            pipe([(px, Y + ph + 3, pz), (px, Y + ph + 5, pz), (x, Y + ph + 5, z), (x, Y + h + 2, z)], 0.4)
    with at((34, Y, 6), -90):  # smelter hall, front to the square
        gridbox("metal", (-14, -1, -8), (14, 8.5, 8), 2.0, (0.46, 0.36, 0.33), 0, True)
        gable(-14, 14, -8, 8, 8.5, 4.2, 1.0)
        for i in range(8):
            block("metal", (-14 + i * 4, 4, 8.1), (0.7, 9, 0.7), None, 0.06, DKIRON)
        for i in range(7):
            pane(-12 + i * 4, 6.2, 8.1, 0, 2.4, 1.6) if i != 3 else None
        block("dark", (0, 2.3, 8.05), (5.6, 4.6, 0.2), None, 0)
        block("glow", (0, 0.4, 7.9), (5.0, 0.7, 0.6), None, 0)
        LANTERNS.append(Vector((0, 2.4, 10)))
        stack(-9, 8, -4, 1.8, 24)
        stack(-3, 8, -4.5, 1.5, 19)
        stack(9, 8, -4, 1.0, 13)
        pipe([(11, 9, 4), (11, 14, 4), (18, 14, 4), (18, 0, 4)], 0.5)
    lattice((22, Y + 1, -22), (30, Y + 17, -23.5), 1.6, 1.6, 8, RUST, 0.13, False)  # ore conveyor
    ore_heap(18, Y, -24, 4.0)
    ore_heap(12, Y, -30, 3.0, (0.46, 0.38, 0.28))
    house(-28, Y, -22, 35, 13, 9, 2)  # foreman
    house(-37, Y, 4, 88, 9, 7.5, 2)
    house(-32, Y, 24, 122, 9, 7, 1)
    house(-14, Y, -31, 8, 8.5, 7, 1)
    stall(-6.5, Y + 0.06, 2.5, 90, "cloth_ochre")
    stall(5.5, Y + 0.06, 8.0, -155, "cloth_rust")
    with at((-11, Y + 0.06, 11), 40):
        tent("cloth_plum")
    # Open shed: cover from falling rock
    with at((8, Y, -23), 0):
        for x in (-6, 0, 6):
            for z in (-3.5, 3.5):
                beam("metal", (x, -0.4, z), (x, 5.0, z), 0.4, tint=DKIRON, col=True)
        gable(-6.6, 6.6, -4, 4, 5.0, 1.8, 0.6)
        ore_cart(3.5, 0.05, 0, 10)
    # Landing strip, lit along both sides
    deck(-24, 30, 34, 48, Y + 0.25, 3.0, (0.46, 0.43, 0.44), 0.5)
    for i in range(9):
        block("metal", (-20 + i * 5.8, Y + 0.28, 41), (3.0, 0.04, 0.5), None, 0, (0.92, 0.60, 0.20))
        for z in (34.6, 47.4):
            lathe("amber", (-22 + i * 6.3, Y + 0.25, z), [(0.2, 0), (0.18, 0.12), (0.05, 0.18)], 8)
    block("metal", (0, Y + 0.12, 33.2), (7, 0.2, 2.0), None, 0.03, STEEL, 0, True)
    rails((-26, Y + 0.05, -8), (-26, Y + 0.05, 16))
    ore_cart(-26, Y + 0.08, 2, 90)
    ore_cart(-26, Y + 0.08, 6, 90)
    for x, z in ((14, 14), (15.6, 13), (-15, -12), (24, 22), (25.4, 23)):
        crate(x, Y + 0.05, z, rng.uniform(0.9, 1.5), rng.uniform(0, 80), rng.choice(("metal", "wood")))


# ---------------------------------------------------------------- Sulfur Ridge Lookout
def lookout():
    Y = 26.0
    T = (18, 12)
    stairs((0, -8), (11, 5), Y, Y + 7.0, 4.0, 26)
    with at((T[0], Y + 7.0, T[1]), 0):
        gridbox("stone", (-6, -2, -6), (6, 1.0, 6), 1.6, BAS, 0.4, True)
        stairs((-9.5, 0), (-6, 0), 0, 1.0, 4, 5)
        lattice((0, 1.0, 0), (0, 30, 0), 7.5, 2.6, 12, RUST, 0.2, False)
        for sx in (-1, 1):
            for sz in (-1, 1):
                beam(None, (sx * 3.7, 1, sz * 3.7), (sx * 1.4, 30, sz * 1.4), 0.4, col=True)
        # Flights inside the mast up to the platform
        y, k = 1.0, 0
        while y < 13:
            z = -1.6 if k % 2 else 1.6
            x0, x1 = (2.0, -2.0) if k % 2 else (-2.0, 2.0)
            a, b = Vector((x0, y, z)), Vector((x1, y + 3, z))
            n = 9
            for i in range(n):
                block("metal", a.lerp(b, (i + 0.5) / n), (0.5, 0.1, 1.5), None, 0.02, STEEL)
            dd = (b - a).normalized()
            block(None, (a + b) / 2 - UP * 0.1, ((b - a).length + 0.4, 0.2, 1.6), [dd, Vector((-dd.y, dd.x, 0)) if dd.x > 0 else Vector((dd.y, -dd.x, 0)), (0, 0, 1)], col=True)
            block("metal", (x1 + (0.8 if x1 > 0 else -0.8), y + 2.95, 0), (1.6, 0.14, 4.8), None, 0.03, STEEL, 0, True)
            y += 3
            k += 1
        for x0, x1, z0, z1 in ((-6, 6, -6, -2.6), (-6, 6, 2.6, 6), (-6, -3.4, -2.6, 2.6), (3.4, 6, -2.6, 2.6)):
            deck(x0, x1, z0, z1, 13.1, 1.7, STEEL, 0.2, False)
        rail([(-6, -6), (6, -6), (6, 6), (-6, 6), (-6, -6)], 13.1)
        for sx in (-1, 1):
            for sz in (-1, 1):
                beam("metal", (sx * 6, 13, sz * 6), (sx * 3, 8.6, sz * 3), 0.25, tint=DKIRON)
        block("metal", (0, 30.3, 0), (5, 0.4, 5), None, 0.08, DKIRON)
        lathe("metal", (0, 30.5, 0), [(1.3, 0), (1.3, 0.4), (0.3, 0.5)], 12, DKIRON)
        lathe("glow", (0, 31.0, 0), [(0.8, 0), (1.0, 1.0), (0.8, 2.0)], 12)
        for i in range(6):
            a = math.tau * i / 6
            beam("metal", (math.cos(a) * 1.25, 30.6, math.sin(a) * 1.25), (math.cos(a) * 1.25, 33.4, math.sin(a) * 1.25), 0.12, tint=DKIRON, bevel=0)
        lathe("metal", (0, 33.3, 0), [(1.6, 0), (1.0, 0.8), (0.1, 1.5)], 12, RUST)
        beam("metal", (0, 34.5, 0), (0, 40, 0), 0.12, tint=DKIRON)
        lathe("red", (0, 40, 0), [(0.15, 0), (0.18, 0.2), (0.04, 0.4)], 8)
        tube("metal", (2.2, 22, 1.5), (4.0, 22.6, 3.0), [(0.2, 0), (1.5, 0.8), (1.6, 1)], 14, STEEL)
    for x, z, yaw, c in ((-10, 18, 30, "cloth_ochre"), (-4, 28, -20, "cloth_rust")):
        with at((x, Y, z), yaw):
            tent(c)
    fire(-3, 20)
    with at((-14, Y, 2), 90):  # rock shed: cover from falling rock
        for x in (-4.5, 4.5):
            for z in (-3, 3):
                gridbox("stone", (x - 0.7, -1, z - 0.7), (x + 0.7, 3.6, z + 0.7), 1.0, BAS, 0.1, True)
        gridbox("stone", (-5.6, -1, -4.2), (5.6, 3.6, -3.4), 1.6, BAS, 0, True)
        for i in range(8):
            block("wood", (-5.2 + i * 1.5, 3.9, 0), (1.4, 0.4, 9.0), None, 0.06, jit(TIMBER, 0.1), 0.03, True)
        crate(-3, 0, -2, 1.1, 10)
        barrel(-1.4, 0, -2.4)
        lantern((0, 3.6, 2.4), 1.2, True)
    rail([(-37, 12), (-36, 26), (-28, 36), (-10, 44)], [gy(-37, 12), gy(-36, 26), gy(-28, 36), gy(-10, 44)])
    rail([(28, -24), (42, -18), (52, -8), (56, 4)], [gy(28, -24), gy(42, -18), gy(52, -8), gy(56, 4)])
    beam("metal", (40, Y, -8), (40, Y + 1.5, -8), 0.14, tint=DKIRON, col=True)  # telescope
    tube("copper", (39.5, Y + 1.5, -7.6), (41.2, Y + 2.0, -9.0), [(0.12, 0), (0.12, 0.5), (0.2, 0.55), (0.2, 1)], 10, (0.8, 0.6, 0.4))
    for x, z in ((-24, -6), (-8, -10), (24, 34), (46, 18)):  # sulfur chimneys on the ridge
        y = gy(x, z)
        lathe("stone", (x, y, z), [(2.2, -0.6), (1.5, 0.8), (0.9, 2.4), (0.55, 3.2), (0.35, 3.1)], 9, (0.74, 0.66, 0.24), True, 0.14)


# ---------------------------------------------------------------- shipyard
def drydock():
    X, Z = 90.0, 60.0
    gridbox("metal", (-X, -1.8, -Z), (X, -0.02, Z), 10.0, DKIRON)
    for i in range(18):
        for k in range(12):
            x0, z0 = -X + i * 10 + 0.06, -Z + k * 10 + 0.06
            t = jit(rng.choice(((0.52, 0.48, 0.48), (0.46, 0.42, 0.43), (0.56, 0.50, 0.48), (0.48, 0.38, 0.35))), 0.06)
            vs = [(x0, 0.0, z0), (x0, 0.0, z0 + 9.88), (x0 + 9.88, 0.0, z0 + 9.88), (x0 + 9.88, 0.0, z0)]
            bk("metal").add(vs, [(0, 1, 2, 3)], t, [(v[0], v[2]) if (i + k) % 2 else (v[2], v[0]) for v in vs])
    block(None, (0, -0.9, 0), (2 * X, 1.8, 2 * Z), col=True)
    edges = [((-X, -Z), (-14, -Z)), ((-2, -Z), (X, -Z)), ((X, -Z), (X, Z)), ((X, Z), (6, Z)), ((-6, Z), (-X, Z)), ((-X, Z), (-X, -Z))]
    for a, b in edges:
        n = max(1, int(math.dist(a, b) / 10))
        for i in range(n):
            p, q = (Vector((a[0], 0.1, a[1])).lerp(Vector((b[0], 0.1, b[1])), t) for t in (i / n + 0.002, (i + 1) / n - 0.002))
            beam("metal", p, q, 1.6, 0.5, jit(RUST, 0.1), 0.06, True)
            m = (p + q) / 2
            block("metal", m - UP * 1.3, (1.4, 2.8, 1.4), None, 0.1, DKIRON)
            if i % 2:
                lathe("red" if i % 4 == 1 else "amber", m + UP * 0.35, [(0.25, 0), (0.22, 0.2), (0.05, 0.35)], 8)
    for x in range(-80, 81, 20):  # trusses in the hollow
        for z in range(-50, 51, 20):
            g = gy(x, z)
            for s in (-1, 1):
                beam("metal", (x + s * 2.4, g - 1, z), (x + s * 0.8, -1.7, z), 0.55, tint=DKIRON)
                beam("metal", (x, g - 0.8, z), (x + s * 9, -1.8, z), 0.35, tint=RUST)
            block(None, (x, (g - 1.8) / 2, z), (3.6, -1.8 - g + 1, 1.0), col=True)
    # Ramps to the roads
    for x0, x1, sz, zz in ((-14, -2, -1, -86), (-6, 6, 1, 84)):
        g = gy((x0 + x1) / 2, zz)
        a, b = Vector(((x0 + x1) / 2, 0.0, sz * Z)), Vector(((x0 + x1) / 2, g + 0.1, zz))
        d = (b - a).normalized()
        sd = Vector((1, 0, 0))
        uu = sd.cross(d) if sd.cross(d).y > 0 else -sd.cross(d)
        n = 8
        for i in range(n):
            block("metal", a.lerp(b, (i + 0.5) / n) - uu * 0.25, (x1 - x0, 0.5, (b - a).length / n - 0.05), [sd, uu, sd.cross(uu)], 0.05, jit(PLATE, 0.1))
        block(None, (a + b) / 2 - uu * 0.25, (x1 - x0, 0.5, (b - a).length + 0.6), [sd, uu, sd.cross(uu)], col=True)
        for s in (x0, x1):
            rail([(s, a.z), (s, b.z)], [a.y, b.y])
    # Berth marking
    for i in range(16):
        for z in (-46, 46):
            block("metal", (-60 + i * 8, 0.03, z), (5.0, 0.05, 0.8), None, 0, (0.92, 0.60, 0.20))
    for x, z, yaw in ((-76, -50, -35), (76, -50, -145), (-30, 53, 20), (76, 50, 145)):
        tower_crane(x, 0, z, yaw, 34, 34, 20)
    # Control tower
    with at((-76, 0, 44), 45):
        gridbox("metal", (-4.5, 0, -4.5), (4.5, 5, 4.5), 1.8, STEEL, 0.3, True)
        lattice((0, 5, 0), (0, 15, 0), 5.0, 4.4, 5, DKIRON, 0.22)
        lathe("metal", (0, 15, 0), [(3.2, 0), (5.4, 1.2), (5.4, 2.0)], 8, STEEL, True)
        lathe("amber", (0, 17, 0), [(5.2, 0), (5.7, 1.9)], 8)
        lathe("metal", (0, 18.9, 0), [(6.4, 0), (6.4, 0.4), (3.0, 1.2), (0.4, 1.4)], 8, RUST)
        for i in range(8):
            a = math.tau * i / 8
            beam("metal", (math.cos(a) * 5.35, 17, math.sin(a) * 5.35), (math.cos(a) * 5.85, 18.95, math.sin(a) * 5.85), 0.22, tint=DKIRON, bevel=0)
        beam("metal", (0, 20, 0), (0, 27, 0), 0.18, tint=DKIRON)
        lathe("red", (0, 27, 0), [(0.2, 0), (0.24, 0.3), (0.05, 0.5)], 8)
        door(0, 0, 4.45, 0, 1.8, 2.8)
    for x, z, r, h in ((-84, -34, 3.6, 7), (-84, -24, 3.6, 7), (84, 30, 3.8, 8), (84, 20, 3.8, 8)):  # tanks
        silo(x, 0, z, r, h)
    pipe([(-84, 11, -34), (-84, 12.5, -34), (-84, 12.5, -24), (-84, 11, -24)], 0.4)
    for x, z in ((-50, -54), (-42, -54), (40, -54), (50, 54), (30, 54), (-50, 54)):  # hull plate stacks
        for k in range(rng.randint(3, 6)):
            block("metal", (x + rng.uniform(-.2, .2), 0.2 + k * 0.34, z), (6.4, 0.28, 3.6), yaw_axes(rng.uniform(-4, 4)), 0.04, jit(rng.choice((PLATE, STEEL, RUST)), 0.1))
        block(None, (x, 0.9, z), (6.4, 1.8, 3.6), col=True)
    for x, z in ((20, -53), (22, -54.5), (60, 54), (62, 55), (-20, 53.5)):
        crate(x, 0, z, 1.7, rng.uniform(0, 40), "metal")
    # Smelters round the yard
    for x, z, yaw in ((-116, -28, 90), (118, 6, -90), (60, -96, 0)):
        g = min(gy(x + a, z + b) for a in (-9, 9) for b in (-9, 9))
        with at((x, g, z), yaw):
            gridbox("stone", (-9, -2, -6), (9, 7.5, 6), 2.0, BAS, 0.3, True)
            gable(-9, 9, -6, 6, 7.5, 3.6, 0.9)
            block("dark", (0, 2.4, 6.0), (4.4, 4.6, 0.3), None, 0)
            block("glow", (0, 0.5, 6.0), (3.8, 0.8, 0.5), None, 0)
            stack(-5, 7, -2, 1.5, 18)
            stack(4, 7, -2.5, 1.1, 13)
            LANTERNS.append(Vector((0, 2.6, 8)))


# ---------------------------------------------------------------- loose models
def speeder_stop_ignis():
    bay(0, 0, 0)
    gridbox("stone", (-2.8, -1.4, -2.7), (2.8, -0.02, 2.7), 1.4, BAS, -0.25, True)
    beam("metal", (2.4, 0, 2.3), (2.4, 2.8, 2.3), 0.14, tint=DKIRON, col=True)
    lathe("glow", (2.4, 2.8, 2.3), [(0.12, 0), (0.18, 0.14), (0.05, 0.34)], 8)


REGIONS = {"cinderforge": cinderforge, "slag_harbor": slag_harbor, "obsidian_citadel": bastion, "forge": forge, "caldera_spire": caldera, "sanctum": sanctum, "cinder_canyon": rift,
           "ash_refinery": refinery, "sulfur_watch": lookout, "drydock": drydock, "prison_pier": prison_pier}


def grey():
    """The kit's masonry and timber are sand coloured: turn those warm tones into basalt and dark wood."""
    for (g, mat), b in kit.B.items():
        for i, t in enumerate(b.tint):
            lum = t @ (0.3, 0.55, 0.15)
            if mat == "stone":
                sand = np.clip((t[:, 0] - t[:, 2] - 0.18) / 0.08, 0, 1) * (t[:, 1] > 0.36)
                b.tint[i] = t * (1 - sand[:, None]) + np.outer(lum, (0.70, 0.63, 0.63)) * sand[:, None]
            if mat in ("stone", "flag") and g == "mark_cinderforge":
                b.tint[i] = b.tint[i] * (0.60, 0.59, 0.64)
            elif mat == "wood":
                b.tint[i] = np.where((lum > 0.42)[:, None], t * 0.72, t)


def main():
    reset()
    bm.HM = read_heights()
    only = [a[5:] for a in sys.argv if a.startswith("only=")]
    with group("mark_speeder_stop"):
        speeder_stop_ignis()
    if "barge" in sys.argv:  # a model of its own for the missions: bow -z, deck at height 0
        kit.B.clear()
        kit.COLS.clear()
        with group("barge"), at((0, -1.5, 0), 90):
            barge()
        kit.COLS.clear()
        LANTERNS.clear()
        grey()
        return finish("ore_barge.glb", rays=12)
    for key, fn in REGIONS.items():
        if not only or key in only:
            with region(key):
                fn()
    grey()
    finish("ignis_places.glb", rays=6 if "draft" in sys.argv else 18, alone=True)


if __name__ == "__main__":
    main()
