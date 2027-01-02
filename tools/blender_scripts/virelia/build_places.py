# Builds the places of Virelia after Tom's reference pictures: virelia_places.glb, and virelia_plants.json with the trees
# and plants that belong to them. Every group is modelled around its region's centre (x, z local, y = world height).
# Spots other systems use are in scripts/worlds/virelia_places.gd; keep them clear.
# Run: python build_places.py [draft] [bits | only=<region>]   (after build_land.py)
import json
import os
import sys

from places_kit import *
from mathutils.bvhtree import BVHTree
import places_city
import places_wild
import places_inside

REGIONS = {"sylvan_spire": places_city.city, **getattr(places_wild, "REGIONS", {})}


def oak():
    """The kit's sand-coloured masonry and timber turn grey and dark brown."""
    for (g, mat), b in kit.B.items():
        for i, t in enumerate(b.tint):
            if mat == "stone":
                sand = np.clip((t[:, 0] - t[:, 2] - 0.20) / 0.06, 0, 1) * (t[:, 1] > 0.30)
                b.tint[i] = t * (1 - sand[:, None]) + np.outer(t @ (0.3, 0.55, 0.15), (0.94, 0.95, 0.80)) * sand[:, None]
            elif mat == "wood":
                b.tint[i] = np.where((t @ (0.3, 0.55, 0.15) > 0.57)[:, None], t * 0.78, t)


def solids():
    """Whatever a hero could walk into but was built without a body gets its own shape: stones, furniture, pillars, crystals."""
    MATS = ("stone", "wood", "clay", "crystal", "metal", "gold", "bone", "lime", "shingle", "red", "flag")
    for g in sorted({k[0] for k in kit.B}):
        c = bm.CENTRES[next(k for k in sorted(bm.CENTRES, key=len, reverse=True) if k in g)]
        col = kit.COLS.setdefault(g, kit.Bucket())
        vs = [tuple(p) for a in col.v for p in a]
        fs = list(col.f)
        for o in kit.ROCKS:
            if o["grp"] == g and o["col"]:
                v, _ = kit.mesh_arrays(o)
                fs += [tuple(i + len(vs) for i in p.vertices) for p in o.data.polygons]
                vs += [(p[0], p[2], -p[1]) for p in v]
        tree = BVHTree.FromPolygons(vs, fs)
        found = []
        for m in MATS:
            b = kit.B.get((g, m))
            if not b:
                continue
            ends = np.cumsum([len(a) for a in b.v])
            part = [[] for _ in b.v]
            for f in b.f:
                i = int(np.searchsorted(ends, f[0], side="right"))
                part[i].append(tuple(k - int(ends[i]) + len(b.v[i]) for k in f))
            for a, faces in zip(b.v, part):
                lo, hi = a.min(0), a.max(0)
                size = np.sort(hi - lo)
                if size[2] < 0.45 or size[1] < 0.24 or not faces:
                    continue
                x, z = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
                floor = float(vland.sample(bm.HM, c[0] + x, c[1] + z))
                q = tree.ray_cast(Vector((x, lo[1] + 0.3, z)), Vector((0, -1, 0)), 6)[0]
                floor = max(floor, q.y) if q else floor
                if hi[1] < floor + 0.40 or lo[1] > floor + 2.0:
                    continue
                pts = [*a[:: max(1, len(a) // 10)], a.mean(0)]
                near = sum(tree.find_nearest(Vector(p), 0.30)[0] is not None for p in pts)
                if near < len(pts) * 0.6 and not (tree.ray_cast(Vector(pts[-1]), Vector((0, 1, 0)))[0] and tree.ray_cast(Vector(pts[-1]), Vector((0, -1, 0)))[0] and tree.ray_cast(Vector(pts[-1]), Vector((1, 0, 0)))[0] and tree.ray_cast(Vector(pts[-1]), Vector((-1, 0, 0)))[0]):
                    found.append((m, a, faces))
        for m, a, faces in found:
            col.add(a, faces, (1, 1, 1))
        if not col.v:
            del kit.COLS[g]
        print("SOLID", g, len(found), {m: sum(f[0] == m for f in found) for m in MATS if any(f[0] == m for f in found)}, flush=True)


def main():
    reset()
    draft = "draft" in sys.argv
    if "bits" in sys.argv:
        places_wild.bits()
        oak()
        return finish("virelia_bits.glb", rays=8 if draft else 24, alone=True)
    img = bpy.data.images.load(os.path.join(kit.OUT, "virelia_height.exr"))
    n = img.size[0]
    px = np.empty(n * n * 4, "f")
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    bm.HM = px.reshape(n, n, 4)[::-1, :, 0]
    only = [a[5:] for a in sys.argv if a.startswith("only=")]
    for key, fn in REGIONS.items():
        if not only or key in only:
            with region(key):
                fn()
                places_inside.flush()
    oak()
    solids()
    if not only:
        with open(os.path.join(kit.OUT, "virelia_plants.json"), "w") as f:
            json.dump(PLANTS, f)
    places_inside.write_spots(os.path.join(HERE, "rooms.json"))
    finish("virelia_places.glb", rays=6 if draft else 18, alone=True)


if __name__ == "__main__":
    main()
