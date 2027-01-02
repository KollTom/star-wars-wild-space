"""
Star Wars: Wild Space — walkable medium ships (Firespray, YT-1300, U-Wing, Outrigger).
Run: blender --background --python tools/blender_scripts/build_medium_ships.py [-- firespray yt1300 uwing wildspace_custom]

Bow is +Y (Godot -Z), feet at Z 0, so Godot (x, y, z) = Blender (x, z, -y).
The cabins are laid out around scripts/flight/ship_catalog.gd (stations, cabin_bounds, exit_local, cockpit_pos,
turret_seats). Names the game looks up: BoardingRamp (hinge), Canopy / CockpitDome (hidden in first person),
CockpitRadarScreen (live radar, YT-1300 only). Turret guns are added by the game on top of the pedestals.
"""
import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from aaa_ship_lib import (
    clear_scene, make_pbr_mat, add_box, add_cyl, add_sphere, add_torus, finalize_mesh, export_glb,
)

ROOT = os.path.dirname(os.path.dirname(SCRIPT_DIR))
OUT_DIR = os.path.join(ROOT, "assets", "models", "ships")
TEX = os.path.join(ROOT, "assets", "textures", "ships")

FLOOR = 0.24
IVORY, SLATE, GUN, CRIMSON, COBALT, OLIVE, TAN, GLASS, CYAN, AMBER, BRASS, GRATE, PADDED, LEATHER, CONSOLE, RUG, \
    COPPER, BACTA, SCREEN, RUBBER, MIRROR = range(21)


def ship_mats():
    def tex(name, key, metallic, roughness, tint=(1, 1, 1, 1), **kw):
        return make_pbr_mat(name, key, tex_dir=TEX, metallic=metallic, roughness=roughness, tint=tint, **kw)

    def glow(name, col, strength):
        return make_pbr_mat(name, None, tint=(col[0] * 0.1, col[1] * 0.1, col[2] * 0.1, 1.0), roughness=0.3,
                            metallic=0.0, emission=((*col, 1.0), strength))
    return [
        tex("HullIvory", "hull_plated_ivory", 0.22, 0.56),
        tex("HullSlate", "hull_imperial_slate", 0.54, 0.44),
        tex("HullGunmetal", "hull_gunmetal_ribbed", 0.74, 0.40),
        tex("HullCrimson", "hull_painted_crimson", 0.20, 0.52),
        tex("HullCobalt", "hull_painted_cobalt", 0.22, 0.50),
        tex("HullOlive", "hull_painted_olive", 0.28, 0.56),
        tex("HullTan", "hull_plated_ivory", 0.22, 0.60, tint=(0.80, 0.60, 0.36, 1.0)),
        make_pbr_mat("CanopyGlass", None, tint=(0.05, 0.09, 0.13, 1.0), metallic=0.85, roughness=0.10),
        glow("GlowCyan", (0.16, 0.66, 1.0), 1.7),
        glow("GlowAmber", (1.0, 0.54, 0.18), 1.7),
        make_pbr_mat("TrimBrass", None, tint=(0.62, 0.46, 0.24, 1.0), metallic=0.84, roughness=0.36),
        tex("DeckGrating", "cabin_grated_floor", 0.74, 0.46),
        tex("PaddedBulkhead", "cabin_padded_wall", 0.0, 0.88),
        tex("TuftedLeather", "cabin_tufted_leather", 0.0, 0.52, tint=(0.62, 0.50, 0.44, 1.0)),
        tex("ConsolePanel", "cockpit_console_panel", 0.56, 0.38, use_emission_map=True, em_strength=1.6),
        tex("CorellianRug", "cabin_woven_rug", 0.0, 0.95),
        make_pbr_mat("PipeCopper", None, tint=(0.52, 0.28, 0.16, 1.0), metallic=0.84, roughness=0.40),
        glow("GlowBacta", (0.06, 0.62, 0.42), 0.55),
        glow("GlowScreen", (0.03, 0.20, 0.27), 0.7),
        make_pbr_mat("RubberSeal", None, tint=(0.035, 0.037, 0.042, 1.0), metallic=0.1, roughness=0.75),
        make_pbr_mat("MirrorGlass", None, tint=(0.62, 0.70, 0.74, 1.0), metallic=1.0, roughness=0.06),
    ]


# ------------------------------------------------------------------ surface kit

class Hull:
    """Superellipse tube through stations (pos, side_offset, height_offset, half_width, half_up, half_down, exponent).

    axis 'y': length along Y, section in X/Z.  axis 'z': length along Z, section in X/Y (offset2 is Y).
    axis 'x': length along X, section in Y/Z (side_offset is Y).
    surf(u, v): u 0..1 along the length, v 0..1 around, v 0.25 being the top (or +Y / front for axis 'z').
    """

    def __init__(self, axis, stations):
        self.axis, self.st = axis, stations

    def params(self, u):
        s = self.st
        f = min(max(u, 0.0), 1.0) * (len(s) - 1)
        i = min(int(f), len(s) - 2)
        t = f - i
        p0, p1, p2, p3 = s[max(i - 1, 0)], s[i], s[i + 1], s[min(i + 2, len(s) - 1)]
        out = [p1[0] + (p2[0] - p1[0]) * t]
        for k in range(1, 7):  # monotone cubic: smooth but never overshoots into the cabin
            a, b, c, d = p0[k], p1[k], p2[k], p3[k]
            m1 = (c - a) * 0.5 if (b - a) * (c - b) > 0 else 0.0
            m2 = (d - b) * 0.5 if (c - b) * (d - c) > 0 else 0.0
            lim = 3 * abs(c - b)
            m1, m2 = max(-lim, min(lim, m1)), max(-lim, min(lim, m2))
            out.append((2 * t ** 3 - 3 * t * t + 1) * b + (t ** 3 - 2 * t * t + t) * m1
                       + (-2 * t ** 3 + 3 * t * t) * c + (t ** 3 - t * t) * m2)
        return out

    def _place(self, pos, a, b):
        return Vector({'y': (a, pos, b), 'z': (a, b, pos), 'x': (pos, a, b)}[self.axis])

    def center(self, u):
        p = self.params(u)
        return self._place(p[0], p[1], p[2])

    def __call__(self, u, v):
        pos, o1, o2, w, hu, hd, e = self.params(u)
        a = math.tau * v
        c, s = math.cos(a), math.sin(a)
        c = math.copysign(abs(c) ** (2 / e), c)
        s = math.copysign(abs(s) ** (2 / e), s)
        return self._place(pos, o1 + w * c, o2 + (hu if s > 0 else hd) * s)

    def normal(self, u, v, d=0.004):
        n = (self(min(u + d, 1), v) - self(max(u - d, 0), v)).cross(self(u, v + d) - self(u, v - d))
        out = self(u, v) - self.center(u)
        if n.length < 1e-9:
            n = out
        n.normalize()
        return n if n.dot(out) >= 0 else -n


def quad(bm, mat, vs, smooth=True):
    vs = list(dict.fromkeys(vs))
    if len(vs) >= 3:
        f = bm.faces.new(vs)
        f.material_index, f.smooth = mat, smooth


def tube(bm, mat, hull, nu=20, nv=32, cap=None, end=None):
    """Closed solid of a whole hull; cap / end are the materials of its first / last face."""
    rings = [[bm.verts.new(hull(i / nu, k / nv)) for k in range(nv)] for i in range(nu + 1)]
    for a, b in zip(rings, rings[1:]):
        for k in range(nv):
            quad(bm, mat, (a[k], a[(k + 1) % nv], b[(k + 1) % nv], b[k]))
    quad(bm, mat if cap is None else cap, rings[0], False)
    quad(bm, mat if end is None else end, rings[-1], False)


def arch(bm, mat, hull, inner, inner_mats, y0, y1, nu=14, sub=3, v0=-0.12):
    """Hollow cabin tunnel: outer skin from `hull` (v0 over the top to the other side), inner skin from the
    polyline `inner` [(x, z), ...] (right wall bottom, over the ceiling, to left wall bottom)."""
    pts, mats = [], []
    for (a, b), m in zip(zip(inner, inner[1:]), inner_mats):
        for k in range(sub):
            t = k / sub
            pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            mats.append(m)
    pts.append(inner[-1])
    n = len(pts)
    rows = []
    for i in range(nu + 1):
        u = i / nu
        y = y0 + (y1 - y0) * u
        rows.append(([bm.verts.new(hull(u, v0 + (0.5 - 2 * v0) * k / (n - 1))) for k in range(n)],
                     [bm.verts.new((x, y, z)) for x, z in pts]))
    for (o0, i0), (o1, i1) in zip(rows, rows[1:]):
        for k in range(n - 1):
            quad(bm, mat, (o0[k], o0[k + 1], o1[k + 1], o1[k]))
            quad(bm, mats[k], (i0[k], i1[k], i1[k + 1], i0[k + 1]), False)
        for k in (0, n - 1):
            quad(bm, GUN, (o0[k], o1[k], i1[k], i0[k]), False)
    for o, inn in (rows[0], rows[-1]):
        for k in range(n - 1):
            quad(bm, GUN, (o[k], inn[k], inn[k + 1], o[k + 1]), False)


def rib(bm, mat, inner, y, depth=0.16, thick=0.07):
    """Portal frame hugging the cabin lining, so it never narrows the walkway."""
    def inset(x, z):
        return x - math.copysign(thick, x), z - (thick if z > 2.0 else 0.0)
    rows = [([bm.verts.new((x, yy, z)) for x, z in inner],
             [bm.verts.new((inset(x, z)[0], yy, inset(x, z)[1])) for x, z in inner]) for yy in (y - depth / 2, y + depth / 2)]
    (o0, i0), (o1, i1) = rows
    n = len(inner)
    for k in range(n - 1):
        quad(bm, mat, (o0[k], o0[k + 1], o1[k + 1], o1[k]), False)
        quad(bm, mat, (i0[k], i1[k], i1[k + 1], i0[k + 1]), False)
        quad(bm, mat, (o0[k], i0[k], i0[k + 1], o0[k + 1]), False)
        quad(bm, mat, (o1[k], o1[k + 1], i1[k + 1], i1[k]), False)
    for k in (0, n - 1):
        quad(bm, mat, (o0[k], o1[k], i1[k], i0[k]), False)


def patch(bm, mat, hull, u0, u1, v0, v1, lift=0.03, nu=None, nv=None, chamfer=0.03, mirror=False):
    """Raised armour plate that follows the hull surface, with chamfered edges."""
    nu = nu or max(1, round((u1 - u0) * 14))
    nv = nv or max(1, round((v1 - v0) * 30))
    size = max(0.05, (hull(u1, v0) - hull(u0, v0)).length)
    girth = max(0.05, (hull(u0, v1) - hull(u0, v0)).length)
    cu, cv = min(0.3, chamfer / size) * (u1 - u0), min(0.3, chamfer / girth) * (v1 - v0)
    for sx in ((1, -1) if mirror else (1,)):
        def ring_pt(u, v, d):
            p = hull(u, v) + hull.normal(u, v) * d
            return bm.verts.new((p.x * sx, p.y, p.z))
        top = [[ring_pt(u0 + cu + (u1 - u0 - 2 * cu) * i / nu, v0 + cv + (v1 - v0 - 2 * cv) * k / nv, lift)
                for k in range(nv + 1)] for i in range(nu + 1)]
        bot = [[ring_pt(u0 + (u1 - u0) * i / nu, v0 + (v1 - v0) * k / nv, -0.03)
                for k in range(nv + 1)] for i in range(nu + 1)]
        for i in range(nu):
            for k in range(nv):
                quad(bm, mat, (top[i][k], top[i + 1][k], top[i + 1][k + 1], top[i][k + 1]))
                quad(bm, mat, (bot[i][k], bot[i][k + 1], bot[i + 1][k + 1], bot[i + 1][k]))
        for i in range(nu):
            for k in (0, nv):
                quad(bm, mat, (top[i][k], bot[i][k], bot[i + 1][k], top[i + 1][k]), False)
        for k in range(nv):
            for i in (0, nu):
                quad(bm, mat, (top[i][k], top[i][k + 1], bot[i][k + 1], bot[i][k]), False)


def plating(bm, hull, u0, u1, v0, v1, cols, rows, mats, seed, skip=0.12, mirror=True, gap=0.05):
    """Irregular armour tiling. `mats` is a weighted list of material indices."""
    rng = random.Random(seed)
    us = [u0 + (u1 - u0) * i / cols for i in range(cols + 1)]
    vs = [v0 + (v1 - v0) * i / rows for i in range(rows + 1)]
    used = set()
    for i in range(cols):
        for k in range(rows):
            if (i, k) in used:
                continue
            w = 2 if i + 1 < cols and (i + 1, k) not in used and rng.random() < 0.38 else 1
            h = 2 if w == 1 and k + 1 < rows and rng.random() < 0.25 else 1
            used.update((i + a, k + b) for a in range(w) for b in range(h))
            if rng.random() < skip:
                continue
            du, dv = (us[1] - us[0]) * gap, (vs[1] - vs[0]) * gap
            patch(bm, rng.choice(mats), hull, us[i] + du, us[i + w] - du, vs[k] + dv, vs[k + h] - dv,
                  lift=rng.uniform(0.018, 0.045), chamfer=0.02, mirror=mirror)


def greebles(bm, seed, x0, x1, y0, y1, z, n, mats=(GUN, SLATE, BRASS), up=1, tall=0.14, mirror=True):
    """Machinery clutter on a flat deck: small boxes and pipes."""
    rng = random.Random(seed)
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        sx, sy, h = rng.uniform(0.1, 0.42), rng.uniform(0.12, 0.6), rng.uniform(0.05, tall)
        m, pipe = rng.choice(mats), rng.random() < 0.3
        for s in ((1, -1) if mirror else (1,)):
            if pipe:
                add_cyl(bm, m, h * 0.42, sy * 2.2, (x * s, y, z + up * h * 0.35), (90, 0, 0), segs=8)
            else:
                add_box(bm, m, (sx, sy, h), (x * s, y, z + up * h * 0.4), bevel=0.015)


def engine(bm, x, y, z, r, glow, depth=0.7, segs=24, body=GUN):
    """Thruster bell facing -Y, its lip at y."""
    prof = [(r * 1.02, depth), (r * 1.12, depth * 0.45), (r * 1.08, 0.04), (r * 0.98, 0.0), (r * 0.90, 0.05), (r * 0.70, depth * 0.55)]
    rings = [[bm.verts.new((x + math.cos(a) * pr, y + d, z + math.sin(a) * pr))
              for a in (math.tau * k / segs for k in range(segs))] for pr, d in prof]
    for i in range(len(rings) - 1):
        for k in range(segs):
            quad(bm, body if i != 2 else BRASS, (rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]))
    quad(bm, body, rings[0], False)
    quad(bm, glow, rings[-1], False)
    for k in range(6):
        a = math.tau * k / 6
        add_box(bm, body, (r * 0.62, depth * 0.30, r * 0.025), (x + math.cos(a) * r * 0.45, y + depth * 0.40, z + math.sin(a) * r * 0.45),
                (0, -math.degrees(a), 0), bevel=0)
    add_cyl(bm, body, r * 0.10, depth * 0.55, (x, y + depth * 0.36, z), (90, 0, 0), segs=12, r2=r * 0.18)


def gear(bm, x, y, top, size=(0.8, 1.1)):
    """Landing leg: pad on Z 0, twin pistons, knee brace."""
    add_box(bm, GUN, (size[0], size[1], 0.10), (x, y, 0.05), bevel=0.03, taper_x=0.86, taper_y=0.86)
    add_box(bm, SLATE, (size[0] * 0.56, size[1] * 0.6, 0.12), (x, y, 0.14), bevel=0.03)
    for dy in (-0.16, 0.16):
        add_cyl(bm, BRASS, 0.055, top - 0.1, (x, y + dy, (top + 0.1) / 2 + 0.05), segs=10)
    add_cyl(bm, GUN, 0.12, (top - 0.1) * 0.5, (x, y, top - (top - 0.1) * 0.22), segs=12)


def ramp(mats, width, length, hinge):
    """BoardingRamp hinge: lies on the ground at rotation 0, the game swings it shut in flight."""
    pivot = bpy.data.objects.new("BoardingRamp", None)
    bpy.context.scene.collection.objects.link(pivot)
    pivot.location = hinge
    bm = bmesh.new()
    tilt = math.degrees(math.atan2(hinge[2], length))
    def at(x, d, up):
        a = math.radians(tilt)
        return (x, -d * math.cos(a), -hinge[2] * d / length + up)
    add_box(bm, GUN, (width, length, 0.09), at(0, length / 2, 0.0), (tilt, 0, 0), bevel=0.02)
    add_box(bm, GRATE, (width - 0.5, length - 0.16, 0.03), at(0, length / 2, 0.05), (tilt, 0, 0), bevel=0.0)
    for k in range(1, 8):
        add_box(bm, SLATE, (width - 0.56, 0.05, 0.02), at(0, length * k / 8, 0.07), (tilt, 0, 0), bevel=0.0)
    for s in (-1, 1):
        add_box(bm, SLATE, (0.12, length, 0.16), at(s * (width / 2 + 0.03), length / 2, 0.06), (tilt, 0, 0), bevel=0.03)
        add_box(bm, AMBER, (0.05, length * 0.86, 0.02), at(s * (width / 2 - 0.15), length / 2, 0.065), (tilt, 0, 0), bevel=0.0)
        add_cyl(bm, BRASS, 0.07, 0.3, (s * (width / 2 - 0.05), -0.02, -0.02), (0, 90, 0), segs=12)
    finish("BoardingRampMesh", bm, mats, parent=pivot)


def finish(name, bm, mats, uv_scale=0.30, parent=None):
    obj = finalize_mesh(name, bm, mats, uv_scale=uv_scale, parent=parent)
    me = obj.data
    me.set_sharp_from_angle(angle=math.radians(38))
    # finalize_mesh shades per face; use the smooth normals so curved hulls don't band
    col = me.color_attributes[0].data
    for i, n in enumerate(me.corner_normals):
        a = 0.72 + 0.28 * max(0.0, n.vector.z * 0.5 + 0.5)
        col[i].color = (a, a, a, 1.0)
    return obj


def save(ship):
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons)
    print("TRIS", ship, tris)
    export_glb(os.path.join(OUT_DIR, "ship_%s.glb" % ship))


# ------------------------------------------------------------------ cabin kit

def lining(hw, top):
    """Cabin cross-section and its materials: wainscot, padding, slate cove, ceiling."""
    pts = [(hw, 0.2), (hw, 0.86), (hw, 1.98), (hw - 0.42, top), (-hw + 0.42, top), (-hw, 1.98), (-hw, 0.86), (-hw, 0.2)]
    return pts, [SLATE, PADDED, SLATE, SLATE, SLATE, PADDED, SLATE]


def cabin_shell(bm, hw, top, y0, y1, rib_ys, lane=0.8):
    """Deck, ribs, light coves, pipes shared by the three arch-shaped cabins."""
    pts, _ = lining(hw, top)
    ln, cy = y1 - y0, (y0 + y1) / 2
    add_box(bm, GUN, (hw * 2 + 0.5, ln, 0.18), (0, cy, 0.13), bevel=0.02)
    add_box(bm, GRATE, (lane * 2, ln - 0.04, 0.03), (0, cy, FLOOR - 0.015), bevel=0.0)
    for s in (-1, 1):
        add_box(bm, SLATE, (hw - lane - 0.07, ln - 0.04, 0.03), (s * (hw + lane + 0.07) / 2, cy, FLOOR - 0.015), bevel=0.0)
        add_box(bm, AMBER, (0.035, ln - 0.3, 0.02), (s * (lane + 0.035), cy, FLOOR - 0.012), bevel=0.0)
        # brass rail between wainscot and padding, pipes up in the cove
        add_box(bm, BRASS, (0.03, ln - 0.1, 0.04), (s * (hw - 0.015), cy, 0.88), bevel=0.0)
        add_cyl(bm, COPPER, 0.035, ln - 0.1, (s * (hw - 0.13), cy, 2.03), (90, 0, 0), segs=8)
        add_cyl(bm, GUN, 0.05, ln - 0.1, (s * (hw - 0.24), cy, 2.17), (90, 0, 0), segs=8)
        # light cove panels between ribs
        edges = [y0] + list(rib_ys) + [y1]
        for a, b in zip(edges, edges[1:]):
            if b - a > 0.7:
                add_box(bm, GUN, (0.30, b - a - 0.34, 0.06), (s * 0.62, (a + b) / 2, top - 0.02), bevel=0.02)
                add_box(bm, AMBER, (0.12, b - a - 0.52, 0.03), (s * 0.62, (a + b) / 2, top - 0.05), bevel=0.0)
    add_box(bm, SLATE, (hw * 2, 0.06, 1.85), (0, y1 - 0.03, 1.07), bevel=0.0)  # closes the corners the round nose leaves
    for y in rib_ys:
        rib(bm, GUN, pts, y)


def door_frame(bm, mat, hw_out, y, top, z_out, door_hw=1.3, door_top=2.55):
    """Rear bulkhead with the walk-through opening and a lit threshold."""
    w = hw_out - door_hw
    for s in (-1, 1):
        add_box(bm, mat, (w, 0.34, z_out - 0.2), (s * (door_hw + w / 2), y, (z_out + 0.2) / 2), bevel=0.06)
        add_box(bm, GUN, (0.12, 0.46, door_top - 0.2), (s * (door_hw + 0.02), y, (door_top + 0.2) / 2), bevel=0.03)
        add_box(bm, AMBER, (0.03, 0.05, door_top - 0.7), (s * (door_hw - 0.045), y - 0.1, (door_top + 0.3) / 2), bevel=0.0)
        add_box(bm, CONSOLE, (0.22, 0.04, 0.3), (s * (door_hw + 0.34), y + 0.18, 1.45), bevel=0.01)
    add_box(bm, mat, (door_hw * 2 + 0.2, 0.34, z_out - door_top), (0, y, (z_out + door_top) / 2), bevel=0.04)
    add_box(bm, GUN, (door_hw * 2 + 0.3, 0.46, 0.12), (0, y, door_top + 0.03), bevel=0.03)


def seat(bm, x, y, facing=0.0):
    """Pilot chair looking along +Y; facing in degrees turns it."""
    def at(dx, dy, z):
        a = math.radians(facing)
        return (x + dx * math.cos(a) - dy * math.sin(a), y + dx * math.sin(a) + dy * math.cos(a), z)
    add_cyl(bm, GUN, 0.26, 0.06, at(0, 0, FLOOR + 0.03), segs=16)
    add_cyl(bm, BRASS, 0.07, 0.22, at(0, 0, FLOOR + 0.15), segs=10)
    add_box(bm, GUN, (0.60, 0.58, 0.08), at(0, 0, 0.50), (0, 0, facing), bevel=0.03)
    add_box(bm, LEATHER, (0.54, 0.54, 0.14), at(0, 0.02, 0.60), (0, 0, facing), bevel=0.05, segs=2, smooth=True)
    add_box(bm, GUN, (0.56, 0.08, 0.86), at(0, -0.31, 0.96), (8, 0, facing) if facing == 0 else (0, 0, facing), bevel=0.03)
    add_box(bm, LEATHER, (0.48, 0.12, 0.62), at(0, -0.24, 0.98), (8, 0, facing) if facing == 0 else (0, 0, facing), bevel=0.05, segs=2, smooth=True)
    add_box(bm, LEATHER, (0.30, 0.11, 0.18), at(0, -0.29, 1.42), (0, 0, facing), bevel=0.04, segs=2, smooth=True)
    for s in (-1, 1):
        add_box(bm, GUN, (0.08, 0.40, 0.06), at(s * 0.33, 0.02, 0.80), (0, 0, facing), bevel=0.02)


def helm(bm, y, hw=1.15):
    """Flight console facing the seat behind it (screens look toward -Y)."""
    add_box(bm, GUN, (hw * 2, 0.50, 0.62), (0, y + 0.12, 0.53), bevel=0.05)
    add_box(bm, CONSOLE, (hw * 2 - 0.12, 0.46, 0.05), (0, y - 0.02, 0.90), (26, 0, 0), bevel=0.01)
    add_box(bm, SLATE, (hw * 2 + 0.06, 0.22, 0.10), (0, y + 0.26, 1.04), bevel=0.03)
    for x, w in ((0, 0.62), (-hw * 0.62, 0.46), (hw * 0.62, 0.46)):
        add_box(bm, GUN, (w + 0.08, 0.06, 0.38), (x, y + 0.26, 1.27), (-12, 0, 0), bevel=0.02)
        add_box(bm, SCREEN if x == 0 else CONSOLE, (w, 0.02, 0.30), (x, y + 0.225, 1.27), (-12, 0, 0), bevel=0.0)
    for s in (-1, 1):
        add_box(bm, GUN, (0.30, 0.62, 0.50), (s * (hw - 0.10), y - 0.36, 0.48), bevel=0.04)
        add_box(bm, CONSOLE, (0.24, 0.54, 0.03), (s * (hw - 0.10), y - 0.36, 0.745), bevel=0.0)
    add_cyl(bm, GUN, 0.025, 0.30, (0, y - 0.30, 0.98), (-24, 0, 0), segs=8)
    add_box(bm, LEATHER, (0.34, 0.05, 0.05), (0, y - 0.36, 1.12), bevel=0.02)


def holo_table(bm, x, y, r=0.36):
    """Mission table station: round plotting pedestal with a wireframe planet."""
    add_cyl(bm, GUN, r * 0.8, 0.08, (x, y, FLOOR + 0.04), segs=20)
    add_cyl(bm, SLATE, r * 0.45, 0.62, (x, y, 0.58), segs=16, r2=r * 0.6)
    add_cyl(bm, GUN, r, 0.10, (x, y, 0.93), segs=24)
    add_torus(bm, BRASS, r, 0.028, (x, y, 0.98), maj_segs=28, min_segs=6)
    add_cyl(bm, SCREEN, r * 0.82, 0.02, (x, y, 0.985), segs=24)
    for rot in ((0, 0, 0), (90, 0, 0), (90, 0, 60), (90, 0, 120)):
        add_torus(bm, CYAN, r * 0.5, 0.005, (x, y, 1.32), rot, maj_segs=20, min_segs=4)
    add_torus(bm, AMBER, r * 0.72, 0.005, (x, y, 1.32), (18, 10, 0), maj_segs=24, min_segs=4)


def slicing_desk(bm, x, side):
    """Slicing terminal against the wall; side is +1 for starboard. x is the wall face."""
    def put(cx, y, z, size, mat, rot=(0, 0, 0), bevel=0.02):
        add_box(bm, mat, size, (x[0] - side * cx, x[1] + y, z), rot, bevel=bevel)
    put(0.26, 0, 0.55, (0.50, 1.10, 0.62), GUN, bevel=0.04)
    put(0.30, 0, 0.90, (0.52, 1.14, 0.06), SLATE)
    put(0.40, 0, 0.945, (0.24, 0.72, 0.03), CONSOLE, (0, side * -6, 0), 0.0)
    put(0.08, 0, 1.36, (0.12, 1.10, 0.74), GUN, bevel=0.03)
    put(0.135, -0.26, 1.42, (0.02, 0.46, 0.50), SCREEN, bevel=0.0)
    put(0.135, 0.27, 1.42, (0.02, 0.46, 0.50), CONSOLE, bevel=0.0)
    for k, w in enumerate((0.34, 0.22, 0.30, 0.14, 0.26, 0.34)):
        put(0.148, -0.26 + side * (0.17 - w / 2), 1.60 - k * 0.07, (0.006, w, 0.016), AMBER if k == 3 else CYAN, bevel=0.0)
    for k in range(16):
        put(0.44 + 0.08 * (k // 8), -0.28 + 0.08 * (k % 8), 0.955, (0.045, 0.05, 0.03), (IVORY, SLATE, CRIMSON, IVORY)[k * 7 % 4], (0, side * -6, 0), 0.0)
    for k in range(5):
        add_cyl(bm, COPPER if k % 2 else RUBBER, 0.018, 0.5, (x[0] - side * 0.07, x[1] - 0.44 + k * 0.05, 1.95), segs=6)


def workbench(bm, x, y, side, ln=2.0):
    """Weapon bench along a wall. x is the wall face, side +1 starboard."""
    cx = x - side * 0.36
    add_box(bm, SLATE, (0.72, ln, 0.08), (cx, y, 0.98), bevel=0.02)
    add_box(bm, RUBBER, (0.50, ln * 0.6, 0.012), (cx - side * 0.05, y, 1.025), bevel=0.0)
    for dy in (-ln / 2 + 0.24, ln / 2 - 0.24):
        add_box(bm, GUN, (0.62, 0.40, 0.72), (cx, y + dy, 0.60), bevel=0.03)
        for z in (0.44, 0.64, 0.84):
            add_box(bm, SLATE, (0.02, 0.32, 0.15), (cx - side * 0.315, y + dy, z), bevel=0.01)
            add_box(bm, BRASS, (0.03, 0.12, 0.02), (cx - side * 0.335, y + dy, z), bevel=0.0)
    # tool wall
    add_box(bm, GUN, (0.05, ln, 0.78), (x - side * 0.03, y, 1.50), bevel=0.01)
    add_box(bm, AMBER, (0.05, ln * 0.7, 0.03), (x - side * 0.12, y, 1.93), bevel=0.0)
    add_box(bm, GUN, (0.14, ln * 0.74, 0.05), (x - side * 0.10, y, 1.97), bevel=0.01)
    for k, (h, m) in enumerate([(0.34, BRASS), (0.26, SLATE), (0.40, COPPER), (0.30, BRASS), (0.36, SLATE)]):
        yy = y - ln * 0.36 + k * ln * 0.10
        add_box(bm, m, (0.025, 0.035, h), (x - side * 0.075, yy, 1.72 - h / 2), bevel=0.008)
        add_box(bm, m, (0.03, 0.10, 0.05), (x - side * 0.075, yy, 1.72), bevel=0.012)
    # rifle on hooks, vice, parts tray, monitor
    add_cyl(bm, RUBBER, 0.018, 0.62, (x - side * 0.09, y + ln * 0.26, 1.60), (90, 0, 0), segs=8)
    add_box(bm, GUN, (0.05, 0.34, 0.09), (x - side * 0.09, y + ln * 0.20, 1.57), bevel=0.012)
    add_box(bm, LEATHER, (0.045, 0.20, 0.12), (x - side * 0.09, y + ln * 0.08, 1.54), bevel=0.015)
    add_box(bm, GUN, (0.16, 0.12, 0.12), (cx - side * 0.16, y - ln * 0.30, 1.08), bevel=0.02)
    add_cyl(bm, BRASS, 0.014, 0.24, (cx - side * 0.26, y - ln * 0.30, 1.09), (0, 90, 0), segs=8)
    add_box(bm, OLIVE, (0.24, 0.34, 0.06), (cx, y + ln * 0.30, 1.05), bevel=0.01)
    add_box(bm, GUN, (0.10, 0.44, 0.32), (x - side * 0.14, y - ln * 0.02, 1.24), bevel=0.02)
    add_box(bm, CONSOLE, (0.02, 0.38, 0.26), (x - side * 0.195, y - ln * 0.02, 1.24), bevel=0.0)


def bacta_tank(bm, bx, by):
    """Healing tank with its status screen on the -X side."""
    add_cyl(bm, GUN, 0.74, 0.30, (bx, by, 0.36), segs=28, r2=0.66)
    add_cyl(bm, GUN, 0.62, 0.32, (bx, by, 2.44), segs=28, r2=0.70)
    add_cyl(bm, BACTA, 0.50, 1.80, (bx, by, 1.40), segs=28)
    for z in (0.54, 0.92, 1.88, 2.26):
        add_torus(bm, BRASS if z in (0.54, 2.26) else SLATE, 0.53, 0.035, (bx, by, z), maj_segs=28, min_segs=6)
    for k in range(4):
        a = math.radians(k * 90 + 45)
        add_cyl(bm, SLATE, 0.04, 1.86, (bx + math.cos(a) * 0.58, by + math.sin(a) * 0.58, 1.40), segs=8)
    add_box(bm, GUN, (0.10, 0.42, 0.52), (bx - 0.72, by, 1.05), (0, -14, 0), bevel=0.03)
    add_box(bm, CONSOLE, (0.02, 0.36, 0.42), (bx - 0.78, by, 1.05), (0, -14, 0), bevel=0.0)


def reactor(bm, hx, hy):
    """Hyperdrive core behind cage doors, front toward -X."""
    add_cyl(bm, GUN, 0.62, 0.32, (hx, hy, 0.36), segs=24, r2=0.52)
    add_cyl(bm, GUN, 0.52, 0.34, (hx, hy, 2.42), segs=24, r2=0.62)
    add_cyl(bm, CYAN, 0.30, 1.76, (hx, hy, 1.40), segs=20)
    for z in (0.66, 0.96, 1.26, 1.56, 1.86, 2.16):
        add_torus(bm, SLATE if z not in (0.66, 2.16) else BRASS, 0.44, 0.055, (hx, hy, z), maj_segs=24, min_segs=6)
    for dy in (-0.72, 0.72):
        add_box(bm, GUN, (0.10, 0.10, 2.3), (hx - 0.72, hy + dy, 1.36), bevel=0.02)
        add_box(bm, GUN, (1.4, 0.06, 2.3), (hx, hy + dy * 1.03, 1.36), bevel=0.01)
    for z in (0.32, 2.48):
        add_box(bm, GUN, (0.10, 1.5, 0.12), (hx - 0.72, hy, z), bevel=0.02)
    for k in range(1, 8):
        add_cyl(bm, SLATE, 0.014, 2.1, (hx - 0.72, hy - 0.72 + k * 0.18, 1.40), segs=6)
    for z in (0.9, 1.4, 1.9):
        add_box(bm, SLATE, (0.03, 1.36, 0.03), (hx - 0.72, hy, z), bevel=0.0)


def sabacc_lounge(bm, tx, ty):
    """Curved tufted booth, pedestal table, rug."""
    add_box(bm, RUG, (3.0, 2.7, 0.02), (tx - 0.25, ty + 0.10, 0.225), bevel=0.0)
    for k in range(7):
        deg = 64 + k * 19
        a = math.radians(deg)
        x, y = tx + math.cos(a) * 1.55, ty + math.sin(a) * 1.55
        ca, sa = math.cos(a), math.sin(a)
        add_box(bm, GUN, (0.58, 0.60, 0.24), (x, y, 0.34), (0, 0, deg - 90), bevel=0.02)
        add_box(bm, LEATHER, (0.60, 0.62, 0.20), (x - ca * 0.02, y - sa * 0.02, 0.56), (0, 0, deg - 90), bevel=0.07, segs=2, smooth=True)
        add_box(bm, LEATHER, (0.70, 0.18, 0.66), (x + ca * 0.32, y + sa * 0.32, 0.92), (0, 0, deg - 90), bevel=0.07, segs=2, smooth=True)
        add_box(bm, BRASS, (0.72, 0.05, 0.04), (x + ca * 0.36, y + sa * 0.36, 1.26), (0, 0, deg - 90), bevel=0.01)
    add_cyl(bm, GUN, 0.42, 0.06, (tx, ty, 0.25), segs=24)
    add_cyl(bm, SLATE, 0.18, 0.62, (tx, ty, 0.58), segs=18, r2=0.26)
    add_cyl(bm, GUN, 0.74, 0.10, (tx, ty, 0.93), segs=32)
    add_torus(bm, BRASS, 0.74, 0.035, (tx, ty, 0.96), maj_segs=36, min_segs=6)
    for k in range(16):  # checkered playfield
        a = math.radians(k * 22.5)
        add_box(bm, AMBER if k % 2 else RUBBER, (0.17, 0.12, 0.012), (tx + math.cos(a) * 0.52, ty + math.sin(a) * 0.52, 0.985), (0, 0, k * 22.5), bevel=0.0)
        if k % 4 == 1:
            add_cyl(bm, CYAN, 0.045, 0.20, (tx + math.cos(a) * 0.52, ty + math.sin(a) * 0.52, 1.10), segs=8, r2=0.015)
    add_cyl(bm, SCREEN, 0.26, 0.012, (tx, ty, 0.985), segs=24)
    for rot in ((22, 18, 0), (-55, 42, 0), (78, 12, 0)):
        add_torus(bm, AMBER, 0.24, 0.005, (tx, ty, 1.42), rot, maj_segs=24, min_segs=4)
    add_sphere(bm, AMBER, 0.045, (tx, ty, 1.42), segs=10, rings=8)


def wardrobe(bm, x, y):
    """Mirror on a port wall whose face is at x."""
    add_box(bm, GUN, (0.20, 1.06, 2.0), (x + 0.10, y, 1.24), bevel=0.04)
    add_box(bm, BRASS, (0.04, 0.92, 1.78), (x + 0.21, y, 1.24), bevel=0.01)
    add_box(bm, MIRROR, (0.03, 0.82, 1.66), (x + 0.23, y, 1.24), bevel=0.0)
    add_box(bm, AMBER, (0.05, 0.82, 0.04), (x + 0.24, y, 2.18), bevel=0.0)


def turret_hatch(bm, x, y, ceil):
    """Gunner station: floor plate, ceiling hatch, retracted ladder kept above head height."""
    add_cyl(bm, SLATE, 0.46, 0.012, (x, y, FLOOR + 0.004), segs=24)
    add_torus(bm, CYAN, 0.42, 0.014, (x, y, FLOOR + 0.006), maj_segs=28, min_segs=4)
    add_cyl(bm, GUN, 0.60, 0.10, (x, y, ceil - 0.04), segs=24)
    add_torus(bm, BRASS, 0.52, 0.045, (x, y, ceil - 0.09), maj_segs=28, min_segs=6)
    add_cyl(bm, RUBBER, 0.46, 0.02, (x, y, ceil - 0.10), segs=24)
    for s in (-1, 1):
        add_box(bm, SLATE, (0.04, 0.04, ceil - 2.32), (x + s * 0.2, y + 0.2, (ceil + 2.32) / 2), bevel=0.0)
    for z in (2.36, 2.52):
        add_cyl(bm, BRASS, 0.016, 0.4, (x, y + 0.2, z), (0, 90, 0), segs=8)


def pedestal(bm, x, y, z0, z1, r=0.56):
    """Dorsal turret mount: the game's gun ring sits on its top."""
    add_cyl(bm, SLATE, r * 1.65, (z1 - z0) * 0.45, (x, y, z0 + (z1 - z0) * 0.225), segs=24, r2=r * 1.35)
    add_cyl(bm, GUN, r * 1.2, (z1 - z0) * 0.55, (x, y, z1 - (z1 - z0) * 0.275), segs=24, r2=r)
    add_torus(bm, BRASS, r * 1.36, 0.035, (x, y, z0 + (z1 - z0) * 0.45), maj_segs=28, min_segs=6)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        add_box(bm, SLATE, (0.09, 0.09, (z1 - z0) * 0.5), (x + math.cos(a) * r * 1.12, y + math.sin(a) * r * 1.12, z1 - (z1 - z0) * 0.32),
                (0, 0, math.degrees(a)), bevel=0.02)


def crate(bm, x, y, size=(0.6, 0.6, 0.5), mat=OLIVE, z=FLOOR):
    add_box(bm, mat, size, (x, y, z + size[2] / 2), bevel=0.04)
    add_box(bm, GUN, (size[0] + 0.03, size[1] + 0.03, 0.06), (x, y, z + size[2] * 0.72), bevel=0.01)
    add_box(bm, BRASS, (size[0] + 0.05, 0.10, 0.08), (x, y, z + size[2] * 0.72), bevel=0.01)


# ------------------------------------------------------------------ Firespray

def build_firespray():
    clear_scene()
    mats = ship_mats()
    bm = bmesh.new()
    top, hw = 2.74, 2.48
    pts, imats = lining(hw, top)

    base = Hull('y', [  # rounded "iron" base around the bounty bay
        (-3.40, 0, 1.55, 3.35, 1.62, 1.35, 3.2),
        (-2.00, 0, 1.55, 3.78, 1.70, 1.38, 3.0),
        (-0.40, 0, 1.55, 3.92, 1.72, 1.38, 2.9),
        (1.40, 0, 1.55, 3.72, 1.68, 1.36, 2.9),
        (3.00, 0, 1.55, 3.20, 1.52, 1.32, 3.2),
    ])
    arch(bm, OLIVE, base, pts, imats, -3.40, 3.00)
    plating(bm, base, 0.02, 0.98, -0.10, 0.19, 8, 5, [OLIVE, OLIVE, OLIVE, TAN, SLATE], 11)
    nose = Hull('y', [
        (2.98, 0, 1.55, 3.20, 1.52, 1.32, 3.2),
        (3.60, 0, 1.45, 2.92, 1.34, 1.20, 3.0),
        (4.25, 0, 1.28, 2.36, 0.98, 0.98, 2.7),
        (4.75, 0, 1.10, 1.55, 0.50, 0.62, 2.4),
    ])
    tube(bm, OLIVE, nose, 8, 36, SLATE)
    plating(bm, nose, 0.05, 0.80, 0.0, 0.22, 3, 4, [OLIVE, OLIVE, TAN], 5)
    patch(bm, CRIMSON, nose, 0.12, 0.86, 0.225, 0.275, lift=0.05)
    for s in (-1, 1):
        patch(bm, CRIMSON, base, 0.10, 0.62, 0.012 if s > 0 else 0.448, 0.052 if s > 0 else 0.488, lift=0.06)
        # chin blasters
        add_box(bm, GUN, (0.46, 1.0, 0.42), (s * 1.15, 4.35, 0.78), bevel=0.08)
        add_cyl(bm, GUN, 0.10, 1.3, (s * 1.15, 5.10, 0.80), (90, 0, 0), segs=14)
        add_cyl(bm, BRASS, 0.14, 0.34, (s * 1.15, 5.78, 0.80), (90, 0, 0), segs=14)
        add_cyl(bm, RUBBER, 0.07, 0.02, (s * 1.15, 5.955, 0.80), (90, 0, 0), segs=12)
        for sy in (-2.3, 2.1):
            gear(bm, s * 2.95, sy, 0.62)
        engine(bm, s * 2.42, -4.02, 1.62, 0.84, AMBER, depth=0.66)
        greebles(bm, 21 + s, s * 1.0, s * 2.9, 2.0, 2.7, 3.14, 5, mirror=False, tall=0.10)
    door_frame(bm, OLIVE, hw, -3.34, top, top)
    add_box(bm, GUN, (6.0, 0.9, 0.16), (0, -3.0, 0.16), bevel=0.04)

    # neck and head: the tall tower, set back so the cockpit bulges out of its face
    neck = Hull('z', [
        (2.95, 0, -0.10, 2.90, 2.35, 2.55, 3.4),
        (3.45, 0, -0.05, 2.50, 2.16, 2.26, 3.3),
        (4.30, 0, 0.02, 2.24, 2.02, 2.00, 3.3),
        (5.60, 0, 0.02, 2.14, 1.92, 1.86, 3.3),
        (6.90, 0, -0.08, 1.98, 1.76, 1.68, 3.3),
        (7.80, 0, -0.22, 1.66, 1.44, 1.42, 3.2),
        (8.36, 0, -0.36, 1.12, 0.94, 0.98, 2.8),
    ])
    tube(bm, SLATE, neck, 24, 36)
    # v 0.25 is the front (+Y), 0.0 / 0.5 the sides, 0.75 the back
    plating(bm, neck, 0.10, 0.96, -0.23, 0.12, 9, 6, [SLATE, SLATE, SLATE, TAN, OLIVE, GUN], 7)
    patch(bm, OLIVE, neck, 0.0, 0.10, -0.24, 0.24, lift=0.08, nu=2, nv=18, mirror=True)
    for v in (0.0, 0.5):
        patch(bm, CRIMSON, neck, 0.70, 0.80, v - 0.05, v + 0.05, lift=0.06)
    for k in range(7):  # spine radiator
        patch(bm, GUN, neck, 0.20 + k * 0.085, 0.255 + k * 0.085, 0.71, 0.79, lift=0.10)
    add_box(bm, GUN, (0.70, 0.5, 3.4), (0, -2.02, 4.95), (9, 0, 0), bevel=0.08)
    for s in (-1, 1):
        add_cyl(bm, COPPER, 0.06, 3.6, (s * 0.55, -2.02, 4.9), (9, 0, 0), segs=10)
    pedestal(bm, 0, -0.4, 8.25, 9.13, 0.54)
    # tractor / torpedo ports under the cockpit
    for s in (-1, 1):
        add_cyl(bm, GUN, 0.24, 0.5, (s * 0.8, 2.18, 3.75), (90, 0, 0), segs=18)
        add_cyl(bm, RUBBER, 0.17, 0.02, (s * 0.8, 2.44, 3.75), (90, 0, 0), segs=18)
        add_cyl(bm, BRASS, 0.05, 1.5, (s * 1.45, 1.62, 6.9), (0, 0, 0), segs=8)
    # canopy surround
    add_torus(bm, GUN, 1.50, 0.13, (0, 1.92, 5.45), (90, 0, 0), maj_segs=36, min_segs=8)

    # side stabiliser wings on gimbal hubs
    for s in (-1, 1):
        add_cyl(bm, GUN, 0.78, 1.5, (s * 2.85, 0, 4.55), (0, 90, 0), segs=28)
        add_torus(bm, BRASS, 0.80, 0.07, (s * 3.52, 0, 4.55), (0, 90, 0), maj_segs=28, min_segs=6)
        wing = Hull('x', [
            (s * 3.40, 0, 4.55, 0.42, 1.30, 1.30, 3.2),
            (s * 3.90, 0, 4.45, 0.40, 2.05, 2.10, 3.4),
            (s * 4.90, 0, 4.20, 0.30, 1.85, 2.05, 3.4),
            (s * 5.60, 0, 3.98, 0.20, 1.45, 1.70, 3.2),
            (s * 5.92, 0, 3.90, 0.10, 1.05, 1.30, 2.6),
        ])
        tube(bm, TAN, wing, 12, 28)
        for v0, v1 in ((0.03, 0.12), (0.14, 0.22), (-0.12, -0.02), (-0.22, -0.14)):
            for a, b in ((0.26, 0.50), (0.53, 0.80)):
                patch(bm, TAN if (v0 + a) % 0.2 > 0.05 else SLATE, wing, a, b, v0, v1, lift=0.03)
                patch(bm, TAN, wing, a, b, 0.5 - v1, 0.5 - v0, lift=0.03)
        for y in (-0.36, 0.36):
            add_box(bm, CRIMSON, (0.9, 0.05, 0.26), (s * 4.6, y, 4.55), bevel=0.015)
            for k in range(4):
                add_box(bm, GUN, (0.06, 0.06, 1.0), (s * (4.30 + k * 0.2), y * 0.94, 3.1), bevel=0.01)

    # cabin
    cabin_shell(bm, hw, top, -3.3, 3.0, (-2.55, -0.95, 1.05, 2.45))
    helm(bm, 2.62)
    seat(bm, 0, 1.62)
    turret_hatch(bm, 0, -0.6, top)
    workbench(bm, -hw, -0.55, -1, 2.0)
    holo_table(bm, -1.72, 1.35)
    slicing_desk(bm, (hw, -0.05), 1)
    for y in (-1.75, 1.55):  # carbonite slabs
        add_box(bm, GUN, (0.24, 1.02, 2.0), (hw - 0.14, y, 1.26), bevel=0.05)
        add_box(bm, SLATE, (0.12, 0.80, 1.74), (hw - 0.27, y, 1.26), bevel=0.03)
        body = Hull('z', [(0.55, 0, y, 0.10, 0.17, 0.17, 2.2), (1.05, 0, y, 0.12, 0.20, 0.20, 2.2), (1.35, 0, y, 0.13, 0.27, 0.27, 2.4),
                          (1.62, 0, y, 0.12, 0.27, 0.27, 2.6), (1.72, 0, y, 0.09, 0.08, 0.08, 2.0), (1.86, 0, y, 0.13, 0.11, 0.11, 2.0), (1.98, 0, y, 0.05, 0.05, 0.05, 2.0)])
        body.st = [(z, hw - 0.33, b, c, d, e, f) for z, _, b, c, d, e, f in body.st]
        tube(bm, SLATE, body, 14, 14)
        for dy in (-0.2, 0.2):
            add_box(bm, SLATE, (0.07, 0.12, 0.10), (hw - 0.38, y + dy, 1.42), bevel=0.03)
        add_box(bm, CYAN, (0.03, 0.06, 0.30), (hw - 0.28, y + 0.455, 1.35), bevel=0.0)
        add_box(bm, CONSOLE, (0.03, 0.10, 0.24), (hw - 0.27, y - 0.455, 1.35), bevel=0.0)
    crate(bm, -2.05, -2.55, (0.62, 0.7, 0.52))
    crate(bm, -2.10, -2.55, (0.44, 0.5, 0.36), TAN, FLOOR + 0.52)
    for k, y in enumerate((-1.95, -2.75)):  # weapon lockers aft port
        add_box(bm, GUN, (0.10, 0.62, 0.9), (-hw + 0.05, y, 1.55), bevel=0.02)

    finish("FiresprayHull", bm, mats)
    cbm = bmesh.new()
    dome = Hull('y', [
        (1.70, 0, 5.45, 1.50, 1.50, 1.50, 2.2), (2.30, 0, 5.45, 1.46, 1.44, 1.46, 2.2),
        (2.95, 0, 5.42, 1.20, 1.14, 1.20, 2.2), (3.40, 0, 5.38, 0.78, 0.72, 0.78, 2.2), (3.58, 0, 5.36, 0.30, 0.28, 0.30, 2.0)])
    tube(cbm, GLASS, dome, 12, 32)
    for v in (0.0, 0.125, 0.25, 0.375, 0.5, 0.75):
        patch(cbm, GUN, dome, 0.12, 0.97, v - 0.010, v + 0.010, lift=0.035, nu=10, nv=1)
    patch(cbm, GUN, dome, 0.50, 0.55, 0.0, 0.5, lift=0.035, nu=1, nv=20)
    patch(cbm, GUN, dome, 0.50, 0.55, 0.5, 1.0, lift=0.035, nu=1, nv=20)
    finish("CockpitDome", cbm, mats)
    ramp(mats, 2.45, 3.0, (0, -3.40, FLOOR))
    save("firespray")


# ------------------------------------------------------------------ U-Wing

def build_uwing():
    clear_scene()
    mats = ship_mats()
    bm = bmesh.new()
    top, hw = 2.66, 1.98
    pts, imats = lining(hw, top)
    body = Hull('y', [
        (-3.60, 0, 1.60, 2.30, 1.36, 1.38, 4.4),
        (-2.40, 0, 1.60, 2.46, 1.46, 1.40, 4.2),
        (0.00, 0, 1.60, 2.50, 1.48, 1.40, 4.0),
        (2.00, 0, 1.60, 2.46, 1.46, 1.40, 4.0),
        (3.20, 0, 1.60, 2.32, 1.34, 1.36, 3.6),
    ])
    arch(bm, IVORY, body, pts, imats, -3.60, 3.20)
    plating(bm, body, 0.02, 0.98, 0.135, 0.215, 7, 2, [IVORY, IVORY, SLATE], 3)
    patch(bm, COBALT, body, 0.03, 0.97, 0.228, 0.272, lift=0.05, nu=10, nv=2)
    plating(bm, body, 0.02, 0.27, -0.09, 0.11, 2, 3, [IVORY, IVORY, GUN], 8)
    plating(bm, body, 0.78, 0.98, -0.09, 0.11, 2, 3, [IVORY, COBALT, IVORY], 9)
    for s in (-1, 1):  # sliding troop doors: panel, windows, rails, handle
        x = s * 2.49
        add_box(bm, IVORY, (0.12, 3.10, 1.92), (x, -0.05, 1.46), bevel=0.05)
        add_box(bm, COBALT, (0.14, 3.00, 0.22), (x, -0.05, 0.86), bevel=0.02)
        for y in (-0.80, 0.70):
            add_box(bm, GUN, (0.15, 0.92, 0.58), (x, y, 1.86), bevel=0.05)
            add_box(bm, GLASS, (0.17, 0.76, 0.42), (x, y, 1.86), bevel=0.04)
        for z in (0.42, 2.48):
            add_box(bm, GUN, (0.18, 4.3, 0.08), (x, -0.35, z), bevel=0.02)
        add_box(bm, BRASS, (0.20, 0.08, 0.42), (x, 1.30, 1.40), bevel=0.02)
        for y in (-2.7, 2.5):
            gear(bm, s * 1.95, y, 0.50, (0.6, 0.9))

    # nose tub; the windscreen above it is its own mesh
    nose = Hull('y', [
        (3.18, 0, 1.60, 2.32, 1.34, 1.36, 3.6),
        (3.80, 0, 1.50, 2.14, 1.30, 1.22, 3.0),
        (4.40, 0, 1.30, 1.92, 0.74, 0.98, 2.8),
        (5.60, 0, 1.12, 1.66, 0.36, 0.76, 2.6),
        (6.90, 0, 1.00, 1.28, 0.28, 0.56, 2.5),
        (7.70, 0, 0.94, 0.72, 0.18, 0.32, 2.3),
    ])
    tube(bm, IVORY, nose, 16, 32, SLATE)
    plating(bm, nose, 0.22, 0.90, -0.12, 0.06, 5, 2, [IVORY, IVORY, COBALT, SLATE], 4)
    add_box(bm, GUN, (0.9, 0.9, 0.22), (0, 6.6, 0.42), bevel=0.05)
    for s in (-1, 1):
        add_cyl(bm, GUN, 0.05, 0.9, (s * 0.3, 7.5, 0.55), (90, 0, 0), segs=10)
        # shoulder fairings that carry the wings
        shoulder = Hull('y', [
            (-3.5, s * 2.62, 2.02, 0.42, 0.48, 0.42, 3.0), (-2.0, s * 2.74, 2.05, 0.58, 0.56, 0.46, 3.0),
            (0.2, s * 2.70, 2.10, 0.50, 0.50, 0.38, 2.8), (2.6, s * 2.48, 2.08, 0.34, 0.36, 0.28, 2.6), (3.6, s * 2.30, 2.0, 0.12, 0.14, 0.12, 2.2)])
        tube(bm, IVORY, shoulder, 14, 20)
        patch(bm, COBALT, shoulder, 0.15, 0.80, 0.22, 0.28, lift=0.03, nu=8)
        # aft swept wings: airfoil section, chord along Y
        wing = Hull('x', [
            (s * 2.40, -1.75, 2.10, 1.45, 0.20, 0.18, 2.4), (s * 4.40, -2.35, 2.16, 1.22, 0.17, 0.14, 2.4),
            (s * 6.80, -3.20, 2.24, 0.98, 0.13, 0.11, 2.4), (s * 8.70, -4.00, 2.32, 0.74, 0.09, 0.08, 2.4), (s * 9.15, -4.25, 2.34, 0.50, 0.05, 0.05, 2.2)])
        tube(bm, IVORY, wing, 14, 24)
        for v0, v1 in ((0.13, 0.24), (0.26, 0.37)):
            for a, b, m in ((0.14, 0.36, IVORY), (0.38, 0.60, COBALT), (0.62, 0.70, IVORY), (0.72, 0.94, COBALT)):
                patch(bm, m, wing, a, b, v0, v1, lift=0.018)
                patch(bm, SLATE, wing, a, b, v0 + 0.5, v1 + 0.5, lift=0.015)
        add_cyl(bm, GUN, 0.08, 1.5, (s * 9.05, -3.75, 2.33), (90, 0, 0), segs=12)
        add_cyl(bm, GUN, 0.34, 0.62, (s * 2.72, -1.75, 2.12), segs=24)
        add_torus(bm, BRASS, 0.34, 0.04, (s * 2.72, -1.75, 2.44), maj_segs=24, min_segs=6)
        # forward strike arms
        arm = Hull('y', [
            (1.6, s * 2.55, 1.55, 0.26, 0.34, 0.34, 3.0), (3.4, s * 2.72, 1.55, 0.38, 0.32, 0.32, 3.0), (6.5, s * 2.92, 1.52, 0.33, 0.24, 0.24, 3.0),
            (9.2, s * 3.06, 1.50, 0.25, 0.17, 0.17, 3.0), (10.5, s * 3.12, 1.50, 0.15, 0.11, 0.11, 2.6)])
        tube(bm, IVORY, arm, 14, 18)
        for a, b, m in ((0.22, 0.42, COBALT), (0.45, 0.66, IVORY), (0.69, 0.90, COBALT)):
            patch(bm, m, arm, a, b, 0.17, 0.33, lift=0.02)
            patch(bm, SLATE, arm, a, b, -0.05, 0.05, lift=0.02)
            patch(bm, SLATE, arm, a, b, 0.45, 0.55, lift=0.02)
        add_cyl(bm, GUN, 0.045, 1.0, (s * 3.12, 10.7, 1.50), (90, 0, 0), segs=10)
        add_cyl(bm, BRASS, 0.07, 0.14, (s * 3.12, 11.15, 1.50), (90, 0, 0), segs=10)
        # stacked engines
        for z in (0.98, 2.14):
            pod = Hull('y', [
                (-4.7, s * 3.30, z, 0.52, 0.52, 0.52, 2.0), (-3.6, s * 3.30, z, 0.58, 0.58, 0.58, 2.0),
                (-1.9, s * 3.28, z, 0.54, 0.54, 0.54, 2.0), (-0.9, s * 3.26, z, 0.44, 0.44, 0.44, 2.0)])
            tube(bm, SLATE, pod, 10, 24, RUBBER, RUBBER)
            patch(bm, COBALT, pod, 0.62, 0.72, 0.0, 0.5, lift=0.025, nu=1, nv=12)
            patch(bm, COBALT, pod, 0.62, 0.72, 0.5, 1.0, lift=0.025, nu=1, nv=12)
            patch(bm, IVORY, pod, 0.12, 0.55, 0.10 if s > 0 else 0.40 - 0.14, 0.24 if s > 0 else 0.40, lift=0.03)
            add_torus(bm, GUN, 0.44, 0.07, (s * 3.26, -0.90, z), (90, 0, 0), maj_segs=24, min_segs=6)
            add_sphere(bm, GUN, 0.20, (s * 3.26, -0.95, z), (1, 1.6, 1), segs=14, rings=8)
            engine(bm, s * 3.30, -5.28, z, 0.50, AMBER, depth=0.62)
        add_box(bm, GUN, (0.5, 2.6, 0.7), (s * 2.86, -2.6, 1.56), bevel=0.08)
    door_frame(bm, IVORY, hw, -3.54, top, top, 1.24, 2.5)
    greebles(bm, 31, 0.75, 1.7, -3.2, -1.0, 3.07, 8, tall=0.10)
    greebles(bm, 33, 0.75, 1.6, 1.3, 2.6, 3.06, 4, tall=0.08)
    pedestal(bm, 0, 0.2, 3.02, 3.73, 0.54)

    # troop bay
    cabin_shell(bm, hw, top, -3.5, 3.2, (-2.75, -0.55, 1.15, 2.55), lane=0.72)
    helm(bm, 2.86, 1.05)
    seat(bm, 0, 1.92)
    turret_hatch(bm, 0, -0.4, top)
    for s, y0, y1 in ((1, -0.70, 1.75), (-1, -0.70, 1.75)):  # jump seats
        n = 4
        for k in range(n):
            y = y0 + 0.32 + k * (y1 - y0) / n
            add_box(bm, LEATHER, (0.44, 0.50, 0.10), (s * (hw - 0.30), y, 0.70), bevel=0.04, segs=2, smooth=True)
            add_box(bm, LEATHER, (0.10, 0.50, 0.62), (s * (hw - 0.10), y, 1.14), bevel=0.04, segs=2, smooth=True)
            add_box(bm, GUN, (0.40, 0.05, 0.05), (s * (hw - 0.26), y - 0.30, 0.92), bevel=0.01)
            for dy in (-0.13, 0.13):  # harness
                add_box(bm, OLIVE, (0.02, 0.05, 0.60), (s * (hw - 0.165), y + dy, 1.16), bevel=0.0)
            add_box(bm, BRASS, (0.03, 0.10, 0.08), (s * (hw - 0.17), y, 0.94), bevel=0.01)
        add_box(bm, GUN, (0.40, y1 - y0, 0.06), (s * (hw - 0.26), (y0 + y1) / 2, 0.62), bevel=0.01)
        for y in (y0 + 0.1, y1 - 0.1):
            add_box(bm, GUN, (0.30, 0.06, 0.40), (s * (hw - 0.22), y, 0.42), bevel=0.01)
        add_box(bm, SLATE, (0.30, y1 - y0, 0.24), (s * (hw - 0.24), (y0 + y1) / 2, 1.86), bevel=0.03)  # overhead stowage
        add_cyl(bm, BRASS, 0.02, 4.6, (s * 0.92, -0.2, 2.42), (90, 0, 0), segs=8)  # grab rails
        for y in (-2.2, -0.2, 1.8):
            add_cyl(bm, BRASS, 0.014, 0.22, (s * 0.92, y, 2.52), segs=6)
    slicing_desk(bm, (hw, -1.62), 1)
    holo_table(bm, -1.45, -1.55, 0.33)
    crate(bm, -1.55, -2.45, (0.62, 0.62, 0.46), COBALT)

    finish("UWingHull", bm, mats)
    cbm = bmesh.new()
    glass = Hull('y', [
        (3.55, 0, 1.62, 1.86, 1.12, 0.60, 2.8), (4.30, 0, 1.50, 1.80, 1.12, 0.40, 2.7),
        (5.30, 0, 1.30, 1.56, 1.06, 0.30, 2.5), (6.30, 0, 1.12, 1.26, 0.82, 0.24, 2.4), (7.05, 0, 1.02, 0.86, 0.46, 0.16, 2.3), (7.35, 0, 0.98, 0.42, 0.18, 0.10, 2.0)])
    tube(cbm, GLASS, glass, 14, 32)
    for v in (0.07, 0.16, 0.34, 0.43):
        patch(cbm, IVORY, glass, 0.10, 0.96, v - 0.010, v + 0.010, lift=0.035, nu=12, nv=1)
    for u in (0.02, 0.36, 0.64):
        patch(cbm, IVORY, glass, u, u + 0.045, 0.0, 0.5, lift=0.035, nu=1, nv=20)
    finish("Canopy", cbm, mats)
    ramp(mats, 2.35, 3.1, (0, -3.65, FLOOR))
    save("uwing")


# ------------------------------------------------------------------ Outrigger

def build_wildspace_custom():
    clear_scene()
    mats = ship_mats()
    bm = bmesh.new()
    top, hw = 2.74, 2.18
    pts, imats = lining(hw, top)
    body = Hull('y', [
        (-3.45, 0, 1.55, 2.50, 1.50, 1.34, 3.4),
        (-2.20, 0, 1.55, 2.74, 1.60, 1.36, 3.2),
        (0.00, 0, 1.55, 2.84, 1.62, 1.36, 3.0),
        (1.80, 0, 1.55, 2.74, 1.58, 1.36, 3.0),
        (3.10, 0, 1.52, 2.52, 1.46, 1.32, 3.0),
    ])
    arch(bm, OLIVE, body, pts, imats, -3.45, 3.10)
    plating(bm, body, 0.02, 0.98, -0.09, 0.20, 8, 5, [OLIVE, OLIVE, OLIVE, SLATE, TAN], 17)
    prow = Hull('y', [
        (3.08, 0, 1.52, 2.52, 1.46, 1.32, 3.0),
        (3.90, 0, 1.44, 2.30, 1.02, 1.16, 2.9),
        (5.20, 0, 1.30, 1.86, 0.74, 0.90, 2.8),
        (6.70, 0, 1.16, 1.24, 0.46, 0.60, 2.7),
        (7.70, 0, 1.06, 0.72, 0.24, 0.34, 2.5),
        (8.02, 0, 1.02, 0.34, 0.10, 0.16, 2.2),
    ])
    tube(bm, OLIVE, prow, 16, 32, SLATE)
    plating(bm, prow, 0.20, 0.92, -0.14, 0.16, 6, 4, [OLIVE, OLIVE, SLATE, TAN], 23)
    patch(bm, CRIMSON, prow, 0.56, 0.97, 0.215, 0.285, lift=0.045, nu=8, nv=3)
    for s in (-1, 1):
        patch(bm, CRIMSON, body, 0.06, 0.94, 0.045 if s > 0 else 0.435, 0.065 if s > 0 else 0.455, lift=0.06, nu=10)
        add_cyl(bm, GUN, 0.09, 2.0, (s * 1.35, 6.3, 0.72), (90, 0, 0), segs=12)
        add_cyl(bm, BRASS, 0.12, 0.3, (s * 1.35, 7.25, 0.72), (90, 0, 0), segs=12)
        add_box(bm, GUN, (0.42, 1.2, 0.34), (s * 1.40, 5.0, 0.76), bevel=0.07)
        for y in (-2.5, 2.3):
            gear(bm, s * 2.1, y, 0.50, (0.6, 0.9))
        # canard fins on the prow
        fin = Hull('x', [(s * 1.4, 5.3, 1.24, 0.70, 0.08, 0.08, 2.4), (s * 2.5, 4.9, 1.20, 0.46, 0.06, 0.06, 2.4), (s * 3.1, 4.65, 1.17, 0.26, 0.03, 0.03, 2.2)])
        tube(bm, SLATE, fin, 5, 16)
        # outrigger pylon
        pylon = Hull('x', [
            (s * 2.3, 0.10, 1.62, 1.95, 0.34, 0.32, 2.7), (s * 3.2, -0.45, 1.60, 1.60, 0.25, 0.24, 2.6),
            (s * 4.0, -0.95, 1.58, 1.36, 0.22, 0.22, 2.6), (s * 4.9, -1.30, 1.56, 1.24, 0.22, 0.22, 2.6)])
        tube(bm, SLATE, pylon, 10, 24)
        for a, b, m in ((0.16, 0.40, SLATE), (0.43, 0.66, OLIVE)):
            for v0, v1 in ((0.13, 0.24), (0.26, 0.37)):
                patch(bm, m, pylon, a, b, v0, v1, lift=0.02)
                patch(bm, GUN, pylon, a, b, v0 + 0.5, v1 + 0.5, lift=0.02)
        # nacelle
        nac = Hull('y', [
            (-3.70, s * 4.95, 1.58, 0.86, 0.86, 0.86, 2.1), (-2.40, s * 4.95, 1.58, 1.02, 1.02, 1.00, 2.2),
            (-0.60, s * 4.95, 1.58, 1.05, 1.05, 1.02, 2.3), (0.90, s * 4.95, 1.58, 0.94, 0.94, 0.92, 2.2), (1.70, s * 4.95, 1.58, 0.80, 0.80, 0.80, 2.1)])
        tube(bm, OLIVE, nac, 14, 28, RUBBER, RUBBER)
        outer = 0.0 if s > 0 else 0.5
        for a, b, m in ((0.06, 0.26, GUN), (0.29, 0.52, OLIVE), (0.55, 0.62, CRIMSON), (0.65, 0.88, OLIVE)):
            for dv in (-0.11, 0.0, 0.11):
                patch(bm, m, nac, a, b, outer + dv - 0.048, outer + dv + 0.048, lift=0.03)
            patch(bm, m if m != GUN else SLATE, nac, a, b, 0.20 if s > 0 else 0.22, 0.28 if s > 0 else 0.30, lift=0.03)
        add_torus(bm, GUN, 0.80, 0.11, (s * 4.95, 1.70, 1.58), (90, 0, 0), maj_segs=30, min_segs=8)
        add_sphere(bm, SLATE, 0.32, (s * 4.95, 1.62, 1.58), (1, 1.7, 1), segs=18, rings=10)
        for k in range(10):
            a = math.tau * k / 10
            add_box(bm, GUN, (0.46, 0.05, 0.10), (s * 4.95 + math.cos(a) * 0.54, 1.72, 1.58 + math.sin(a) * 0.54), (25, -math.degrees(a), 0), bevel=0.0)
        engine(bm, s * 4.95, -4.40, 1.58, 0.82, CYAN, depth=0.76)
        tail = Hull('z', [(2.45, s * 4.95, -2.10, 0.10, 0.95, 0.95, 2.4), (3.10, s * 5.05, -2.45, 0.07, 0.66, 0.66, 2.4), (3.70, s * 5.14, -2.80, 0.04, 0.38, 0.38, 2.2)])
        tube(bm, SLATE, tail, 6, 16)
        patch(bm, CRIMSON, tail, 0.60, 0.90, -0.12, 0.12, lift=0.012)
        patch(bm, CRIMSON, tail, 0.60, 0.90, 0.38, 0.62, lift=0.012)
        add_cyl(bm, COPPER, 0.06, 2.2, (s * 3.55, -1.9, 1.88), (90, 0, 0), segs=10)
    door_frame(bm, OLIVE, hw, -3.39, top, top)

    # dorsal spine carrying the turret
    spine = Hull('y', [
        (-3.20, 0, 3.02, 0.62, 0.34, 0.2, 2.8), (-1.60, 0, 3.04, 0.98, 0.66, 0.2, 2.8), (-0.20, 0, 3.04, 1.06, 0.76, 0.2, 2.8),
        (1.20, 0, 3.02, 0.90, 0.56, 0.2, 2.7), (2.50, 0, 2.94, 0.50, 0.20, 0.2, 2.5)])
    tube(bm, SLATE, spine, 14, 24)
    for a, b, m in ((0.06, 0.30, CRIMSON), (0.72, 0.94, CRIMSON)):
        patch(bm, m, spine, a, b, 0.19, 0.31, lift=0.025)
    plating(bm, spine, 0.05, 0.95, 0.03, 0.16, 6, 1, [SLATE, GUN, OLIVE], 41)
    pedestal(bm, 0, -0.4, 3.72, 4.43, 0.52)
    greebles(bm, 43, 1.15, 1.9, -2.6, 1.4, 3.13, 9, tall=0.12)

    # cabin
    cabin_shell(bm, hw, top, -3.35, 3.1, (-2.55, -0.55, 1.0, 2.45))
    helm(bm, 2.76)
    seat(bm, 0, 1.80)
    turret_hatch(bm, 0, -0.2, top)
    workbench(bm, hw, -0.85, 1, 1.9)
    slicing_desk(bm, (-hw, -0.95), -1)
    holo_table(bm, -1.62, 1.55)
    # crew bunk, forward starboard, with curtain rail and blanket
    add_box(bm, GUN, (0.86, 1.86, 0.26), (hw - 0.44, 1.32, 0.38), bevel=0.03)
    add_box(bm, LEATHER, (0.80, 1.78, 0.16), (hw - 0.44, 1.32, 0.58), bevel=0.06, segs=2, smooth=True)
    add_box(bm, RUG, (0.84, 1.05, 0.05), (hw - 0.44, 1.02, 0.67), bevel=0.02)
    add_box(bm, PADDED, (0.52, 0.34, 0.12), (hw - 0.46, 2.0, 0.71), bevel=0.05, segs=2, smooth=True)
    add_box(bm, SLATE, (0.36, 1.86, 0.30), (hw - 0.20, 1.32, 1.78), bevel=0.04)
    add_box(bm, AMBER, (0.04, 0.5, 0.03), (hw - 0.38, 1.9, 1.62), bevel=0.0)
    crate(bm, -1.75, -2.45, (0.64, 0.64, 0.50))
    crate(bm, -1.80, 0.32, (0.50, 0.50, 0.40), TAN)

    finish("OutriggerHull", bm, mats)
    cbm = bmesh.new()
    glass = Hull('y', [
        (2.35, 0, 3.00, 0.50, 0.12, 0.12, 2.4), (3.05, 0, 2.94, 1.08, 0.50, 0.12, 2.4), (3.90, 0, 2.50, 1.24, 1.02, 0.5, 2.3),
        (4.80, 0, 2.14, 1.06, 0.92, 0.5, 2.3), (5.60, 0, 1.94, 0.66, 0.36, 0.4, 2.2), (5.95, 0, 1.84, 0.26, 0.08, 0.2, 2.0)])
    tube(cbm, GLASS, glass, 14, 28)
    for v in (0.06, 0.17, 0.33, 0.44):
        patch(cbm, GUN, glass, 0.06, 0.96, v - 0.012, v + 0.012, lift=0.035, nu=12, nv=1)
    for u in (0.18, 0.42, 0.62):
        patch(cbm, GUN, glass, u, u + 0.04, 0.0, 0.5, lift=0.035, nu=1, nv=18)
    finish("Canopy", cbm, mats)
    ramp(mats, 2.45, 3.0, (0, -3.45, FLOOR))
    save("wildspace_custom")


# ------------------------------------------------------------------ YT-1300

CAB_X, CAB_Y = 3.80, 5.40
R_DISC, FRONT_CUT, REAR_CUT = 6.55, 5.46, 5.72


def cabin_radius(th):
    """Distance from the centre to the chamfered cabin wall."""
    c, s = abs(math.cos(th)), abs(math.sin(th))
    return min(CAB_X / max(c, 1e-6), CAB_Y / max(s, 1e-6), 8.85 / (1.3 * c + 0.95 * s))


def disc_radius(th):
    s = math.sin(th)
    return min(R_DISC, (FRONT_CUT if s > 0 else REAR_CUT) / max(abs(s), 1e-6))


def ring(bm, prof, mats, t0, t1, n, smooth=True):
    """Solid swept around Z. prof(th) gives a closed [(r, z), ...] outline; mats is one index per edge."""
    full = abs(t1 - t0) > 359.9
    rows = []
    for i in range(n if full else n + 1):
        th = math.radians(t0 + (t1 - t0) * i / n)
        rows.append([bm.verts.new((math.cos(th) * r, math.sin(th) * r, z)) for r, z in prof(th)])
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if full else [])
    m = len(rows[0])
    for a, b in pairs:
        for k in range(m):
            quad(bm, mats[k], (a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]), smooth)
    if not full:
        quad(bm, GUN, rows[0], False)
        quad(bm, GUN, rows[-1], False)


def cone_z(r):
    """Height of the dorsal saucer at radius r."""
    return 2.42 + (R_DISC - r) * 0.40 if r > 2.7 else 3.96


class Saucer:
    """Dorsal cone as a (u: radius, v: angle) surface for patch()/plating()."""
    axis = 'z'

    def __call__(self, u, v):
        th = math.tau * v
        r = 2.8 + (disc_radius(th) - 2.8) * u
        return Vector((math.cos(th) * r, math.sin(th) * r, cone_z(r)))

    def normal(self, u, v):
        th = math.tau * v
        return Vector((math.cos(th) * 0.4, math.sin(th) * 0.4, 1.0)).normalized()


def build_yt1300():
    clear_scene()
    mats = ship_mats()
    bm = bmesh.new()

    # --- saucer: dorsal shell (its underside is the cabin ceiling), rim trench, ventral shell
    def dorsal(th):
        R = disc_radius(th)
        return [(0.6, 3.96), (2.7, 3.96), (R, cone_z(R)), (R, cone_z(R) - 0.20), (2.6, 3.24), (0.6, 3.24)]
    ring(bm, dorsal, [SLATE, IVORY, GUN, SLATE, SLATE, GUN], 0, 360, 72)
    add_cyl(bm, GUN, 0.75, 0.70, (0, 0, 3.60), segs=24)

    def ventral(th):
        rc, R = cabin_radius(th) + 0.02, disc_radius(th)
        R = max(R, rc + 0.12)
        lip = 0.92 if math.sin(th) > 0.89 else 1.30  # low under the bow window, for the pilot's view
        return [(rc, 0.22), (rc, lip), (R, lip), (R, lip - 0.22), (rc + (R - rc) * 0.45, 0.46)]
    ring(bm, ventral, [GUN, GUN, GUN, IVORY, SLATE], -72, 252, 64)

    def trench(th):
        rc = cabin_radius(th) + 0.02
        R = max(disc_radius(th) - 0.34, rc + 0.08)
        return [(rc, 1.2), (rc, 2.5), (R, cone_z(R) - 0.1), (R, 1.2)]
    ring(bm, trench, [GUN] * 4, -73, 62, 30)
    ring(bm, trench, [GUN] * 4, 118, 253, 30)
    # trench machinery
    rng = random.Random(1300)
    for k in range(76):
        deg = -50 + rng.random() * 104
        for flip in (0, 1):
            th = math.radians(deg if not flip else 180 - deg)
            r = disc_radius(th) - 0.24
            if flip == 0:
                w, h, z, m = rng.uniform(0.12, 0.6), rng.uniform(0.08, 0.5), rng.uniform(1.42, 2.2), rng.choice([GUN, SLATE, SLATE, COPPER, IVORY])
            add_box(bm, m, (0.20, w, h), (math.cos(th) * r, math.sin(th) * r, z), (0, 0, math.degrees(th)), bevel=0.02)
    # sublight drive: glowing band either side of the ramp, louvred
    for a, b in ((-71, -36), (216, 251)):
        def drive(th):
            R = disc_radius(th)
            inner = max(R - 0.36, cabin_radius(th) + 0.1)
            return [(inner, 1.45), (inner, 2.24), (R - 0.10, 2.24), (R - 0.10, 1.45)]
        ring(bm, drive, [CYAN] * 4, a, b, 12)
        for k in range(13):
            th = math.radians(a + (b - a) * k / 12)
            R = disc_radius(th)
            add_box(bm, GUN, (0.26, 0.07, 1.0), (math.cos(th) * (R - 0.06), math.sin(th) * (R - 0.06), 1.84), (0, 0, math.degrees(th)), bevel=0.01)
        def louvre(th):
            R = disc_radius(th)
            return [(R - 0.2, 1.81), (R - 0.2, 1.87), (R + 0.02, 1.87), (R + 0.02, 1.81)]
        ring(bm, louvre, [SLATE] * 4, a, b, 12)
    add_box(bm, CYAN, (2.6, 0.05, 0.07), (0, -5.74, 2.70), bevel=0.0)

    # plating on the cone; front centre stays clean for the canopy brow
    skin = Saucer()
    plating(bm, skin, 0.06, 0.98, -0.245, 0.115, 4, 14, [IVORY, IVORY, IVORY, IVORY, SLATE, TAN], 77, skip=0.16)
    for v0, v1 in ((0.055, 0.085), (-0.115, -0.085)):
        patch(bm, CRIMSON, skin, 0.34, 0.92, v0, v1, lift=0.055, nu=3, nv=3, mirror=True)
    for k in range(6):  # six engine heat vents on the aft deck
        a = math.radians(222 + k * 19.2)
        x, y = math.cos(a) * 4.1, math.sin(a) * 4.1
        add_cyl(bm, GUN, 0.40, 0.12, (x, y, cone_z(4.1) + 0.05), (0, 0, 0), segs=20)
        add_torus(bm, SLATE, 0.40, 0.04, (x, y, cone_z(4.1) + 0.11), maj_segs=20, min_segs=6)
        for j in (-0.2, 0.0, 0.2):
            add_box(bm, RUBBER, (0.62 - abs(j), 0.06, 0.05), (x, y + j, cone_z(4.1) + 0.12), bevel=0.0)
    add_torus(bm, SLATE, 2.72, 0.10, (0, 0, 3.96), maj_segs=48, min_segs=6)
    greebles(bm, 91, 0.9, 2.3, -1.6, 1.6, 3.96, 14, tall=0.16)
    # raised central fore-aft spine with both gun mounts
    add_box(bm, IVORY, (1.7, 4.3, 0.26), (0, -0.9, 4.06), bevel=0.08, taper_x=0.86, taper_y=0.92)
    add_box(bm, CRIMSON, (0.30, 0.9, 0.03), (0, -0.92, 4.20), bevel=0.0)
    pedestal(bm, 0, 0.4, 4.14, 5.43, 0.54)
    pedestal(bm, 0, -2.2, 4.14, 5.33, 0.54)
    # rectenna dish, port bow
    add_cyl(bm, GUN, 0.30, 0.5, (-2.5, 2.35, 3.95), segs=16)
    add_box(bm, SLATE, (0.12, 0.5, 0.5), (-2.5, 2.45, 4.25), bevel=0.03)
    dish = [bm.verts.new((-2.5 + math.cos(a) * r, 2.75 + d + math.sin(a) * r * 0.26, 4.42 + math.sin(a) * r))
            for r, d in ((0.10, 0.0), (0.42, 0.06), (0.72, 0.22), (0.76, 0.20), (0.44, 0.0), (0.10, -0.06)) for a in (math.tau * k / 24 for k in range(24))]
    for i in range(5):
        for k in range(24):
            quad(bm, IVORY if i != 0 else SLATE, (dish[i * 24 + k], dish[i * 24 + (k + 1) % 24], dish[(i + 1) * 24 + (k + 1) % 24], dish[(i + 1) * 24 + k]))
    quad(bm, SLATE, dish[:24], False)
    quad(bm, SLATE, dish[-24:], False)
    add_cyl(bm, BRASS, 0.02, 0.5, (-2.5, 3.05, 4.46), (90, 0, 0), segs=8)
    add_sphere(bm, BRASS, 0.05, (-2.5, 3.3, 4.46), segs=10, rings=6)

    for s in (-1, 1):
        # docking arms
        add_cyl(bm, IVORY, 1.02, 1.5, (s * 5.62, 0, 1.78), (0, 90, 0), segs=32)
        add_cyl(bm, SLATE, 0.86, 0.22, (s * 6.42, 0, 1.78), (0, 90, 0), segs=32)
        add_torus(bm, GUN, 0.92, 0.09, (s * 6.40, 0, 1.78), (0, 90, 0), maj_segs=32, min_segs=8)
        add_cyl(bm, GUN, 0.60, 0.06, (s * 6.52, 0, 1.78), (0, 90, 0), segs=24)
        for k in range(8):
            a = math.tau * k / 8
            add_box(bm, BRASS, (0.05, 0.10, 0.10), (s * 6.54, math.cos(a) * 0.72, 1.78 + math.sin(a) * 0.72), bevel=0.01)
        # mandibles: kept below the pilot's eye line
        jaw = Hull('y', [
            (5.44, s * 2.50, 0.94, 1.32, 0.46, 0.40, 5.0), (6.60, s * 2.42, 0.92, 1.18, 0.42, 0.36, 5.0),
            (8.20, s * 2.26, 0.86, 0.92, 0.36, 0.30, 5.0), (9.20, s * 2.10, 0.82, 0.70, 0.28, 0.25, 4.5), (9.45, s * 2.06, 0.80, 0.60, 0.20, 0.18, 4.0)])
        tube(bm, IVORY, jaw, 14, 28)
        for a, b, m in ((0.06, 0.30, IVORY), (0.32, 0.50, SLATE), (0.52, 0.78, IVORY)):
            patch(bm, m, jaw, a, b, 0.145, 0.245, lift=0.03)
            patch(bm, IVORY, jaw, a, b, 0.255, 0.355, lift=0.02)
        patch(bm, CRIMSON, jaw, 0.36, 0.94, 0.238, 0.262, lift=0.045, nu=6)
        for a, b in ((0.10, 0.34), (0.38, 0.62), (0.66, 0.86)):  # side trench
            for v in (0.0, 0.5):
                patch(bm, GUN, jaw, a, b, v - 0.05, v + 0.05, lift=0.03)
        add_box(bm, GUN, (0.72, 0.10, 0.22), (s * 2.06, 9.50, 0.80), bevel=0.02)
        for dx in (-0.18, 0.18):
            add_cyl(bm, AMBER, 0.075, 0.03, (s * 2.06 + dx, 9.56, 0.80), (90, 0, 0), segs=14)
        add_cyl(bm, GUN, 0.05, 1.5, (s * 1.12, 8.2, 0.66), (90, 0, 0), segs=10)
        add_cyl(bm, BRASS, 0.075, 0.2, (s * 1.12, 8.95, 0.66), (90, 0, 0), segs=10)
        for y in (-3.3, 3.1):
            gear(bm, s * 4.25, y, 0.78, (0.9, 1.2))
    # freight bay between the jaws
    add_box(bm, GUN, (2.7, 1.7, 0.46), (0, 6.0, 0.72), bevel=0.06)
    greebles(bm, 95, 0.1, 1.1, 5.7, 6.7, 0.95, 12, tall=0.12)
    # starboard escape pod on its tube, the outline everyone knows
    boom = Hull('y', [(1.8, 5.30, 1.86, 0.62, 0.62, 0.62, 2.2), (3.2, 5.72, 1.86, 0.66, 0.66, 0.66, 2.2), (4.6, 5.86, 1.86, 0.70, 0.70, 0.70, 2.1)])
    tube(bm, IVORY, boom, 8, 24)
    pod = Hull('y', [(4.55, 5.86, 1.86, 0.80, 0.80, 0.80, 2.0), (5.10, 5.86, 1.86, 0.80, 0.80, 0.80, 2.0), (6.00, 5.86, 1.82, 0.52, 0.52, 0.50, 2.0), (6.40, 5.86, 1.80, 0.30, 0.30, 0.30, 2.0)])
    tube(bm, GLASS, pod, 9, 24, GUN)
    for k in range(8):
        patch(bm, SLATE, pod, 0.36, 0.99, k / 8 - 0.011, k / 8 + 0.011, lift=0.03, nu=5, nv=1)
    for u in (0.05, 0.62):
        for v in (0.0, 0.5):
            patch(bm, SLATE, pod, u, u + (0.28 if u < 0.1 else 0.05), v, v + 0.5, lift=0.03, nu=1, nv=12)

    # --- cabin: deck, chamfered walls
    corners = [(CAB_X, -4.12), (CAB_X, 4.12), (2.87, 5.40), (-2.87, 5.40), (-CAB_X, 4.12), (-CAB_X, -4.12), (-2.87, -5.40), (2.87, -5.40)]
    lo, hi = ([bm.verts.new((x * 1.02, y * 1.01, z)) for x, y in corners] for z in (0.05, 0.20))
    quad(bm, GUN, lo, False)
    quad(bm, GUN, hi, False)
    for k in range(8):
        quad(bm, GUN, (lo[k], lo[(k + 1) % 8], hi[(k + 1) % 8], hi[k]), False)
    add_box(bm, GRATE, (2.4, 10.6, 0.04), (0, 0, 0.20), bevel=0.0)
    for s in (-1, 1):
        add_box(bm, SLATE, (2.36, 8.24, 0.04), (s * 2.48, 0, 0.20), bevel=0.0)
        for y in (-4.7, 4.7):
            add_box(bm, SLATE, (1.62, 1.2, 0.04), (s * 2.05, y, 0.20), bevel=0.0)
        add_box(bm, AMBER, (0.04, 9.2, 0.02), (s * 1.24, 0, 0.215), bevel=0.0)
    def wall(p0, p1, bands):
        a, b = Vector((*p0, 0)), Vector((*p1, 0))
        d = b - a
        yaw = math.degrees(math.atan2(d.y, d.x))
        nrm = Vector((-d.y, d.x, 0)).normalized()
        if nrm.dot(a + b) < 0:
            nrm = -nrm
        mid = (a + b) / 2 + nrm * 0.06
        for z0, z1, m, t in bands:
            add_box(bm, m, (d.length + 0.04, 0.12 + t, z1 - z0), (mid.x, mid.y, (z0 + z1) / 2), (0, 0, yaw), bevel=0.0)
    bands = [(0.1, 0.85, SLATE, 0.0), (0.85, 0.90, BRASS, 0.05), (0.90, 1.98, PADDED, 0.0)]
    low = bands + [(1.98, 2.50, SLATE, 0.0)]  # the saucer slopes down to the bow and stern corners
    for s in (-1, 1):
        wall((s * CAB_X, -4.12), (s * CAB_X, 4.12), bands + [(1.98, 2.74, SLATE, 0.0)])
        wall((s * CAB_X, -2.8), (s * CAB_X, 2.8), [(2.74, 3.02, SLATE, 0.0)])
    for a, b in ((1, 2), (3, 4), (5, 6), (7, 0)):
        wall(corners[a], corners[b], low)
    for s in (-1, 1):  # aft bulkhead either side of the ramp
        wall((s * 2.9, -5.40), (s * 1.55, -5.40), low)
        add_box(bm, GUN, (0.16, 0.42, 2.45), (s * 1.52, -5.46, 1.42), bevel=0.03)
        add_box(bm, AMBER, (0.03, 0.05, 1.9), (s * 1.43, -5.40, 1.45), bevel=0.0)
        add_box(bm, CONSOLE, (0.24, 0.04, 0.32), (s * 1.95, -5.31, 1.45), bevel=0.01)
    add_box(bm, GUN, (3.2, 0.42, 0.14), (0, -5.46, 2.66), bevel=0.03)
    add_box(bm, SLATE, (3.3, 0.14, 0.12), (0, -5.46, 2.76), bevel=0.0)

    # ribs: wall posts and roof beams under the cone
    for y in (-3.95, -1.15, 1.35, 3.70):
        for s in (-1, 1):
            r_in = math.hypot(2.4, y)
            z_a = 3.24 - max(0.0, math.hypot(CAB_X, y) - 2.6) * 0.40 - 0.06
            z_b = 3.24 - max(0.0, r_in - 2.6) * 0.40 - 0.10
            add_box(bm, GUN, (0.12, 0.22, z_a - 0.15), (s * (CAB_X - 0.06), y, (z_a + 0.25) / 2), bevel=0.03)
            for (x0, za), (x1, zb) in (((CAB_X, z_a), (2.4, z_b)), ((2.4, z_b), (0.0, 3.24 - max(0.0, abs(y) - 2.6) * 0.40 - 0.10))):
                L = math.hypot(x0 - x1, za - zb)
                add_box(bm, GUN, (L + 0.06, 0.20, 0.14), (s * (x0 + x1) / 2, y, (za + zb) / 2), (0, s * math.degrees(math.atan2(zb - za, x0 - x1)), 0), bevel=0.03)
            add_box(bm, GUN, (0.14, 0.18, 0.30), (s * (CAB_X - 0.17), y, 2.05), bevel=0.02)
            add_box(bm, AMBER, (0.03, 0.10, 0.20), (s * (CAB_X - 0.25), y, 2.05), bevel=0.0)
    for s in (-1, 1):
        for x, z, r, m in ((3.58, 2.36, 0.05, COPPER), (3.44, 2.46, 0.035, GUN), (0.95, 2.62, 0.05, COPPER), (1.10, 2.62, 0.035, BRASS)):
            add_cyl(bm, m, r, 7.6 if x > 2 else 6.6, (s * x, 0, z), (90, 0, 0), segs=10)
        for y in (-2.5, 0.1, 2.5):
            add_box(bm, GUN, (0.04, 0.05, 0.62), (s * 1.02, y, 2.92), bevel=0.0)
    for y in (-3.1, -1.9, 1.9, 3.1):
        add_box(bm, GUN, (0.9, 0.34, 0.10), (0, y, 2.90), bevel=0.02)
        add_box(bm, AMBER, (0.76, 0.18, 0.03), (0, y, 2.84), bevel=0.0)
    turret_hatch(bm, 0, 0.0, 3.24)

    # bow window: open to space, so the cockpit view stays clear
    add_box(bm, GUN, (5.9, 0.40, 0.72), (0, 5.42, 0.58), bevel=0.05)
    add_box(bm, IVORY, (5.9, 0.34, 0.16), (0, 5.46, 2.60), bevel=0.04)
    for x, tilt in ((2.78, 8), (1.72, 5), (0.62, 2)):
        for s in (-1, 1):
            add_box(bm, GUN, (0.09, 0.13, 1.78), (s * x, 5.48, 1.74), (0, s * tilt, 0), bevel=0.02)
    add_box(bm, GUN, (5.6, 0.10, 0.06), (0, 5.50, 2.12), bevel=0.02)

    # flight deck
    add_box(bm, GUN, (3.7, 0.62, 0.58), (0, 5.02, 0.50), bevel=0.05)
    add_box(bm, CONSOLE, (3.6, 0.58, 0.05), (0, 4.80, 0.86), (24, 0, 0), bevel=0.01)
    add_box(bm, SLATE, (3.7, 0.18, 0.10), (0, 5.14, 0.97), bevel=0.03)
    for s in (-1, 1):
        add_box(bm, GUN, (0.42, 1.1, 0.52), (s * 1.92, 4.42, 0.47), bevel=0.05)
        add_box(bm, CONSOLE, (0.34, 1.0, 0.04), (s * 1.92, 4.42, 0.745), bevel=0.0)
        seat(bm, s * 0.92, 3.92)
        add_cyl(bm, GUN, 0.025, 0.34, (s * 0.92, 4.46, 0.92), (-20, 0, 0), segs=8)
        add_box(bm, LEATHER, (0.34, 0.05, 0.05), (s * 0.92, 4.40, 1.08), bevel=0.02)
    add_box(bm, GUN, (0.40, 0.72, 0.50), (0, 4.30, 0.46), bevel=0.05)
    for k in range(4):
        add_cyl(bm, BRASS if k % 2 else CRIMSON, 0.018, 0.16, (-0.12 + k * 0.08, 4.18, 0.78), (18, 0, 0), segs=8)
    add_box(bm, GUN, (0.52, 0.06, 0.40), (0, 5.035, 1.08), (-24, 0, 0), bevel=0.02)

    bacta_tank(bm, 2.85, 2.40)
    for y in (1.62, 3.28):
        add_cyl(bm, OLIVE, 0.12, 0.86, (3.52, y, 0.66), segs=14)
        add_sphere(bm, OLIVE, 0.12, (3.52, y, 1.09), segs=12, rings=8)
        add_cyl(bm, BRASS, 0.04, 0.10, (3.52, y, 1.24), segs=8)

    # slicing desk is the control station of the hyperdrive core
    reactor(bm, 3.0, -2.62)
    slicing_desk(bm, (CAB_X, -1.28 + 0.02), 1)
    holo_table(bm, 2.55, 0.35, 0.40)

    sabacc_lounge(bm, -1.75, 1.35)

    # engineering bench, stools, wardrobe mirror
    workbench(bm, -CAB_X, -1.95, -1, 2.2)
    for y in (-2.4, -1.5):
        add_cyl(bm, GUN, 0.17, 0.04, (-2.55, y, 0.24), segs=16)
        add_cyl(bm, BRASS, 0.03, 0.46, (-2.55, y, 0.48), segs=8)
        add_cyl(bm, LEATHER, 0.19, 0.09, (-2.55, y, 0.74), segs=20)
    wardrobe(bm, -CAB_X, -3.62)
    crate(bm, 2.35, -4.35, (0.7, 0.7, 0.55))
    crate(bm, 2.35, -4.35, (0.46, 0.46, 0.36), TAN, FLOOR + 0.54)

    finish("FrontierFreighterHull", bm, mats)

    rbm = bmesh.new()
    uv = rbm.loops.layers.uv.verify()
    a = math.radians(24)
    vs = [rbm.verts.new((x, 5.000 + math.sin(a) * z, 1.08 + math.cos(a) * z)) for x, z in ((-0.22, -0.17), (0.22, -0.17), (0.22, 0.17), (-0.22, 0.17))]
    f = rbm.faces.new(vs)
    for loop, c in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv].uv = c
    finalize_mesh("CockpitRadarScreen", rbm, [mats[SCREEN]], box_uv=False)
    ramp(mats, 2.7, 3.2, (0.0, -5.40, 0.22))
    save("yt1300")


BUILDERS = {"firespray": build_firespray, "yt1300": build_yt1300, "uwing": build_uwing, "wildspace_custom": build_wildspace_custom}

if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILDERS)
    for ship_id in wanted:
        BUILDERS[ship_id]()
