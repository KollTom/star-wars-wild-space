"""
Star Wars: Wild Space - the four first-person cockpits.
Run: python3 tools/blender_scripts/build_cockpits.py [fighter tie freighter capital_bridge]

The pilot's eye is the origin and looks along +Y (Godot -Z); the camera carries the whole model, so only what faces the
eye matters. six_dof_ship.gd puts the live radar on CockpitRadarScreen and moves FlightStickL, FlightStickR and
ThrottleLever around their origins.
"""
import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import clear_scene, make_pbr_mat, add_box, add_cyl, add_torus, export_glb
from build_blasters import loft
from build_fighters import beam, turned
from build_medium_ships import ROOT, TEX, finish, quad
from build_props_and_speeders import hose, rod

FRAME, DARK, METAL, BLACK, PANEL, ACCENT, BRASS, AMBER, CYAN, GREEN, RED, WHITE, SCREEN, PAD, COPPER = range(15)


def mats(frame, accent, pad, screen=(0.02, 0.10, 0.12)):
    m = make_pbr_mat

    def lit(name, c, e=1.5):
        return m(name, None, tint=(c[0] * 0.12, c[1] * 0.12, c[2] * 0.12, 1), metallic=0.0, roughness=0.3, emission=((*c, 1), e))
    return [
        m("CockpitStrut", "hull_imperial_slate", tex_dir=TEX, tint=(*frame, 1), metallic=0.45, roughness=0.50),
        m("CockpitDark", None, tint=(0.030, 0.032, 0.037, 1), metallic=0.2, roughness=0.72),
        m("CockpitTrim", None, tint=(0.34, 0.36, 0.39, 1), metallic=0.85, roughness=0.36),
        m("StickGrip", None, tint=(0.014, 0.014, 0.016, 1), metallic=0.0, roughness=0.62),
        m("CockpitConsole", None, tint=(0.085, 0.090, 0.100, 1), metallic=0.45, roughness=0.50),
        m("CockpitAccent", None, tint=(*accent, 1), metallic=0.10, roughness=0.55),
        m("TrimBrass", None, tint=(0.60, 0.42, 0.18, 1), metallic=0.88, roughness=0.34),
        lit("LedAmber", (1.0, 0.36, 0.05)), lit("LedCyan", (0.05, 0.58, 1.0)), lit("LedGreen", (0.08, 0.85, 0.22)),
        lit("FireRed", (1.0, 0.05, 0.03)), lit("LedWhite", (0.80, 0.86, 0.95), 1.0),
        m("ScreenGlass", None, tint=(0.004, 0.012, 0.016, 1), metallic=0.0, roughness=0.55, emission=((*screen, 1), 0.22)),
        m("CockpitPadding", None, tint=(*pad, 1), metallic=0.0, roughness=0.82),
        m("CopperWire", None, tint=(0.50, 0.24, 0.12, 1), metallic=0.84, roughness=0.38),
    ]


class Face:
    """Instrument face: u to the pilot's right, v up along the face, d out towards the pilot."""

    def __init__(self, bm, origin, yaw=0.0, tilt=0.0, seed=1):
        self.bm, self.rng = bm, random.Random(seed)
        self.m = Matrix.Translation(origin) @ Matrix.Rotation(math.radians(-yaw), 4, 'Z') @ Matrix.Rotation(math.radians(-tilt), 4, 'X')

    def put(self, build):
        temp = bmesh.new()
        build(temp)
        vm = {v: self.bm.verts.new(self.m @ v.co) for v in temp.verts}
        for f in temp.faces:
            nf = self.bm.faces.new([vm[v] for v in f.verts])
            nf.material_index, nf.smooth = f.material_index, f.smooth
        temp.free()

    def box(self, mat, w, h, u, v, d0=0.0, d1=0.006, bevel=0.0012, turn=0.0):
        self.put(lambda t: add_box(t, mat, (w, d1 - d0, h), (u, -(d0 + d1) / 2, v), (0, turn, 0), bevel=bevel))

    def cyl(self, mat, r, u, v, d0, d1, segs=16, r2=None):
        self.put(lambda t: add_cyl(t, mat, r, d1 - d0, (u, -(d0 + d1) / 2, v), (90, 0, 0), segs=segs, r2=r2))

    def plate(self, w, h, u, v, mat=PANEL):
        """Sub-panel with a screw in each corner."""
        self.box(mat, w, h, u, v, 0.0, 0.005, 0.0025)
        for a in (-1, 1):
            for b in (-1, 1):
                self.cyl(METAL, 0.0026, u + a * (w / 2 - 0.007), v + b * (h / 2 - 0.007), 0.004, 0.0066, 6)

    def buttons(self, cols, rows, u, v, step=0.017, size=0.011, lit=0.35, colours=(AMBER, CYAN, GREEN, RED, WHITE)):
        self.box(DARK, cols * step + 0.004, rows * step + 0.004, u, v, 0.004, 0.0065, 0.001)
        for i in range(cols):
            for k in range(rows):
                on = self.rng.random() < lit
                self.box(self.rng.choice(colours) if on else self.rng.choice((METAL, PANEL, PANEL, BLACK)), size, size,
                         u + (i - (cols - 1) / 2) * step, v + (k - (rows - 1) / 2) * step, 0.005, 0.011, 0.0018)

    def toggles(self, n, u, v, step=0.019):
        self.box(DARK, n * step + 0.006, 0.030, u, v, 0.004, 0.0065, 0.001)
        for i in range(n):
            x = u + (i - (n - 1) / 2) * step
            up = self.rng.choice((-1, 1))
            self.cyl(METAL, 0.0050, x, v, 0.006, 0.009, 10)
            self.put(lambda t: rod(t, METAL, (x, -0.008, v), (x, -0.024, v + up * 0.009), 0.0019, 8, 0.0027))
            self.box(self.rng.choice((AMBER, GREEN, RED, DARK)), 0.005, 0.0025, x, v + 0.0115, 0.006, 0.0075, 0.0)

    def knob(self, r, u, v, mat=BLACK):
        a = self.rng.uniform(-130, 130)
        self.cyl(METAL, r * 1.22, u, v, 0.004, 0.007, 20)
        self.cyl(mat, r, u, v, 0.006, 0.020, 14, r2=r * 0.86)
        self.box(WHITE, r * 0.20, r * 0.9, u + math.sin(math.radians(a)) * r * 0.42, v + math.cos(math.radians(a)) * r * 0.42, 0.019, 0.0207, 0.0, a)

    def dial(self, r, u, v, needle=AMBER, value=None):
        value = self.rng.uniform(-110, 110) if value is None else value
        self.put(lambda t: add_torus(t, METAL, r, r * 0.13, (u, -0.008, v), (90, 0, 0), maj_segs=28, min_segs=8))
        self.cyl(DARK, r * 0.95, u, v, 0.003, 0.007, 28)
        for k in range(11):
            a = -135 + k * 27
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            self.box(RED if k > 8 else WHITE, r * (0.09 if k % 5 == 0 else 0.05), r * (0.22 if k % 5 == 0 else 0.14), u + s * r * 0.76, v + c * r * 0.76, 0.007, 0.0076, 0.0, a)
        s, c = math.sin(math.radians(value)), math.cos(math.radians(value))
        self.box(needle, r * 0.075, r * 0.78, u + s * r * 0.30, v + c * r * 0.30, 0.0085, 0.0094, 0.0, value)
        self.cyl(BLACK, r * 0.14, u, v, 0.007, 0.012, 12)

    def slider(self, h, u, v, mat=AMBER):
        self.box(DARK, 0.016, h, u, v, 0.004, 0.0065, 0.001)
        self.box(METAL, 0.003, h * 0.88, u, v, 0.0062, 0.0072, 0.0)
        k = v + self.rng.uniform(-0.34, 0.34) * h
        self.box(BLACK, 0.017, 0.011, u, k, 0.007, 0.018, 0.002)
        self.box(mat, 0.013, 0.0022, u, k, 0.0178, 0.0186, 0.0)

    def screen(self, w, h, u, v, kind="bars", col=CYAN):
        """Small display in a raised frame. kind: bars, wave, grid, text or ship."""
        f = 0.010
        for a, b, x, z in ((w + 2 * f, f, 0, h / 2 + f / 2), (w + 2 * f, f, 0, -h / 2 - f / 2), (f, h, -w / 2 - f / 2, 0), (f, h, w / 2 + f / 2, 0)):
            self.box(METAL, a, b, u + x, v + z, 0.002, 0.014, 0.002)
        self.box(SCREEN, w, h, u, v, 0.002, 0.007, 0.0)
        line = lambda mw, mh, x, z, m=col, turn=0.0: self.box(m, mw, mh, u + x, v + z, 0.007, 0.0076, 0.0, turn)
        t = 0.0016
        if kind == "bars":
            n = max(4, round(w / 0.016))
            for i in range(n):
                k = self.rng.uniform(0.15, 0.80) * h
                line(w / n * 0.55, k, (i + 0.5) / n * w - w / 2, k / 2 - h * 0.42, RED if k > 0.68 * h else col)
            line(w * 0.92, t, 0, -h * 0.44)
        elif kind == "wave":
            for i in range(1, 6):
                line(t * 0.4, h * 0.9, i / 6 * w - w / 2, 0)
            for i in range(1, 4):
                line(w * 0.94, t * 0.4, 0, i / 4 * h - h / 2)
            n, ph = 26, self.rng.uniform(0, 6)
            pt = [((i / n - 0.5) * w * 0.94, math.sin(i * 0.62 + ph) * math.sin(i * 0.21 + ph) * h * 0.34) for i in range(n + 1)]
            for (x0, z0), (x1, z1) in zip(pt, pt[1:]):
                line(t, math.hypot(x1 - x0, z1 - z0) * 1.12, (x0 + x1) / 2, (z0 + z1) / 2, GREEN, 90 - math.degrees(math.atan2(z1 - z0, x1 - x0)))
        elif kind == "text":
            n = int(h / 0.0085) - 1
            for i in range(n):
                k = self.rng.uniform(0.30, 0.86) * w
                line(k, 0.0028, k / 2 - w * 0.44, h * 0.42 - i * 0.0085, AMBER if self.rng.random() < 0.18 else col)
        elif kind == "ship":   # top view of a fighter with a shield ring
            q = h * 0.36
            for i in range(24):
                a = i * 15
                line(q * 0.24, t, math.cos(math.radians(a)) * q * 1.12, math.sin(math.radians(a)) * q * 1.12, col, 90 - a)
            line(q * 0.16, q * 1.3, 0, 0.05 * q, GREEN)
            line(q * 1.3, q * 0.22, 0, -q * 0.22, GREEN)
            for s in (-1, 1):
                line(q * 0.07, q * 0.70, s * q * 0.62, 0.02 * q, GREEN)
                for i in range(5):
                    line(w * 0.07, h * 0.09, s * w * 0.42, (i - 2) * h * 0.15, col if i < 4 else AMBER)
        else:                  # grid: perspective floor with a target
            for i in range(-4, 5):
                line(t * 0.6, h * 0.56, i * w * 0.075, -h * 0.17, col, i * 7)
            for i in range(5):
                line(w * (0.62 + i * 0.07), t * 0.6, 0, h * 0.06 - i * h * 0.105)
            for s in (-1, 1):
                line(t, h * 0.16, s * h * 0.09 + w * 0.10, h * 0.24, RED)
                line(h * 0.18, t, w * 0.10, h * 0.24 + s * h * 0.08, RED)

    def guard(self, u, v):
        """Red switch under a striped guard."""
        self.box(DARK, 0.030, 0.036, u, v, 0.004, 0.007, 0.001)
        self.box(RED, 0.013, 0.015, u, v - 0.004, 0.006, 0.013, 0.002)
        for s in (-1, 1):
            self.box(ACCENT, 0.0030, 0.032, u + s * 0.012, v, 0.006, 0.018, 0.0008)
        self.box(ACCENT, 0.027, 0.006, u, v + 0.013, 0.006, 0.018, 0.001)


# ------------------------------------------------------------------ shared structure

SHELL = bmesh.new()     # open walls, kept apart so close() can turn every face to the eye


def wall(mat, pts):
    quad(SHELL, mat, [SHELL.verts.new(p) for p in pts], False)


def tub(prof, edges, squash=1.0):
    """Faceted wall around the pilot: prof is (radius, z, material of the band below it), edges the facet azimuths."""
    pt = lambda r, z, a: Vector((math.sin(math.radians(a)) * r, math.cos(math.radians(a)) * r * squash, z))
    for a0, a1 in zip(edges, edges[1:]):
        for (r0, z0, m), (r1, z1, _m) in zip(prof, prof[1:]):
            wall(m, [pt(r0, z0, a0), pt(r0, z0, a1), pt(r1, z1, a1), pt(r1, z1, a0)])
    return pt


def facet(bm, pt, a0, a1, top, low, seed):
    """Face on facet a0..a1 between the profile points top and low; also returns its width and height."""
    mid = (a0 + a1) / 2
    c = [(pt(r, z, a0) + pt(r, z, a1)) / 2 for r, z in (top[:2], low[:2])]
    along = c[0] - c[1]
    out = Vector((math.sin(math.radians(mid)), math.cos(math.radians(mid)), 0))
    edge = pt(low[0], low[1], a1) - pt(low[0], low[1], a0)
    yaw = -math.degrees(math.atan2(edge.y, edge.x))
    return Face(bm, (c[0] + c[1]) / 2, yaw, math.degrees(math.atan2(along.dot(out), along.z)), seed), edge.length, along.length


def seams(bm, pt, edges, prof, mat=METAL, r=0.0045):
    """Metal bead along every facet edge."""
    for a in edges:
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            rod(bm, mat, pt(r0, z0, a), pt(r1, z1, a), r, 6)


def roll(bm, pt, edges, r, z, thick, mat=PAD, stitch=True):
    """Padded roll along the rim of the hood."""
    span = [edges[0] + (edges[-1] - edges[0]) * i / 28 for i in range(29)]
    ps = [pt(r, z, a) for a in span]
    for i, (a, b) in enumerate(zip(ps, ps[1:])):
        d = (b - a).normalized()
        side = d.cross(Vector((0, 0, 1)))
        g = 0.003
        loft(bm, mat, [(a.lerp(b, t), side * (thick * k), Vector((0, 0, thick * 0.72 * k))) for t, k in ((g / (b - a).length, 0.90), (0.12, 1.0), (0.88, 1.0), (1 - g / (b - a).length, 0.90))], 0.8, 14)


def strut(bm, pts, w, t, mat=FRAME, trim=METAL, bolts=True, inward=None):
    """Window post through pts with a raised inner rail and bolts, facing the eye."""
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        up = -(a + b).normalized() if inward is None else Vector(inward)
        d = (b - a).normalized()
        beam(bm, mat, a - d * w * 0.3, b + d * w * 0.3, w, t, up, w * 0.14)
        beam(bm, BLACK, a, b, w * 1.30, t * 0.45, up, 0.0)                  # rubber seal behind it
        beam(bm, trim, a + d * w * 0.4, b - d * w * 0.4, w * 0.26, t * 1.18, up, w * 0.05)
        if bolts:
            n = max(1, int((b - a).length / 0.085))
            x = d.cross(up).normalized()
            for i in range(n):
                c = a.lerp(b, (i + 0.5) / n)
                for s in (-1, 1):
                    p = c + x * w * 0.33 * s + up * t * 0.5
                    rod(bm, METAL, p - up * 0.002, p + up * 0.003, w * 0.055, 8)


def lamp(bm, mat, a, b, w=0.010):
    """Thin light strip in a channel, facing the eye."""
    a, b = Vector(a), Vector(b)
    up = -(a + b).normalized()
    beam(bm, DARK, a, b, w * 2.2, w * 0.8, up, w * 0.2)
    beam(bm, mat, a.lerp(b, 0.02) + up * w * 0.45, b.lerp(a, 0.02) + up * w * 0.45, w, w * 0.3, up, 0.0)


def radar(face, w, h, u=0.0, v=0.0):
    """Live radar in a deep bezel; the game replaces the quad's material."""
    f = 0.020
    for a, b, x, z in ((w + 2 * f, f, 0, h / 2 + f / 2), (w + 2 * f, f, 0, -h / 2 - f / 2), (f, h, -w / 2 - f / 2, 0), (f, h, w / 2 + f / 2, 0)):
        face.box(PANEL, a, b, u + x, v + z, 0.0, 0.026, 0.005)
    for a in (-1, 1):
        for b in (-1, 1):
            face.cyl(METAL, 0.0048, u + a * (w / 2 + f / 2), v + b * (h / 2 + f / 2), 0.025, 0.029, 6)
        for k in range(5):
            face.box((AMBER, WHITE, CYAN, WHITE, AMBER)[k], 0.0050, 0.013, u + a * (w / 2 + f / 2), v + (k - 2) * 0.030, 0.025, 0.029, 0.001)
    bm = bmesh.new()
    vs = [bm.verts.new(face.m @ Vector((u + a * w / 2, -0.012, v + b * h / 2))) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    f = bm.faces.new(vs)
    uv = bm.loops.layers.uv.verify()
    for loop, c in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = c
    me = bpy.data.meshes.new("CockpitRadarScreen")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(make_pbr_mat("RadarPlaceholder", None, tint=(0.01, 0.05, 0.06, 1), emission=((0.05, 0.32, 0.36, 1), 0.8)))
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("CockpitRadarScreen", me))


def _part(name, bm, ms, loc):
    finish(name, bm, ms, uv_scale=2.5).location = loc


def sticks(ms, x, y, z, yoke=False, scale=1.0):
    """Both flight sticks: rubber boot, shaft, moulded grip with trigger, thumb hat and buttons."""
    for s, name in ((-1, "FlightStickL"), (1, "FlightStickR")):
        bm = bmesh.new()
        for k in range(4):
            add_torus(bm, BLACK, 0.040 - k * 0.007, 0.0075, (0, 0, 0.004 + k * 0.010), maj_segs=22, min_segs=8)
        add_cyl(bm, METAL, 0.0095, 0.11, (0, 0, 0.065), segs=14)
        add_cyl(bm, BRASS, 0.0140, 0.012, (0, 0, 0.076), segs=16)
        tilt = 0.10                                                 # the grip leans towards the pilot
        at = lambda t, u=0.0, v=0.0: Vector((u, -t * tilt + v, 0.082 + t))
        loft(bm, BLACK, [(at(t), (w, 0, 0), (0, d, 0)) for t, w, d in ((0, 0.014, 0.017), (0.012, 0.020, 0.024), (0.035, 0.0175, 0.021), (0.062, 0.0185, 0.0225), (0.088, 0.0175, 0.021), (0.104, 0.021, 0.025))], 0.85, 20)
        for k in range(4):
            add_box(bm, PANEL, (0.037, 0.006, 0.0045), at(0.030 + k * 0.016, 0, -0.0195), bevel=0.0015)
        loft(bm, PANEL, [(at(t), (w, 0, 0), (0, d, 0)) for t, w, d in ((0.103, 0.0215, 0.026), (0.108, 0.0245, 0.029), (0.132, 0.0235, 0.027), (0.140, 0.0190, 0.022))], 0.65, 20)
        add_cyl(bm, RED, 0.0068, 0.008, at(0.143, s * -0.008, 0.004), segs=14)
        add_torus(bm, METAL, 0.0078, 0.0014, at(0.1415, s * -0.008, 0.004), maj_segs=16, min_segs=6)
        add_cyl(bm, METAL, 0.0045, 0.010, at(0.144, s * 0.010, -0.006), segs=12)
        add_cyl(bm, AMBER, 0.0032, 0.004, at(0.122, s * -0.010, -0.0275), (90, 0, 0), segs=10)
        add_cyl(bm, CYAN, 0.0032, 0.004, at(0.122, s * 0.010, -0.0275), (90, 0, 0), segs=10)
        add_box(bm, METAL, (0.009, 0.008, 0.026), at(0.100, 0, 0.028), (-14, 0, 0), bevel=0.002)
        if yoke:
            add_box(bm, PANEL, (0.150, 0.022, 0.018), (s * -0.050, 0.010, 0.050), bevel=0.005)
            add_cyl(bm, METAL, 0.013, 0.030, (s * -0.118, 0.010, 0.050), (0, 90, 0), segs=14)
            add_box(bm, AMBER, (0.050, 0.002, 0.004), (s * -0.050, -0.0015, 0.050), bevel=0.0)
        _part(name, bm, ms, (s * x, y, z))


def throttle(ms, loc):
    bm = bmesh.new()
    add_cyl(bm, METAL, 0.020, 0.034, (0, 0, 0), (0, 90, 0), segs=20)
    for s in (-1, 1):
        beam(bm, METAL, (s * 0.011, 0, 0), (s * 0.011, -0.012, 0.118), 0.006, 0.016, (0, 1, 0), 0.0015)
    loft(bm, BLACK, [((x, -0.014, 0.128), (0, r * 1.15, 0), (0, 0, r)) for x, r in ((-0.043, 0.011), (-0.038, 0.016), (-0.018, 0.0145), (0.018, 0.0145), (0.038, 0.016), (0.043, 0.011))], 0.9, 18)
    for s in (-1, 1):
        add_cyl(bm, ACCENT, 0.0145, 0.006, (s * 0.030, -0.014, 0.128), (0, 90, 0), segs=18)
    add_box(bm, AMBER, (0.022, 0.003, 0.004), (0, -0.031, 0.130), bevel=0.0)
    _part("ThrottleLever", bm, ms, loc)


def quadrant(bm, loc, side=-1):
    """Slotted housing the throttle lever stands in."""
    x, y, z = loc
    add_box(bm, PANEL, (0.110, 0.200, 0.060), (x, y - 0.01, z - 0.042), bevel=0.010)
    for s in (-1, 1):
        add_box(bm, METAL, (0.012, 0.170, 0.012), (x + s * 0.032, y - 0.01, z - 0.010), bevel=0.003)
        for k in range(6):
            add_box(bm, WHITE if k < 5 else RED, (0.008, 0.0025, 0.002), (x + s * 0.046, y - 0.075 + k * 0.027, z - 0.011), bevel=0.0)
    add_box(bm, BLACK, (0.050, 0.170, 0.006), (x, y - 0.01, z - 0.012), bevel=0.001)


def close(name, bm, ms):
    global SHELL
    finish(name, bm, ms, uv_scale=2.2)
    me = finish("CockpitShell", SHELL, ms, uv_scale=2.2).data
    SHELL = bmesh.new()
    for p in me.polygons:
        if p.normal.dot(p.center) > 0:
            p.flip()


def export(name):
    print("TRIS", name, sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons))
    export_glb(os.path.join(ROOT, "assets", "models", "cockpits", "cockpit_%s.glb" % name))


# ------------------------------------------------------------------ the four cockpits

def build_fighter():
    """X-Wing and Delta-7: narrow tub, wrap-around console, bolted canopy frame."""
    clear_scene()
    ms = mats((0.46, 0.48, 0.50), (0.62, 0.20, 0.05), (0.075, 0.060, 0.048))
    bm = bmesh.new()
    edges = [-96, -66, -41, -16.5, 16.5, 41, 66, 96]
    hood = [(1.10, -0.150, FRAME), (0.86, -0.158, PANEL), (0.835, -0.196, DARK), (0.865, -0.200, DARK), (0.840, -0.212, PANEL), (0.735, -0.455, DARK), (0.725, -0.470, PANEL), (0.44, -0.490, DARK), (0.42, -0.95, DARK)]
    pt = tub(hood, edges)
    seams(bm, pt, edges[1:-1], [(0.838, -0.212), (0.733, -0.455)])
    roll(bm, pt, edges, 0.862, -0.156, 0.026)
    top, low = hood[4], hood[5]
    f, w, h = facet(bm, pt, -16.5, 16.5, top, low, 3)
    radar(f, 0.27, 0.195)
    for s, seed in ((-1, 5), (1, 9)):
        f, w, h = facet(bm, pt, *sorted((s * 16.5, s * 41)), top, low, seed)
        f.plate(w - 0.022, h - 0.016, 0, 0)
        if s < 0:
            f.screen(0.118, 0.084, -0.070, 0.056, "ship", CYAN)
            f.buttons(5, 5, 0.076, 0.056)
            f.dial(0.032, -0.112, -0.054)
            f.dial(0.032, -0.034, -0.054, CYAN)
            f.toggles(4, 0.076, -0.028)
            f.buttons(5, 2, 0.076, -0.074, lit=0.6, colours=(AMBER, AMBER, RED))
        else:
            f.dial(0.040, -0.098, 0.058)
            f.dial(0.040, 0.000, 0.058, RED)
            f.screen(0.076, 0.084, 0.102, 0.056, "bars", GREEN)
            f.toggles(6, -0.066, -0.026)
            f.knob(0.014, -0.112, -0.074)
            f.knob(0.014, -0.066, -0.074)
            f.knob(0.014, -0.020, -0.074)
            f.screen(0.112, 0.052, 0.080, -0.060, "wave")
        f, w, h = facet(bm, pt, *sorted((s * 41, s * 66)), top, low, seed + 1)
        f.plate(w - 0.022, h - 0.016, 0, 0)
        f.screen(0.140, 0.100, -s * 0.060, 0.046, "grid" if s < 0 else "text", AMBER if s > 0 else CYAN)
        for k in range(4):
            f.slider(0.100, s * (0.050 + k * 0.026), 0.046, (AMBER, CYAN, GREEN, RED)[k])
        f.buttons(9, 2, -s * 0.050, -0.064)
        f.guard(s * 0.070, -0.066)
        f.guard(s * 0.112, -0.066)
        f, w, h = facet(bm, pt, *sorted((s * 66, s * 96)), top, low, seed + 2)
        f.plate(w - 0.022, h - 0.016, 0, 0)
        f.buttons(8, 4, -s * 0.080, 0.050, lit=0.25)
        f.dial(0.045, s * 0.060, 0.050)
        f.toggles(8, -s * 0.080, -0.050)
        # stick plinths and side ledges
        add_box(bm, PANEL, (0.150, 0.150, 0.050), (s * 0.27, 0.565, -0.468), bevel=0.012)
        add_box(bm, ACCENT, (0.120, 0.004, 0.010), (s * 0.27, 0.489, -0.462), bevel=0.001)
        hose(bm, BLACK, [(s * 0.36, 0.62, -0.47), (s * 0.40, 0.50, -0.455), (s * 0.44, 0.42, -0.48), (s * 0.50, 0.30, -0.47)], 0.012, segs=8, steps=5)
        hose(bm, COPPER, [(s * 0.35, 0.60, -0.475), (s * 0.38, 0.47, -0.47), (s * 0.42, 0.38, -0.485), (s * 0.47, 0.27, -0.475)], 0.006, segs=6, steps=5)
        # canopy: front posts, side rails, the bow behind them
        a, b = (s * 0.500, 0.830, -0.150), (s * 0.420, 0.700, 0.395)
        strut(bm, [a, b], 0.058, 0.040)
        strut(bm, [b, (s * 0.560, 0.200, 0.560)], 0.046, 0.036)
        strut(bm, [(s * 0.900, 0.330, -0.150), (s * 0.620, 0.260, 0.480)], 0.056, 0.040)
        strut(bm, [a, (s * 0.900, 0.330, -0.150), (s * 0.98, -0.1, -0.150)], 0.052, 0.040, bolts=False)
        beam(bm, PANEL, (s * 0.455, 0.735, 0.290), (s * 0.405, 0.690, 0.400), 0.105, 0.050, (0, -1, -0.3), 0.012)     # corner gusset
        g = [Vector(a).lerp(Vector(b), t) - Vector(a).normalized() * 0.055 for t in (0.20, 0.52)]                     # canopy grab handle
        rod(bm, ACCENT, g[0], g[1], 0.0095, 12)
        for q in g:
            rod(bm, METAL, q, q + Vector(a).normalized() * 0.050, 0.007, 8)
        lamp(bm, WHITE, (s * 0.60, 0.665, -0.125), (s * 0.80, 0.420, -0.125), 0.006)
    strut(bm, [(-0.420, 0.700, 0.400), (0.420, 0.700, 0.400)], 0.062, 0.042)
    strut(bm, [(0, 0.700, 0.405), (0, 0.18, 0.64)], 0.046, 0.036)
    # overhead switch box on the top bar and the gunsight on the hood
    f = Face(bm, (0, 0.655, 0.372), 0, -28, 21)
    f.box(PANEL, 0.260, 0.052, 0, 0, -0.030, 0.004, 0.006)
    f.toggles(6, -0.050, 0.0)
    f.buttons(4, 2, 0.070, 0.0, 0.016)
    add_box(bm, PANEL, (0.120, 0.090, 0.036), (-0.21, 0.880, -0.128), bevel=0.010)
    add_box(bm, DARK, (0.084, 0.060, 0.010), (-0.21, 0.876, -0.107), bevel=0.003)
    add_box(bm, GREEN, (0.050, 0.003, 0.006), (-0.21, 0.833, -0.128), bevel=0.0)
    quadrant(bm, (-0.56, 0.47, -0.375))
    close("CockpitFighterFrame", bm, ms)
    sticks(ms, 0.27, 0.56, -0.445)
    throttle(ms, (-0.56, 0.47, -0.375))
    export("fighter")


def _tie_wall(bm, r0, y0, r1, y1, n, cz):
    """Ribbed inside of the cockpit ball between the window ring and the pilot's sides."""
    for k in range(n):
        a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
        p = lambda r, y, a: Vector((math.cos(a) * r, y, cz + math.sin(a) * r))
        for i in range(3):
            t0, t1 = i / 3, (i + 1) / 3
            bow = lambda t: (r0 + (r1 - r0) * math.sin(t * math.pi / 2), y0 + (y1 - y0) * (1 - math.cos(t * math.pi / 2)) * 0.6 + (y1 - y0) * t * 0.4)
            (ra, ya), (rb, yb) = bow(t0), bow(t1)
            wall((FRAME, PANEL, FRAME)[i], [p(ra, ya, a0), p(ra, ya, a1), p(rb, yb, a1), p(rb, yb, a0)])
            rod(bm, DARK if i != 1 else METAL, p(ra, ya, a0), p(rb, yb, a0), 0.011, 6)


def build_tie():
    """TIE: black ball with the round window, red and white lamps, twin yokes."""
    clear_scene()
    ms = mats((0.27, 0.28, 0.31), (0.30, 0.31, 0.33), (0.020, 0.020, 0.023), (0.10, 0.02, 0.015))
    bm = bmesh.new()
    cz, wy = 0.06, 0.84
    o = Vector((0, 0, cz))
    # window ring, inner ring, eight spokes
    turned(bm, [(wy + 0.09, 0.735, FRAME), (wy + 0.02, 0.740, FRAME), (wy - 0.03, 0.755, METAL), (wy - 0.045, 0.785, FRAME), (wy - 0.045, 0.850, DARK), (wy + 0.05, 0.900, DARK)][::-1], o, segs=48)
    lens = [f for f in bm.faces if len(f.verts) > 4]
    bmesh.ops.delete(bm, geom=lens, context='FACES')
    add_torus(bm, FRAME, 0.262, 0.021, (0, wy, cz), (90, 0, 0), maj_segs=40, min_segs=10)
    add_torus(bm, METAL, 0.262, 0.009, (0, wy - 0.018, cz), (90, 0, 0), maj_segs=40, min_segs=8)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        d = Vector((math.cos(a), 0, math.sin(a)))
        y = Vector((0, wy, 0))
        beam(bm, FRAME, o + y + d * 0.275, o + y + d * 0.745, 0.030, 0.042, (0, 1, 0), 0.006)
        beam(bm, METAL, o + y + d * 0.29, o + y + d * 0.735, 0.008, 0.052, (0, 1, 0), 0.0)
        beam(bm, DARK, o + y + d * 0.690 - Vector((0, 0.012, 0)), o + y + d * 0.765 - Vector((0, 0.012, 0)), 0.066, 0.050, (0, 1, 0), 0.010)
        for q in (-1, 0, 1):
            b = a + math.radians(22.5 + q * 9)
            add_cyl(bm, METAL, 0.0065, 0.010, o + Vector((math.cos(b) * 0.818, wy - 0.048, math.sin(b) * 0.818)), (90, 0, 0), segs=8)
    _tie_wall(bm, 0.850, wy - 0.04, 1.12, -0.25, 24, cz)
    for k in range(12):         # lamps between the ribs
        a = math.tau * (k + 0.5) / 12
        if math.sin(a) > -0.3:
            c = o + Vector((math.cos(a) * 1.005, 0.44, math.sin(a) * 1.005))
            u = Vector((-math.sin(a), 0, math.cos(a)))
            lamp(bm, RED if k % 2 else WHITE, c - u * 0.055, c + u * 0.055, 0.010)
    edges = [-100, -64, -40, -15.5, 15.5, 40, 64, 100]
    hood = [(1.05, -0.225, DARK), (0.80, -0.215, PANEL), (0.78, -0.245, DARK), (0.81, -0.250, DARK), (0.79, -0.262, PANEL), (0.690, -0.490, DARK), (0.67, -0.505, PANEL), (0.42, -0.520, DARK), (0.40, -0.98, DARK)]
    pt = tub(hood, edges)
    seams(bm, pt, edges[1:-1], [(0.788, -0.262), (0.690, -0.490)])
    roll(bm, pt, edges, 0.800, -0.212, 0.018, DARK)
    top, low = hood[4], hood[5]
    f, w, h = facet(bm, pt, -15.5, 15.5, top, low, 3)
    radar(f, 0.23, 0.17, 0, 0.002)
    for s, seed in ((-1, 15), (1, 19)):
        f, w, h = facet(bm, pt, *sorted((s * 15.5, s * 40)), top, low, seed)
        f.plate(w - 0.022, h - 0.014, 0, 0, DARK)
        f.screen(0.120, 0.090, -s * 0.062, 0.046, "ship" if s < 0 else "grid", RED)
        f.buttons(5, 5, s * 0.076, 0.046, lit=0.55, colours=(RED, WHITE, WHITE, AMBER))
        f.buttons(8, 2, -s * 0.050, -0.066, lit=0.7, colours=(WHITE, WHITE, RED))
        f.toggles(4, s * 0.085, -0.066)
        f, w, h = facet(bm, pt, *sorted((s * 40, s * 64)), top, low, seed + 1)
        f.plate(w - 0.022, h - 0.014, 0, 0, DARK)
        f.dial(0.038, -s * 0.092, 0.050, RED)
        f.dial(0.038, 0.0, 0.050, RED)
        f.screen(0.070, 0.076, s * 0.092, 0.050, "bars" if s < 0 else "text", WHITE)
        f.buttons(12, 2, 0.0, -0.058, lit=0.4, colours=(WHITE, RED, AMBER))
        f, w, h = facet(bm, pt, *sorted((s * 64, s * 100)), top, low, seed + 2)
        f.buttons(14, 5, -s * 0.10, 0.02, lit=0.35, colours=(WHITE, RED))
        add_box(bm, PANEL, (0.150, 0.150, 0.050), (s * 0.20, 0.545, -0.500), bevel=0.012)
        # equipment racks and air hoses in the upper corners
        for q, z in ((0, 0.62), (1, 0.50)):
            g = Face(bm, (s * (0.86 + q * 0.07), 0.62 - q * 0.12, z), s * 52, -30, seed + 5 + q)
            g.box(PANEL, 0.190, 0.080, 0, 0, -0.050, 0.004, 0.008)
            g.buttons(7, 3, -0.010, 0.0, lit=0.4, colours=(WHITE, RED, AMBER))
        hose(bm, BLACK, [(s * 0.70, 0.76, 0.72), (s * 0.88, 0.62, 0.40), (s * 0.97, 0.52, 0.05), (s * 0.90, 0.50, -0.24)], 0.022, segs=10, steps=8)
        hose(bm, DARK, [(s * 0.74, 0.74, 0.72), (s * 0.94, 0.58, 0.38), (s * 1.02, 0.48, 0.04), (s * 0.95, 0.46, -0.24)], 0.014, segs=8, steps=8)
    quadrant(bm, (-0.47, 0.46, -0.410))
    close("CockpitTieFrame", bm, ms)
    sticks(ms, 0.20, 0.54, -0.475, yoke=True)
    throttle(ms, (-0.47, 0.46, -0.410))
    export("tie")


def build_freighter():
    """Firespray, U-Wing and Outrigger: broad worn dashboard, five windows, overhead switch panel, leather."""
    clear_scene()
    ms = mats((0.50, 0.46, 0.40), (0.55, 0.38, 0.12), (0.155, 0.075, 0.036))
    bm = bmesh.new()
    edges = [-98, -70, -45, -17, 17, 45, 70, 98]
    hood = [(1.25, -0.165, FRAME), (0.92, -0.172, PANEL), (0.895, -0.212, DARK), (0.925, -0.216, DARK), (0.900, -0.228, ACCENT), (0.892, -0.248, PANEL), (0.785, -0.478, DARK), (0.77, -0.492, PANEL), (0.45, -0.510, DARK), (0.43, -0.98, DARK)]
    pt = tub(hood, edges)
    seams(bm, pt, edges[1:-1], [(0.898, -0.230), (0.783, -0.478)], BRASS)
    roll(bm, pt, edges, 0.922, -0.166, 0.034)
    top, low = hood[5], hood[6]
    f, w, h = facet(bm, pt, -17, 17, top, low, 3)
    radar(f, 0.28, 0.195)
    for s, seed in ((-1, 25), (1, 29)):
        f, w, h = facet(bm, pt, *sorted((s * 17, s * 45)), top, low, seed)
        f.plate(w - 0.024, h - 0.014, 0, 0)
        f.dial(0.046, -s * 0.128, 0.052)
        f.dial(0.046, -s * 0.020, 0.052, CYAN if s < 0 else RED)
        f.screen(0.100, 0.086, s * 0.108, 0.050, "wave" if s < 0 else "ship", GREEN if s < 0 else CYAN)
        f.toggles(6, -s * 0.110, -0.030)
        f.buttons(7, 3, -s * 0.108, -0.082, lit=0.35)
        f.knob(0.018, s * 0.030, -0.060, METAL)
        f.knob(0.018, s * 0.082, -0.060, METAL)
        f.guard(s * 0.140, -0.060)
        f, w, h = facet(bm, pt, *sorted((s * 45, s * 70)), top, low, seed + 1)
        f.plate(w - 0.024, h - 0.014, 0, 0)
        f.screen(0.170, 0.110, -s * 0.070, 0.042, "text" if s < 0 else "grid", AMBER)
        for k in range(5):
            f.slider(0.115, s * (0.055 + k * 0.026), 0.042, (AMBER, GREEN, CYAN, AMBER, RED)[k])
        f.toggles(11, 0.0, -0.066)
        f, w, h = facet(bm, pt, *sorted((s * 70, s * 98)), top, low, seed + 2)
        f.plate(w - 0.024, h - 0.014, 0, 0)
        f.buttons(10, 6, -s * 0.09, 0.030, lit=0.25)
        f.dial(0.050, s * 0.080, 0.045)
        add_box(bm, PANEL, (0.170, 0.160, 0.050), (s * 0.28, 0.565, -0.488), bevel=0.012)
        add_box(bm, BRASS, (0.130, 0.004, 0.008), (s * 0.28, 0.484, -0.480), bevel=0.001)
        hose(bm, COPPER, [(s * 0.40, 0.66, -0.49), (s * 0.43, 0.52, -0.475), (s * 0.48, 0.40, -0.50), (s * 0.56, 0.28, -0.49)], 0.010, segs=8, steps=5)
        # window posts and the padded side wall
        a, b = (s * 0.395, 0.930, -0.165), (s * 0.330, 0.800, 0.430)
        c, d = (s * 0.900, 0.560, -0.165), (s * 0.740, 0.500, 0.450)
        strut(bm, [a, b], 0.052, 0.044)
        strut(bm, [c, d], 0.078, 0.050)
        strut(bm, [b, d, (s * 0.80, 0.0, 0.50)], 0.080, 0.050)
        strut(bm, [a, c, (s * 1.08, 0.05, -0.165)], 0.052, 0.040, bolts=False)
        strut(bm, [(s * 1.08, 0.10, -0.165), (s * 0.86, 0.10, 0.48)], 0.09, 0.05)
        lamp(bm, AMBER, (s * 0.345, 0.775, 0.375), (s * 0.70, 0.500, 0.385), 0.007)
    strut(bm, [(-0.330, 0.800, 0.435), (0.330, 0.800, 0.435)], 0.080, 0.050)
    # overhead panel, sloping back over the pilot
    f = Face(bm, (0, 0.580, 0.520), 0, -58, 41)
    f.box(FRAME, 0.560, 0.300, 0, 0, -0.050, 0.000, 0.012)
    f.plate(0.530, 0.270, 0, 0)
    f.toggles(9, -0.150, -0.095)
    f.toggles(9, 0.085, -0.095)
    f.buttons(8, 3, -0.165, -0.035, lit=0.45)
    f.dial(0.034, -0.020, -0.032)
    f.dial(0.034, 0.065, -0.032, CYAN)
    f.buttons(6, 3, 0.180, -0.035, lit=0.45)
    f.guard(0.236, -0.092)
    f.screen(0.180, 0.080, -0.120, 0.060, "bars", AMBER)
    f.buttons(10, 4, 0.110, 0.060, lit=0.2)
    # lucky dice on a chain, hung from the top bar
    sway = Vector((0.225, 0.775, 0.400))
    for q, (dz, dx) in enumerate(((0.092, -0.010), (0.112, 0.012))):
        e = sway + Vector((dx, 0, -dz))
        rod(bm, BRASS, sway, e, 0.0014, 6)
        add_box(bm, BRASS, (0.019, 0.019, 0.019), e, (24, 35 + q * 20, 15), bevel=0.003)
    quadrant(bm, (-0.62, 0.50, -0.385))
    close("CockpitFreighterFrame", bm, ms)
    sticks(ms, 0.28, 0.56, -0.465, yoke=True)
    throttle(ms, (-0.62, 0.50, -0.385))
    export("freighter")


def build_capital_bridge():
    """Helm of a capital ship: tall slanted bridge windows, a crescent console, two crew stations further forward."""
    clear_scene()
    ms = mats((0.40, 0.43, 0.48), (0.12, 0.20, 0.34), (0.050, 0.055, 0.065))
    bm = bmesh.new()
    # the bridge window: sill, slanted mullions, lintel with lamps
    span = (-2.60, -1.62, -0.78, 0.78, 1.62, 2.60)
    y = lambda x, up: 2.35 - 0.16 * abs(x) ** 1.4 + (0.30 if up else 0.0)
    for x0, x1 in zip(span, span[1:]):
        strut(bm, [(x0, y(x0, True), 1.22), (x1, y(x1, True), 1.22)], 0.20, 0.12)
        strut(bm, [(x0, y(x0, False), -0.44), (x1, y(x1, False), -0.44)], 0.15, 0.12)
        lamp(bm, WHITE, (x0 * 0.985, y(x0, True) - 0.12, 1.06), (x1 * 0.985, y(x1, True) - 0.12, 1.06), 0.020)
    for x in span:
        strut(bm, [(x, y(x, False), -0.44), (x * 0.97, y(x, True), 1.22)], 0.105 if abs(x) < 1 else 0.13, 0.10)
    for s in (-1, 1):            # side walls and ceiling close the room
        wall(FRAME, [(s * x, yy, z) for x, yy, z in ((2.56, 1.75, 1.3), (2.56, 1.75, -1.2), (2.7, -0.4, -1.2), (2.7, -0.4, 1.3))])
        for k in range(4):
            yy = 1.55 - k * 0.45
            strut(bm, [(s * 2.52, yy, -1.1), (s * 2.52, yy, 1.25)], 0.10, 0.10, bolts=False, inward=(-s, 0, 0))
            lamp(bm, CYAN, (s * 2.50, yy - 0.22, 0.05), (s * 2.50, yy - 0.22, 0.60), 0.016)
    wall(FRAME, ((-2.7, 2.7, 1.30), (2.7, 2.7, 1.30), (2.7, -0.4, 1.34), (-2.7, -0.4, 1.34)))
    wall(DARK, ((-2.7, 2.7, -1.15), (2.7, 2.7, -1.15), (2.7, -0.4, -1.15), (-2.7, -0.4, -1.15)))
    for a, b in zip(span, span[1:]):      # wall under the window
        wall(PANEL, ((a, y(a, False), -0.44), (b, y(b, False), -0.44), (b, y(b, False), -1.15), (a, y(a, False), -1.15)))
    # crew stations below the window, screens facing the captain
    for s in (-1, 1):
        for q, x in enumerate((0.98, 1.72)):
            f = Face(bm, (s * x, 1.62 - q * 0.22, -0.52), s * (14 + q * 14), 18, 50 + q + s)
            f.box(PANEL, 0.640, 0.340, 0, 0, -0.080, 0.0, 0.020)
            f.screen(0.260, 0.180, -0.150, 0.040, ("grid", "bars")[q], CYAN)
            f.screen(0.200, 0.110, 0.130, 0.075, ("text", "wave")[q], AMBER)
            f.buttons(10, 3, 0.130, -0.045, 0.022, 0.015, 0.4)
            f.buttons(12, 2, -0.150, -0.110, 0.022, 0.015, 0.3)
    # helm: crescent desk with a brass rail
    edges = [-84, -60, -38, -16, 16, 38, 60, 84]
    desk = [(0.880, -0.268, FRAME), (0.860, -0.250, FRAME), (0.830, -0.262, PANEL), (0.705, -0.480, DARK), (0.690, -0.498, PANEL), (0.44, -0.510, DARK), (0.42, -1.10, DARK)]
    pt = tub([(0.880, -1.10, FRAME)] + desk, edges)
    seams(bm, pt, edges[1:-1], [(0.830, -0.262), (0.705, -0.480)])
    span2 = [edges[0] + (edges[-1] - edges[0]) * i / 14 for i in range(15)]
    for a, b in zip(span2, span2[1:]):
        rod(bm, BRASS, pt(0.900, -0.208, a), pt(0.900, -0.208, b), 0.011, 10)
    for a in span2[::2]:
        rod(bm, METAL, pt(0.900, -0.208, a), pt(0.875, -0.262, a), 0.008, 8)
    top, low = desk[2], desk[3]
    f, w, h = facet(bm, pt, -16, 16, top, low, 3)
    radar(f, 0.29, 0.195)
    for s, seed in ((-1, 35), (1, 39)):
        f, w, h = facet(bm, pt, *sorted((s * 16, s * 38)), top, low, seed)
        f.plate(w - 0.020, h - 0.014, 0, 0)
        f.screen(0.215, 0.100, 0.0, 0.048, "ship" if s < 0 else "bars", CYAN)
        f.buttons(12, 3, 0.0, -0.060, lit=0.40, colours=(CYAN, CYAN, WHITE, AMBER))
        f, w, h = facet(bm, pt, *sorted((s * 38, s * 60)), top, low, seed + 1)
        f.plate(w - 0.020, h - 0.014, 0, 0)
        f.screen(0.110, 0.140, -s * 0.062, 0.022, "text", CYAN)
        f.dial(0.036, s * 0.050, 0.052)
        f.dial(0.036, s * 0.050, -0.042, CYAN)
        f.slider(0.150, s * 0.108, 0.010, CYAN)
        f, w, h = facet(bm, pt, *sorted((s * 60, s * 84)), top, low, seed + 2)
        f.plate(w - 0.020, h - 0.014, 0, 0)
        f.buttons(12, 7, 0, 0.0, lit=0.3, colours=(CYAN, WHITE, AMBER, RED))
        add_box(bm, PANEL, (0.130, 0.130, 0.050), (s * 0.24, 0.545, -0.490), bevel=0.012)
    quadrant(bm, (-0.44, 0.44, -0.400))
    close("CockpitCapitalBridge", bm, ms)
    sticks(ms, 0.24, 0.54, -0.465)
    throttle(ms, (-0.44, 0.44, -0.400))
    export("capital_bridge")


BUILD = {"fighter": build_fighter, "tie": build_tie, "freighter": build_freighter, "capital_bridge": build_capital_bridge}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in BUILD] or BUILD:
        BUILD[name]()
