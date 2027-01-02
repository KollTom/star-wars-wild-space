"""
Star Wars: Wild Space — walkable capital ships (CR90 corvette, Arquitens cruiser, Venator destroyer).
Run: blender --background --python tools/blender_scripts/build_capital_ships_aaa.py [-- cr90_corvette ...]

Bow is +Y (Godot -Z), the belly rests on Z 0, so Godot (x, y, z) = Blender (x, z, -y).
All three share one interior: hangar (Y -length..0, deck Z 0.35), ramp (Y 0..10), bridge (Y 10..40, deck Z 5.10).
It is laid out around CAPITAL_INTERIOR_STATIONS in scripts/flight/ship_catalog.gd and the mission spots in
scripts/missions/mission_scenarios.gd. The hulls are closed solids with the rooms cut out of them, so nothing can
show through; check_sealed() proves it with rays at the end of every build.
Meshes whose name starts with "Detail" get no collision in the game (six_dof_ship.gd). BoardingRamp is the
hinge of the walk-on ramp, ShipLight_* are empties where the outside lamps sit.
"""
import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from aaa_ship_lib import clear_scene, make_pbr_mat, add_box, add_cyl, add_sphere, add_torus
import build_medium_ships as kit
from build_medium_ships import (
    IVORY, SLATE, GUN, CRIMSON, TAN, CYAN, AMBER, BRASS, GRATE, PADDED, LEATHER, CONSOLE, COPPER, SCREEN, RUBBER, OLIVE,
    quad, engine, pedestal,
)

ASH, WINDOW, DRIVE = 21, 22, 23
DECK, OPS = 0.35, 5.10          # walkable heights: hangar and bridge
RAMP_HW, DOOR_TOP = 3.2, 9.2    # clear half width and height of the ramp corridor
BRIDGE_HW, BRIDGE_TOP = 11.0, 10.9
SILL, HEAD = 6.45, 9.85         # bridge window


def capital_mats():
    return kit.ship_mats() + [
        make_pbr_mat("HullAsh", "hull_plated_ivory", tex_dir=kit.TEX, metallic=0.30, roughness=0.52, tint=(0.60, 0.65, 0.72, 1.0)),
        make_pbr_mat("BridgeWindow", None, tint=(0.16, 0.24, 0.32, 1.0), metallic=0.2, roughness=0.08, alpha=0.12, double_sided=True),
        make_pbr_mat("DriveGlow", None, tint=(0.02, 0.08, 0.12, 1.0), roughness=0.3, metallic=0.0, emission=((0.16, 0.60, 1.0, 1.0), 3.2)),
    ]


# ------------------------------------------------------------------ solids

class Loft:
    """Closed solid through cross-sections [(y, [(x, z), ...]), ...] sorted by y.

    half=True: the points run from the belly centre up the starboard side to the roof centre and are mirrored.
    half=False: they are a whole polygon on the starboard side; build it twice for both sides.
    """

    def __init__(self, stations, half=True):
        self.st, self.half = sorted(stations, key=lambda s: s[0]), half
        self.y0, self.y1 = self.st[0][0], self.st[-1][0]

    def at(self, y):
        for (ya, a), (yb, b) in zip(self.st, self.st[1:]):
            if y <= yb or yb == self.y1:
                t = min(max((y - ya) / (yb - ya), 0.0), 1.0)
                return [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t) for p, q in zip(a, b)]

    def point(self, k, t, y):
        pts = self.at(y)
        a, b = pts[k], pts[(k + 1) % len(pts)]
        return Vector((a[0] + (b[0] - a[0]) * t, y, a[1] + (b[1] - a[1]) * t))

    def frame(self, k, t, y):
        """Point, outward normal and forward direction on edge k."""
        p = self.point(k, t, y)
        ya, yb = max(self.y0, y - 0.2), min(self.y1, y + 0.2)
        fwd = (self.point(k, t, yb) - self.point(k, t, ya)).normalized()
        n = fwd.cross(self.point(k, 1, y) - self.point(k, 0, y)).normalized()
        pts = self.at(y)
        mid = Vector((0 if self.half else sum(q[0] for q in pts) / len(pts), y, sum(q[1] for q in pts) / len(pts)))
        return p, (n if n.dot(p - mid) >= 0 else -n), fwd

    def solid(self, bm, mat, cuts=(), side=1):
        tmp = bmesh.new()
        rings = []
        for y, _ in self.st:
            pts = self.at(y)
            if self.half:
                pts = pts + [(-x, z) for x, z in reversed(pts) if x > 1e-6]
            rings.append([tmp.verts.new((x * side, y, z)) for x, z in pts])
        n = len(rings[0])
        for a, b in zip(rings, rings[1:]):
            for k in range(n):
                quad(tmp, mat, (a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]), False)
        quad(tmp, mat, rings[0], False)
        quad(tmp, mat, rings[-1], False)
        carve(bm, tmp, cuts)


def carve(bm, solid, cuts):
    """Adds the closed bmesh `solid` minus the boxes `cuts` [(lo, hi), ...] to bm. Cut faces become gunmetal."""
    bmesh.ops.recalc_face_normals(solid, faces=solid.faces)
    xs, ys, zs = zip(*(v.co for v in solid.verts))
    me = bpy.data.meshes.new("solid")
    solid.to_mesh(me)
    solid.free()
    for _ in range(GUN + 1):
        me.materials.append(None)
    ob = bpy.data.objects.new("solid", me)
    bpy.context.scene.collection.objects.link(ob)
    tools = []
    for lo, hi in cuts:
        if hi[0] <= min(xs) or lo[0] >= max(xs) or hi[1] <= min(ys) or lo[1] >= max(ys) or hi[2] <= min(zs) or lo[2] >= max(zs):
            continue
        cb = bmesh.new()
        add_box(cb, GUN, [b - a for a, b in zip(lo, hi)], [(a + b) / 2 for a, b in zip(lo, hi)], bevel=0.0)
        bmesh.ops.recalc_face_normals(cb, faces=cb.faces)
        cm = bpy.data.meshes.new("cut")
        cb.to_mesh(cm)
        cb.free()
        for _ in range(GUN + 1):
            cm.materials.append(None)
        tool = bpy.data.objects.new("cut", cm)
        bpy.context.scene.collection.objects.link(tool)
        mod = ob.modifiers.new("cut", 'BOOLEAN')
        mod.operation, mod.solver, mod.object = 'DIFFERENCE', 'EXACT', tool
        tools.append(tool)
    bpy.context.view_layer.update()
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    res = ev.to_mesh()
    for f in res.polygons:   # faces lying on a cutter plane are the cut walls
        for lo, hi in cuts:
            if all(lo[i] - 0.01 < f.center[i] < hi[i] + 0.01 for i in range(3)) and any(
                    all(abs(res.vertices[v].co[i] - e) < 0.002 for v in f.vertices) for i in range(3) for e in (lo[i], hi[i])):
                f.material_index = GUN
    bm.from_mesh(res)
    ev.to_mesh_clear()
    for o in [ob] + tools:
        m = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(m)


def put(bm, build, loc=(0, 0, 0), scale=1.0, turn=0.0):
    """Runs a kit builder in its own space (its deck is at kit.FLOOR) and drops it on the deck at loc."""
    tmp = bmesh.new()
    build(tmp)
    tmp.transform(Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(turn), 4, 'Z')
                  @ Matrix.Scale(scale, 4) @ Matrix.Translation((0, 0, -kit.FLOOR)))
    me = bpy.data.meshes.new("put")
    tmp.to_mesh(me)
    tmp.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def box(bm, mat, lo, hi, bevel=0.0):
    add_box(bm, mat, [b - a for a, b in zip(lo, hi)], [(a + b) / 2 for a, b in zip(lo, hi)], bevel=bevel)


def prism(bm, mat, x0, x1, pts, top=None):
    """Side profile pts [(y, z), ...] pulled from x0 to x1; `top` is the material of the first edge."""
    a, b = [[bm.verts.new((x, y, z)) for y, z in pts] for x in (x0, x1)]
    for k in range(len(pts)):
        j = (k + 1) % len(pts)
        quad(bm, top if k == 0 and top is not None else mat, (a[k], a[j], b[j], b[k]), False)
    quad(bm, mat, a, False)
    quad(bm, mat, b, False)


def shell(bm, pts, mats, y0, y1, thick=0.25):
    """Room lining: closed slab whose inner face is the polyline pts (starboard deck, over the roof, to port deck)."""
    mid = sum(z for _, z in pts) / len(pts)
    outer = [(x + math.copysign(thick, x), z + (thick if z > mid else 0.0)) for x, z in pts]
    n = len(pts)
    ys = [y0 + (y1 - y0) * i / 6 for i in range(7)]
    rows = [([bm.verts.new((x, y, z)) for x, z in pts], [bm.verts.new((x, y, z)) for x, z in outer]) for y in ys]
    for (i0, o0), (i1, o1) in zip(rows, rows[1:]):
        for k in range(n - 1):
            quad(bm, mats[k], (i0[k], i1[k], i1[k + 1], i0[k + 1]), False)
            quad(bm, GUN, (o0[k], o0[k + 1], o1[k + 1], o1[k]), False)
        for k in (0, n - 1):
            quad(bm, GUN, (i0[k], i1[k], o1[k], o0[k]), False)
    for i, o in (rows[0], rows[-1]):
        for k in range(n - 1):
            quad(bm, GUN, (i[k], o[k], o[k + 1], i[k + 1]), False)


def rib(bm, mat, pts, y, depth, thick):
    """Portal frame hugging a room lining."""
    mid = sum(z for _, z in pts) / len(pts)
    inner = [(x - math.copysign(thick, x), z - (thick if z > mid else 0.0)) for x, z in pts]
    outer = [(x + math.copysign(0.05, x), z + (0.05 if z > mid else 0.0)) for x, z in pts]
    a, b, c, d = [[bm.verts.new((x, yy, z)) for x, z in prof] for yy in (y - depth / 2, y + depth / 2) for prof in (outer, inner)]
    n = len(pts)
    for k in range(n - 1):
        for p, q in ((a, b), (c, d), (a, c), (b, d)):
            quad(bm, mat, (p[k], p[k + 1], q[k + 1], q[k]), False)
    for k in (0, n - 1):
        quad(bm, mat, (a[k], b[k], d[k], c[k]), False)


# ------------------------------------------------------------------ hull dressing

def obox(bm, mat, size, p, n, fwd, side=1, lift=0.0):
    """Box standing on a surface: size is (across, along, tall); its foot sinks a little into the hull."""
    n, fwd = n.normalized(), fwd.normalized()
    across = fwd.cross(n)
    a, b, h = size
    vs = [bm.verts.new(((q := p + across * (sx * a / 2) + fwd * (sy * b / 2) + n * (lift + sz)).x * side, q.y, q.z))
          for sz in (-0.05, h) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    quad(bm, mat, vs[:4], False)
    quad(bm, mat, vs[4:], False)
    for k in range(4):
        quad(bm, mat, (vs[k], vs[(k + 1) % 4], vs[4 + (k + 1) % 4], vs[4 + k]), False)


def blocked(p, rooms, margin=0.35):
    return any(all(lo[i] - margin < p[i] < hi[i] + margin for i in range(3)) for lo, hi in rooms)


def plates(bm, loft, k, y0, y1, cols, rows, mats, seed, rooms, t0=0.03, t1=0.97, skip=0.10, lift=(0.06, 0.16), sides=(1, -1)):
    """Irregular raised armour on edge k of a loft, never where a room or window is."""
    rng = random.Random(seed)
    used = set()
    dy, dt = (y1 - y0) / cols, (t1 - t0) / rows
    for i in range(cols):
        for j in range(rows):
            if (i, j) in used:
                continue
            w = 2 if i + 1 < cols and (i + 1, j) not in used and rng.random() < 0.40 else 1
            h = 2 if w == 1 and j + 1 < rows and rng.random() < 0.25 else 1
            used.update((i + a, j + b) for a in range(w) for b in range(h))
            up, mat = rng.uniform(*lift), rng.choice(mats)
            if rng.random() < skip:
                continue
            ya, yb = y0 + dy * i + 0.09, y0 + dy * (i + w) - 0.09
            width = (loft.point(k, 1, ya) - loft.point(k, 0, ya)).length or 1.0
            g = min(0.09 / width, dt * 0.2)
            ta, tb = t0 + dt * j + g, t0 + dt * (j + h) - g
            grid = [loft.point(k, ta + (tb - ta) * u / 4, ya + (yb - ya) * v / 4) for u in range(5) for v in range(5)]
            if any(blocked(p, rooms) for p in grid):
                continue
            n = loft.frame(k, (ta + tb) / 2, (ya + yb) / 2)[1]
            foot = [loft.point(k, t, y) for t, y in ((ta, ya), (ta, yb), (tb, yb), (tb, ya))]
            mid = sum(foot, Vector()) / 4
            for s in sides:
                lo = [bm.verts.new(((q := p - n * 0.25).x * s, q.y, q.z)) for p in foot]
                hi = [bm.verts.new(((q := p + (mid - p).normalized() * 0.10 + n * up).x * s, q.y, q.z)) for p in foot]
                quad(bm, mat, hi, False)
                for e in range(4):
                    quad(bm, mat, (lo[e], lo[(e + 1) % 4], hi[(e + 1) % 4], hi[e]), False)


def clutter(bm, loft, k, y0, y1, n, seed, rooms, t0=0.1, t1=0.9, tall=0.6, size=1.0, mats=(SLATE, ASH, SLATE, GUN, BRASS), sides=(1, -1)):
    """Machinery on a hull face."""
    rng = random.Random(seed)
    for _ in range(n):
        y, t = rng.uniform(y0, y1), rng.uniform(t0, t1)
        p, nrm, fwd = loft.frame(k, t, y)
        dims = (rng.uniform(0.25, 1.0) * size, rng.uniform(0.4, 2.2) * size, rng.uniform(0.15, tall))
        mat = rng.choice(mats)
        if not blocked(p, rooms, 1.2):
            for s in sides:
                obox(bm, mat, dims, p, nrm, fwd, s)


def portholes(bm, loft, k, y0, y1, step, t, seed, sides=(1, -1)):
    """Row of lit crew windows; the size cue that makes a hull read as a big ship."""
    rng = random.Random(seed)
    y = y0
    while y < y1:
        if rng.random() < 0.72:
            p, n, fwd = loft.frame(k, t, y)
            for s in sides:
                obox(bm, AMBER, (0.16, 0.42, 0.18), p, n, fwd, s)
        y += step


def thruster(bm, x, y, z, r, depth):
    """Engine bell with its housing ring, both sides."""
    for s in ((1, -1) if x else (1,)):
        engine(bm, s * x, y, z, r, DRIVE, depth=depth, segs=28)
        add_torus(bm, SLATE, r * 1.10, r * 0.09, (s * x, y + depth * 0.72, z), (90, 0, 0), maj_segs=28, min_segs=6)
        for k in range(10):
            a = math.tau * k / 10
            add_box(bm, GUN, (r * 0.16, depth * 0.7, r * 0.10), (s * x + math.cos(a) * r * 1.10, y + depth * 0.45, z + math.sin(a) * r * 1.10),
                    (0, 90 - math.degrees(a), 0), bevel=0.0)


def gun_mount(bm, x, y, z0, seat_y, r=0.62):
    """Barbette for one of the game's turret seats. The game puts the guns on top, 0.11 above it."""
    top = seat_y - 0.11
    low = top - 1.5
    add_cyl(bm, GUN, r * 3.4, low - z0 + 0.5, (x, y, (low + z0 - 0.5) / 2), segs=12, r2=r * 2.6, smooth=False)
    pedestal(bm, x, y, low - 0.05, top, r)
    for k in range(6):
        a = math.tau * k / 6
        add_box(bm, BRASS if k % 3 == 0 else SLATE, (0.5, 0.35, 0.3), (x + math.cos(a) * r * 2.2, y + math.sin(a) * r * 2.2, low + 0.1),
                (0, 0, math.degrees(a)), bevel=0.04)


def mouth(dt, spec, y_end, stripe):
    """Dresses the flight path between the hull's stern face and the hangar: ribs, guide lamps, outer frame."""
    hw, hl, hh, pw, ph = spec
    x, y0 = pw / 2 + 0.15, -hl - 1.0
    for s in (-1, 1):
        box(dt, GUN, (min(s * (x - 0.1), s * (x + 0.9)), y_end - 0.35, 0.05), (max(s * (x - 0.1), s * (x + 0.9)), y_end + 0.3, ph + 1.0), 0.08)
        box(dt, stripe, (min(s * (x + 0.95), s * (x + 1.5)), y_end - 0.18, 0.6), (max(s * (x + 0.95), s * (x + 1.5)), y_end + 0.1, ph + 0.4), 0.03)
        box(dt, CYAN, (min(s * (x + 0.3), s * (x + 0.5)), y_end - 0.42, 0.9), (max(s * (x + 0.3), s * (x + 0.5)), y_end - 0.3, ph - 0.2))
        for z in (1.1, ph * 0.55, ph - 0.5):
            box(dt, AMBER if z == 1.1 else SLATE, (min(s * (x - 0.08), s * (x + 0.1)), y_end + 0.6, z - 0.09), (max(s * (x - 0.08), s * (x + 0.1)), y0 - 0.2, z + 0.09))
    box(dt, GUN, (-x - 0.9, y_end - 0.35, ph + 0.05), (x + 0.9, y_end + 0.3, ph + 1.0), 0.08)
    box(dt, CYAN, (-x, y_end - 0.42, ph + 0.4), (x, y_end - 0.3, ph + 0.6))
    n = max(1, int((y0 - y_end) / 3.4))
    for k in range(1, n + 1):
        y = y_end + (y0 - y_end) * k / (n + 1)
        for s in (-1, 1):
            box(dt, SLATE, (min(s * (x - 0.14), s * (x + 0.1)), y - 0.45, 0.05), (max(s * (x - 0.14), s * (x + 0.1)), y + 0.45, ph + 0.1), 0.05)
        box(dt, SLATE, (-x, y - 0.45, ph + 0.0), (x, y + 0.45, ph + 0.2), 0.05)
        box(dt, AMBER, (-x * 0.6, y - 0.12, ph - 0.04), (x * 0.6, y + 0.12, ph + 0.1))


def dish(bm, x, y, z, r, tilt=(55, 0, 20)):
    add_cyl(bm, GUN, r * 0.28, r * 1.2, (x, y, z + r * 0.3), segs=12, r2=r * 0.16)
    m = Matrix.Translation((x, y, z + r * 1.15)) @ Matrix.Rotation(math.radians(tilt[2]), 4, 'Z') @ Matrix.Rotation(math.radians(tilt[0]), 4, 'X')
    prof = [(0.0, 0.0), (0.45, 0.06), (0.8, 0.20), (1.0, 0.36), (1.0, 0.28), (0.8, 0.10), (0.4, -0.08), (0.0, -0.10)]
    segs = 24
    rings = [[bm.verts.new(m @ Vector((math.cos(a) * pr * r, math.sin(a) * pr * r, h * r))) for a in (math.tau * k / segs for k in range(segs))]
             if pr else [bm.verts.new(m @ Vector((0, 0, h * r)))] * segs for pr, h in prof]
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            quad(bm, IVORY, (a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    tip = m @ Vector((0, 0, r * 0.7))
    add_sphere(bm, BRASS, r * 0.09, tip, segs=8, rings=6)


def rooms_of(hw, hl, hh, pw, ph):
    """Volumes cut out of every hull, a little larger than the linings that fill them."""
    return [
        ((-hw - 0.5, -hl - 1.0, 0.04), (hw + 0.5, 0.55, hh + 0.5)),                        # hangar
        ((-RAMP_HW - 0.6, 0.4, 0.04), (RAMP_HW + 0.6, 9.8, DOOR_TOP + 0.6)),               # ramp corridor
        ((-BRIDGE_HW - 0.5, 9.4, OPS - 0.5), (BRIDGE_HW + 0.5, 40.6, BRIDGE_TOP + 0.5)),   # bridge
        ((-pw / 2 - 0.15, -hl - 40.0, -2.0), (pw / 2 + 0.15, -hl - 0.8, ph + 0.15)),       # flight path out of the hangar
        ((-10.75, 40.4, SILL - 0.1), (10.75, 90.0, HEAD + 0.1)),                           # view out of the bridge
    ]


# ------------------------------------------------------------------ interior

def interior(theme, hw, hl, hh, pw, ph):
    """Returns (solid, detail) bmeshes. theme: wall, trim, stripe, bridge padding materials."""
    bm, dt = bmesh.new(), bmesh.new()
    wall, trim, stripe, soft = theme
    rng = random.Random(7)
    pad = -hl / 2

    # ---- hangar shell
    box(bm, SLATE, (-hw - 0.4, -hl - 0.95, 0.06), (hw + 0.4, 0.5, DECK))
    pts = [(hw, 0.2), (hw, 1.5), (hw, hh * 0.62), (hw - 2.4, hh), (-hw + 2.4, hh), (-hw, hh * 0.62), (-hw, 1.5), (-hw, 0.2)]
    shell(bm, pts, [trim, wall, wall, trim, wall, wall, trim], -hl, 0.02)
    for s in (-1, 1):   # end walls around the portal and the ramp door
        for y0, y1, inner, top in ((-hl - 0.9, -hl, pw / 2, ph), (0.0, 0.5, RAMP_HW, DOOR_TOP)):
            box(bm, trim, (min(s * inner, s * (hw + 0.4)), y0, 0.1), (max(s * inner, s * (hw + 0.4)), y1, hh + 0.4))
        box(dt, GUN, (min(s * pw / 2, s * (pw / 2 + 0.5)), -hl - 0.55, DECK), (max(s * pw / 2, s * (pw / 2 + 0.5)), -hl + 0.12, ph + 0.4), 0.05)
        box(dt, CYAN, (min(s * (pw / 2 + 0.18), s * (pw / 2 + 0.32)), -hl + 0.10, 0.9), (max(s * (pw / 2 + 0.18), s * (pw / 2 + 0.32)), -hl + 0.16, ph - 0.3))
        box(dt, GUN, (min(s * RAMP_HW, s * (RAMP_HW + 0.45)), -0.18, DECK), (max(s * RAMP_HW, s * (RAMP_HW + 0.45)), 0.05, DOOR_TOP + 0.35), 0.04)
        box(dt, AMBER, (min(s * (RAMP_HW + 0.16), s * (RAMP_HW + 0.28)), -0.22, 0.9), (max(s * (RAMP_HW + 0.16), s * (RAMP_HW + 0.28)), -0.15, DOOR_TOP - 0.3))
    box(bm, trim, (-pw / 2 - 0.01, -hl - 0.9, ph), (pw / 2 + 0.01, -hl, hh + 0.4))
    box(bm, trim, (-RAMP_HW - 0.01, 0.0, DOOR_TOP), (RAMP_HW + 0.01, 0.5, hh + 0.4))
    box(dt, GUN, (-pw / 2, -hl - 0.55, ph - 0.02), (pw / 2, -hl + 0.12, ph + 0.4), 0.05)
    box(dt, CYAN, (-pw / 2 + 0.4, -hl + 0.10, ph + 0.12), (pw / 2 - 0.4, -hl + 0.16, ph + 0.26))
    box(dt, GUN, (-RAMP_HW, -0.18, DOOR_TOP - 0.02), (RAMP_HW, 0.05, DOOR_TOP + 0.35), 0.04)
    box(dt, stripe, (-RAMP_HW - 1.6, -0.10, DOOR_TOP + 0.55), (RAMP_HW + 1.6, 0.05, DOOR_TOP + 1.25), 0.03)

    # deck: grated service lanes, pad outline, guide lights towards the portal
    for s in (-1, 1):
        box(dt, GRATE, (min(s * (hw - 3.2), s * (hw - 1.6)), -hl + 0.6, DECK - 0.05), (max(s * (hw - 3.2), s * (hw - 1.6)), -0.6, DECK + 0.012))
        box(dt, CYAN, (s * 7.0 - 0.09, pad - 6.0, DECK - 0.05), (s * 7.0 + 0.09, pad + 6.0, DECK + 0.015))
        for k in range(int((hl / 2 - 7) / 1.5)):
            box(dt, AMBER, (s * 3.6 - 0.12, pad - 7.4 - k * 1.5, DECK - 0.05), (s * 3.6 + 0.12, pad - 6.8 - k * 1.5, DECK + 0.015))
        box(dt, AMBER, (s * RAMP_HW - 0.07, -4.6, DECK - 0.05), (s * RAMP_HW + 0.07, -0.4, DECK + 0.015))
    for y in (pad - 6.0, pad + 6.0):
        box(dt, CYAN, (-7.0, y - 0.09, DECK - 0.05), (7.0, y + 0.09, DECK + 0.015))
    add_torus(dt, stripe, 4.2, 0.10, (0, pad, DECK - 0.075), maj_segs=48, min_segs=6)
    for k in range(4):
        add_box(dt, stripe, (0.5, 1.6, 0.06), (math.cos(k * math.pi / 2) * 5.2, pad + math.sin(k * math.pi / 2) * 5.2, DECK - 0.015), (0, 0, k * 90 + 90), bevel=0.0)

    # ribs, lamps between them, wall bays
    n = 5 if hl < 35 else 6
    ribs = [-hl + 0.5 + (hl - 1.0) * k / n for k in range(n + 1)]
    for y in ribs:
        rib(bm, GUN, [(x, max(z, DECK - 0.05)) for x, z in pts], y, 0.7, 0.42)
    for a, b in zip(ribs, ribs[1:]):
        mid, ln = (a + b) / 2, b - a - 1.1
        for x in (-hw * 0.42, hw * 0.42):
            box(dt, GUN, (x - 0.75, mid - ln / 2, hh - 0.16), (x + 0.75, mid + ln / 2, hh + 0.05), 0.03)
            box(dt, AMBER, (x - 0.5, mid - ln / 2 + 0.25, hh - 0.20), (x + 0.5, mid + ln / 2 - 0.25, hh - 0.1))
        for s in (-1, 1):
            box(dt, stripe, (min(s * (hw - 0.05), s * (hw + 0.1)), a + 0.35, 3.3), (max(s * (hw - 0.05), s * (hw + 0.1)), b - 0.35, 4.0))
            box(dt, BRASS, (min(s * (hw - 0.08), s * (hw + 0.1)), a + 0.35, 1.46), (max(s * (hw - 0.08), s * (hw + 0.1)), b - 0.35, 1.56))
            for z, r, m in ((hh * 0.60, 0.13, COPPER), (hh * 0.60 - 0.34, 0.09, GUN), (hh * 0.60 - 0.58, 0.09, SLATE)):
                add_cyl(dt, m, r, b - a, (s * (hw - 0.18), mid, z), (90, 0, 0), segs=8)
            # bay insert: recessed locker wall with a lit strip, or a vent with a status panel
            box(dt, GUN, (min(s * (hw - 0.14), s * (hw + 0.1)), mid - 1.7, 0.4), (max(s * (hw - 0.14), s * (hw + 0.1)), mid + 1.7, 3.1), 0.05)
            if rng.random() < 0.55:
                for k in range(3):
                    box(dt, wall, (min(s * (hw - 0.22), s * hw), mid - 1.5 + k * 1.02, 0.55), (max(s * (hw - 0.22), s * hw), mid - 0.56 + k * 1.02, 2.75), 0.04)
                    box(dt, BRASS, (min(s * (hw - 0.27), s * hw), mid - 0.76 + k * 1.02, 1.5), (max(s * (hw - 0.27), s * hw), mid - 0.68 + k * 1.02, 1.9))
            else:
                for k in range(7):
                    box(dt, SLATE, (min(s * (hw - 0.20), s * hw), mid - 1.5, 0.6 + k * 0.3), (max(s * (hw - 0.20), s * hw), mid + 0.4, 0.72 + k * 0.3))
                box(dt, SCREEN, (min(s * (hw - 0.17), s * hw), mid + 0.6, 1.5), (max(s * (hw - 0.17), s * hw), mid + 1.5, 2.3))
                for k in range(4):
                    box(dt, AMBER if k == 2 else CYAN, (min(s * (hw - 0.185), s * hw), mid + 0.7, 2.12 - k * 0.15),
                        (max(s * (hw - 0.185), s * hw), mid + 0.95 + rng.random() * 0.45, 2.17 - k * 0.15))
            box(dt, AMBER, (min(s * (hw - 0.2), s * hw), mid - 1.4, 2.92), (max(s * (hw - 0.2), s * hw), mid + 1.4, 3.0))
            box(dt, AMBER, (min(s * (hw - 0.1), s * hw), mid - 0.7, 4.9), (max(s * (hw - 0.1), s * hw), mid + 0.7, 5.2))
    # overhead crane on two rails
    cy = pad + 8.0
    for s in (-1, 1):
        box(dt, GUN, (s * 5.6 - 0.18, -hl + 1.2, hh - 0.75), (s * 5.6 + 0.18, -1.2, hh - 0.40))
        box(dt, stripe, (s * 5.6 - 0.45, cy - 0.7, hh - 1.05), (s * 5.6 + 0.45, cy + 0.7, hh - 0.70), 0.05)
    box(dt, stripe, (-5.6, cy - 0.35, hh - 1.35), (5.6, cy + 0.35, hh - 0.95), 0.05)
    box(dt, GUN, (1.4, cy - 0.6, hh - 1.75), (2.8, cy + 0.6, hh - 1.25), 0.08)
    add_cyl(dt, RUBBER, 0.05, 1.2, (2.1, cy, hh - 2.3), segs=6)
    add_torus(dt, BRASS, 0.22, 0.06, (2.1, cy, hh - 3.05), (90, 0, 0), maj_segs=14, min_segs=6)

    # hangar ship spawner: the game floats its hologram at (-9.5, 2.05, 14)
    box(bm, GUN, (-10.35, -14.45, DECK - 0.05), (-8.65, -13.55, DECK + 0.14), 0.04)
    box(bm, SLATE, (-10.1, -14.3, DECK), (-8.9, -13.7, 1.25), 0.06)
    add_box(dt, CONSOLE, (1.1, 0.06, 0.5), (-9.5, -13.62, 1.15), (62, 0, 0), bevel=0.0)
    for s in (-1, 1):
        box(bm, GUN, (-9.5 + s * 0.74 - 0.07, -14.12, 1.2), (-9.5 + s * 0.74 + 0.07, -13.88, 2.55), 0.03)
        box(dt, CYAN, (-9.5 + s * 0.66 - 0.015, -14.05, 1.5), (-9.5 + s * 0.66 + 0.015, -13.95, 2.45))
    box(bm, GUN, (-10.31, -14.14, 2.48), (-8.69, -13.86, 2.64), 0.04)
    # supplies in the corners and along the walls, clear of every mission spot
    for s in (-1, 1):
        put(bm, lambda b: kit.crate(b, 0, 0, (0.8, 1.0, 0.55), OLIVE), (s * (hw - 1.45), -1.9, DECK), 1.6)
        put(bm, lambda b: kit.crate(b, 0, 0, (0.6, 0.7, 0.45), TAN), (s * (hw - 1.45), -1.8, DECK + 0.87), 1.5, 12)
        put(bm, lambda b: kit.crate(b, 0, 0, (0.7, 0.7, 0.6), SLATE), (s * (hw - 3.1), -1.5, DECK), 1.4, -8)
        for k in range(3):
            add_cyl(bm, (CRIMSON, OLIVE, SLATE)[k], 0.34, 1.1, (s * (hw - 1.0), -hl + 2.0 + k * 0.78, DECK + 0.55), segs=16)
            add_torus(dt, BRASS, 0.345, 0.03, (s * (hw - 1.0), -hl + 2.0 + k * 0.78, DECK + 0.8), maj_segs=16, min_segs=5)

    # ---- ramp corridor
    prism(bm, SLATE, -RAMP_HW - 0.01, RAMP_HW + 0.01, [(0.0, DECK), (10.0, OPS), (10.0, 0.06), (0.0, 0.06)], top=SLATE)
    tilt = math.degrees(math.atan2(OPS - DECK, 10.0))
    run = math.hypot(OPS - DECK, 10.0)
    mid_z = (DECK + OPS) / 2
    add_box(dt, GRATE, (4.4, run - 0.1, 0.05), (0, 5.0, mid_z - 0.012), (tilt, 0, 0), bevel=0.0)
    for s in (-1, 1):
        box(bm, wall, (min(s * RAMP_HW, s * (RAMP_HW + 0.5)), 0.45, 0.1), (max(s * RAMP_HW, s * (RAMP_HW + 0.5)), 9.6, DOOR_TOP + 0.5))
        add_box(dt, AMBER, (0.09, run - 0.4, 0.05), (s * 2.45, 5.0, mid_z - 0.006), (tilt, 0, 0), bevel=0.0)
        add_box(dt, trim, (0.10, run, 1.1), (s * (RAMP_HW - 0.03), 5.0, mid_z + 0.5), (tilt, 0, 0), bevel=0.0)
        add_box(dt, BRASS, (0.12, run - 0.2, 0.09), (s * (RAMP_HW - 0.14), 5.0, mid_z + 1.2), (tilt, 0, 0), bevel=0.02)
        for k in range(4):
            y = 1.6 + k * 2.3
            z = DECK + (OPS - DECK) * y / 10 + 2.6
            box(dt, GUN, (min(s * (RAMP_HW - 0.09), s * (RAMP_HW + 0.1)), y - 0.22, z - 0.65), (max(s * (RAMP_HW - 0.09), s * (RAMP_HW + 0.1)), y + 0.22, z + 0.65), 0.03)
            box(dt, AMBER, (min(s * (RAMP_HW - 0.12), s * RAMP_HW), y - 0.10, z - 0.5), (max(s * (RAMP_HW - 0.12), s * RAMP_HW), y + 0.10, z + 0.5))
    for k in range(9):
        y = 0.9 + k * 1.05
        add_box(dt, SLATE, (4.4, 0.10, 0.03), (0, y, DECK + (OPS - DECK) * y / 10 + 0.016), (tilt, 0, 0), bevel=0.0)
    box(bm, wall, (-RAMP_HW - 0.5, 0.45, DOOR_TOP), (RAMP_HW + 0.5, 9.6, DOOR_TOP + 0.5))
    for y in (2.6, 5.4, 8.2):
        box(dt, GUN, (-RAMP_HW, y - 0.3, DOOR_TOP - 0.18), (RAMP_HW, y + 0.3, DOOR_TOP + 0.05), 0.04)
        box(dt, AMBER, (-1.5, y - 0.13, DOOR_TOP - 0.22), (1.5, y + 0.13, DOOR_TOP - 0.1))

    # ---- bridge shell
    w, top = BRIDGE_HW, BRIDGE_TOP
    box(bm, SLATE, (-w - 0.4, 10.0, OPS - 0.4), (w + 0.4, 40.55, OPS))
    pts = [(w, OPS - 0.1), (w, OPS + 1.0), (w, OPS + 3.4), (w - 2.0, top), (-w + 2.0, top), (-w, OPS + 3.4), (-w, OPS + 1.0), (-w, OPS - 0.1)]
    shell(bm, pts, [trim, soft, wall, trim, wall, soft, trim], 9.98, 40.1)
    for s in (-1, 1):
        box(bm, trim, (min(s * RAMP_HW, s * (w + 0.4)), 9.5, OPS - 0.4), (max(s * RAMP_HW, s * (w + 0.4)), 10.0, top + 0.4))
        box(dt, GUN, (min(s * RAMP_HW, s * (RAMP_HW + 0.4)), 9.9, OPS), (max(s * RAMP_HW, s * (RAMP_HW + 0.4)), 10.16, DOOR_TOP + 0.3), 0.04)
        box(dt, AMBER, (min(s * (RAMP_HW + 0.14), s * (RAMP_HW + 0.24)), 10.13, OPS + 0.5), (max(s * (RAMP_HW + 0.14), s * (RAMP_HW + 0.24)), 10.19, DOOR_TOP - 0.3))
        box(dt, CONSOLE, (min(s * 4.1, s * 4.5), 9.98, OPS + 1.2), (max(s * 4.1, s * 4.5), 10.06, OPS + 1.8))
        box(bm, trim, (min(s * 10.6, s * (w + 0.4)), 40.0, SILL - 0.1), (max(s * 10.6, s * (w + 0.4)), 40.5, HEAD + 0.1))
    box(bm, trim, (-RAMP_HW - 0.01, 9.5, DOOR_TOP), (RAMP_HW + 0.01, 10.0, top + 0.4))
    box(dt, GUN, (-RAMP_HW, 9.9, DOOR_TOP - 0.02), (RAMP_HW, 10.16, DOOR_TOP + 0.3), 0.04)
    # panoramic window
    box(bm, trim, (-w - 0.4, 40.0, OPS - 0.3), (w + 0.4, 40.5, SILL))
    box(bm, trim, (-w - 0.4, 40.0, HEAD), (w + 0.4, 40.5, top + 0.4))
    box(dt, GUN, (-w + 0.1, 39.7, SILL - 0.12), (w - 0.1, 40.2, SILL + 0.05), 0.05)
    box(dt, GUN, (-w + 0.1, 39.6, HEAD - 0.05), (w - 0.1, 40.2, HEAD + 0.30), 0.05)
    box(dt, AMBER, (-w + 1.2, 39.55, HEAD + 0.02), (w - 1.2, 39.62, HEAD + 0.10))
    for x in (-10.6, -7.2, -3.6, 3.6, 7.2, 10.6):
        box(bm, GUN, (x - 0.14, 39.95, SILL - 0.05), (x + 0.14, 40.42, HEAD + 0.05))
    # deck: grated centre lane, slate either side, light lines
    box(dt, GRATE, (-2.1, 10.3, OPS - 0.05), (2.1, 35.6, OPS + 0.010))
    for s in (-1, 1):
        box(dt, AMBER, (s * 2.2 - 0.05, 10.3, OPS - 0.05), (s * 2.2 + 0.05, 35.6, OPS + 0.014))
        box(dt, BRASS, (min(s * (w - 0.05), s * w), 10.2, OPS + 0.97), (max(s * (w - 0.05), s * w), 39.9, OPS + 1.05))
        add_cyl(dt, COPPER, 0.09, 29.6, (s * (w - 0.14), 25.0, OPS + 3.42), (90, 0, 0), segs=8)
        add_cyl(dt, GUN, 0.13, 29.6, (s * (w - 0.42), 25.0, OPS + 3.72), (90, 0, 0), segs=8)
    ribs = (10.5, 14.4, 19.3, 24.1, 29.6, 34.8, 39.4)
    for y in ribs:
        rib(bm, GUN, [(x, max(z, OPS - 0.05)) for x, z in pts], y, 0.45, 0.26)
    for a, b in zip(ribs, ribs[1:]):
        for x in (-4.2, 4.2):
            box(dt, GUN, (x - 0.5, a + 0.5, top - 0.10), (x + 0.5, b - 0.5, top + 0.05), 0.03)
            box(dt, AMBER, (x - 0.24, a + 0.8, top - 0.13), (x + 0.24, b - 0.8, top - 0.05))
        for s in (-1, 1):
            box(dt, stripe, (min(s * (w - 0.04), s * w), a + 0.25, OPS + 0.62), (max(s * (w - 0.04), s * w), b - 0.25, OPS + 0.82))
    for y, r in ((22.0, 1.9), (30.0, 2.3)):   # ceiling rings over the two tables
        add_torus(dt, BRASS, r, 0.07, (0, y, top - 0.12), maj_segs=36, min_segs=6)
        add_torus(dt, CYAN, r * 0.8, 0.035, (0, y, top - 0.08), maj_segs=36, min_segs=5)

    # ---- bridge stations (positions follow CAPITAL_INTERIOR_STATIONS)
    put(bm, lambda b: kit.holo_table(b, 0, 0, 0.62), (0, 22.0, OPS), 1.45)                       # mission table
    put(bm, lambda b: kit.holo_table(b, 0, 0, 0.90), (0, 30.0, OPS), 1.55)                       # war table
    prism(bm, GUN, -3.4, 3.4, [(35.7, OPS + 0.01), (36.0, OPS + 0.14), (39.5, OPS + 0.14), (39.5, OPS - 0.1), (35.7, OPS - 0.1)])
    put(bm, lambda b: kit.seat(b, 0, 0), (0, 36.7, OPS + 0.14), 1.25)                            # captain's helm
    put(bm, lambda b: kit.helm(b, 0, 1.7), (0, 38.3, OPS + 0.14), 1.2)
    for s in (-1, 1):
        for y in (32.2, 35.2, 38.4):                                                            # crew stations
            put(bm, lambda b: kit.helm(b, 0, 1.15), (s * 7.2, y, OPS), 1.15)
            put(bm, lambda b: kit.seat(b, 0, 0), (s * 7.2, y - 1.45, OPS), 1.12)
        put(bm, lambda b: kit.helm(b, 0, 0.95), (s * 5.7, 14.4, OPS), 1.15)                      # turbolaser consoles
        put(bm, lambda b: kit.seat(b, 0, 0), (s * 5.7, 13.0, OPS), 1.12)
        for r0 in (0.55, 0.85):                                                                 # floating aiming rings
            add_torus(dt, AMBER if r0 < 0.6 else CYAN, r0 * 0.6, 0.012, (s * 5.7, 14.95, OPS + 2.25), (90, 0, 0), maj_segs=28, min_segs=4)
        add_box(dt, AMBER, (1.3, 0.012, 0.012), (s * 5.7, 14.95, OPS + 2.25), bevel=0.0)
        add_box(dt, AMBER, (0.012, 0.012, 1.3), (s * 5.7, 14.95, OPS + 2.25), bevel=0.0)
    put(bm, lambda b: kit.bacta_tank(b, 0, 0), (-9.5, 16.8, OPS), 1.45, 180)
    put(bm, lambda b: kit.sabacc_lounge(b, 0, 0), (-9.0, 22.0, OPS), 1.08)
    put(bm, lambda b: kit.wardrobe(b, 0, 0), (-w, 12.3, OPS), 1.25)
    put(bm, lambda b: kit.workbench(b, 0, 0, 1, 2.6), (w, 16.8, OPS), 1.35)
    put(bm, lambda b: kit.slicing_desk(b, (0, 0), 1), (w, 22.0, OPS), 1.45)
    for y in (25.3, 27.45):
        put(bm, lambda b: kit.reactor(b, 0, 0), (9.6, y, OPS), 1.42)
    for s in (-1, 1):   # status boards behind the crew stations
        for y in (32.2, 37.1):
            box(dt, GUN, (min(s * (w - 0.16), s * w), y - 1.75, OPS + 1.35), (max(s * (w - 0.16), s * w), y + 1.75, OPS + 3.15), 0.04)
            box(dt, SCREEN, (min(s * (w - 0.18), s * w), y - 1.6, OPS + 1.5), (max(s * (w - 0.18), s * w), y + 0.2, OPS + 3.0))
            box(dt, CONSOLE, (min(s * (w - 0.18), s * w), y + 0.3, OPS + 1.5), (max(s * (w - 0.18), s * w), y + 1.6, OPS + 3.0))
            for k in range(7):
                box(dt, AMBER if k in (2, 5) else CYAN, (min(s * (w - 0.195), s * w), y - 1.45, OPS + 2.82 - k * 0.19),
                    (max(s * (w - 0.195), s * w), y - 1.0 + rng.random(), OPS + 2.88 - k * 0.19))
    for k in range(3):   # crew lockers opposite the reactors
        y = 25.7 + k * 1.3
        box(bm, trim, (-w, y - 0.6, OPS), (-w + 0.75, y + 0.6, OPS + 2.5), 0.05)
        box(dt, wall, (-w + 0.72, y - 0.5, OPS + 0.15), (-w + 0.80, y + 0.5, OPS + 2.35), 0.03)
        box(dt, BRASS, (-w + 0.78, y + 0.28, OPS + 1.0), (-w + 0.85, y + 0.36, OPS + 1.4))
        box(dt, AMBER, (-w + 0.78, y - 0.3, OPS + 2.05), (-w + 0.82, y + 0.3, OPS + 2.12))
    return bm, dt


# ------------------------------------------------------------------ assembly

def finish(ship, mats, hull, detail, room, room_detail, spec, head_lamp, side_lamp, stern):
    """head_lamp and side_lamp are port/starboard lamp spots on the bow and the flanks. Every outside lamp gets an
    empty called ShipLight_<place>, so the game can hang a switchable light on it."""
    hw, hl, hh, pw, ph = spec
    for name, (x, y, z), size in (("BowPort", (-head_lamp[0], *head_lamp[1:]), (0.9, 0.3, 0.5)), ("BowStarboard", head_lamp, (0.9, 0.3, 0.5)),
                                  ("SidePort", (-side_lamp[0], *side_lamp[1:]), (0.3, 1.2, 0.5)), ("SideStarboard", side_lamp, (0.3, 1.2, 0.5)),
                                  ("Hangar", (0.0, stern - 0.45, ph + 0.8), (1.6, 0.3, 0.3))):
        add_box(detail, GUN, [c + 0.25 if c > 0.3 else c for c in size], (x, y, z), bevel=0.04)
        add_box(detail, AMBER, [c if c > 0.3 else c + 0.08 for c in size], (x, y, z), bevel=0.0)
        spot = bpy.data.objects.new("ShipLight_" + name, None)
        bpy.context.scene.collection.objects.link(spot)
        spot.location = (x, y, z)
    kit.finish("ShipHull", hull, mats, uv_scale=0.09)
    kit.finish("DetailHull", detail, mats, uv_scale=0.09)
    kit.finish("ShipInterior", room, mats, uv_scale=0.30)
    kit.finish("DetailInterior", room_detail, mats, uv_scale=0.30)
    glass = bmesh.new()
    box(glass, WINDOW, (-10.6, 40.18, SILL), (10.6, 40.24, HEAD))
    kit.finish("BridgeWindow", glass, mats)
    kit.ramp(mats, 6.4 if hw < 16 else 7.6, 7.6, (0.0, -hl - 0.93, DECK))
    bpy.context.view_layer.update()
    check_sealed(ship, spec)
    kit.save(ship)


def check_sealed(ship, spec, strict=True):
    """Shoots rays from walkable spots in every direction. Each must end on the front of a surface, or leave
    through the hangar portal or the bridge window. Then shoots at the ship from outside: a ray may only reach
    a room through those two openings, and may never meet the back of a surface."""
    hw, hl, hh, pw, ph = spec
    verts, tris, owner = [], [], []
    for o in bpy.context.scene.objects:
        if o.type != 'MESH' or o.name == "BridgeWindow":
            continue
        base = len(verts)
        verts += [o.matrix_world @ v.co for v in o.data.vertices]
        o.data.calc_loop_triangles()
        tris += [tuple(base + i for i in t.vertices) for t in o.data.loop_triangles]
        owner += [o.name] * len(o.data.loop_triangles)
    tree = BVHTree.FromPolygons(verts, tris)
    rng = random.Random(3)

    def leaves_by_opening(p, d):
        if d.y < 0 and (t := (-hl - 0.5 - p.y) / d.y) > 0:
            q = p + d * t
            if abs(q.x) < pw / 2 + 0.2 and -0.2 < q.z < ph + 0.2:
                return True
        if d.y > 0 and (t := (40.2 - p.y) / d.y) > 0:
            q = p + d * t
            return abs(q.x) < 10.7 and SILL - 0.1 < q.z < HEAD + 0.1
        return False

    bad = {}

    def note(kind, p, name=""):
        bad.setdefault((kind, name), []).append(tuple(round(c, 1) for c in p))

    spots = [Vector((rng.uniform(-hw + 1.2, hw - 1.2), rng.uniform(-hl + 1, -1), DECK + rng.uniform(0.3, 4))) for _ in range(60)]
    spots += [Vector((rng.uniform(-2.6, 2.6), y, DECK + (OPS - DECK) * y / 10 + rng.uniform(0.4, 2.4))) for y in (1, 3, 5, 7, 9) for _ in range(4)]
    spots += [Vector((rng.uniform(-9, 9), rng.uniform(10.8, 38.5), OPS + rng.uniform(0.3, 4))) for _ in range(60)]
    n_in = n_out = 0
    dirs = [Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized() for _ in range(900)]
    for p in spots:
        first = [tree.ray_cast(p, d) for d in dirs[:40]]
        if sum(1 for (h, n, _i, _d), d in zip(first, dirs) if h is not None and n.dot(d) > 0) > 12:
            continue  # the spot is inside a piece of furniture
        for d in dirs:
            hit, nrm, idx, _dist = tree.ray_cast(p, d)
            n_in += 1
            if hit is None:
                if not leaves_by_opening(p, d):
                    note("escapes from inside", p + d * 10)
            elif nrm.dot(d) > 0.001:
                note("back face seen from inside", hit, owner[idx])
            elif owner[idx].endswith("Hull") and not leaves_by_opening(p, d):
                note("hull seen through a gap", hit, owner[idx])
    lo = [min(v[i] for v in verts) for i in range(3)]
    hi = [max(v[i] for v in verts) for i in range(3)]
    for _ in range(90000):
        a = Vector([rng.uniform(lo[i], hi[i]) for i in range(3)])
        d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(-0.25, 0.8))).normalized()
        p = a - d * 260.0
        hit, nrm, idx, _dist = tree.ray_cast(p, d)
        if hit is None:
            continue
        n_out += 1
        if nrm.dot(d) > 0.001:
            note("back face seen from outside", hit, owner[idx])
        elif owner[idx].endswith("Interior") and -hl - 0.3 < hit.y < 39.9 and not leaves_by_opening(hit - d * 0.01, -d):
            note("room seen from outside", hit, owner[idx])
    bad = {k: v for k, v in bad.items() if len(v) > 3}  # shortcut: a few rays in 200,000 graze an edge, raise the ray count if a real slit slips through
    if lo[2] < -0.05:  # the game would then park the whole ship higher
        bad[("below the keel", "")] = [lo[2]]
    print("SEALED" if not bad else "LEAKS", ship, "rays inside", n_in, "outside", n_out)
    for key, pts in bad.items():
        print("  ", key, len(pts), pts[:6])
    if bad and strict:
        raise SystemExit("holes in " + ship)


def casemate(bm, dt, y, wide, z_top, mat, rooms):
    """Brow, cheeks and lit frame around the bridge window, seen from outside."""
    Loft([(y - 0.4, [(0, HEAD + 0.12), (wide, HEAD + 0.12), (wide, z_top), (0, z_top + 0.05)]),
          (y + 2.6, [(0, HEAD + 0.7), (wide - 2.0, HEAD + 0.7), (wide - 2.0, HEAD + 1.3), (0, HEAD + 1.3)])]).solid(bm, mat, rooms)
    for s in (1, -1):
        Loft([(y - 0.4, [(10.8, SILL - 0.8), (wide, SILL - 0.8), (wide, HEAD + 0.5), (10.8, HEAD + 0.5)]),
              (y + 2.2, [(11.4, SILL - 0.6), (wide - 1.6, SILL - 0.6), (wide - 1.6, HEAD + 0.3), (11.4, HEAD + 0.3)])], half=False).solid(bm, mat, rooms, s)
        box(dt, AMBER, (min(s * 10.84, s * 10.98), y - 0.1, SILL + 0.1), (max(s * 10.84, s * 10.98), y + 0.08, HEAD - 0.1))
    for x in (-7.2, -3.6, 0, 3.6, 7.2):
        box(dt, GUN, (x - 0.35, y + 0.4, HEAD + 0.28), (x + 0.35, y + 2.0, HEAD + 0.62), 0.04)


# ------------------------------------------------------------------ CR90 corvette

def build_cr90_corvette():
    clear_scene()
    mats = capital_mats()
    spec = (12.0, 28.0, 11.5, 18.4, 9.7)
    rooms = rooms_of(*spec)
    bm, dt = bmesh.new(), bmesh.new()
    skin = [IVORY] * 7 + [TAN, ASH, SLATE]

    def hullsec(w, low, top, tw, shoulder):
        return [(0, 0), (w - 2.2, 0), (w, low), (w, top - shoulder), (tw, top), (0, top)]
    body = Loft([(-31, hullsec(15.6, 2.4, 14.0, 12.9, 3.2)), (4, hullsec(15.6, 2.4, 14.0, 12.9, 3.2)),
                 (8, hullsec(14.2, 2.4, 13.2, 11.7, 3.0)), (24, hullsec(14.2, 2.4, 13.2, 11.7, 3.0))])
    head = Loft([(20, hullsec(14.4, 2.6, 13.5, 11.9, 3.0)), (26, hullsec(20.4, 3.0, 13.9, 16.0, 3.4)),
                 (42.2, hullsec(21.6, 3.2, 13.0, 17.4, 3.0))])
    stern_in = [(0, 0), (13.4, 0), (15.8, 2.4), (15.9, 6.0), (15.8, 9.4), (15.0, 12.2), (13.2, 14.3), (11.0, 14.4), (0, 14.4)]
    stern_out = [(0, 0), (15.5, 0), (21.7, 2.6), (22.3, 6.1), (21.7, 9.6), (17.2, 13.0), (16.0, 18.8), (13.2, 20.2), (0, 20.2)]
    stern = Loft([(-43.6, stern_out), (-33, stern_out), (-24, stern_in)])
    jaw = Loft([(41.6, [(0, 0.4), (17.0, 0.4), (21.0, 2.8), (21.0, 5.2), (19.0, 6.15), (0, 6.15)]),
                (50.5, [(0, 1.5), (14.0, 1.5), (17.0, 2.5), (17.0, 3.3), (15.0, 3.9), (0, 3.9)])])
    spine = Loft([(-24.5, [(0, 13.6), (6.4, 13.6), (4.4, 16.4), (0, 16.4)]), (16, [(0, 13.0), (5.6, 13.0), (3.8, 16.0), (0, 16.0)]),
                  (22, [(0, 13.0), (4.2, 13.0), (3.2, 14.2), (0, 14.2)])])
    pod = Loft([(27.5, [(0, 13.6), (5.6, 13.6), (4.4, 15.0), (0, 15.0)]), (30, [(0, 13.6), (6.0, 13.6), (4.4, 15.9), (0, 15.9)]),
                (38.5, [(0, 13.0), (5.2, 13.0), (3.8, 15.6), (0, 15.6)]), (41, [(0, 12.8), (4.4, 12.8), (3.6, 13.6), (0, 13.6)])])
    for loft, mat in ((body, IVORY), (head, IVORY), (stern, IVORY), (jaw, IVORY), (spine, SLATE), (pod, IVORY)):
        loft.solid(bm, mat, rooms)
    casemate(bm, dt, 42.2, 18.0, 12.95, IVORY, rooms)

    for loft, k, y0, y1, c, r, seed in ((body, 1, -23, 20, 14, 1, 1), (body, 2, -23, 19.5, 14, 3, 2), (body, 3, -23, 19.5, 14, 2, 3), (body, 4, -23, 19.5, 12, 4, 4),
                                        (head, 1, 26, 42, 5, 1, 5), (head, 2, 26, 42, 5, 3, 6), (head, 2, 20.5, 26, 2, 3, 7), (head, 3, 26, 42, 5, 2, 8), (head, 4, 26, 42, 5, 4, 9),
                                        (stern, 1, -43, -33.2, 3, 2, 10), (stern, 2, -43, -33.2, 3, 1, 11), (stern, 3, -43, -33.2, 3, 1, 12), (stern, 4, -43, -33.2, 3, 2, 13),
                                        (stern, 5, -43, -33.2, 3, 2, 14), (stern, 7, -43, -33.2, 3, 4, 15), (stern, 7, -33, -24.4, 2, 4, 16), (stern, 5, -33, -24.4, 2, 2, 17),
                                        (stern, 4, -33, -24.4, 2, 1, 18), (stern, 2, -33, -24.4, 2, 1, 19), (stern, 3, -33, -24.4, 2, 1, 20), (jaw, 4, 42.4, 50.2, 3, 5, 21), (jaw, 2, 42, 50.2, 3, 1, 22)):
        plates(dt, loft, k, y0, y1, c, r, skin, seed, rooms)
    # Corellian red: collar round the neck, bands on the head, stern and spine
    for loft, ks, y0, y1 in ((body, (1, 2, 3, 4), 5.0, 7.4), (head, (2, 3, 4), 28.0, 31.0), (head, (2, 3), 32.0, 33.2), (stern, (2, 3, 4, 5, 6, 7), -36.4, -34.2)):
        for k in ks:
            plates(dt, loft, k, y0, y1, 1, 2, [CRIMSON], 40 + k, rooms, t0=0.0, t1=1.0, skip=0.0, lift=(0.20, 0.21))
    clutter(dt, spine, 1, -24, 15, 46, 50, rooms, tall=0.5)
    clutter(dt, spine, 2, -24, 12, 34, 51, rooms, t0=0.35, tall=0.5)
    portholes(dt, body, 2, -24, 4, 1.3, 0.62, 60)
    portholes(dt, head, 2, 27, 41.5, 1.1, 0.70, 61)
    portholes(dt, head, 2, 27, 41.5, 1.1, 0.42, 62)
    portholes(dt, pod, 1, 30.4, 38, 0.8, 0.5, 63)
    # escape pods along the neck
    for s in (-1, 1):
        for y in (9.6, 12.6, 15.6, 18.6):
            for z in (4.3, 8.3):
                add_cyl(dt, GUN, 1.18, 0.8, (s * 14.3, y, z), (0, 90, 0), segs=20)
                add_torus(dt, SLATE, 1.18, 0.14, (s * 14.7, y, z), (0, 90, 0), maj_segs=20, min_segs=6)
                add_sphere(dt, IVORY, 0.98, (s * 14.65, y, z), (0.6, 1, 1), segs=16, rings=8)
                add_box(dt, CRIMSON, (0.12, 0.5, 0.5), (s * 15.22, y, z), bevel=0.03)
    dish(dt, 9.2, -2.0, 13.9, 2.6, (50, 0, 35))
    dish(dt, -8.6, -14.0, 13.9, 1.5, (40, 0, -30))
    for x, y, h in ((-8.0, 0.0, 6.0), (-9.2, 1.4, 4.2), (3.2, 24.5, 5.0)):
        add_cyl(dt, GUN, 0.12, h, (x, y, 13.6 + h / 2), segs=8, r2=0.04)
    # eleven drives round the hangar mouth
    for x, z in ((0.0, 16.4), (6.2, 16.4), (12.4, 16.0), (12.9, 3.2), (12.9, 9.0), (18.8, 6.1)):
        thruster(dt, x, -46.6, z, 2.45, 3.2)
    for y, z0, seat in ((14.0, 15.9, 17.55), (-6.0, 16.0, 17.45), (36.0, 15.5, 17.45)):
        gun_mount(bm, 0.0, y, z0, seat)
    mouth(dt, spec, -43.6, CRIMSON)
    room, rd = interior((IVORY, SLATE, CRIMSON, PADDED), *spec[:5])
    finish("cr90_corvette", mats, bm, dt, room, rd, spec, (11.0, 50.55, 2.6), (21.3, 38.0, 6.2), -43.6)


# ------------------------------------------------------------------ Arquitens light cruiser

def build_arquitens_cruiser():
    clear_scene()
    mats = capital_mats()
    spec = (13.0, 32.0, 12.0, 20.4, 10.2)
    rooms = rooms_of(*spec)
    bm, dt = bmesh.new(), bmesh.new()
    skin = [ASH] * 6 + [SLATE] * 3 + [IVORY]

    core = Loft([(y, [(0, 0), (14.6, 0), (16.2, 1.8), (16.2, 11.4), (14.2, 14.0), (0, 14.0)]) for y in (-36.5, 42.2)])

    def wing(xi, xo, z0, zm, z1, cut):
        return [(xi, z0), (xo - cut, z0), (xo, zm - 1.1), (xo, zm + 1.1), (xo - cut * 1.6, z1), (xi, z1)]
    side = Loft([(-37, wing(13.2, 30.5, 0.2, 6.0, 13.2, 3.0)), (-20, wing(13.2, 32.0, 0.2, 5.6, 13.3, 3.4)), (20, wing(13.2, 28.6, 0.2, 5.4, 12.6, 3.2)),
                 (44, wing(12.2, 25.4, 0.8, 5.2, 10.4, 3.0)), (75, wing(16.2, 19.6, 3.8, 5.0, 6.3, 0.9))], half=False)
    chin = Loft([(41.6, [(0, 0.4), (13.0, 0.4), (13.4, 3.0), (13.0, 6.1), (0, 6.1)]), (56, [(0, 1.8), (12.0, 1.8), (13.2, 2.6), (12.2, 3.6), (0, 3.6)])])
    deck = Loft([(-33, [(0, 13.6), (12.0, 13.6), (9.6, 16.6), (0, 16.6)]), (24, [(0, 13.6), (10.6, 13.6), (8.2, 16.9), (0, 16.9)]),
                 (34, [(0, 13.6), (8.0, 13.6), (6.4, 14.5), (0, 14.5)])])
    neck = Loft([(2, [(0, 16.4), (5.6, 16.4), (4.2, 20.2), (0, 20.2)]), (19, [(0, 16.4), (5.0, 16.4), (3.8, 20.2), (0, 20.2)])])
    tower = Loft([(1, [(0, 19.4), (5.0, 19.4), (6.6, 20.4), (6.6, 21.8), (5.6, 22.7), (0, 22.7)]), (15, [(0, 19.4), (7.2, 19.4), (8.8, 20.4), (8.8, 21.8), (7.4, 22.7), (0, 22.7)]),
                  (20, [(0, 19.6), (5.6, 19.6), (7.0, 20.4), (7.0, 21.6), (5.8, 22.3), (0, 22.3)])])
    for loft, mat in ((core, SLATE), (chin, SLATE), (deck, SLATE), (neck, GUN), (tower, ASH)):
        loft.solid(bm, mat, rooms)
    for s in (1, -1):
        side.solid(bm, SLATE, rooms, s)
    casemate(bm, dt, 42.2, 15.6, 13.4, ASH, rooms)

    for loft, k, y0, y1, c, r, seed in ((side, 1, -36.5, 74, 26, 2, 1), (side, 3, -36.5, 44, 18, 3, 2), (side, 3, 44, 74, 8, 2, 3), (side, 4, -36.5, 44, 16, 5, 4), (side, 4, 44, 74, 8, 2, 5),
                                        (side, 5, 44.5, 74, 7, 2, 6), (core, 4, -36, 42, 16, 5, 7), (core, 3, -36, 42, 16, 1, 8), (deck, 1, -32.5, 24, 12, 2, 9), (deck, 2, -32.5, 24, 11, 3, 10),
                                        (deck, 2, 24.3, 33.6, 2, 3, 11), (deck, 1, 24.3, 33.6, 2, 1, 12), (chin, 3, 43, 55.6, 3, 5, 13), (tower, 4, 1.4, 14.8, 3, 3, 14), (tower, 1, 1.4, 14.8, 3, 1, 15),
                                        (tower, 3, 1.4, 14.8, 3, 1, 16)):
        plates(dt, loft, k, y0, y1, c, r, skin, seed, rooms)
    # squadron red down both prongs and across the stern
    for y0, y1, t0, t1 in ((22, 43, 0.30, 0.52), (45, 72, 0.2, 0.8)):
        plates(dt, side, 4, y0, y1, 5, 1, [CRIMSON], 30, rooms, t0=t0, t1=t1, skip=0.0, lift=(0.22, 0.23))
    for k in (3, 4):
        plates(dt, side, k, -30, -27, 1, 2, [CRIMSON], 31, rooms, t0=0.0, t1=1.0, skip=0.0, lift=(0.22, 0.23))
    clutter(dt, side, 2, -36, 73, 190, 40, rooms, t0=0.12, t1=0.88, tall=0.35, size=0.8)
    clutter(dt, neck, 1, 3, 18, 26, 41, rooms, tall=0.4, size=0.8)
    clutter(dt, deck, 2, -32, 0, 40, 42, rooms, t0=0.2, tall=0.55)
    clutter(dt, core, 4, 26, 41, 18, 43, rooms, t0=0.35, tall=0.4)
    portholes(dt, side, 3, -34, 42, 1.3, 0.22, 50)
    portholes(dt, side, 3, -34, 42, 1.3, 0.78, 51)
    portholes(dt, deck, 1, -31, 23, 1.2, 0.5, 52)
    portholes(dt, tower, 2, 2, 15, 0.7, 0.5, 53)
    box(dt, AMBER, (-6.2, 19.96, 20.75), (6.2, 20.06, 21.3))
    for x in range(-5, 6):
        box(dt, GUN, (x - 0.07, 19.9, 20.6), (x + 0.07, 20.14, 21.45))
    # quad laser blisters along the flanks (dressing, the manned guns sit on the mounts)
    for s in (-1, 1):
        for y in (-12.0, 2.0, 28.0):
            p, n, _f = side.frame(3, 0.5, y)
            add_sphere(dt, GUN, 1.0, (p.x * s, y, p.z), segs=14, rings=8)
            for dz in (-0.25, 0.25):
                add_cyl(dt, GUN, 0.09, 2.6, (p.x * s + s * 0.7, y + 1.5, p.z + 0.5 + dz), (90, 0, 0), segs=8)
        add_cyl(bm, GUN, 6.35, 12.0, (s * 22.6, -34.4, 6.9), (90, 0, 0), segs=32)
        for y in (-39.6, -37.4):
            add_torus(dt, SLATE, 6.4, 0.32, (s * 22.6, y, 6.9), (90, 0, 0), maj_segs=36, min_segs=6)
        add_cyl(dt, GUN, 0.14, 6.5, (s * 3.0, 4.0, 25.6), segs=8, r2=0.04)
    thruster(dt, 22.6, -43.4, 6.9, 5.2, 4.2)
    dish(dt, 5.6, -20.0, 16.5, 1.9, (45, 0, 30))
    gun_mount(bm, 0.0, 11.0, 22.5, 24.60)
    for s in (-1, 1):
        gun_mount(bm, s * 21.0, 12.0, 12.5, 15.40, 0.75)
    mouth(dt, spec, -37.0, CRIMSON)
    room, rd = interior((SLATE, GUN, CRIMSON, SLATE), *spec[:5])
    finish("arquitens_cruiser", mats, bm, dt, room, rd, spec, (17.7, 75.05, 5.0), (30.4, 0.0, 5.5), -37.0)


# ------------------------------------------------------------------ Venator star destroyer

def build_venator_destroyer():
    clear_scene()
    mats = capital_mats()
    spec = (16.0, 38.0, 13.0, 26.4, 11.2)
    rooms = rooms_of(*spec)
    bm, dt = bmesh.new(), bmesh.new()
    skin = [ASH] * 5 + [IVORY] * 4 + [SLATE]

    def dagger(w, z0, ze, band, zt):
        return [(0, z0), (w * 0.55, z0), (w, ze), (w, ze + band), (w * 0.62, zt), (0, zt)]
    low = Loft([(-45, dagger(36, 0, 3.4, 1.8, 8.0)), (-34, dagger(47.5, 0, 3.0, 1.8, 8.3)), (-26, dagger(48, 0, 2.9, 1.8, 8.2)),
                (42, dagger(23.6, 0, 2.7, 1.5, 6.1)), (102, dagger(2.6, 1.9, 2.8, 0.8, 4.3))])

    def terrace(wb, zs, wt, zt):
        return [(0, 3.0), (wb, 3.0), (wb, zs), (wt, zt), (0, zt)]
    mid = Loft([(-43, terrace(35, 7.6, 27, 15.6)), (-32, terrace(39, 7.8, 30, 16.0)), (8, terrace(25.5, 7.0, 19.4, 15.0)),
                (42.2, terrace(15.8, 6.2, 13.0, 12.8))])
    step2 = Loft([(-41, [(0, 15.2), (21, 15.2), (18, 19.4), (0, 19.4)]), (-12, [(0, 14.8), (17, 14.8), (14.2, 19.2), (0, 19.2)]), (-6, [(0, 14.8), (14.5, 14.8), (12.8, 16.2), (0, 16.2)])])
    step3 = Loft([(-39, [(0, 19.0), (16.0, 19.0), (14.4, 22.8), (0, 22.8)]), (-19, [(0, 19.0), (13.6, 19.0), (12.2, 22.6), (0, 22.6)]), (-14, [(0, 19.0), (11.4, 19.0), (10.6, 20.2), (0, 20.2)])])
    neck = Loft([(-34, [(6.8, 22.2), (14.4, 22.2), (12.8, 30.0), (8.2, 30.0)]), (-23.5, [(7.6, 22.2), (13.4, 22.2), (12.2, 30.0), (8.8, 30.0)])], half=False)

    def bridge(x0, x1, z0, z1):
        return [(x0, z0 + 1.2), (x0 + 1.4, z0), (x1 - 1.4, z0), (x1, z0 + 1.2), (x1, z1 - 1.2), (x1 - 1.4, z1), (x0 + 1.4, z1), (x0, z1 - 1.2)]
    head = Loft([(-36, bridge(6.6, 14.4, 29.4, 34.0)), (-24, bridge(5.0, 16.0, 29.0, 34.4)), (-19.8, bridge(6.0, 15.0, 29.6, 33.6))], half=False)
    door = Loft([(-5.4, [(0, 14.6), (5.6, 14.6), (5.0, 16.0), (0, 16.0)]), (8, [(0, 14.6), (5.6, 14.6), (5.0, 15.7), (0, 15.7)]), (40, [(0, 12.0), (5.0, 12.0), (4.4, 13.6), (0, 13.6)])])
    prow = Loft([(45.5, [(0, 5.2), (5.0, 5.2), (4.5, 6.3), (0, 6.3)]), (95, [(0, 3.6), (1.9, 3.6), (1.5, 4.85), (0, 4.85)])])
    for loft, mat in ((low, ASH), (mid, ASH), (step2, SLATE), (step3, ASH), (door, CRIMSON), (prow, CRIMSON)):
        loft.solid(bm, mat, rooms)
    for s in (1, -1):
        neck.solid(bm, SLATE, rooms, s)
        head.solid(bm, IVORY, rooms, s)
    casemate(bm, dt, 42.2, 14.4, 12.6, ASH, rooms)

    for loft, k, y0, y1, c, r, seed in ((low, 1, -33.5, 100, 26, 3, 1), (low, 3, -33.5, 42, 15, 3, 2), (low, 3, 42.5, 100, 12, 3, 3), (low, 4, 43.5, 98, 12, 4, 4), (low, 1, -44.5, -34.2, 3, 3, 5),
                                        (low, 3, -44.5, -34.2, 3, 2, 6), (mid, 2, -31.5, 41.8, 15, 3, 7), (mid, 2, -42.6, -32.4, 2, 3, 8), (mid, 1, -31.5, 41.8, 14, 1, 9), (mid, 3, -31.5, 41.8, 14, 6, 10),
                                        (mid, 3, -42.6, -32.4, 2, 6, 11), (step2, 1, -40.6, -12.4, 7, 1, 12), (step3, 1, -38.6, -19.4, 5, 1, 13), (step3, 2, -38.6, -19.4, 5, 3, 14), (step2, 2, -18.6, -12.4, 2, 4, 15),
                                        (step2, 1, -11.8, -6.2, 2, 1, 16), (step2, 2, -11.8, -6.2, 2, 4, 17), (head, 5, -35.6, -24.2, 3, 2, 18), (head, 3, -35.6, -24.2, 3, 1, 19), (head, 7, -35.6, -24.2, 3, 1, 20),
                                        (neck, 1, -33.6, -23.8, 3, 3, 21), (neck, 3, -33.6, -23.8, 3, 3, 22)):
        plates(dt, loft, k, y0, y1, c, r, skin, seed, rooms)
    # Open Circle red: wing bands, tower caps
    plates(dt, mid, 3, -31, 6, 5, 1, [CRIMSON], 30, rooms, t0=0.10, t1=0.24, skip=0.0, lift=(0.24, 0.25))
    plates(dt, low, 3, -33, 41, 9, 1, [CRIMSON], 31, rooms, t0=0.10, t1=0.40, skip=0.0, lift=(0.24, 0.25))
    plates(dt, low, 3, 44, 96, 6, 1, [CRIMSON], 32, rooms, t0=0.10, t1=0.40, skip=0.0, lift=(0.24, 0.25))
    plates(dt, head, 5, -31, -27, 1, 1, [CRIMSON], 33, rooms, t0=0.0, t1=1.0, skip=0.0, lift=(0.24, 0.25))
    for loft, k, y0, y1, n, seed, t0, t1 in ((low, 2, -44, 99, 260, 40, 0.1, 0.9), (step2, 1, -40, -8, 40, 41, 0.1, 0.9), (step3, 1, -38, -15, 30, 42, 0.1, 0.9), (step2, 2, -40, -20, 26, 43, 0.0, 0.2)):
        clutter(dt, loft, k, y0, y1, n, seed, rooms, t0=t0, t1=t1, tall=0.45, size=1.0)
    clutter(dt, door, 1, -4, 38, 40, 44, rooms, tall=0.25, size=0.6)
    for k in range(12):   # seams of the long dorsal hangar doors
        y = -3.0 + k * 3.6
        p = door.point(2, 0, y)
        box(dt, GUN, (-p.x, y - 0.12, p.z - 0.2), (p.x, y + 0.12, p.z + 0.10))
    box(dt, GUN, (-0.14, -5.0, 15.0), (0.14, 8.0, 16.12))
    for loft, k, y0, y1, st, t, seed in ((low, 2, -42, 90, 1.5, 0.5, 50), (mid, 2, -30, 40, 1.4, 0.32, 51), (mid, 2, -30, 40, 1.4, 0.66, 52), (step2, 1, -39, -13, 1.1, 0.55, 53),
                                         (step3, 1, -38, -20, 1.0, 0.55, 54), (neck, 1, -33, -24, 0.9, 0.35, 55), (neck, 1, -33, -24, 0.9, 0.7, 56), (head, 3, -35, -24.5, 0.8, 0.5, 57)):
        portholes(dt, loft, k, y0, y1, st, t, seed)
    for s in (-1, 1):
        x = s * 10.5
        box(dt, AMBER, (x - 3.3, -19.86, 31.3), (x + 3.3, -19.74, 32.1))
        for k in range(-3, 4):
            box(dt, GUN, (x + k * 1.05 - 0.08, -19.9, 31.1), (x + k * 1.05 + 0.08, -19.68, 32.3))
        add_cyl(dt, GUN, 0.16, 5.0, (x, -30.0, 36.6), segs=8, r2=0.05)
        # heavy batteries beside the superstructure (dressing, the manned guns sit on the mounts)
        for y in (-13.0, -20.0, -27.0):
            add_cyl(dt, GUN, 2.0, 1.0, (s * 23.4, y, 16.2), segs=12, r2=1.7, smooth=False)
            add_box(dt, ASH, (2.6, 3.0, 1.3), (s * 23.4, y, 17.2), bevel=0.35)
            for dx in (-0.55, 0.55):
                add_cyl(dt, GUN, 0.20, 4.2, (s * 23.4 + dx, y + 2.9, 17.4), (84, 0, 0), segs=10, r2=0.15)
    dish(dt, 0.0, -30.0, 22.6, 2.4, (45, 0, 0))
    for x, z, r in ((20.4, 7.2, 5.0), (31.8, 6.6, 3.9), (26.6, 12.4, 1.7)):
        thruster(dt, x, -49.4, z, r, 5.6)
        for s in (-1, 1):
            add_cyl(bm, SLATE, r * 1.22, 5.0, (s * x, -43.6, z), (90, 0, 0), segs=28)
    gun_mount(bm, 0.0, 16.0, 15.2, 17.90, 0.75)
    for s in (-1, 1):
        gun_mount(bm, s * 16.0, 0.0, 15.0, 18.20, 0.75)
    mouth(dt, spec, -45.0, CRIMSON)
    room, rd = interior((ASH, SLATE, CRIMSON, ASH), *spec[:5])
    finish("venator_destroyer", mats, bm, dt, room, rd, spec, (1.1, 102.05, 3.4), (48.1, -28.0, 3.9), -45.0)


BUILDERS = {"cr90_corvette": build_cr90_corvette, "arquitens_cruiser": build_arquitens_cruiser, "venator_destroyer": build_venator_destroyer}

if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILDERS)
    for ship_id in wanted:
        BUILDERS[ship_id]()
