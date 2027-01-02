"""Where there is water and how high it stands: assets/models/worlds/virelia/virelia_water.exr, read by VireliaTerrainBuilder.water_level().
Same grid as the height map. It reaches a little over the banks, so water is where it stands higher than the land.
python tools/blender_scripts/virelia/build_water_map.py   (needs bpy, numpy and scipy; run it after every change of the land)"""
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import virelia_land as land  # noqa: E402

DRY = -1000.0
ax = np.arange(land.N) * land.STEP - land.W / 2
x, z = np.meshgrid(ax, ax)
inside, level = land.river(x, z)
level = np.where(inside > -3.0, level, DRY)
for k, (_, y) in land.LAKES.items():
    level = np.where(land.lake_sd(k, x, z) > -3.0, np.maximum(level, y), level)
px = np.ones((land.N, land.N, 4), "f")
px[..., :3] = level[::-1, :, None]
img = bpy.data.images.new("w", land.N, land.N, float_buffer=True, is_data=True)
img.pixels.foreach_set(px.ravel())
s = bpy.context.scene.render.image_settings
s.file_format, s.color_depth, s.exr_codec = "OPEN_EXR", "32", "ZIP"
img.filepath_raw = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/worlds/virelia/virelia_water.exr")
img.file_format = "OPEN_EXR"
img.save()
print("water on %.1f %% of the map" % (100.0 * (level > DRY).mean()))
