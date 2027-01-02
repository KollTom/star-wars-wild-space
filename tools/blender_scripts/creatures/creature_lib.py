"""Turns a short description of an animal (bones, soft shapes, hard parts, poses) into a rigged, painted GLB.

Soft shapes are rounded cones melted together as a distance field, so every shape also tells which bone moves the
skin near it and which colour it gets. Forward is +Y, up is +Z, metres. Runs with the bpy module (pip install bpy).
"""
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

FPS = 30


def srgb(hexcol):
    h = hexcol.lstrip("#")
    return np.array([(int(h[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4)])


def mirrored(items):
    """Every entry whose bone name ends in .L is repeated for .R with x flipped."""
    out = []
    for it in items:
        out.append(it)
        if it["bone"].endswith(".L"):
            m = dict(it, bone=it["bone"][:-2] + ".R")
            for k in ("a", "b"):
                m[k] = (-it[k][0], it[k][1], it[k][2])
            out.append(m)
    return out


def shape(bone, a, b, ra, rb, col, k=None, sx=1.0):
    return {"bone": bone, "a": a, "b": b, "ra": ra, "rb": rb, "col": srgb(col), "k": k, "sx": sx}


def _cone(p, s):
    """Distance to a cone with round ends, squeezed sideways by sx."""
    sc = np.array([1.0 / s["sx"], 1.0, 1.0])
    a, b = np.array(s["a"]) * sc, np.array(s["b"]) * sc
    p = p * sc
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0.0, 1.0)
    d = np.linalg.norm(p - (a + t[..., None] * ab), axis=-1)
    return (d - (s["ra"] + (s["rb"] - s["ra"]) * t)) * min(1.0, s["sx"])


def _all_distances(pts, shapes):
    return np.stack([_cone(pts, s) for s in shapes], axis=-1)


def _surface(field):
    """Naive surface nets: one vertex per cell the surface passes through, one quad per crossed grid edge."""
    inside = field < 0
    cells = np.zeros(np.array(field.shape) - 1, int)
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cut = lambda o: tuple(slice(q, field.shape[a] - 1 + q) for a, q in enumerate(o))
    for o in corners:
        cells += inside[cut(o)]
    cell = np.argwhere((cells > 0) & (cells < 8))
    index = np.full(cells.shape, -1)
    index[tuple(cell.T)] = np.arange(len(cell))
    total, hits = np.zeros((len(cell), 3)), np.zeros(len(cell))
    for a in corners:
        for ax in range(3):
            if a[ax]:
                continue
            b = tuple(q + (i == ax) for i, q in enumerate(a))
            fa, fb = field[tuple((cell + a).T)], field[tuple((cell + b).T)]
            m = (fa < 0) != (fb < 0)
            t = np.where(m, fa / np.where(m, fa - fb, 1.0), 0.0)
            p = np.array(a) + t[:, None] * (np.array(b) - np.array(a))
            total[m] += p[m]
            hits[m] += 1
    quads = []
    for ax in range(3):
        lo = [slice(1, -1)] * 3
        hi = list(lo)
        lo[ax], hi[ax] = slice(0, -1), slice(1, None)
        x, y = inside[tuple(lo)], inside[tuple(hi)]
        for m, flip in ((x & ~y, False), (~x & y, True)):
            e = np.argwhere(m) + 1
            e[:, ax] -= 1
            u, w = np.eye(3, dtype=int)[(ax + 1) % 3], np.eye(3, dtype=int)[(ax + 2) % 3]
            q = np.stack([index[tuple((e - d).T)] for d in (u + w, w, 0 * u, u)], 1)
            quads.append(q[:, ::-1] if flip else q)
    return cell + total / hits[:, None], np.concatenate(quads)


class Creature:
    def __init__(self, name, bones, shapes, voxel, blend, faces):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.render.fps = FPS
        self.name = name
        self.shapes = mirrored(shapes)
        self.blend = blend
        self.bones = dict(bones)
        for n, (parent, h, t) in list(bones.items()):
            if n.endswith(".L"):
                pr = parent[:-2] + ".R" if parent and parent.endswith(".L") else parent
                self.bones[n[:-2] + ".R"] = (pr, (-h[0], h[1], h[2]), (-t[0], t[1], t[2]))
        self.bone_names = list(self.bones)
        self.parts = []  # (verts, faces, colours, weights)
        self.saddle_from = None  # parts from here on become a mesh of their own, "<name>Saddle"
        self._skin(voxel, faces)
        self._armature()
        self.clips = {}

    # --- mesh -------------------------------------------------------------------------------------------------
    def _skin(self, voxel, faces):
        ends = np.array([s[e] for s in self.shapes for e in ("a", "b")])
        pad = max(max(s["ra"], s["rb"]) for s in self.shapes) + 4 * voxel
        lo, hi = ends.min(0) - pad, ends.max(0) + pad
        n = np.ceil((hi - lo) / voxel).astype(int)
        axes = [lo[i] + np.arange(n[i]) * voxel for i in range(3)]
        pts = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
        field = None
        for s in self.shapes:
            d = _cone(pts, s)
            if field is None:
                field = d
                continue
            k = s["k"] or self.blend
            h = np.clip(0.5 + 0.5 * (field - d) / k, 0.0, 1.0)
            field = field * (1 - h) + d * h - k * h * (1 - h)
        v, quads = _surface(field)
        v = v * voxel + lo
        me = bpy.data.meshes.new("skin")
        me.from_pydata(v.tolist(), [], quads.tolist())
        ob = bpy.data.objects.new("skin", me)
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        mod = ob.modifiers.new("d", "DECIMATE")
        mod.ratio = min(1.0, faces / (2.0 * len(quads)))
        bpy.ops.object.modifier_apply(modifier="d")
        me = ob.data
        v = np.array([x.co for x in me.vertices])
        f = [list(p.vertices) for p in me.polygons]
        d = _all_distances(v, self.shapes)
        col = np.exp(-(d - d.min(-1, keepdims=True)) / (self.blend * 0.35))
        col = (col / col.sum(-1, keepdims=True)) @ np.stack([s["col"] for s in self.shapes])
        self.skin_v = v
        self.skin_w = self._weights(d)
        vn = np.zeros_like(v)
        for q in f:
            nn = np.cross(v[q[1]] - v[q[0]], v[q[2]] - v[q[0]])
            for i in q:
                vn[i] += nn
        self.skin_n = vn / np.maximum(np.linalg.norm(vn, axis=1), 1e-9)[:, None]
        self.skin_c = col
        self.parts.append((v, f, col, self.skin_w))
        bpy.data.objects.remove(ob)

    def _weights(self, d):
        w = np.zeros((len(d), len(self.bone_names)))
        for i, s in enumerate(self.shapes):
            j = self.bone_names.index(s["bone"])
            w[:, j] = np.maximum(w[:, j], np.exp(-(d[:, i] - d.min(-1)) / (self.blend * 0.45)))
        keep = np.argsort(w, axis=1)[:, :-4]
        np.put_along_axis(w, keep, 0.0, axis=1)
        w[w < 0.04] = 0.0
        return w / w.sum(-1, keepdims=True)

    def hard(self, bone, v, f, col):
        v = np.asarray(v, float)
        w = np.zeros((len(v), len(self.bone_names)))
        w[:, self.bone_names.index(bone)] = 1.0
        col = np.asarray(col)
        self.parts.append((v, f, np.tile(col, (len(v), 1)) if col.ndim == 1 else col, w))
        if bone.endswith(".L"):
            self.hard(bone[:-2] + ".R", v * [-1, 1, 1], [q[::-1] for q in f], col)

    def ball(self, bone, c, r, col, seg=8, scale=(1, 1, 1)):
        v, f = [], []
        for i in range(1, seg // 2):
            t = math.pi * i / (seg // 2)
            for j in range(seg):
                p = 2 * math.pi * j / seg
                v.append((c[0] + r * scale[0] * math.sin(t) * math.cos(p), c[1] + r * scale[1] * math.sin(t) * math.sin(p), c[2] + r * scale[2] * math.cos(t)))
        rings = seg // 2 - 1
        v += [(c[0], c[1], c[2] + r * scale[2]), (c[0], c[1], c[2] - r * scale[2])]
        for j in range(seg):
            k = (j + 1) % seg
            f.append([rings * seg, j, k])
            f.append([rings * seg + 1, (rings - 1) * seg + k, (rings - 1) * seg + j])
            for i in range(rings - 1):
                f.append([i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k, i * seg + k])
        self.hard(bone, v, f, srgb(col))

    def spike(self, bone, path, radii, cols, seg=6, flat=1.0):
        """Tapered tube along a path: horns, claws, spines, teeth. Ends in a point. cols: colour at root and tip."""
        path = [Vector(p) for p in path]
        v, f, c = [], [], []
        c0, c1 = srgb(cols[0]), srgb(cols[-1])
        side = None
        for i, p in enumerate(path[:-1]):
            d = (path[i + 1] - path[max(i - 1, 0)]).normalized()
            if side is None:
                side = d.cross(Vector((1, 0, 0)) if abs(d.x) < 0.8 else Vector((0, 1, 0))).normalized()
            side = (side - d * side.dot(d)).normalized()
            up = d.cross(side)
            for j in range(seg):
                a = 2 * math.pi * j / seg
                v.append(tuple(p + side * math.cos(a) * radii[i] + up * math.sin(a) * radii[i] * flat))
                c.append(c0 + (c1 - c0) * i / (len(path) - 1))
        v.append(tuple(path[-1]))
        c.append(c1)
        for i in range(len(path) - 2):
            for j in range(seg):
                k = (j + 1) % seg
                f.append([i * seg + j, i * seg + k, (i + 1) * seg + k, (i + 1) * seg + j])
        last = (len(path) - 2) * seg
        for j in range(seg):
            f.append([last + j, last + (j + 1) % seg, len(v) - 1])
        self.hard(bone, v, f, np.array(c))

    def locks(self, pick, count, length, width, seed=1, lift=0.05, sweep=(0, -0.25, -1.0), min_gap=0.0, tip_dark=0.75):
        """Hanging tufts of fur. pick(verts, normals) -> mask of places they may grow from."""
        rng = np.random.default_rng(seed)
        spots = np.nonzero(pick(self.skin_v, self.skin_n))[0]
        rng.shuffle(spots)
        chosen = []
        for i in spots:
            if len(chosen) >= count:
                break
            if all(np.linalg.norm(self.skin_v[i] - self.skin_v[j]) > min_gap for j in chosen):
                chosen.append(i)
        v, f, c, w = [], [], [], []
        for i in chosen:
            p, n = self.skin_v[i], self.skin_n[i]
            down = np.array(sweep, float) + rng.normal(0, 0.14, 3)
            down -= n * (down @ n) * 0.85
            down /= np.linalg.norm(down)
            side = np.cross(down, n)
            side /= max(np.linalg.norm(side), 1e-6)
            ln, wd = length * rng.uniform(0.7, 1.25), width * rng.uniform(0.75, 1.2)
            tone = self.skin_c[i] * rng.uniform(0.78, 1.22)
            base = len(v)
            for t, half, out in ((0.0, 0.75, 0.0), (0.4, 1.0, 1.0), (0.75, 0.65, 0.8)):
                m = p + down * ln * t + n * (lift * out - 0.02)
                if t > 0:
                    m[2] -= ln * t * 0.12
                for q, ridge in ((-1, 0.0), (0, 0.22), (1, 0.0)):
                    v.append(m + side * wd * half * 0.5 * q + n * wd * ridge)
                    c.append(tone * (1.0 - (1.0 - tip_dark) * t) * (1.12 if q == 0 else 0.9))
            v.append(p + down * ln + n * (lift * 0.2) - np.array([0, 0, ln * 0.12]))
            c.append(tone * tip_dark)
            for r in range(2):
                for q in range(2):
                    a = base + r * 3 + q
                    f.append([a, a + 1, a + 4, a + 3])
            f += [[base + 6, base + 7, base + 9], [base + 7, base + 8, base + 9]]
            w += [self.skin_w[i]] * 10
        self.parts.append((np.array(v), f, np.array(c), np.array(w)))

    def block(self, bone, c, size, col, turn=(0, 0, 0), puff=0.0):
        """Box with bevelled look: puff pushes the middle of every side out. turn: degrees around x, y, z."""
        m = Matrix.Rotation(math.radians(turn[2]), 3, "Z") @ Matrix.Rotation(math.radians(turn[1]), 3, "Y") @ Matrix.Rotation(math.radians(turn[0]), 3, "X")
        v = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        f = []
        for a, b, d, e in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            mid = [sum(v[i][k] for i in (a, b, d, e)) / 4 * (1 + puff) for k in range(3)]
            v.append(tuple(mid))
            n = len(v) - 1
            f += [[a, b, n], [b, d, n], [d, e, n], [e, a, n]]
        w = [tuple(Vector(c) + m @ Vector([p[k] * size[k] / 2 for k in range(3)])) for p in v]
        self.hard(bone, w, f, srgb(col))

    def wrap(self, bone, y, axis_z, arc, gap, thick, col, steps=12, wavy=0.0):
        """Cloth or strap lying around the trunk: y = (front, back), arc = degrees from straight up, both sides."""
        ys = np.linspace(y[0], y[1], 2 if abs(y[0] - y[1]) < 0.25 else 5)
        v, f = [], []
        ang = np.radians(np.linspace(-arc, arc, steps + 1))
        reach = np.linspace(0.2, 2.2, 160)
        trunk = [q for q in self.shapes if not q["bone"].endswith((".L", ".R"))]
        for yy in ys:
            for a in ang:
                d = np.array([math.sin(a), 0.0, math.cos(a)])
                pts = np.array([0, yy, axis_z]) + reach[:, None] * d
                out = reach[np.argmax(_all_distances(pts, trunk).min(-1) > gap)]
                if wavy and abs(abs(a) - math.radians(arc)) < 1e-6:
                    out += wavy
                for r in (out, out + thick):
                    v.append(np.array([0, yy, axis_z]) + d * r)
        n, m = len(ys), steps + 1
        at = lambda i, j, k: (i * m + j) * 2 + k
        for i in range(n - 1):
            for j in range(steps):
                f.append([at(i, j, 1), at(i, j + 1, 1), at(i + 1, j + 1, 1), at(i + 1, j, 1)])
        for j in range(steps):
            f.append([at(0, j, 0), at(0, j + 1, 0), at(0, j + 1, 1), at(0, j, 1)])
            f.append([at(n - 1, j, 1), at(n - 1, j + 1, 1), at(n - 1, j + 1, 0), at(n - 1, j, 0)])
        for i in range(n - 1):
            f.append([at(i, 0, 1), at(i + 1, 0, 1), at(i + 1, 0, 0), at(i, 0, 0)])
            f.append([at(i, steps, 0), at(i + 1, steps, 0), at(i + 1, steps, 1), at(i, steps, 1)])
        self.hard(bone, v, f, srgb(col))
        return max(p[2] for p in v)

    def saddle(self, y, axis_z, gap, blanket, arc=62):
        """Blanket, seat, bedroll, bags and straps for a rider, about y. Everything after this call is part of it."""
        self.saddle_from = len(self.parts)
        lea, dark, roll = "#6a4328", "#3f2a1c", "#a08a62"
        top = self.wrap("body", (y + 0.48, y - 0.55), axis_z, arc, gap, 0.035, blanket, 14, 0.05)
        for yy in (y + 0.22, y - 0.32):
            self.wrap("body", (yy + 0.045, yy - 0.045), axis_z, 180, gap + 0.045, 0.02, dark, 22)
        self.wrap("body", (y + 0.30, y - 0.34), axis_z, arc * 0.55, gap + 0.045, 0.06, lea, 8)
        self.block("body", (0, y + 0.29, top + 0.10), (0.34, 0.12, 0.24), lea, (14, 0, 0), 0.2)
        self.block("body", (0, y - 0.33, top + 0.08), (0.50, 0.12, 0.26), lea, (-14, 0, 0), 0.2)
        self.spike("body", [(-0.52, y - 0.58, top + 0.05), (-0.50, y - 0.58, top + 0.05), (0.50, y - 0.58, top + 0.05), (0.52, y - 0.58, top + 0.05)], [0.05, 0.15, 0.15], (roll, roll), seg=9)
        for x in (-0.28, 0.28):
            self.block("body", (x, y - 0.58, top + 0.05), (0.05, 0.31, 0.31), dark)
        return top

    # --- rig --------------------------------------------------------------------------------------------------
    def _armature(self):
        arm = bpy.data.armatures.new(self.name + "Rig")
        self.rig = bpy.data.objects.new(self.name + "Rig", arm)
        bpy.context.collection.objects.link(self.rig)
        bpy.context.view_layer.objects.active = self.rig
        bpy.ops.object.mode_set(mode="EDIT")
        for n, (parent, h, t) in self.bones.items():
            b = arm.edit_bones.new(n)
            b.head, b.tail = h, t
            if parent:
                b.parent = arm.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        self.rest = {n: arm.bones[n].matrix_local.to_quaternion() for n in self.bones}
        for pb in self.rig.pose.bones:
            pb.rotation_mode = "QUATERNION"
        self.legs = {}
        for n, (parent, h, t) in self.bones.items():
            if n.startswith("shin"):
                hip = Vector(self.bones[parent][1])
                knee, foot = Vector(h), Vector(t)
                self.legs[n[4:]] = (parent, n, hip, knee, foot)

    def _posed(self, pose, shift):
        """Bone -> (rotation, head position) in creature space. pose: bone -> (pitch, yaw, roll) degrees."""
        out = {}
        for n, (parent, h, _t) in self.bones.items():
            pitch, yaw, roll = pose.get(n, (0, 0, 0))
            turn = Matrix.Rotation(math.radians(yaw), 3, "Z") @ Matrix.Rotation(math.radians(pitch), 3, "X") @ Matrix.Rotation(math.radians(roll), 3, "Y")
            if parent:
                pr, ph = out[parent]
                out[n] = (pr @ turn, ph + pr @ (Vector(h) - Vector(self.bones[parent][1])))
            else:
                out[n] = (turn, Vector(h) + Vector(shift))
        return out

    def clip(self, name, seconds, fn, loop=True):
        """fn(t 0..1) -> dict: 'pose' {bone: (pitch, yaw, roll)}, 'shift' (x, y, z), 'feet' {leg: (dy, dz)} from rest."""
        act = bpy.data.actions.new(name)
        self.rig.animation_data_create()
        self.rig.animation_data.action = act
        frames = max(2, round(seconds * FPS))
        last = {}
        step = 2 if seconds > 1.0 else 1
        for fr in range(0, frames + 1, step):
            t = fr / frames
            d = fn(t % 1.0 if loop else t)
            pose, shift = dict(d.get("pose", {})), d.get("shift", (0, 0, 0))
            world = self._posed(pose, shift)
            for leg, (up, low, hip, knee, foot) in self.legs.items():
                if d.get("feet") is None:
                    break
                dy, dz = d["feet"].get(leg, (0, 0))
                body_r = world[self.bones[up][0]][0]
                body_pitch = math.atan2(body_r[2][1], body_r[1][1])
                h = world[up][1]
                goal = Vector((0, foot.y + dy - h.y, foot.z + dz - h.z))
                r1, r2 = knee - hip, foot - knee
                l1, l2 = Vector((0, r1.y, r1.z)).length, Vector((0, r2.y, r2.z)).length
                dist = min(max(goal.length, abs(l1 - l2) * 1.05 + 0.01), (l1 + l2) * 0.999)
                rest_up, rest_low = math.atan2(r1.z, r1.y), math.atan2(r2.z, r2.y)
                bend = 1.0 if (r1.y * r2.z - r1.z * r2.y) > 0 else -1.0
                ang = math.atan2(goal.z, goal.y)
                in1 = math.acos(max(-1, min(1, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))))
                a1 = ang - bend * in1
                kx, kz = l1 * math.cos(a1), l1 * math.sin(a1)
                a2 = math.atan2(dist * math.sin(ang) - kz, dist * math.cos(ang) - kx)
                t1, t2 = a1 - rest_up, a2 - rest_low
                pose[up] = (math.degrees(t1 - body_pitch), 0, 0)
                pose[low] = (math.degrees(t2 - t1), 0, 0)
            for n in self.bones:
                pitch, yaw, roll = pose.get(n, (0, 0, 0))
                q = Quaternion((0, 0, 1), math.radians(yaw)) @ Quaternion((1, 0, 0), math.radians(pitch)) @ Quaternion((0, 1, 0), math.radians(roll))
                r = self.rest[n]
                q = r.inverted() @ q @ r
                if n in last and last[n].dot(q) < 0:
                    q = -q
                last[n] = q
                pb = self.rig.pose.bones[n]
                pb.rotation_quaternion = q
                pb.keyframe_insert("rotation_quaternion", frame=fr)
                if self.bones[n][0] is None:
                    pb.location = r.inverted() @ Vector(shift)
                    pb.keyframe_insert("location", frame=fr)
        act.use_fake_user = True
        tr = self.rig.animation_data.nla_tracks.new()
        tr.name = name
        tr.strips.new(name, 0, act)
        tr.mute = True
        self.rig.animation_data.action = None
        self.clips[name] = act

    # --- paint and save -----------------------------------------------------------------------------------------
    def finish(self, path, tex, paint, glow=None):
        """glow: the same for the colour that shines by itself. paint(nodes, links, colour_socket, object_coords) -> colour socket with the animal's own markings."""
        vs, fs, cs, ws, off = [], [], [], [], 0
        for v, f, c, w in self.parts:
            vs.append(v); cs.append(c); ws.append(w)
            fs += [[i + off for i in q] for q in f]
            off += len(v)
        v, c, w = np.concatenate(vs), np.concatenate(cs), np.concatenate(ws)
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(v.tolist(), [], fs)
        me.shade_smooth()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(ob)
        if self.saddle_from is not None:
            body_v = sum(len(p[0]) for p in self.parts[:self.saddle_from])
        alive = np.ones(len(v))  # alpha: 0 on the saddle, for markings that belong to the skin only
        if self.saddle_from is not None:
            alive[body_v:] = 0.0
        attr = me.color_attributes.new("paint", "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", np.concatenate([np.clip(c, 0, 1), alive[:, None]], 1).astype(np.float32).ravel())
        for j, n in enumerate(self.bone_names):
            g = ob.vertex_groups.new(name=n)
            for i in np.nonzero(w[:, j])[0]:
                g.add([int(i)], float(w[i, j]), "REPLACE")
        for o in bpy.context.selected_objects:
            o.select_set(False)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.002)
        bpy.ops.object.mode_set(mode="OBJECT")
        self._bake(ob, tex, paint, glow)
        me.color_attributes.remove(me.color_attributes["paint"])
        ob.parent = self.rig
        ob.modifiers.new("Armature", "ARMATURE").object = self.rig
        if self.saddle_from is not None:
            for p in me.polygons:
                p.select = p.vertices[0] >= body_v
            for e in me.edges:
                e.select = e.vertices[0] >= body_v
            for q in me.vertices:
                q.select = q.index >= body_v
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.separate(type="SELECTED")
            bpy.ops.object.mode_set(mode="OBJECT")
            extra = next(o for o in bpy.context.selected_objects if o is not ob)
            extra.name = extra.data.name = self.name + "Saddle"
        for pb in self.rig.pose.bones:
            pb.matrix_basis = Matrix()
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=path, export_format="GLB", export_animation_mode="NLA_TRACKS", export_image_format="JPEG", export_jpeg_quality=90,
            export_force_sampling=False, export_optimize_animation_size=True, export_vertex_color="NONE")
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        print("%s: %d triangles, %d bones, %d clips, %d KB" % (self.name, tris, len(self.bones), len(self.clips), os.path.getsize(path) // 1024))

    def _bake(self, ob, tex, paint, glow):
        mat = bpy.data.materials.new(self.name)
        mat.use_nodes = True
        nt = mat.node_tree
        nodes, links = nt.nodes, nt.links
        nodes.clear()
        at = nodes.new("ShaderNodeAttribute"); at.attribute_name = "paint"
        tc = nodes.new("ShaderNodeTexCoord")
        skin = nodes.new("ShaderNodeMix"); skin.data_type = "RGBA"
        links.new(at.outputs["Alpha"], skin.inputs["Factor"]); links.new(at.outputs["Color"], skin.inputs["A"])
        links.new(paint(nodes, links, at.outputs["Color"], tc.outputs["Object"]), skin.inputs["B"])
        col = skin.outputs["Result"]
        ao = nodes.new("ShaderNodeAmbientOcclusion"); ao.samples = 8; ao.inputs["Distance"].default_value = max(ob.dimensions) * 0.16
        ramp = nodes.new("ShaderNodeMapRange"); ramp.inputs["To Min"].default_value = 0.34
        links.new(ao.outputs["AO"], ramp.inputs["Value"])
        # light from above painted in, cool in the shade like the rest of Kessera
        geo = nodes.new("ShaderNodeNewGeometry")
        sep = nodes.new("ShaderNodeSeparateXYZ"); links.new(geo.outputs["Normal"], sep.inputs[0])
        lit = nodes.new("ShaderNodeMapRange"); lit.inputs["From Min"].default_value = -1.0
        lit.inputs["To Min"].default_value = 0.62; lit.inputs["To Max"].default_value = 1.12
        links.new(sep.outputs["Z"], lit.inputs["Value"])
        mul = nodes.new("ShaderNodeMath"); mul.operation = "MULTIPLY"
        links.new(ramp.outputs[0], mul.inputs[0]); links.new(lit.outputs[0], mul.inputs[1])
        shade = nodes.new("ShaderNodeMix"); shade.data_type = "RGBA"
        shade.inputs["A"].default_value = (0.42, 0.33, 0.50, 1); shade.inputs["B"].default_value = (1, 1, 1, 1)
        shade.clamp_factor = False
        links.new(mul.outputs[0], shade.inputs["Factor"])
        out = nodes.new("ShaderNodeMix"); out.data_type = "RGBA"; out.blend_type = "MULTIPLY"; out.inputs["Factor"].default_value = 1.0
        links.new(col, out.inputs["A"]); links.new(shade.outputs["Result"], out.inputs["B"])
        em = nodes.new("ShaderNodeEmission"); links.new(out.outputs["Result"], em.inputs[0])
        mo = nodes.new("ShaderNodeOutputMaterial"); links.new(em.outputs[0], mo.inputs[0])
        img = bpy.data.images.new(self.name + "_paint", tex, tex)
        ti = nodes.new("ShaderNodeTexImage"); ti.image = img
        nodes.active = ti
        ob.data.materials.append(mat)
        sc = bpy.context.scene
        sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.device = "CPU"
        bpy.ops.object.bake(type="EMIT", margin=6)
        img.pack()
        if glow:
            links.new(glow(nodes, links, at.outputs["Color"], tc.outputs["Object"], at.outputs["Alpha"]), em.inputs[0])
            shine = bpy.data.images.new(self.name + "_glow", tex // 2, tex // 2)
            ti.image = shine
            bpy.ops.object.bake(type="EMIT", margin=6)
            shine.pack()
        nodes.clear()
        ti = nodes.new("ShaderNodeTexImage"); ti.image = img
        bs = nodes.new("ShaderNodeBsdfPrincipled"); bs.inputs["Roughness"].default_value = 0.92
        bs.inputs["Specular IOR Level"].default_value = 0.2
        links.new(ti.outputs[0], bs.inputs["Base Color"])
        if glow:
            tg = nodes.new("ShaderNodeTexImage"); tg.image = shine
            links.new(tg.outputs[0], bs.inputs["Emission Color"]); bs.inputs["Emission Strength"].default_value = 1.0
        mo = nodes.new("ShaderNodeOutputMaterial"); links.new(bs.outputs[0], mo.inputs[0])


def noise_tone(nodes, links, col, coords, scale, stretch, low, high, detail=3.0):
    """Multiplies a colour with soft noise; stretch makes it streaky, like fur."""
    mp = nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
    links.new(coords, mp.inputs[0])
    nz = nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = scale; nz.inputs["Detail"].default_value = detail
    links.new(mp.outputs[0], nz.inputs["Vector"])
    r = nodes.new("ShaderNodeMapRange")
    r.inputs["From Min"].default_value = 0.3; r.inputs["From Max"].default_value = 0.7
    r.inputs["To Min"].default_value = low; r.inputs["To Max"].default_value = high
    links.new(nz.outputs[0], r.inputs["Value"])
    return tinted(nodes, links, col, r.outputs[0])


def tinted(nodes, links, col, factor):
    m = nodes.new("ShaderNodeVectorMath"); m.operation = "SCALE"
    links.new(col, m.inputs[0]); links.new(factor, m.inputs["Scale"])
    return m.outputs[0]


def gait(phase, offsets, stride, stance, lift):
    """Feet of a walk or run. offsets: leg -> phase. Each foot pushes back on the ground, then swings forward."""
    feet = {}
    for leg, o in offsets.items():
        p = (phase + o) % 1.0
        if p < stance:
            feet[leg] = (stride * (0.5 - p / stance), 0.0)
        else:
            q = (p - stance) / (1.0 - stance)
            s = q * q * (3 - 2 * q)
            feet[leg] = (stride * (s - 0.5), lift * math.sin(math.pi * q))
    return feet


def wave(t, times=1, phase=0.0):
    return math.sin(2 * math.pi * (t * times + phase))


def ease(t, a, b):
    """0 before a, 1 after b, smooth in between."""
    x = max(0.0, min(1.0, (t - a) / (b - a)))
    return x * x * (3 - 2 * x)


def membrane(creature, side, rows, thick=0.014, sag=0.0):
    """Thin skin of a wing. rows: from the front edge to the back edge, each a list of (point, {bone: weight}, colour) from the body
    to the tip. side: 1 for .L, -1 mirrors it to .R. Two layers with a rim, so it can be seen from above and below."""
    names = creature.bone_names
    nr, nc = len(rows), len(rows[0])
    v, col, w = [], [], []
    for up in (1, -1):
        for i, row in enumerate(rows):
            for j, (p, bones, c) in enumerate(row):
                edge = i in (0, nr - 1) or j == nc - 1
                v.append((p[0] * side, p[1], p[2] + (0 if edge else up * thick * 0.5) - (sag * math.sin(math.pi * i / (nr - 1)) if not edge else 0)))
                col.append(srgb(c[0] if up == 1 else c[1]))
                r = np.zeros(len(names))
                for b, k in bones.items():
                    r[names.index(b if side == 1 else b.replace(".L", ".R"))] = k
                w.append(r / r.sum())
    f, n = [], nr * nc
    for i in range(nr - 1):
        for j in range(nc - 1):
            a, b, d, e = i * nc + j, i * nc + j + 1, (i + 1) * nc + j + 1, (i + 1) * nc + j
            f.append([a, e, d, b] if side == 1 else [a, b, d, e])
            f.append([n + q for q in ([a, b, d, e] if side == 1 else [a, e, d, b])])
    creature.parts.append((np.array(v), f, np.array(col), np.array(w)))
