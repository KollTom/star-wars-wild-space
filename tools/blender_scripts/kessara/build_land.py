# Builds the ground, all cliffs and the painted ground textures of Kessara.
# Run: blender --background --factory-startup --python build_land.py [-- notex | texonly]
import math
import os
import sys
from multiprocessing import get_context

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
import kessara_mountains
import land
import mountains
from kit import band, boulder, mesa

CELLS = 4


def save_height(h):
    img = bpy.data.images.new("h", land.N, land.N, float_buffer=True, is_data=True)
    px = np.ones((land.N, land.N, 4), "f")
    px[..., :3] = h[::-1, :, None]
    img.pixels.foreach_set(px.ravel())
    s = bpy.context.scene.render.image_settings
    s.file_format, s.color_depth, s.exr_codec = "OPEN_EXR", "32", "ZIP"
    img.filepath_raw = os.path.join(kit.OUT, "kessara_height.exr")
    img.file_format = "OPEN_EXR"
    img.save()


def ground_mesh(h, ratio=0.13):
    n = land.N
    ax = np.arange(n + 1) * land.STEP - land.W / 2
    x, z = np.meshgrid(ax, ax)
    y = np.pad(h, ((0, 1), (0, 1)), "wrap")
    v = np.stack([x, -z, y], -1).reshape(-1, 3)
    j, i = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    a = (j * (n + 1) + i).ravel()
    f = np.stack([a, a + n + 1, a + n + 2, a + 1], 1)
    me = bpy.data.meshes.new("ground")
    me.from_pydata(v, [], f.tolist())
    ob = bpy.data.objects.new("ground", me)
    bpy.context.scene.collection.objects.link(ob)
    # Both sides of the world seam must keep identical vertices.
    edge = np.flatnonzero((np.abs(x) > 719).ravel() | (np.abs(z) > 719).ravel())
    g = ob.vertex_groups.new(name="keep")
    g.add([int(e) for e in edge], 1.0, "REPLACE")
    md = ob.modifiers.new("d", "DECIMATE")
    md.ratio, md.vertex_group, md.invert_vertex_group, md.vertex_group_factor = ratio, "keep", True, 1000.0
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = me2
    w = np.array([tuple(q.co) for q in me2.vertices])
    west, east = (np.sort(w[np.abs(w[:, 0] - s) < 0.01][:, 1]) for s in (-720, 720))
    assert len(west) == len(east) == n + 1 and np.allclose(west, east), "world seam: %d %d" % (len(west), len(east))
    err = np.abs(w[:, 2] - land.sample(h, w[:, 0], -w[:, 1]))
    print("PART ground", len(me2.polygons), "tris, off the height map by %.2f m at most 99%%" % np.percentile(err, 99))
    return ob


def rims():
    """Cliff faces for every edge in land.py; heights are read back from the ground so ramps stay open."""
    lip = [(1.6, 0.10), (3.4, -0.25), (6.0, -1.6)]

    def level(x, z):
        return land.height(x, z, False)

    c = land.CANYON
    near = [k for k, p in enumerate(c) if p[0] < 45 and -75 < p[1] < 62]
    run = c[near[0] - 1:near[-1] + 2]
    rest = np.vstack([c[near[-1]:], c[:near[0] + 1]])
    rest = rest[rest[:, 1] > -486]
    bot = land.CANYON_FLOOR - 1
    band("canyon_city", run, bot, level, 3, 0.8, 2.0, 0.8, (2.4, 6), 1.0, 0.0, 5, 0.17, smooth=0, inward=True, lip=lip, push=0.6, closed=False)
    k = int(np.argmax(np.hypot(*np.diff(rest, axis=0).T) > 30)) + 1  # gap left by the opening to the sanctuary
    for i, part in enumerate((rest[:k], rest[k:]) if k > 1 else (rest,)):
        band("canyon_%d" % i, part, bot, level, 5 + i, 1.6, 3.2, 1.2, (4, 10), 1.5, 0.0, 9, 0.30, smooth=0, inward=True, lip=lip, push=0.8, closed=False)

    free = kessara_mountains.open_land(*land.grid(land.N))

    def edge(name, loop, seed, inward, paint, butt=2.8, ratio=0.30, slope=0.0):
        """Top and foot from the ground on both sides of the loop; where a ramp runs through, the rock dives under it."""
        s = land.chaikin(loop, 0)
        t = np.roll(s, -1, 0) - np.roll(s, 1, 0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        nrm = np.stack([t[:, 1], -t[:, 0]], 1)
        area = np.sum(s[:, 0] * np.roll(s[:, 1], -1) - np.roll(s[:, 0], -1) * s[:, 1])
        nrm *= 1 if (area > 0) != inward else -1  # to the low side
        hi = land.height(s[:, 0] - nrm[:, 0] * 7, s[:, 1] - nrm[:, 1] * 7)
        lo = land.height(s[:, 0] + nrm[:, 0] * 9, s[:, 1] + nrm[:, 1] * 9)
        mid = land.height(s[:, 0], s[:, 1])
        ramp = hi - lo < 4.5
        for q in (-1, 1):
            ramp |= np.roll(ramp, q)
        hi, lo = np.where(ramp, np.minimum(mid, np.minimum(hi, lo)) - 2.5, hi + 0.2), np.where(ramp, np.minimum(mid, lo) - 5, lo - 2)

        def pick(vals):
            return lambda x, z: vals[np.argmin((x[:, None] - s[None, :, 0]) ** 2 + (z[:, None] - s[None, :, 1]) ** 2, 1)]
        band(name, loop, pick(lo), pick(hi), seed, 1.3, butt, 1.0, (3, 7), 1.3, 0.02, 4, ratio, smooth=0, inward=inward, lip=lip, push=1.0, paint=paint,
             batter=lambda x, z: slope * land.sample(free, x, z))

    edge("gorge", land.GORGE, 11, True, "crimson", 3.4, slope=0.15)
    edge("mesa", land.MESA, 13, False, "crimson", 3.2, slope=0.25)
    edge("basalt", land.BASALT, 17, False, "basalt", 2.6, slope=0.25)
    for i, (loop, _) in enumerate(land.STEPS):
        edge("step%d" % i, loop, 19 + i, False, "sand", 2.0)


def rough_loop(cx, cz, rad, seed, squash=0.8):
    r = np.random.default_rng(seed)
    a = (np.arange(9) + r.uniform(0.1, 0.9, 9)) * math.tau / 9
    return [(cx + math.cos(t) * rad * q, cz + math.sin(t) * rad * q * squash) for t, q in zip(a, r.uniform(0.7, 1.15, 9))]


def city_rocks():
    """The rock the city leans on and the far side of its canyon."""
    mesa("back", [(-66, -20), (-38, -26), (-25, -30), (-19, -35), (-19, -52), (-36, -64), (-66, -62), (-74, -40)], -4, 40, 8, 1.0, 3.2, 1.0, (4, 9), 1.1, 0.10, 0, 0.22)
    mesa("back_west", [(-46, -18), (-39, -16), (-36, -4), (-37.5, 6), (-42, 12), (-50, 8), (-56, -8), (-54, -20)], -4, 13, 17, 0.8, 2.0, 0.8, (2.5, 5), 0.9, 0.16, 0, 0.22)
    mesa("front", [(24.5, 23), (29, 21), (37, 25), (40, 42), (26, 45), (22.5, 33)], -60, 0.5, 21, 0.8, 1.9, 0.8, (2.4, 5), 0.9, 0.03, 6, 0.18, jag=0)  # low: ships leave the pad over it
    mesa("shelf_end", [(3.0, 35.5), (12, 35), (23, 36), (27, 46), (15, 51), (3, 46)], -8, 2.6, 23, 0.7, 1.4, 0.7, (1.8, 4), 0.8, 0.05, 0, 0.2)
    mesa("plaza_step", [(-6, 8), (3, 9), (8.6, 7.6), (9.4, 10.2), (3, 11.8), (0.5, 15), (-0.8, 19), (-1.0, 30), (-6, 30)], -6, -0.75, 27, 0.6, 1.2, 0.6, (1.5, 3), 0.6, 0.02, 1, 0.25, jag=0)
    mesa("yard_step", [(-10, -29), (9, -29), (9.4, -33), (11, -46), (-10, -46)], -6, 4.3, 29, 0.7, 1.2, 0.7, (2, 4), 0.7, 0.02, 1, 0.22, jag=0)
    mesa("east_ledge", [(50, -30), (62, -44), (72, -34), (66, 10), (52, 14), (47, -4)], -60, -12, 27, 1.3, 3.0, 1.2, (4, 9), 1.6, 0.06, 8, 0.24)
    mesa("butte", [(96, -204), (116, -214), (140, -206), (146, -184), (126, -172), (104, -178)], -3, 50, 31, 1.6, 5.0, 1.6, (6, 14), 1.8, 0.09, 8, 0.24)
    mesa("spire", [(82, -250), (91, -255), (99, -248), (95, -239), (84, -240)], -3, 38, 35, 1.4, 2.4, 1.1, (5, 10), 1.4, 0.05, 6, 0.3, group=26)
    mesa("east_tower", [(92, -28), (108, -36), (124, -22), (122, 6), (104, 14), (92, 0)], 4, 34, 41, 1.4, 3.6, 1.3, (5, 11), 1.6, 0.10, 4, 0.24)
    for i, (c, sz) in enumerate([((3.4, -2.2, 14.4), (2.3, 1.7, 1.8)), ((6.6, -2.7, 15.2), (2.2, 1.4, 1.7)), ((9.6, -3.0, 16.6), (1.9, 1.2, 1.5)),
                                 ((1.8, -2.3, 16.7), (1.4, 1.1, 1.2)), ((5.4, -3.0, 17.3), (1.3, 0.8, 1.1)), ((12.2, -3.1, 18.3), (1.3, 0.9, 1.0)),
                                 ((21.9, -2.6, 28.6), (1.3, 1.3, 1.6)), ((21.6, -2.5, 24.0), (0.9, 1.0, 1.0)), ((-31, 5.1, -19), (2.2, 1.8, 2.0)),
                                 ((-36, 0.2, 17.0), (1.7, 1.3, 1.5)), ((-13, 5.0, -52), (2.4, 1.9, 2.0)), ((8.5, 5.0, -40), (1.6, 1.2, 1.4))]):
        boulder("cb%02d" % i, c, sz, 500 + i)


def mountain_mesh(field, paints, ratio, blocks=620):
    """Mountains and rubble slopes: a height field of mountains.py, thinned out where it is smooth."""
    y, paint, rubble, ground = field
    n, st = mountains.N, mountains.STEP
    on = y > -90
    cell = on[:-1, :-1] & on[1:, :-1] & on[:-1, 1:] & on[1:, 1:]
    cell &= np.maximum.reduce([(y - ground)[a:a + n - 1, b:b + n - 1] for a in (0, 1) for b in (0, 1)]) > -0.05
    j, i = np.nonzero(cell)
    q = np.stack([j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1], 1)
    ids, f = np.unique(q, return_inverse=True)
    v = np.stack([(ids % n) * st - land.W / 2, land.W / 2 - (ids // n) * st, y.ravel()[ids]], 1)
    me = bpy.data.meshes.new("mountains")
    me.from_pydata(v, [], f.reshape(-1, 4).tolist())
    ob = bpy.data.objects.new("mountains", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.modifiers.new("d", "DECIMATE").ratio = ratio
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = me
    print("PART mountains", len(q) * 2, "->", len(me.polygons), "tris", flush=True)
    w = np.array([tuple(p.co) for p in me.vertices])
    k = tuple(np.clip(np.round((c + land.W / 2) / st).astype(int), 0, n - 1) for c in (-w[:, 1], w[:, 0]))
    me.attributes.new("kind", "INT", "POINT").data.foreach_set("value", np.array([list(kit.PAINTS).index(p) for p in paints])[paint[k]])
    me.attributes.new("rubble", "FLOAT", "POINT").data.foreach_set("value", rubble[k].astype("f"))
    ob["col"], ob["paint"], ob["grp"] = True, "basalt", "land"
    kit.ROCKS.append(ob)
    # Fallen blocks on the slopes
    r = np.random.default_rng(79)
    spots = np.argwhere(on & (rubble > 0.6) & (y - ground > 0.1) & (y - ground < 7))
    for i, (a, b) in enumerate(spots[r.integers(0, len(spots), blocks)]):
        s = 0.35 + 1.5 * r.uniform() ** 3
        boulder("fallen%03d" % i, (b * st - land.W / 2, float(y[a, b]) + s * 0.1, a * st - land.W / 2), (s * r.uniform(0.9, 1.5), s * r.uniform(0.6, 1.0), s * r.uniform(0.8, 1.2)), 3000 + i, 1, paint=paints[paint[a, b]])


def outcrops(h):
    """Free-standing buttes and boulders between the regions, clear of roads, camps and landmarks."""
    mountain_mesh(kessara_mountains.field(h), kessara_mountains.PAINTS, 0.30)
    for i, (a, b, w, tag) in enumerate(land.RAMPS):  # rubble where the cliffs break off beside a ramp
        a, d = np.array(a, float), np.subtract(b, a)
        side = np.array([-d[1], d[0]]) / np.linalg.norm(d)
        loop = {"mesa": land.MESA, "basalt": land.BASALT, "steps": land.STEPS[0][0]}[tag]
        t = next(t for t in np.linspace(0, 1, 60) if land.sdf(np.array([a[0] + d[0] * t]), np.array([a[1] + d[1] * t]), loop)[0] > 0)
        for k, (o, back, s) in enumerate(((0.62, 0, 4.6), (0.72, -5, 3.2), (0.55, 6, 3.4), (0.80, -9, 2.0))):
            for sg in (-1, 1):
                q = a + d * t + d / np.linalg.norm(d) * back + side * sg * w * o
                boulder("ramp%d_%d_%d" % (i, k, sg), (q[0], float(land.sample(h, *q)) + s * 0.25, q[1]), (s, s * 0.9, s * 1.1), 700 + i * 20 + k * 2 + sg, 2, paint={"mesa": "crimson", "basalt": "basalt", "steps": "sand"}[tag])
    r = np.random.default_rng(77)
    n = 0
    while n < 190:
        x, z = r.uniform(-700, 700, 2)
        x, z = np.array([x]), np.array([z])
        if land.road_mask(x, z, 7)[0] > 0 or land.city_zone(x, z)[0] > 0.02 or abs(land.sdf(x, z, land.CANYON)[0]) < 7 or np.hypot(x[0] - 90, z[0] + 530) < 74:
            continue
        if any(math.hypot(x[0] - cx, z[0] - cz) < rr + 8 for cx, cz, rr in land.RESERVED.values()) or any(math.hypot(x[0] - cx, z[0] - cz) < 44 for cx, cz in land.CENTRES.values()):
            continue
        if math.hypot(x[0] + 190, z[0] - 220) < 150 or math.hypot(x[0] + 130, z[0] - 450) < 155 or math.hypot(x[0] - 392, z[0] + 348) < 60:
            continue
        if any(math.hypot(x[0] - a, z[0] - b) < c for a, b, c in ((-30, 88, 14), (18, -104, 10), (-88, -40, 10), (-78, -112, 12), (-14, -74, 6), (-38, -82, 6), (-60, -98, 6))):
            continue
        y = float(land.sample(h, x[0], z[0]))
        dark = land.sdf(x, z, land.BASALT)[0] > -30
        red = math.hypot(x[0] + 390, z[0] + 410) < 190 or math.hypot(x[0] - 90, z[0] + 530) < 170 or math.hypot(x[0] - 550, z[0] - 230) < 230
        for k in range(r.integers(1, 4)):
            s = r.uniform(0.8, 3.4) / (1 + k * 0.7)
            o = r.uniform(-4, 4, 2) * (k > 0)
            boulder("b%03d_%d" % (n, k), (x[0] + o[0], y + s * 0.15, z[0] + o[1]), (s * r.uniform(0.9, 1.4), s * r.uniform(0.6, 1.1), s * r.uniform(0.8, 1.2)), 900 + n * 4 + k, 2,
                    paint="basalt" if dark else ("crimson" if red else "sand"))
        n += 1


def up(a, n):
    """Smooth periodic resize of a square map."""
    m = a.shape[0]
    p = (np.arange(n) + 0.5) * m / n - 0.5
    i = np.floor(p).astype(int)
    f = p - i
    b = a[i % m] * (1 - f)[:, None] + a[(i + 1) % m] * f[:, None]
    return b[:, i % m] * (1 - f)[None] + b[:, (i + 1) % m] * f[None]


def on_top(bvh, x, z):
    """Height of whatever lies uppermost, rock or ground: light is baked there."""
    return np.array([bvh.ray_cast(Vector((a, -b, 200.0)), Vector((0, 0, -1)))[0].z for a, b in zip(x.ravel(), z.ravel())]).reshape(x.shape)


def paint_ground(h, bvh):
    n, m = 2048, 1024
    x, z = land.grid(m)
    y = up(np.roll(np.roll(h, 0, 0), 0, 1), m)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * land.STEP)
    gz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * land.STEP)
    slope = up(np.hypot(gx, gz), m)
    noise1, noise2 = kit.fft_noise(m, 1.9, seed=51), kit.fft_noise(m, 1.5, seed=52)

    def near(key, r0, r1):
        cx, cz = land.CENTRES[key] if isinstance(key, str) else key
        d = np.hypot(land.d_wrap(x, cx), land.d_wrap(z, cz)) + (noise1 - 0.5) * 60
        return (1 - land.smooth(r0, r1, d))[..., None]
    col = np.zeros((m, m, 3))
    col[:] = (0.87, 0.65, 0.44)

    def mix(c, w):
        nonlocal col
        col = col * (1 - w) + np.array(c) * w
    mix((0.80, 0.52, 0.35), (np.clip((noise1 - 0.45) * 2.2, 0, 1) * 0.65)[..., None])
    mix((0.93, 0.71, 0.43), land.dune_mask(x, z)[..., None] * 0.9)
    for key, r0, r1 in (("crimson_mesa", 110, 260), ("shrine_north", 90, 240), ("great_gorge", 100, 240)):
        mix((0.76, 0.43, 0.31), near(key, r0, r1) * 0.8)
    d_c = np.abs(land.sdf(x, z, land.CANYON))
    mix((0.78, 0.47, 0.33), ((1 - land.smooth(6, 60, d_c)) * 0.6)[..., None])
    mix((0.84, 0.60, 0.42), near("watchtower", 90, 200) * 0.6)
    lake = np.hypot(x - 392, (z + 348) * 1.25) + (noise2 - 0.5) * 16
    mix((0.55, 0.56, 0.32), ((1 - land.smooth(30, 62, lake)) * 0.75)[..., None])
    b = land.smooth(-70, 6, land.sdf(x, z, land.BASALT) + (noise1 - 0.5) * 70)
    b = np.maximum(b, 1 - land.smooth(20, 80, np.hypot(x - 600, z - 570) + (noise1 - 0.5) * 50))
    for cx, cz, q, _, paint in land.MOUNTAINS:
        if paint == "basalt":
            b = np.maximum(b, 1 - land.smooth(q, q + 45, np.hypot(x - cx, z - cz) + (noise1 - 0.5) * 40))
    mix((0.37, 0.34, 0.36), (b * 0.92)[..., None])
    rock = np.clip((slope - 0.42) / 0.5, 0, 1) * (1 - land.dune_mask(x, z))
    col *= (1 - 0.30 * rock)[..., None]
    road = land.road_mask(x, z) * (1 - land.smooth(-4, 2, land.sdf(x, z, land.CANYON)))
    mix((0.93, 0.76, 0.56), (road * 0.62)[..., None])
    # Occlusion and sun shadow cast by the cliffs
    k = 512
    gx_, gz_ = land.grid(k)
    gy = np.where(land.sdf(gx_, gz_, land.CANYON) > -3, land.sample(h, gx_, gz_), on_top(bvh, gx_, gz_))
    p = np.stack([gx_.ravel(), -gz_.ravel(), gy.ravel() + 0.85], 1)
    dirs = [(math.cos(a) * 0.72, math.sin(a) * 0.72, 0.69) for a in np.arange(8) * math.tau / 8]
    ao, lit = (q.reshape(k, k) for q in rays(p, np.tile((0.0, 0.0, 1.0), (len(p), 1)), bvh, 8, 34, dirs))
    ao, lit = up(ao, m), up(lit, m)
    col *= (0.62 + 0.38 * np.clip(ao * 1.15, 0, 1))[..., None]
    col *= (0.95 + 0.10 * noise2)[..., None]
    big = np.dstack([up(col[..., c], n) for c in range(3)])
    speck = kit.fft_noise(n, 1.1, seed=53)
    big *= (0.96 + 0.08 * speck)[..., None]
    kit.save_png(os.path.join(kit.TEX, "kessara_ground_paint.png"), big)
    # R sand (ripples), G road, B sunlit
    sand = np.clip(land.dune_mask(x, z) * 1.2 + 0.25 - rock - b, 0, 1)
    kit.save_png(os.path.join(kit.TEX, "kessara_ground_mask.png"), np.dstack([sand, road, lit]))


def split(ob, prefix, normals=None):
    """Cut a mesh into the 4 x 4 world cells so every piece can hop across the world seam with its ground chunk."""
    me = ob.data
    me.calc_loop_triangles()
    tv = np.zeros(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("vertices", tv)
    tl = np.zeros(len(tv), int)
    me.loop_triangles.foreach_get("loops", tl)
    co = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    ln = np.zeros(len(me.loops) * 3, "f")
    me.corner_normals.foreach_get("vector", ln)
    ln = ln.reshape(-1, 3) if normals is None else None
    tri = tv.reshape(-1, 3)
    ctr = co[tri].mean(1)
    size = land.W / CELLS
    cx = np.clip(((ctr[:, 0] + 720) // size).astype(int), 0, CELLS - 1)
    cz = np.clip(((-ctr[:, 1] + 720) // size).astype(int), 0, CELLS - 1)
    rgba = None
    if "Color" in me.color_attributes:
        rgba = np.zeros(len(me.vertices) * 4, "f")
        me.color_attributes["Color"].data.foreach_get("color", rgba)
        rgba = rgba.reshape(-1, 4)
        uv = np.zeros(len(me.loops) * 2, "f")
        me.uv_layers["UVMap"].data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
    for a in range(CELLS):
        for b in range(CELLS):
            pick = np.flatnonzero((cx == a) & (cz == b))
            if not len(pick):
                continue
            used, inv = np.unique(tri[pick], return_inverse=True)
            o = np.array([(a + 0.5) * size - 720, -((b + 0.5) * size - 720), 0])
            m2 = bpy.data.meshes.new("%s_%d_%d" % (prefix, a, b))
            m2.from_pydata((co[used] - o).tolist(), [], inv.reshape(-1, 3).tolist())
            loops = tl.reshape(-1, 3)[pick].ravel()
            if rgba is not None:
                at = m2.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
                at.data.foreach_set("color", rgba[used].ravel())
                m2.color_attributes.active_color = at
                m2.uv_layers.new(name="UVMap").data.foreach_set("uv", uv[loops].ravel())
            m2.shade_smooth()
            m2.normals_split_custom_set((ln[loops] if normals is None else normals[tri[pick].ravel()]).tolist())
            m2.materials.append(bpy.data.materials.get(prefix) or bpy.data.materials.new(prefix))
            bpy.context.scene.collection.objects.link(bpy.data.objects.new(m2.name, m2))
    bpy.data.objects.remove(ob)


# ---------------------------------------------------------------- light, baked on all cores
_JOB = {}


def _occ(k):
    v, n, bvh, dirs, reach, sun, cos = _JOB["a"]
    out = []
    for i in range(k, len(v), _JOB["n"]):
        nn = Vector(n[i])
        o = Vector(v[i]) + nn * 0.15
        occ = 0.0
        if cos:
            t = nn.orthogonal().normalized()
            b = nn.cross(t)
        for x, y, z in dirs:
            hit = bvh.ray_cast(o, t * x + b * y + nn * z if cos else Vector((x, y, z)), reach)
            if hit[0] is not None:
                occ += 1 - hit[3] / reach * (0.8 if cos else 1.0)
        out.append((1 - occ / len(dirs), 0.0 if nn.dot(sun) < 0 or bvh.ray_cast(o + sun * 0.8, sun, 260)[0] is not None else 1.0))
    return np.array(out)


def rays(v, n, bvh, count, reach, dirs=None):
    """Occlusion and sun per point: over a hemisphere round each normal, or along the given world directions."""
    cos = dirs is None
    dirs = dirs or [(math.sqrt((i + 0.5) / count) * math.cos(i * 2.399963), math.sqrt((i + 0.5) / count) * math.sin(i * 2.399963), math.sqrt(1 - (i + 0.5) / count)) for i in range(count)]
    cores = os.cpu_count()
    _JOB.update(a=(v, n, bvh, dirs, reach, Vector((kit.SUN.x, -kit.SUN.z, kit.SUN.y)), cos), n=cores)
    with get_context("fork").Pool(cores) as pool:
        parts = pool.map(_occ, range(cores))
    out = np.zeros((len(v), 2))
    for k, p in enumerate(parts):
        out[k::cores] = p
    return out[:, 0], out[:, 1]


def bake_rock(ob, bvh, count=14, glow=None):
    """Paint, occlusion and sun of all rocks in one go; glow(x, y, z) says how much lava lights a point."""
    v, n = kit.mesh_arrays(ob)
    ln = np.linalg.norm(n, axis=1)
    n[ln < 0.5] = (0, 0, 1)
    ao, lit = rays(v, n, bvh, count, 26.0)
    # Sand that lies hidden under a loose boulder would smear its darkness over the whole triangle round it
    e = np.zeros(len(ob.data.edges) * 2, int)
    ob.data.edges.foreach_get("vertices", e)
    a, b = e.reshape(-1, 2).T
    bright = ao.copy()
    np.maximum.at(bright, a, ao[b])
    np.maximum.at(bright, b, ao[a])
    under = (n[:, 2] > 0.75) & (ao < 0.45)
    ao = np.where(under, bright, ao)
    tint = np.zeros((len(v), 3))
    at = ob.data.attributes["kind"].data
    kind = np.zeros(len(at), int)
    at.foreach_get("value", kind)
    for i, name in enumerate(kit.PAINTS):
        k = kind == i
        if k.any():
            tint[k] = kit.rock_paint(v[k], n[k], name)
    loose = np.zeros(len(v))
    ob.data.attributes["rubble"].data.foreach_get("value", loose)
    dust = np.array([kit.PAINTS[p][2] for p in kit.PAINTS])[kind]
    tint += (dust * 0.86 - tint) * 0.55 * loose[:, None]
    glow = np.zeros(len(v)) if glow is None else glow(v[:, 0], v[:, 2], -v[:, 1]) * np.clip(1.0 - n[:, 2] * 0.7, 0.3, 1)
    uv = ob.data.uv_layers.new(name="UVMap")
    li = np.zeros(len(ob.data.loops), int)
    ob.data.loops.foreach_get("vertex_index", li)
    uv.data.foreach_set("uv", np.stack([lit[li], 1 - glow[li]], 1).astype("f").ravel())  # glTF turns v round, so the game reads the glow itself
    c = ob.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.concatenate([np.clip(tint, 0, 1), np.clip(ao, 0, 1)[:, None]], 1).astype("f").ravel())
    ob.data.color_attributes.active_color = c


def join_rocks(objs, name):
    """One mesh; the attribute "kind" remembers which paint each vertex gets."""
    for o in objs:
        if "kind" in o.data.attributes:
            continue
        a = o.data.attributes.new("kind", "INT", "POINT")
        a.data.foreach_set("value", np.full(len(o.data.vertices), list(kit.PAINTS).index(o["paint"])))
    return kit.join(objs, name)


def main():
    kit.reset()
    os.makedirs(kit.OUT, exist_ok=True)
    h = land.height_grid()
    save_height(h)
    ground = ground_mesh(h)
    rims()
    city_rocks()
    outcrops(h)
    bvh = kit.bvh_of(kit.ROCKS + [ground])
    if "notex" not in sys.argv:
        paint_ground(h, bvh)
    if "texonly" in sys.argv:
        return
    rock = join_rocks(kit.ROCKS, "rock")
    bake_rock(rock, bvh)
    rock.data.shade_smooth()
    rock.data.set_sharp_from_angle(angle=math.radians(38))
    print("PART cliffs", sum(len(p.vertices) - 2 for p in rock.data.polygons), "tris")
    split(rock, "Cliff")
    v = np.array([tuple(q.co) for q in ground.data.vertices])
    gx = (land.sample(h, v[:, 0] + 2, -v[:, 1]) - land.sample(h, v[:, 0] - 2, -v[:, 1])) / 4
    gz = (land.sample(h, v[:, 0], -v[:, 1] + 2) - land.sample(h, v[:, 0], -v[:, 1] - 2)) / 4
    nrm = np.stack([-gx, gz, np.ones(len(v))], 1)
    split(ground, "Ground", nrm / np.linalg.norm(nrm, axis=1, keepdims=True))
    kit.export("kessara_land.glb")


if __name__ == "__main__":
    main()
