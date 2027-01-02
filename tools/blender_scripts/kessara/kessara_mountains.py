# Where the mountains of Kessara stand; how they are shaped is in mountains.py.
import numpy as np

import land
import mountains
from land import near, smooth

PAINTS = ["sand", "crimson", "basalt"]
# x, z, radius: animal homes and the ways of the herds (creature_catalog.gd), herder camp, lost calf, mission spots, parking decks
CLEAR = [(-190, -150, 30), (-210, -230, 24), (-270, -180, 24), (-160, -210, 24), (235, -150, 30), (245, -250, 24), (295, -90, 24), (235, -40, 24),
         (80, 350, 30), (40, 410, 24), (20, 460, 24), (120, 300, 24), (-125, 95, 14), (-110, -165, 18), (200, -95, 18), (40, 270, 18), (-330, -230, 18),
         (-300, -260, 20), (370, 60, 20), (70, 710, 20), (-150, -125, 16), (-168, -326, 14), (-30, 88, 14), (18, -104, 10), (-88, -40, 10), (-78, -112, 14),
         (-14, -74, 6), (-38, -82, 6), (-60, -98, 6), (-190, 220, 110), (-326, 206, 18), (-130, 450, 90), (392, -348, 62), (90, -530, 74), (79, -137, 36)]


def open_land(x, z):
    """1 where rock may lie, 0 on roads, in the town, at camps, homes and landmarks."""
    f = 1 - land.road_mask(x, z, 6.5)
    f = np.minimum(f, 1 - smooth(0.02, 0.3, land.city_zone(x, z)))
    f = np.minimum(f, smooth(5, 11, -land.sdf(x, z, land.CANYON)))
    for a, b, w, _ in land.RAMPS:
        d, _ = land.seg_dist(x, z, [a, b], False)
        f = np.minimum(f, smooth(w * 0.62, w * 0.62 + 8, d))
    for cx, cz, r in [*CLEAR, *((a, b, c + 6) for a, b, c in land.RESERVED.values()), *((a, b, 46) for a, b in land.CENTRES.values())]:
        f = np.minimum(f, smooth(r, r + 14, near(x, z, cx, cz)))
    for cx, cz, r, _, _ in land.BUTTES:  # the heart of a mountain is not cut away by what lies beside it
        f = np.maximum(f, (1 - smooth(r * 0.8, r * 0.8 + 7, near(x, z, cx, cz))) * (1 - land.road_mask(x, z, 6.5)))
    return f


def field(h):
    walls = [(land.GORGE, -5.0, "crimson", True), (land.MESA, land.MESA_TOP - 5, "crimson", False), (land.BASALT, land.BASALT_TOP - 5, "basalt", False)]
    walls += [(loop, top, "sand", False) for loop, top in land.STEPS]
    peaks = set(land.MOUNTAINS)
    f = mountains.field(h, open_land(*land.grid(land.N)), [(x, z, r, up * (1.3 if (x, z, r, up, tag) in peaks else 1.05), tag, (x, z, r, up, tag) in peaks) for x, z, r, up, tag in land.BUTTES], walls, PAINTS, 200, 0.15, 0.7, 3, bulk=0.58, reach=1.0)
    y = f[0]
    y[(land.sdf(*mountains.grid(), land.GORGE) > 26) | (land.sdf(*mountains.grid(), land.CANYON) > -4)] = -99.0
    return f


if __name__ == "__main__":
    mountains.quick(field, land.height_grid, (0.74, 0.44, 0.50))
