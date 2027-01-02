# virelia_floor.png: where a floor, step or wall of a place lies low over the ground, so that no plant grows through it
# (virelia_field.gdshader). Also drops placed bushes that would do the same. Run after build_places.py.
import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage

import build_falls as bf
import virelia_land as land

N = 4096
STEP = land.W / N


def main():
    h = land.height_grid()
    on = np.zeros((N, N), bool)
    rooms = on.copy()
    r = np.random.default_rng(1)
    for name, t in bf.triangles("virelia_places.glb", lambda s: s.split("__")[-1] in ("stone", "flag", "wood", "clay", "lime", "metal")):
        c = next(v for k, v in {**land.CENTRES, "emerald_outpost": land.TOWN, "vista": land.VISTA}.items() if k in name)
        t = t + (c[0], 0, c[1])
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        area = np.linalg.norm(n, axis=1) / 2
        t, area = t[np.abs(n[:, 1]) > area * 0.8], area[np.abs(n[:, 1]) > area * 0.8]
        k = np.repeat(np.arange(len(t)), np.maximum(1, np.ceil(area / (STEP * 0.5) ** 2).astype(int)))  # points all over each triangle
        a, b = r.random((2, len(k)))
        over = a + b > 1
        a[over], b[over] = 1 - a[over], 1 - b[over]
        p = t[k, 0] + (t[k, 1] - t[k, 0]) * a[:, None] + (t[k, 2] - t[k, 0]) * b[:, None]
        up = p[:, 1] - land.sample(h, p[:, 0], p[:, 2])
        p = p[(up > -0.05) & (up < 1.9)]
        ix = ((p[:, (0, 2)] / land.W + 0.5) * N).astype(int) % N
        on[ix[:, 1], ix[:, 0]] = True
        if "_in_" in name:
            rooms[ix[:, 1], ix[:, 0]] = True
    on = ndimage.binary_closing(on, iterations=1) | ndimage.binary_dilation(rooms, iterations=5)  # 1.8 m: tall grass at the wall would lean into the room
    Image.fromarray((on * 255).astype("uint8")).save(os.path.join(bf.kit.TEX, "virelia_floor.png"))
    print("covered", round(on.mean() * land.W ** 2), "m2")
    dist = ndimage.distance_transform_edt(~on) * STEP
    path = os.path.join(bf.kit.OUT, "virelia_plants.json")
    plants = json.load(open(path))
    keep = [p for p in plants if p[0] != "shrub" or p[5] > -900 or dist[int((p[2] / land.W + 0.5) * N) % N, int((p[1] / land.W + 0.5) * N) % N] > 0.9 * p[4]]
    print("bushes dropped", len(plants) - len(keep))
    json.dump(keep, open(path, "w"))


if __name__ == "__main__":
    main()
