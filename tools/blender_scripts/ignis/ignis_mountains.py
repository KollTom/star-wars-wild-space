# Where the mountains of Ignis Prime stand; how they are shaped is in ../kessara/mountains.py.
import numpy as np

import ignis_land as land
import mountains
from land import smooth

PAINTS = ["basalt", "rust", "sulfur", "scoria", "obsidian"]
HOMES = [(-662, -110, 45), (-425, 130, 45), (238, 130, 45), (658, -230, 45), (-276, 262, 24), (434, 184, 24), (252, 290, 24), (366, -152, 24)]  # animals live here


def field(h):
    x, z = land.grid(land.N)
    free = land.open_land(x, z)
    for cx, cz, r in HOMES:
        free = np.minimum(free, smooth(r, r + 14, land.near(x, z, (cx, cz))))
    return mountains.field(h, free, land.BUTTES, [(*w, False) for w in land.PLATEAUS + land.STEPS[:2]], PAINTS, bulk=0.75, reach=0.9)


if __name__ == "__main__":
    mountains.quick(field, land.height_grid, (-0.60, 0.52, 0.52))
