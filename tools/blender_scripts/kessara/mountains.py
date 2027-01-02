# Mountains as one height field on a 1.2 m grid, for any planet with a 1440 m land module: ridges and gullies worn by water,
# hard and soft rock layers, broken joints, blunt worn summits, and rubble slopes at the foot of mountains and plateau walls.
import numpy as np

import land
from land import smooth

N = 1200
STEP = land.W / N


def grid():
    a = np.arange(N) * STEP - land.W / 2
    return np.meshgrid(a, a)


def noise(seed, size):
    """Like ignis_land.noise on this finer grid."""
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None, :]) * N
    k0 = land.W / size / 2
    q = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(N, N))) * np.exp(-((k - k0) / (k0 * 0.5)) ** 2) * (k > 0)).real
    return q / q.std()


def blur(a, r):
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None, :]) * N
    return np.fft.ifft2(np.fft.fft2(a) * np.exp(-0.5 * (k * r * np.pi * 2 / N) ** 2)).real


def crease(seed, size):
    return 1 - np.minimum(np.abs(noise(seed, size)) * 1.1, 1)


def cells(seed, size):
    """Random number per joint block, blocks of about size metres with crooked edges."""
    n = int(land.W / size)
    r = np.random.default_rng(seed)
    jx, jz, v = r.uniform(0.1, 0.9, (n, n)), r.uniform(0.1, 0.9, (n, n)), r.uniform(-1, 1, (n, n))
    x, z = grid()
    x, z = (x + land.W / 2 + noise(seed + 1, 9) * 0.7) / land.W * n, (z + land.W / 2 + noise(seed + 2, 9) * 0.7) / land.W * n
    ix, iz = np.floor(x).astype(int), np.floor(z).astype(int)
    best, out = np.full(x.shape, 1e9), np.zeros(x.shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            j, i = (iz + a) % n, (ix + b) % n
            d = np.hypot(ix + b + jx[j, i] - x, iz + a + jz[j, i] - z)
            k = d < best
            best, out = np.where(k, d, best), np.where(k, v[j, i], out)
    return out


def wear(h, where, drops, seed):
    """Rain: drops run downhill, cut gullies where they are fast and leave rubble where they slow down."""
    r = np.random.default_rng(seed)
    src = np.argwhere(where)
    h = h.copy()
    for _ in range(max(1, drops // 20000)):
        p = src[r.integers(0, len(src), 20000)] + r.uniform(0, 1, (20000, 2))
        d = np.zeros_like(p)
        speed, water, load = np.ones(len(p)), np.ones(len(p)), np.zeros(len(p))
        for _ in range(44):
            i = np.floor(p).astype(int)
            f = p - i
            a, b = i[:, 0] % N, i[:, 1] % N
            a1, b1 = (a + 1) % N, (b + 1) % N
            h00, h01, h10, h11 = h[a, b], h[a, b1], h[a1, b], h[a1, b1]
            gz = (h10 - h00) * (1 - f[:, 1]) + (h11 - h01) * f[:, 1]
            gx = (h01 - h00) * (1 - f[:, 0]) + (h11 - h10) * f[:, 0]
            y = (h00 * (1 - f[:, 1]) + h01 * f[:, 1]) * (1 - f[:, 0]) + (h10 * (1 - f[:, 1]) + h11 * f[:, 1]) * f[:, 0]
            d = d * 0.25 - np.stack([gz, gx], 1) * 0.75
            d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
            q = p + d
            k = np.floor(q).astype(int)
            g = q - k
            c, e = k[:, 0] % N, k[:, 1] % N
            c1, e1 = (c + 1) % N, (e + 1) % N
            y1 = (h[c, e] * (1 - g[:, 1]) + h[c, e1] * g[:, 1]) * (1 - g[:, 0]) + (h[c1, e] * (1 - g[:, 1]) + h[c1, e1] * g[:, 1]) * g[:, 0]
            fall = y1 - y
            cap = np.maximum(-fall, 0.02) * speed * water * 3.0
            give = np.where(fall > 0, np.minimum(fall, load), np.where(load > cap, (load - cap) * 0.12, -np.minimum((cap - load) * 0.10, -fall * 0.5)))
            load = load - give
            for u, v, w in ((a, b, (1 - f[:, 0]) * (1 - f[:, 1])), (a, b1, (1 - f[:, 0]) * f[:, 1]), (a1, b, f[:, 0] * (1 - f[:, 1])), (a1, b1, f[:, 0] * f[:, 1])):
                np.add.at(h, (u, v), np.clip(give, -0.35, 0.35) * w)
            speed = np.sqrt(np.clip(speed ** 2 - fall * 1.2, 0.05, 30))
            water *= 0.975
            p = q
    return h


def layers(y, x, z, seed, tilt=1.0):
    """Hard bands stand as cliffs, soft ones lie as slopes between them."""
    r = np.random.default_rng(seed)
    edge = np.concatenate([[-40.0], -40 + np.cumsum(r.uniform(4.5, 11.0, 40))])
    tilt = (x * 0.045 + z * 0.03) * tilt + noise(seed, 90) * 1.6
    t = y + tilt
    k = np.clip(np.searchsorted(edge, t, "right") - 1, 0, len(edge) - 2)
    lo, hi = edge[k], edge[k + 1]
    f = np.clip((t - lo) / (hi - lo), 0, 1)
    g = np.where(f < 0.58, f * 0.62, 0.36 + (0.64) * smooth(0.58, 0.86, f) * 0.86 + np.clip(f - 0.86, 0, 1) / 0.14 * 0.0896)
    return lo + (hi - lo) * g - tilt


def worn(y, there, size=7.0, keep=0.35):
    """Weather takes what sticks out most: summits and crests end blunt instead of in a point."""
    out = y - blur(y, size)
    return np.where(there, y - np.maximum(out - 0.8, 0) * (1 - keep), y)


def spread(a, r, pick):
    """Highest (np.maximum) or lowest (np.minimum) value within about r cells."""
    for _ in range(r):
        a = pick.reduce([a, np.roll(a, 1, 0), np.roll(a, -1, 0), np.roll(a, 1, 1), np.roll(a, -1, 1)])
        a = pick.reduce([a, np.roll(a, 1, (0, 1)), np.roll(a, -1, (0, 1))]) if _ % 2 else pick.reduce([a, np.roll(a, (1, -1), (0, 1)), np.roll(a, (-1, 1), (0, 1))])
    return a


def no_knobs(y, ground, r):
    """Knobs narrower than about 2 r cells on top of a mountain are gone long ago; its flanks keep their ribs."""
    up = y - ground
    top = smooth(0.55, 0.75, up / np.maximum(spread(up, 16, np.maximum), 8.0))
    flat = spread(spread(y, r, np.minimum), r, np.maximum)
    return y - (y - blur(flat, 1.2)) * top * (y > flat)


def field(h, free, buttes, walls, paints, seed=0, tilt=1.0, beds=0.0, knobs=2, bulk=1.0, reach=0.0):
    """Rock height on this grid (-99 where there is none), number of its paint, share of loose rubble, ground.
    h: the 3 m ground grid. free: 0 where no rock may lie, on the 3 m grid. buttes: x, z, radius, height, paint, peak or table.
    tilt: how far the beds dip, beds: how sharply their edges stand out after the last rain, knobs: half width in cells of what is broken off the tops.
    bulk: below 1 the mass stays wide further up. reach: every mountain is raised until weather leaves it this share of its height (0: take what is left).
    walls: outline, height of its upper level, paint, True where the low side is inside."""
    args = (walls, paints, seed, tilt, beds, knobs, bulk)
    if reach:
        want = [b[3] * reach for b in buttes]
        for _ in range(2):
            y, _, _, ground = field(h, free, buttes, *args)
            up = np.maximum(y - ground, 0)[::3, ::3]
            x, z = (a[::3, ::3] for a in grid())
            tops = [np.percentile(up[np.hypot(land.d_wrap(x, b[0]), land.d_wrap(z, b[1])) < b[2]], 97) for b in buttes]
            buttes = [(*b[:3], b[3] * np.clip(w / max(t, 1), 1.0, 1.5), *b[4:]) for b, t, w in zip(buttes, tops, want)]
    x, z = grid()
    ground = land.sample(h, x, z)
    free = np.clip(land.sample(free, x, z), 0, 1)
    wx, wz = x + noise(seed + 1, 60) * 5 + noise(seed + 2, 22) * 2.0, z + noise(seed + 3, 60) * 5 + noise(seed + 4, 22) * 2.0
    m, paint = np.zeros(x.shape), np.zeros(x.shape, int)
    for cx, cz, rad, up, tag, peak in buttes:
        w = tuple(slice(max(0, int((c + land.W / 2 - rad * 1.45 - 20) / STEP)), int((c + land.W / 2 + rad * 1.45 + 20) / STEP)) for c in (cz, cx))
        t = np.clip(np.hypot(wx[w] - cx, wz[w] - cz) / (rad * 1.45), 0, 1)
        if peak:  # a rounded crown on a slope that eases out
            q = up * 1.22 * np.maximum(1 - (np.hypot(t, 0.19) - 0.19) / (np.hypot(1, 0.19) - 0.19), 0) ** (1.18 * bulk)
        else:
            q = up * 1.12 * np.where(t < 0.42, 1.0 - t * 0.12, 0.95 * np.maximum(1 - (t - 0.42) / 0.58, 0) ** (1.2 * bulk) if bulk < 1 else 0.59 * np.maximum(1 - (t - 0.42) / 0.58, 0) ** 1.2)
        k = q > m[w]
        m[w], paint[w] = np.where(k, q, m[w]), np.where(k, paints.index(tag), paint[w])
    ridge = crease(seed + 5, 58) * 0.55 + crease(seed + 6, 27) * 0.30 + crease(seed + 7, 13) * 0.15
    m = np.maximum(m - 2.4, 0)  # the foot ends soon instead of running out over the plain
    there = m > 0
    m = m * (0.55 + 0.80 * ridge) + noise(seed + 8, 8) * 0.5 * smooth(1, 8, m)
    y = worn(ground + m, there, 9.0, 0.4)
    y = worn(wear(y, there, 260000, seed + 9), there, 7.0, 0.5)
    sharp = layers(y, x, z, seed + 12, tilt)
    y = y + (sharp - y) * smooth(1.5, 7, y - ground)
    gz, gx = np.gradient(y, STEP)
    steep = smooth(0.7, 1.5, np.hypot(gx, gz))
    y = y + (cells(seed + 21, 6.5) * 1.5 + cells(seed + 24, 3.2) * 0.8) * steep
    y = worn(wear(y, there, 60000, seed + 10), there, 3.5, 0.65)
    y = y + (layers(y, x, z, seed + 12, tilt) - y) * smooth(1.5, 7, y - ground) * beds
    y = no_knobs(y, ground, knobs)
    there = there | (y - ground > 0.4)
    rubble = there * (1 - steep) * smooth(0.25, 0.5, np.hypot(gx, gz))
    for loop, top, tag, inside in walls:  # rubble that fell from the plateau walls
        d = land.sdf(x, z, loop) * (1 if inside else -1)
        near = (d > -3) & (d < 40)
        rise = np.clip(top - ground, 0, 30)
        cone = rise * (0.26 + 0.17 * noise(seed + 31, 26) + 0.05 * noise(seed + 32, 9)) - np.maximum(d - 1.5 - 0.25 * rise, 0) * 0.62 + noise(seed + 33, 4) * 0.35
        k = near & (cone > 0.05) & (ground + cone > y)
        y, paint, rubble = np.where(k, ground + cone, y), np.where(k, paints.index(tag), paint), np.where(k, 1.0, rubble)
        there = there | (near & (cone > -1.5) & (rise > 5))
    y = np.where(there, ground + (y - ground + 0.5) * free - 0.5 - 1.2 * (1 - smooth(0.0, 0.7, (y - ground) * free)), -99.0)
    y[y < ground - 1.6] = -99.0
    return y, paint, rubble, ground


def look(name, h, y, paint, rubble, ground, sun):
    """Quick look: relief shading of the whole world as name.png, the numbers as name.npz."""
    from PIL import Image
    np.savez_compressed(name + ".npz", y=y, paint=paint, rubble=rubble, ground=ground)
    s = np.maximum(y, ground)
    gz, gx = np.gradient(s, STEP)
    n = np.stack([-gx, np.ones_like(s), -gz], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lit = np.clip(n @ np.array(sun) * 1.05, 0, 1)
    Image.fromarray((np.where(y > ground, lit, lit * 0.7) * 255).astype("uint8")).save(name + ".png")


def quick(field_of, height_grid, sun):
    """python <planet>_mountains.py /tmp/name: builds only the height field, without Blender."""
    import os
    import sys
    cache = sys.argv[1] + "_h.npy"
    if not os.path.exists(cache):
        np.save(cache, height_grid())
    h = np.load(cache)
    f = field_of(h)
    print("mountain cells", int((f[0] > f[3]).sum()), "highest", f[0].max())
    look(sys.argv[1], h, *f, sun)
