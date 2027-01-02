# Paints the leaf atlas (virelia_leaves.png, 4 x 4 tiles), the bark (virelia_bark.png, tiles) and its normal map.
# Run with any Python that has numpy and pillow; build_flora.py knows the same tile layout.
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/textures/virelia")
T = 512   # one tile in the finished picture
SS = 2    # painted twice as large, then scaled down
r = np.random.default_rng(12)


def hexc(c, k=1.0):
    return tuple(int(np.clip(v * 255 * k, 0, 255)) for v in c)


def leaf(d, x, y, a, L, w, col, vein=True, lobes=0, line=True):
    """One leaf from its stem (x, y) towards angle a, lit half and shaded half, dark outline."""
    c, s = math.cos(a), math.sin(a)
    t = np.linspace(0, 1, 9)
    half = np.sin(np.pi * t ** 0.75) * w * (1 + (0.22 * np.cos(t * math.tau * lobes) if lobes else 0))
    bend = np.sin(t * math.pi) * L * 0.08
    left = [(x + c * L * q - s * (h + b), y + s * L * q + c * (h + b)) for q, h, b in zip(t, half, bend)]
    right = [(x + c * L * q - s * (-h + b), y + s * L * q + c * (-h + b)) for q, h, b in zip(t, half, bend)]
    mid = [(x + c * L * q - s * b, y + s * L * q + c * b) for q, b in zip(t, bend)]
    up_left = c > 0  # the half that looks up gets the light
    d.polygon(left + right[::-1], fill=hexc(col))
    d.polygon((left if not up_left else right) + mid[::-1], fill=hexc(col, 1.22))
    if vein:
        d.line(mid, fill=hexc(col, 0.72), width=max(1, int(w * 0.10)))
    if line:
        d.line(left + right[::-1] + [left[0]], fill=hexc(col, 0.42), width=max(1, int(w * 0.13)))


def tile(w=1, h=1):
    im = Image.new("RGBA", (T * SS * w, T * SS * h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def green(t, warm=0.0):
    """0 deep shade .. 1 sunlit yellow green."""
    a, b, c = np.array((0.13, 0.23, 0.13)), np.array((0.30, 0.44, 0.18)), np.array((0.62, 0.70, 0.30))
    q = a + (b - a) * min(t * 2, 1) if t < 0.5 else b + (c - b) * (t * 2 - 1)
    return tuple(np.clip(q + np.array((0.10, 0.03, -0.03)) * warm, 0, 1))


def clump(size, count, L, spread=0.40, ragged=0.08, flat=0.86):
    """A cushion of leaves: dark ones behind and below, light ones in front and on top."""
    im, d = tile(size, size)
    n = T * SS * size
    for i in range(count):
        k = i / count
        a, q = r.uniform(0, math.tau), math.sqrt(r.uniform(0, 1)) * (spread + ragged * (1 - k))
        lump = 1 + 0.05 * math.sin(a * 7 + 1) + 0.05 * math.sin(a * 11)
        x, y = 0.5 + math.cos(a) * q * lump, 0.5 + math.sin(a) * q * lump * flat
        light = np.clip(0.62 - (y - 0.5) * 1.15 + (k - 0.75) * 0.75 + r.normal(0, 0.07), 0.02, 1)
        out = math.atan2(y - 0.42, x - 0.5) + r.normal(0, 0.7)
        s = L * r.uniform(0.75, 1.2)
        leaf(d, x * n, y * n, out, s, s * 0.30, green(light, r.uniform(-0.3, 0.6)))
    return im


def spray(leaves, L, w, warm=0.0, lobes=0, base=(0.5, 0.98)):
    """Twigs that fan out from the foot of the tile."""
    im, d = tile()
    n = T * SS
    for i in range(9):
        a = -math.pi / 2 + (i - 4) * 0.19 + r.normal(0, 0.05)
        x, y = base[0] * n, base[1] * n
        R = n * r.uniform(0.55, 0.80) * (1 - abs(i - 4) * 0.045)
        pts = [(x + math.cos(a + q * 0.25 * np.sign(i - 4)) * R * q, y + math.sin(a + q * 0.25 * np.sign(i - 4)) * R * q) for q in np.linspace(0, 1, 9)]
        d.line(pts, fill=hexc((0.24, 0.19, 0.12)), width=6)
    todo = []
    for i in range(leaves):
        j = r.integers(9)
        a = -math.pi / 2 + (j - 4) * 0.19
        q = r.uniform(0.22, 0.92)
        px = base[0] * n + math.cos(a + q * 0.25 * np.sign(j - 4)) * n * 0.72 * q
        py = base[1] * n + math.sin(a + q * 0.25 * np.sign(j - 4)) * n * 0.72 * q
        todo.append((px, py, a + r.choice((-1, 1)) * r.uniform(0.3, 1.1), i / leaves))
    for px, py, a, k in todo:
        s = L * r.uniform(0.7, 1.15)
        leaf(d, px, py, a, s, s * w, green(np.clip(0.25 + k * 0.5 + (0.5 - py / n) * 0.4 + r.normal(0, 0.06), 0.03, 1), warm), lobes=lobes)
    return im


def frond():
    """One fern leaf, stem up the middle."""
    im, d = tile()
    n = T * SS
    x0 = n / 2
    for k in np.linspace(0.02, 0.97, 25):
        y = n * (0.985 - k * 0.95)
        L = n * 0.44 * min(1, 0.45 + 3.2 * k) * (1 - k) ** 0.85 + n * 0.012
        for sg in (-1, 1):
            a = -math.pi / 2 + sg * (1.35 - 0.45 * k)
            for q in np.linspace(0.08, 0.95, 9):  # small leaflets along each side rib
                p = (x0 + math.cos(a) * L * q, y + math.sin(a) * L * q)
                for s2 in (-1, 1):
                    leaf(d, p[0], p[1], a + s2 * 0.95, n * 0.052 * (1.15 - q * 0.8), n * 0.014, green(np.clip(0.32 + 0.35 * k + (0.14 if sg > 0 else -0.04) + r.normal(0, 0.03), 0, 1)), False, 0, False)
            leaf(d, x0, y, a, L, n * 0.007, green(0.30), False, 0, False)
    d.line([(x0, n), (x0, n * 0.03)], fill=hexc((0.42, 0.45, 0.20)), width=9)
    return im


def broadleaf():
    im, d = tile()
    n = T * SS
    for i, a in enumerate((-2.55, -0.60, -2.25, -0.90, -1.95, -1.2, -1.55)):
        leaf(d, n * 0.5, n * 0.97, a, n * r.uniform(0.50, 0.80), n * 0.085, green(0.30 + i * 0.075), True)
    return im


def vine(leafy=True):
    """Hanging strand: fixed at the top of the tile, runs out below."""
    im, d = tile()
    n = T * SS
    for x0, L in ((0.18, 0.80), (0.34, 0.97), (0.50, 0.66), (0.66, 0.90), (0.83, 0.74)):
        ph = r.uniform(0, 6)
        pts = [(n * (x0 + 0.025 * math.sin(q * 7 + ph)), n * L * q) for q in np.linspace(0, 1, 30)]
        d.line(pts, fill=hexc((0.25, 0.25, 0.13)), width=8 if leafy else 13)
        for i, (px, py) in enumerate(pts[1:]):
            for sg in (-1, 1):
                if leafy:
                    s = n * 0.055 * (1.2 - 0.6 * i / 30) * r.uniform(0.7, 1.2)
                    leaf(d, px, py, math.pi / 2 + sg * r.uniform(0.4, 1.2), s, s * 0.34, green(np.clip(0.62 - 0.35 * i / 30 + r.normal(0, 0.08), 0, 1)))
                elif r.random() < 0.85:
                    s = n * 0.075 * (1.15 - 0.8 * i / 30)
                    leaf(d, px, py, math.pi / 2 + sg * r.uniform(0.05, 0.5), s, s * 0.13, green(np.clip(0.52 - 0.3 * i / 30 + r.normal(0, 0.08), 0, 1), 0.4), False, 0, False)
    return im


def grass():
    im, d = tile()
    n = T * SS
    for i in range(80):
        k = i / 80
        x = n * r.uniform(0.18, 0.82)
        lean = (x / n - 0.5) * 0.9 + r.normal(0, 0.16)
        L = n * r.uniform(0.45, 0.92) * (1 - 0.25 * k)
        w = n * r.uniform(0.008, 0.016)
        p = [(x + math.sin(lean) * L * q + lean * L * 0.35 * q * q, n - math.cos(lean) * L * q) for q in np.linspace(0, 1, 7)]
        poly = [(px - w * (1 - q), py) for (px, py), q in zip(p, np.linspace(0, 1, 7))] + [(px + w * (1 - q), py) for (px, py), q in zip(p[::-1], np.linspace(1, 0, 7))]
        d.polygon(poly, fill=hexc(green(np.clip(0.28 + 0.55 * k + r.normal(0, 0.08), 0, 1), 0.5)))
    return im


def flowers():
    """Four small flowering plants: white, violet, yellow, pale blue; one per quarter."""
    im, d = tile()
    n = T * SS
    for q, col in enumerate(((0.92, 0.92, 0.84), (0.66, 0.50, 0.82), (0.94, 0.80, 0.36), (0.52, 0.76, 0.86))):
        ox, oy, m = n / 2 * (q % 2), n / 2 * (q // 2), n / 2
        for i in range(12):
            x = ox + m * (0.5 + r.normal(0, 0.10))
            tx, ty = ox + m * r.uniform(0.14, 0.86), oy + m * r.uniform(0.12, 0.55)
            d.line([(x, oy + m * 0.99), ((x + tx) / 2 + 8, (oy + m + ty) / 2), (tx, ty)], fill=hexc(green(0.42)), width=5)
            for s in (-1, 1):
                leaf(d, (x + tx) / 2, (oy + m + ty) / 2, -math.pi / 2 + s * 0.9, m * 0.16, m * 0.03, green(0.45 + 0.1 * s), False)
            R = m * r.uniform(0.05, 0.075)
            for p in range(6):
                a = p * math.tau / 6 + i
                leaf(d, tx, ty, a, R, R * 0.36, tuple(np.array(col) * r.uniform(0.85, 1.05)), False, 0, True)
            d.ellipse([tx - R * .28, ty - R * .28, tx + R * .28, ty + R * .28], fill=hexc((0.96, 0.78, 0.30)))
    return im


def pine():
    """Conifer branch, stem from the foot of the tile upwards."""
    im, d = tile()
    n = T * SS
    x0 = n / 2
    for k in np.linspace(0.03, 0.97, 22):
        y = n * (0.985 - 0.95 * k)
        L = n * 0.44 * (1 - k) ** 1.05 * min(1, 0.5 + 3 * k) + n * 0.03
        for sg in (-1, 1):
            a = -math.pi / 2 + sg * (1.22 - 0.4 * k)
            for q in np.linspace(0.0, 1, max(4, int(L / 26))):
                p = (x0 + math.cos(a) * L * q, y + math.sin(a) * L * q)
                for s2 in (-0.8, -0.3, 0.3, 0.8):
                    c = np.array(green(np.clip(0.20 + 0.30 * q + r.normal(0, 0.06), 0, 1))) * (0.85, 0.98, 1.05)
                    e = (p[0] + math.cos(a + s2) * n * 0.045, p[1] + math.sin(a + s2) * n * 0.045)
                    d.line([p, e], fill=hexc(c), width=6)
            d.line([(x0, y), (x0 + math.cos(a) * L, y + math.sin(a) * L)], fill=hexc((0.27, 0.20, 0.13)), width=5)
    d.line([(x0, n), (x0, n * 0.04)], fill=hexc((0.30, 0.22, 0.14)), width=12)
    return im


def reeds():
    im, d = tile()
    n = T * SS
    for i in range(26):
        x = n * r.uniform(0.25, 0.75)
        lean = (x / n - 0.5) * 0.45 + r.normal(0, 0.06)
        L = n * r.uniform(0.6, 0.95)
        w = n * 0.011
        p = [(x + lean * L * q * q, n - L * q) for q in np.linspace(0, 1, 7)]
        d.polygon([(a - w * (1 - q * 0.9), b) for (a, b), q in zip(p, np.linspace(0, 1, 7))] + [(a + w * (1 - q * 0.9), b) for (a, b), q in zip(p[::-1], np.linspace(1, 0, 7))], fill=hexc(green(0.3 + 0.5 * i / 26)))
        if i % 4 == 0:
            tx, ty = p[-1]
            d.rounded_rectangle([tx - 13, ty - 20, tx + 13, ty + 90], 13, fill=hexc((0.40, 0.25, 0.14)), outline=hexc((0.2, 0.12, 0.08)), width=3)
    return im


def bark(n=1024):
    """Ridged bark, tiles both ways; ridges run upwards. Returns colour and height."""
    y, x = np.mgrid[0:n, 0:n] / n
    t = math.tau
    w = x + 0.012 * np.sin(t * (y + 0.3)) + 0.006 * np.sin(t * (y * 2 + x * 2)) + 0.0025 * np.sin(t * (y * 5 + 3 * x))
    ridge = np.zeros((n, n))
    for f, a, ph, fy in ((9, 0.55, 0.0, 1), (17, 0.32, 1.7, -2), (31, 0.18, 4.0, 3)):
        s = np.sin(t * (w * f + 0.10 * np.sin(t * (y * fy + ph)) + 0.07 * np.sin(t * (y * 3 + x * 2 + ph * 2))) + ph)
        ridge += a * (1 - np.abs(s)) ** 0.8
    crack = 0.5 + 0.5 * np.sin(t * (y * 11 + 1.4 * np.sin(t * (w * 9 + 0.2)) + 0.6 * np.sin(t * w * 17)))
    h = np.clip(1 - ridge, 0, 1) ** 0.8 * (0.82 + 0.18 * np.clip(crack * 3, 0, 1))
    h = (h - h.min()) / (h.max() - h.min())
    tone = 0.45 + 0.55 * h
    big = 0.5 + 0.5 * np.sin(t * (x * 2 + y)) * np.sin(t * (y * 3 - x) + 1)
    col = np.stack([(0.30 + 0.34 * h) * (0.9 + 0.2 * big), (0.21 + 0.27 * h) * (0.94 + 0.12 * big), 0.145 + 0.19 * h], -1)
    noise = r.normal(0, 0.012, (n, n, 1))
    return np.clip(col * (0.85 + 0.25 * tone[..., None]) + noise, 0, 1), h


def main():
    os.makedirs(TEX, exist_ok=True)
    at = Image.new("RGBA", (T * 4, T * 4), (0, 0, 0, 0))

    def put(im, x, y):
        at.paste(im.resize((im.width // SS, im.height // SS), Image.LANCZOS), (x * T, y * T))
    put(clump(2, 3300, 76, 0.38, 0.05, 0.92), 0, 0)
    put(clump(1, 520, 92, 0.32, 0.09), 2, 0)
    put(clump(1, 300, 118, 0.33, 0.10, 0.80), 3, 0)
    put(spray(230, 125, 0.36), 2, 1)
    put(broadleaf(), 3, 1)
    put(frond(), 0, 2)
    put(reeds(), 1, 2)
    put(vine(True), 2, 2)
    put(vine(False), 3, 2)
    put(grass(), 0, 3)
    put(flowers(), 1, 3)
    put(pine(), 2, 3)
    col, h = bark()
    b = Image.fromarray((col * 255).astype("uint8"))
    put(b.convert("RGBA").resize((T * SS, T * SS)), 3, 3)
    a = np.asarray(at).astype(float)
    k = a[..., 3:] / 255
    rgb, w = a[..., :3] * k, k.copy()
    full = rgb.copy()
    for s in (2, 6, 16, 48):  # colour runs on under the clear parts, so no dark rims appear far away
        bl = np.dstack([np.asarray(Image.fromarray(np.dstack([rgb, w * 255])[..., c].astype("uint8")).filter(ImageFilter.GaussianBlur(s))) for c in range(4)]).astype(float)
        bl = bl[..., :3] / np.maximum(bl[..., 3:] / 255, 0.02)
        full = np.where(w > 0.02, full / np.maximum(w, 1e-3) if s == 2 else full, np.clip(bl, 0, 255))
        if s == 2:
            pass
        w = np.maximum(w, (bl.sum(-1, keepdims=True) > 60) * 1.0)
        rgb = full * w
    Image.fromarray(np.dstack([np.clip(full, 0, 255), a[..., 3]]).astype("uint8"), "RGBA").save(os.path.join(TEX, "virelia_leaves.png"))
    b.save(os.path.join(TEX, "virelia_bark.png"))
    gx, gy = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * 7, (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 7
    m = np.sqrt(gx ** 2 + gy ** 2 + 1)
    Image.fromarray((np.stack([gx / m, -gy / m, 1 / m], -1) * 127 + 128).astype("uint8")).save(os.path.join(TEX, "virelia_bark_normal.png"))


if __name__ == "__main__":
    main()
