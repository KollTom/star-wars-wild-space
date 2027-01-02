"""Kessara's painted sky without its moons and with joining ends -> sky_kessara_band.png (needs numpy, scipy, Pillow)."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

T = "assets/textures/kessara/"
a = np.asarray(Image.open(T + "sky_kessara_twilight_raw.jpg").convert("RGB")).astype(float)
h, w, _ = a.shape

# Moons out: smooth fill from the surroundings, brush strokes from the same height further left.
y, x = np.mgrid[:h, :w]
hole = (np.hypot(x - 944, y - 213) < 165) | (np.hypot(x - 1064, y - 193) < 60)
q = 4
small, m = a[::q, ::q].copy(), hole[::q, ::q]
small[m] = small[~m].mean(0)
for _ in range(6000):
    p = np.pad(small, ((1, 1), (1, 1), (0, 0)), "edge")
    small[m] = ((p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 4)[m]
fill = np.stack([zoom(small[..., c], (h / small.shape[0], w / small.shape[1]), order=1) for c in range(3)], -1)
strokes = a - gaussian_filter(a, (12, 12, 0))
fill += np.roll(strokes, 560, 1)
soft = gaussian_filter(hole.astype(float), 14)[..., None]
soft = np.clip(soft * 2, 0, 1)
a = a * (1 - soft) + fill * soft

# Ends joined over n columns: broad colours blend slowly, brush strokes quickly.
n = 360
t = np.linspace(0, 1, n)[None, :, None]
out = np.zeros((h, w - n, 3))
rest = a
for sigma, width in ((40, 1.0), (10, 0.5), (0, 0.15)):
    low = gaussian_filter(rest, (sigma, sigma, 0)) if sigma else rest
    rest = rest - low
    k = np.clip((t - 0.5) / width + 0.5, 0, 1)
    k = k * k * (3 - 2 * k)
    band = low[:, : w - n].copy()
    band[:, :n] = low[:, w - n :] * (1 - k) + low[:, :n] * k
    out += band
Image.fromarray(out.clip(0, 255).astype(np.uint8)).save(T + "sky_kessara_band.png")
