"""
Star Wars: Wild Space - every hand-held blaster, for the hero and for the enemies, and the lightsaber hilts.
Run: python3 tools/blender_scripts/build_blasters.py [names]     (needs bpy, or blender --background --python ... -- names)

Grip at the origin, barrel along Blender +Y (Godot -Z), real size in metres. An empty named "Muzzle" marks the barrel tip.
The hero's three guns keep the bore height and hardpoint positions listed in scripts/studio/modular_catalog.gd.
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SCRIPT_DIR)
from build_mission_table_and_grapple import smooth_path, sweep, xcyl, ycyl, MODELS, TEX_KESS
from aaa_ship_lib import clear_scene, make_pbr_mat, add_box, add_cyl, add_sphere, add_torus, finalize_mesh, export_glb

IRON, STEEL, BRASS, BLACK, WOOD, LEATHER, CYAN, AMBER, RED, WHITE, RUST, CLOTH = range(12)


def mats():
    m = make_pbr_mat
    return [
        m("GunIron", None, tint=(0.070, 0.073, 0.082, 1), metallic=0.78, roughness=0.40),
        m("GunSteel", None, tint=(0.40, 0.42, 0.46, 1), metallic=0.90, roughness=0.30),
        m("GunBrass", None, tint=(0.66, 0.44, 0.18, 1), metallic=0.88, roughness=0.32),
        m("GunBlack", None, tint=(0.020, 0.021, 0.025, 1), metallic=0.35, roughness=0.62),
        m("GunWood", None, tint=(0.125, 0.046, 0.019, 1), metallic=0.0, roughness=0.50),
        m("GunLeather", None, tint=(0.075, 0.036, 0.021, 1), metallic=0.0, roughness=0.75),
        m("GunCyan", None, tint=(0.01, 0.05, 0.07, 1), emission=((0.05, 0.62, 0.95, 1), 1.6)),
        m("GunAmber", None, tint=(0.08, 0.04, 0.01, 1), emission=((1, 0.24, 0.03, 1), 1.5)),
        m("GunRed", None, tint=(0.08, 0.01, 0.01, 1), emission=((1, 0.02, 0.012, 1), 1.4)),
        m("GunEnamel", None, tint=(0.62, 0.62, 0.60, 1), metallic=0.1, roughness=0.42),
        m("GunRust", "oxidized_bronze", TEX_KESS, (0.62, 0.34, 0.22, 1), 0.55, 0.70),
        m("GunCloth", None, tint=(0.42, 0.31, 0.19, 1), metallic=0.0, roughness=0.92),
    ]


def save(name, bm, muzzle):
    obj = finalize_mesh(name, bm, mats(), uv_scale=3.0)
    obj.data.set_sharp_from_angle(angle=math.radians(35))
    tip = bpy.data.objects.new("Muzzle", None)
    tip.location = muzzle
    bpy.context.scene.collection.objects.link(tip)
    bpy.ops.object.select_all(action='SELECT')
    export_glb(os.path.join(MODELS, "weapons", name + ".glb"))


def loft(bm, mat, sections, square=0.55, segs=20):
    """Rounded solid through sections of (centre, half-width vector, half-height vector)."""
    p = lambda v: math.copysign(abs(v) ** square, v)
    rings = [[bm.verts.new(Vector(c) + Vector(u) * p(math.cos(a)) + Vector(v) * p(math.sin(a))) for a in (math.tau * k / segs for k in range(segs))]
             for c, u, v in sections]
    faces = [bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k])) for a, b in zip(rings, rings[1:]) for k in range(segs)]
    for f in faces:
        f.material_index, f.smooth = mat, True
    caps = [bm.faces.new(ring) for ring in (rings[0], rings[-1])]
    for f in caps:
        f.material_index = mat
    bmesh.ops.recalc_face_normals(bm, faces=faces + caps)


def soft(bm, mat, size, center, tilt=0.0, edge=0.006):
    """Rounded block along Y with softened ends: wraps, pads, wooden fore-ends. tilt turns it around X."""
    w, d, h = size[0] / 2, size[1] / 2, size[2] / 2
    rot = Matrix.Rotation(math.radians(tilt), 3, 'X')
    loft(bm, mat, [(Vector(center) + rot @ Vector((0, y, 0)), (w - e, 0, 0), rot @ Vector((0, 0, h - e)))
                   for y, e in ((-d, edge), (-d + edge * 0.3, edge * 0.3), (-d + edge, 0), (d - edge, 0), (d - edge * 0.3, edge * 0.3), (d, edge))])


def trigger(bm, y, z=-0.010, r=0.030):
    """Trigger with its guard, hanging under the receiver in front of the grip."""
    sweep(bm, IRON, [(0, y + r, z), (0, y + r * 0.95, z - r * 0.85), (0, y + r * 0.1, z - r * 1.25), (0, y - r * 0.9, z - r * 1.0)], [0.0032] * 4, 8)
    sweep(bm, STEEL, [(0, y, z), (0, y + 0.005, z - r * 0.45), (0, y + 0.010, z - r * 0.85)], [0.0048, 0.0040, 0.0026], 8)


def grip(bm, mat, length=0.105, rake=17, y=-0.004, z=0.004, w=0.031, d=0.046, cap=BRASS):
    """Raked pistol grip with a contoured back, checkered panels, studs and a butt cap."""
    s, c = math.sin(math.radians(rake)), math.cos(math.radians(rake))
    at = lambda t, off=0.0: (0, y - s * t + c * off, z - c * t - s * off)
    add_box(bm, IRON, (w * 0.42, d, length), at(length / 2), (-rake, 0, 0), bevel=0.004)
    back = Vector((0, c, -s))
    loft(bm, mat, [(at(length * t, d * o), (w / 2 * a, 0, 0), back * (d / 2 * b)) for t, a, b, o in
                   ((0.03, 0.92, 0.80, 0.02), (0.16, 0.98, 0.84, 0.03), (0.42, 1.02, 0.88, -0.02), (0.66, 1.0, 0.86, 0.02), (0.84, 1.08, 0.94, 0.0), (0.97, 1.12, 1.0, -0.02))])
    add_box(bm, cap, (w * 1.02, d * 1.0, 0.007), at(length * 0.985), (-rake, 0, 0), bevel=0.002)
    for sx in (-1, 1):
        for k in range(5):
            p = at(length * (0.26 + k * 0.10))
            add_box(bm, IRON, (0.0022, d * 0.56, 0.0030), (sx * w * 0.515, p[1], p[2]), (-rake, 0, 0), bevel=0.0006)
        p = at(length * 0.16)
        xcyl(bm, cap, 0.0050, sx * w * 0.44, sx * w * 0.58, y=p[1], z=p[2], segs=12)


def bolts(bm, mat, x, spots, r=0.0038):
    for y, z in spots:
        for sx in (-1, 1):
            xcyl(bm, mat, r, sx * (x - 0.001), sx * (x + 0.0022), y=y, z=z, segs=8)


def scope(bm, y, z, length, r=0.013, lens=CYAN, posts=(-0.30, 0.30)):
    ycyl(bm, IRON, r, y - length / 2, y + length / 2, z=z)
    ycyl(bm, BLACK, r * 1.32, y + length * 0.28, y + length / 2 + 0.004, z=z, r2=r * 1.42)
    ycyl(bm, BLACK, r * 1.22, y - length / 2 - 0.004, y - length * 0.30, z=z)
    ycyl(bm, lens, r * 1.05, y + length / 2 + 0.0035, y + length / 2 + 0.0050, z=z)
    ycyl(bm, lens, r * 0.95, y - length / 2 - 0.0050, y - length / 2 - 0.0035, z=z)
    for k in posts:
        ycyl(bm, BRASS, r * 1.15, y + length * k * 0.62 - 0.004, y + length * k * 0.62 + 0.004, z=z)
        add_box(bm, IRON, (0.010, 0.012, r * 1.5), (0, y + length * k * 0.62, z - r * 1.4), bevel=0.002)
    add_cyl(bm, BRASS, 0.0062, 0.012, (0, y, z + r + 0.004), segs=14)
    xcyl(bm, BRASS, 0.0062, r, r + 0.010, y=y, z=z, segs=14)


def holes(bm, r, y0, y1, z, rows, cols, size=0.0042, mat=BLACK):
    """Dark round vents around a barrel shroud of radius r."""
    for i in range(cols):
        yy = y0 + (y1 - y0) * (i + 0.5) / cols
        for k in range(rows):
            a = math.tau * (k + 0.5 * (i % 2)) / rows
            add_cyl(bm, mat, size, 0.0022, (math.cos(a) * r, yy, z + math.sin(a) * r), (0, 90 - math.degrees(a), 0), 10)


def rifle_stock(bm, mat, y0, y1, z0, z1, h0=0.040, h1=0.110, w=0.034, pad=BLACK):
    """Shoulder stock lofted from the receiver (y0) back to the butt plate (y1 < y0)."""
    sections = []
    for i in range(7):
        t = i / 6
        e = t * t * (3 - 2 * t)
        sections.append(((0, y0 + (y1 - y0) * t, z0 + (z1 - z0) * e), (w / 2 * (0.86 + 0.14 * t), 0, 0), (0, 0, (h0 + (h1 - h0) * e) / 2)))
    loft(bm, mat, sections, 0.62)
    add_box(bm, pad, (w * 1.04, 0.014, h1 * 1.02), (0, y1 - 0.004, z1), bevel=0.005, segs=2)


# ---------------------------------------------------------------- the hero's guns

def build_dl44():
    """Heavy pistol: bulky magazine housing, slim barrel, big flared muzzle, wooden grip."""
    bm = bmesh.new()
    z = 0.034
    # Receiver with the broom-handle box in front of the trigger
    add_box(bm, IRON, (0.034, 0.170, 0.034), (0, 0.022, 0.030), bevel=0.005)
    add_box(bm, STEEL, (0.024, 0.150, 0.010), (0, 0.020, 0.049), bevel=0.003)
    add_box(bm, IRON, (0.036, 0.056, 0.058), (0, 0.082, 0.004), bevel=0.005)
    add_box(bm, BLACK, (0.038, 0.040, 0.026), (0, 0.082, -0.008), bevel=0.003)
    for k in range(4):
        add_box(bm, STEEL, (0.0392, 0.003, 0.022), (0, 0.068 + k * 0.0095, -0.008), bevel=0.0008)
    bolts(bm, BRASS, 0.017, [(-0.045, 0.030), (0.040, 0.026), (0.100, 0.030)])
    # Bolt with its knurled cocking ears at the back
    ycyl(bm, STEEL, 0.0125, -0.086, -0.060, z=0.036, segs=18)
    for sx in (-1, 1):
        for k in range(3):
            add_cyl(bm, STEEL, 0.0085, 0.0030, (sx * (0.012 + k * 0.0040), -0.076, 0.040), (0, 90, 0), 14)
    sweep(bm, IRON, [(0, -0.056, 0.040), (0, -0.074, 0.054), (0, -0.090, 0.062)], [0.0065, 0.0055, 0.0038], 8)  # hammer
    # Barrel, cooling fins and the flared flash hider
    ycyl(bm, STEEL, 0.0105, 0.100, 0.290, z=z)
    ycyl(bm, IRON, 0.0165, 0.108, 0.146, z=z)
    for k in range(6):
        ycyl(bm, IRON, 0.0150, 0.156 + k * 0.012, 0.162 + k * 0.012, z=z, segs=22)
    ycyl(bm, BRASS, 0.0165, 0.232, 0.242, z=z)
    ycyl(bm, IRON, 0.0165, 0.242, 0.268, 0.0265, z=z, segs=28)
    ycyl(bm, IRON, 0.0265, 0.268, 0.314, 0.0225, z=z, segs=28)
    ycyl(bm, STEEL, 0.0235, 0.314, 0.328, z=z, segs=28)
    ycyl(bm, BLACK, 0.0170, 0.3275, 0.3295, z=z, segs=24)
    holes(bm, 0.0250, 0.272, 0.306, z, 8, 2, 0.0048)
    ycyl(bm, AMBER, 0.0070, 0.3290, 0.3300, z=z, segs=14)
    # Side-mounted sight tube on the left, open rail on top for the optic
    ycyl(bm, IRON, 0.0095, -0.030, 0.110, x=-0.026, z=0.052, segs=20)
    ycyl(bm, BLACK, 0.0125, 0.084, 0.116, x=-0.026, z=0.052, r2=0.0135, segs=20)
    ycyl(bm, BLACK, 0.0118, -0.040, -0.018, x=-0.026, z=0.052, segs=20)
    ycyl(bm, CYAN, 0.0100, 0.1155, 0.1170, x=-0.026, z=0.052, segs=16)
    for y in (0.0, 0.062):
        add_box(bm, BRASS, (0.018, 0.010, 0.008), (-0.016, y, 0.047), bevel=0.002)
    add_box(bm, BLACK, (0.014, 0.090, 0.010), (0, 0.062, 0.058), bevel=0.002)
    for k in range(6):
        add_box(bm, IRON, (0.018, 0.007, 0.005), (0, 0.024 + k * 0.0152, 0.0645), bevel=0.001)
    add_box(bm, STEEL, (0.004, 0.012, 0.014), (0, 0.302, 0.064), bevel=0.001)  # front blade
    # Power cell on the right, where cores plug in
    xcyl(bm, BRASS, 0.0120, 0.016, 0.026, y=0.060, z=0.026, segs=20)
    xcyl(bm, CYAN, 0.0070, 0.0255, 0.0268, y=0.060, z=0.026, segs=16)
    trigger(bm, 0.022, 0.012, 0.027)
    grip(bm, WOOD, 0.112, 18, y=-0.020, z=0.022, w=0.034, d=0.048)
    save("blaster_dl44", bm, (0, 0.33, z))


def build_e11s():
    """Carbine: perforated shroud, side magazine, folded wire stock, rubber grip."""
    bm = bmesh.new()
    z = 0.036
    ycyl(bm, IRON, 0.0235, -0.120, 0.150, z=z, segs=28)            # receiver tube
    ycyl(bm, BLACK, 0.0255, -0.150, -0.118, z=z, segs=28)
    ycyl(bm, STEEL, 0.0120, -0.158, -0.150, z=z, segs=18)
    ycyl(bm, IRON, 0.0205, 0.150, 0.430, z=z, segs=28)             # barrel shroud
    holes(bm, 0.0202, 0.172, 0.412, z, 6, 9, 0.0058)
    ycyl(bm, STEEL, 0.0240, 0.146, 0.158, z=z, segs=28)
    ycyl(bm, STEEL, 0.0232, 0.424, 0.440, z=z, segs=28)
    ycyl(bm, IRON, 0.0165, 0.440, 0.478, z=z, segs=24)
    ycyl(bm, STEEL, 0.0195, 0.468, 0.488, z=z, segs=24)
    ycyl(bm, BLACK, 0.0120, 0.4875, 0.4895, z=z, segs=20)
    ycyl(bm, RED, 0.0060, 0.4892, 0.4900, z=z, segs=12)
    for k in range(5):                                              # T-shaped heat fins under the barrel
        add_box(bm, BLACK, (0.030, 0.034, 0.005), (0, 0.190 + k * 0.044, z - 0.025), bevel=0.001)
    # Lower receiver and trigger group
    add_box(bm, IRON, (0.030, 0.170, 0.036), (0, 0.010, 0.006), bevel=0.005)
    add_box(bm, STEEL, (0.0315, 0.060, 0.012), (0, -0.010, 0.010), bevel=0.002)
    bolts(bm, STEEL, 0.015, [(-0.060, 0.004), (0.078, 0.004)])
    # Short magazine out of the left side with its housing
    add_box(bm, IRON, (0.030, 0.052, 0.030), (-0.034, 0.112, z), bevel=0.004)
    add_box(bm, BLACK, (0.060, 0.038, 0.020), (-0.070, 0.112, z), bevel=0.004)
    add_box(bm, STEEL, (0.006, 0.042, 0.024), (-0.100, 0.112, z), bevel=0.002)
    # Counter box and charging handle on the right
    add_box(bm, IRON, (0.014, 0.070, 0.028), (0.027, 0.038, z + 0.002), bevel=0.003)
    add_box(bm, RED, (0.002, 0.024, 0.008), (0.0345, 0.050, z + 0.004), bevel=0.0005)
    xcyl(bm, BRASS, 0.0115, 0.022, 0.030, y=0.090, z=0.028, segs=20)
    xcyl(bm, STEEL, 0.0050, 0.020, 0.052, y=-0.040, z=z + 0.006, segs=12)
    add_sphere(bm, BLACK, 0.0085, (0.054, -0.040, z + 0.006), segs=14, rings=8)
    # Wire stock folded forward under the gun
    for sx in (-1, 1):
        sweep(bm, STEEL, [(sx * 0.013, -0.128, 0.012), (sx * 0.016, -0.060, -0.030), (sx * 0.013, 0.130, -0.030), (sx * 0.013, 0.250, -0.022)], [0.0036] * 4, 8)
    add_box(bm, IRON, (0.034, 0.014, 0.050), (0, 0.252, -0.026), bevel=0.004)
    # Top rail, scope rings stay free for the optic part; low iron sights
    add_box(bm, BLACK, (0.016, 0.170, 0.012), (0, 0.075, 0.062), bevel=0.002)
    for k in range(10):
        add_box(bm, IRON, (0.020, 0.008, 0.005), (0, -0.002 + k * 0.0168, 0.0692), bevel=0.001)
    add_box(bm, STEEL, (0.012, 0.006, 0.016), (0, -0.030, 0.066), bevel=0.001)
    add_box(bm, STEEL, (0.004, 0.010, 0.020), (0, 0.430, 0.066), bevel=0.001)
    trigger(bm, 0.028, -0.010, 0.028)
    grip(bm, BLACK, 0.106, 14, y=-0.022, z=-0.004, w=0.031, d=0.046, cap=STEEL)
    save("blaster_e11s", bm, (0, 0.49, z))


def build_dlt19x():
    """Long-range rifle: slim fluted barrel, bipod, wooden cheek stock, ribbed cooling jacket."""
    bm = bmesh.new()
    z = 0.036
    add_box(bm, IRON, (0.040, 0.300, 0.050), (0, 0.030, 0.030), bevel=0.007)
    add_box(bm, STEEL, (0.030, 0.270, 0.010), (0, 0.035, 0.0565), bevel=0.003)
    add_box(bm, BLACK, (0.042, 0.110, 0.022), (0, 0.090, 0.012), bevel=0.003)
    bolts(bm, BRASS, 0.020, [(-0.095, 0.036), (-0.030, 0.036), (0.165, 0.036)])
    # Ribbed cooling jacket, then the free barrel
    ycyl(bm, IRON, 0.0190, 0.180, 0.420, z=z, segs=28)
    for k in range(12):
        ycyl(bm, BLACK if k % 3 else STEEL, 0.0225, 0.188 + k * 0.0194, 0.196 + k * 0.0194, z=z, segs=28)
    ycyl(bm, STEEL, 0.0115, 0.420, 0.612, z=z, segs=20)
    for k in range(6):  # flutes
        a = math.tau * k / 6
        add_box(bm, BLACK, (0.0030, 0.130, 0.0030), (math.cos(a) * 0.0112, 0.506, z + math.sin(a) * 0.0112), (0, -math.degrees(a), 0), bevel=0.0005)
    ycyl(bm, IRON, 0.0165, 0.586, 0.618, z=z, segs=24)
    ycyl(bm, BLACK, 0.0085, 0.6175, 0.6200, z=z, segs=16)
    # Folded bipod under the jacket
    ycyl(bm, BRASS, 0.0245, 0.398, 0.412, z=z, segs=28)
    for sx in (-1, 1):
        sweep(bm, STEEL, [(sx * 0.016, 0.402, 0.012), (sx * 0.028, 0.330, 0.000), (sx * 0.028, 0.225, -0.002)], [0.0050, 0.0044, 0.0040], 10)
        add_box(bm, BLACK, (0.012, 0.022, 0.012), (sx * 0.028, 0.212, -0.002), bevel=0.003)
    # Wooden fore-end the left hand holds, and the gas tube on top of it
    soft(bm, WOOD, (0.046, 0.150, 0.036), (0, 0.262, 0.010))
    ycyl(bm, BRASS, 0.0060, 0.170, 0.400, x=0.019, z=0.060, segs=12)
    # Curved cable from the core to the jacket
    sweep(bm, LEATHER, [(0.026, 0.120, 0.020), (0.036, 0.160, 0.026), (0.030, 0.200, 0.034), (0.022, 0.215, 0.036)], [0.0040] * 4, 8)
    # Magazine and core socket
    add_box(bm, IRON, (0.026, 0.060, 0.070), (0, 0.100, -0.024), (8, 0, 0), bevel=0.005)
    add_box(bm, BRASS, (0.028, 0.062, 0.008), (0, 0.094, -0.058), (8, 0, 0), bevel=0.002)
    xcyl(bm, BRASS, 0.0125, 0.019, 0.028, y=0.100, z=0.028, segs=20)
    xcyl(bm, AMBER, 0.0070, 0.0278, 0.0290, y=0.100, z=0.028, segs=16)
    # Bolt handle
    xcyl(bm, STEEL, 0.0052, 0.018, 0.050, y=-0.030, z=0.044, segs=12)
    add_sphere(bm, STEEL, 0.0090, (0.053, -0.030, 0.043), segs=14, rings=8)
    # Rail
    add_box(bm, BLACK, (0.018, 0.190, 0.010), (0, 0.120, 0.066), bevel=0.002)
    for k in range(11):
        add_box(bm, IRON, (0.022, 0.008, 0.005), (0, 0.036 + k * 0.0168, 0.0725), bevel=0.001)
    # Stock with cheek rest and sling ring
    rifle_stock(bm, WOOD, -0.112, -0.330, 0.028, 0.002, 0.044, 0.112, 0.036)
    soft(bm, LEATHER, (0.041, 0.110, 0.034), (0, -0.242, 0.044), 4)
    for y in (-0.205, -0.280):
        soft(bm, BRASS, (0.043, 0.010, 0.037), (0, y, 0.044), 4, 0.002)
    add_torus(bm, STEEL, 0.011, 0.0025, (0, -0.300, -0.062), (0, 90, 0), 18, 6)
    trigger(bm, 0.022, 0.004, 0.028)
    grip(bm, WOOD, 0.104, 20, y=-0.030, z=0.012, w=0.032, d=0.046)
    save("blaster_dlt19x", bm, (0, 0.62, z))


# ---------------------------------------------------------------- enemy guns

def build_scrap():
    """Scavenger scattergun: three mismatched pipes, tape, a canister and a bent stock."""
    bm = bmesh.new()
    for x, z, r, y1, m in ((-0.022, 0.030, 0.020, 0.40, RUST), (0.022, 0.032, 0.018, 0.36, STEEL), (0.0, 0.062, 0.017, 0.43, RUST)):
        ycyl(bm, m, r, 0.040, y1, x=x, z=z, segs=18)
        ycyl(bm, m, r, y1 - 0.030, y1, r2=r * 1.42, x=x, z=z, segs=18)
        ycyl(bm, BLACK, r * 1.10, y1 - 0.001, y1 + 0.001, x=x, z=z, segs=16)
    for y, tilt, m in ((0.112, 4, CLOTH), (0.128, -5, CLOTH), (0.205, -4, IRON), (0.285, 5, CLOTH), (0.303, -3, CLOTH)):  # lashings around all three
        soft(bm, m, (0.094, 0.020, 0.084), (0, y, 0.042), tilt)
    add_box(bm, RUST, (0.062, 0.170, 0.064), (0, -0.005, 0.036), (0, 3, 0), bevel=0.008)
    add_box(bm, IRON, (0.066, 0.070, 0.040), (0.002, 0.012, 0.044), (0, -4, 0), bevel=0.004)
    bolts(bm, BRASS, 0.033, [(-0.012, 0.052), (0.036, 0.052), (-0.012, 0.034), (0.036, 0.034)], 0.0055)
    ycyl(bm, STEEL, 0.030, -0.060, 0.090, x=0.058, z=0.044, segs=20)       # gas canister
    ycyl(bm, STEEL, 0.030, 0.090, 0.112, r2=0.012, x=0.058, z=0.044, segs=20)
    ycyl(bm, AMBER, 0.0308, 0.004, 0.018, x=0.058, z=0.044, segs=20)
    ycyl(bm, RUST, 0.0315, 0.048, 0.062, x=0.058, z=0.044, segs=20)
    sweep(bm, BLACK, [(0.058, 0.112, 0.044), (0.066, 0.160, 0.074), (0.030, 0.190, 0.090), (0.0, 0.180, 0.078)], [0.0060] * 4, 8)
    add_cyl(bm, BRASS, 0.018, 0.010, (-0.004, -0.030, 0.076), (-20, 0, 0), 18)      # pressure gauge
    add_cyl(bm, AMBER, 0.014, 0.003, (-0.004, -0.0325, 0.0815), (-20, 0, 0), 18)
    sweep(bm, STEEL, [(0, -0.080, 0.040), (0, -0.160, 0.030), (0, -0.250, 0.000), (0, -0.262, -0.080)], [0.0130, 0.0115, 0.0115, 0.0125], 12)
    sweep(bm, STEEL, [(0, -0.090, 0.010), (0, -0.170, -0.030), (0, -0.256, -0.075)], [0.0085] * 3, 10)
    for k in range(5):
        soft(bm, CLOTH, (0.040, 0.036, 0.026), (0, -0.258 - k * 0.001, 0.006 - k * 0.021), 6 if k % 2 else -5)
    trigger(bm, 0.026, 0.006, 0.030)
    grip(bm, CLOTH, 0.104, 16, y=-0.020, z=0.010, w=0.036, d=0.046, cap=RUST)
    save("gun_scrap", bm, (0, 0.43, 0.045))


def build_raider():
    """Raider rifle: curved magazine, wrapped wooden stock, jagged bayonet."""
    bm = bmesh.new()
    z = 0.036
    add_box(bm, IRON, (0.040, 0.230, 0.054), (0, 0.030, 0.026), bevel=0.006)
    add_box(bm, RUST, (0.043, 0.110, 0.030), (0, 0.050, 0.030), bevel=0.004)
    bolts(bm, BRASS, 0.0215, [(0.006, 0.036), (0.094, 0.036), (0.050, 0.024)], 0.005)
    ycyl(bm, IRON, 0.0130, 0.140, 0.560, z=z, segs=20)
    ycyl(bm, WOOD, 0.0230, 0.160, 0.330, z=z - 0.006, segs=20)
    for y in (0.178, 0.246, 0.314):
        ycyl(bm, CLOTH, 0.0255, y - 0.012, y + 0.012, z=z - 0.006, segs=20)
    ycyl(bm, STEEL, 0.0065, 0.140, 0.480, z=z + 0.022, segs=14)
    ycyl(bm, BRASS, 0.0170, 0.470, 0.490, z=z + 0.008, segs=20)
    ycyl(bm, IRON, 0.0200, 0.540, 0.600, r2=0.0170, z=z, segs=20)
    holes(bm, 0.0188, 0.545, 0.592, z, 6, 2, 0.0048)
    ycyl(bm, BLACK, 0.0110, 0.5995, 0.6015, z=z, segs=16)
    # Bayonet under the muzzle: chipped blade
    v = [(0, 0.470, 0.004), (0, 0.690, 0.012), (0, 0.735, 0.000), (0, 0.640, -0.018), (0, 0.610, -0.012), (0, 0.575, -0.024), (0, 0.545, -0.016), (0, 0.470, -0.022)]
    left = [bm.verts.new((-0.0035 if 0 < i < 3 else -0.0045, y, zz)) for i, (_, y, zz) in enumerate(v)]
    right = [bm.verts.new((0.0035 if 0 < i < 3 else 0.0045, y, zz)) for i, (_, y, zz) in enumerate(v)]
    for f in (left, right):
        bm.faces.new(f).material_index = STEEL
    for i in range(len(v)):
        j = (i + 1) % len(v)
        bm.faces.new((left[i], left[j], right[j], right[i])).material_index = STEEL
    add_box(bm, IRON, (0.020, 0.040, 0.034), (0, 0.480, 0.004), bevel=0.004)
    # Curved magazine
    sweep(bm, BLACK, [(0, 0.098, 0.004), (0, 0.108, -0.050), (0, 0.134, -0.100), (0, 0.172, -0.138)], [0.0230, 0.0225, 0.0215, 0.0200], 12, 0.62)
    sweep(bm, RED, [(0.0135, 0.112, -0.040), (0.0132, 0.130, -0.084)], [0.0030, 0.0030], 6)
    # Tall ring sight and side lamp
    add_torus(bm, BRASS, 0.016, 0.0032, (0, 0.010, 0.080), (90, 0, 0), 20, 6)
    add_box(bm, IRON, (0.008, 0.012, 0.014), (0, 0.010, 0.058), bevel=0.002)
    add_box(bm, STEEL, (0.004, 0.010, 0.030), (0, 0.545, 0.064), bevel=0.001)
    rifle_stock(bm, WOOD, -0.080, -0.300, 0.024, -0.010, 0.046, 0.108, 0.036, pad=RUST)
    for y in (-0.150, -0.176, -0.202):
        soft(bm, CLOTH, (0.040, 0.021, 0.083 - (y + 0.202) * 0.45), (0, y, 0.004 + (y + 0.202) * 0.16), 8)
    sweep(bm, LEATHER, [(0, -0.270, -0.066), (0.010, -0.080, -0.120), (0.010, 0.160, -0.060), (0, 0.330, 0.008)], [0.0050] * 4, 6)  # sling
    trigger(bm, 0.022, 0.000, 0.028)
    grip(bm, WOOD, 0.100, 18, y=-0.024, z=0.006, w=0.033, d=0.045, cap=RUST)
    save("gun_raider", bm, (0, 0.60, z))


def build_poacher():
    """Hunting rifle: very long thin barrel, big scope, carved stock with hanging charms."""
    bm = bmesh.new()
    z = 0.034
    add_box(bm, STEEL, (0.034, 0.200, 0.044), (0, 0.030, 0.030), bevel=0.008, segs=2)
    add_box(bm, BRASS, (0.036, 0.080, 0.020), (0, 0.036, 0.034), bevel=0.004)
    ycyl(bm, STEEL, 0.0145, 0.120, 0.400, r2=0.0110, z=z, segs=22)
    ycyl(bm, STEEL, 0.0105, 0.400, 0.860, z=z, segs=18)
    for y in (0.395, 0.560, 0.700):
        ycyl(bm, BRASS, 0.0142, y, y + 0.012, z=z, segs=20)
    ycyl(bm, BRASS, 0.0125, 0.820, 0.870, r2=0.0205, z=z, segs=22)
    ycyl(bm, BLACK, 0.0150, 0.8695, 0.8715, z=z, segs=18)
    soft(bm, WOOD, (0.040, 0.330, 0.036), (0, 0.250, 0.012))
    soft(bm, BRASS, (0.042, 0.018, 0.038), (0, 0.408, 0.012), edge=0.003)
    ycyl(bm, CYAN, 0.0048, 0.130, 0.330, x=0.0195, z=0.026, segs=10)      # kyber charge line
    ycyl(bm, CYAN, 0.0048, 0.130, 0.330, x=-0.0195, z=0.026, segs=10)
    scope(bm, 0.050, 0.080, 0.260, 0.0155, CYAN)
    rifle_stock(bm, WOOD, -0.066, -0.340, 0.024, -0.016, 0.044, 0.120, 0.036, pad=BRASS)
    soft(bm, LEATHER, (0.040, 0.088, 0.103), (0, -0.226, -0.003), 12)
    for k in range(4):   # spare cartridges in the stock wrap
        add_cyl(bm, BRASS, 0.0065, 0.044, (0.0205, -0.254 + k * 0.019, 0.004), (6, 0, 0), 10)
    for x, y, l in ((0.0, 0.330, 0.070), (0.012, 0.345, 0.052)):      # crystal charms
        sweep(bm, LEATHER, [(x, y, 0.0), (x, y, -l)], [0.0018, 0.0018], 5)
        add_cyl(bm, CYAN, 0.0070, 0.024, (x, y, -l - 0.010), segs=6, r2=0.0015)
    xcyl(bm, STEEL, 0.0050, 0.014, 0.050, y=-0.034, z=0.036, segs=12)
    add_sphere(bm, BRASS, 0.0095, (0.053, -0.034, 0.034), segs=14, rings=8)
    trigger(bm, 0.020, 0.008, 0.028)
    grip(bm, WOOD, 0.092, 30, y=-0.026, z=0.012, w=0.033, d=0.044)
    save("gun_poacher", bm, (0, 0.87, z))


def build_repeater():
    """Heavy trooper's rotary repeater: six barrels, drum, carrying handle, fore grip."""
    bm = bmesh.new()
    z = 0.050
    add_box(bm, BLACK, (0.100, 0.260, 0.110), (0, 0.040, z), bevel=0.014, segs=2)
    add_box(bm, IRON, (0.106, 0.120, 0.070), (0, 0.030, z + 0.004), bevel=0.006)
    ycyl(bm, STEEL, 0.050, -0.130, -0.088, z=z, segs=26)
    ycyl(bm, IRON, 0.036, -0.158, -0.128, z=z, segs=22)
    bolts(bm, STEEL, 0.053, [(-0.012, z + 0.024), (0.072, z + 0.024), (-0.012, z - 0.016), (0.072, z - 0.016)], 0.006)
    ycyl(bm, IRON, 0.062, 0.168, 0.200, z=z, segs=30)
    for k in range(6):
        a = math.tau * k / 6
        ycyl(bm, IRON, 0.0145, 0.190, 0.680, x=math.cos(a) * 0.037, z=z + math.sin(a) * 0.037, segs=16)
        ycyl(bm, BLACK, 0.0092, 0.6795, 0.6815, x=math.cos(a) * 0.037, z=z + math.sin(a) * 0.037, segs=12)
    ycyl(bm, STEEL, 0.012, 0.190, 0.660, z=z, segs=14)
    for y in (0.330, 0.490, 0.630):
        ycyl(bm, STEEL, 0.0570, y, y + 0.022, z=z, segs=30)
    ycyl(bm, RED, 0.0635, 0.180, 0.188, z=z, segs=30)
    # Drum magazine under the left side
    ycyl(bm, IRON, 0.066, 0.006, 0.116, x=-0.062, z=z - 0.078, segs=30)
    ycyl(bm, STEEL, 0.050, 0.114, 0.124, x=-0.062, z=z - 0.078, segs=30)
    for k in range(6):
        a = math.tau * k / 6
        ycyl(bm, BRASS, 0.0085, 0.122, 0.128, x=-0.062 + math.cos(a) * 0.034, z=z - 0.078 + math.sin(a) * 0.034, segs=12)
    # Carrying handle and fore grip
    sweep(bm, IRON, [(0, -0.060, z + 0.050), (0, -0.040, z + 0.112), (0, 0.110, z + 0.112), (0, 0.140, z + 0.050)], [0.0095] * 4, 10)
    ycyl(bm, BLACK, 0.0155, -0.010, 0.086, z=z + 0.115, segs=16)
    add_cyl(bm, BLACK, 0.0165, 0.110, (0, 0.250, z - 0.108), segs=16)
    ycyl(bm, IRON, 0.0610, 0.236, 0.264, z=z, segs=30)
    add_box(bm, WHITE, (0.108, 0.050, 0.040), (0, -0.058, z + 0.020), bevel=0.006)
    trigger(bm, 0.018, -0.004, 0.030)
    grip(bm, BLACK, 0.108, 12, y=-0.030, z=0.000, w=0.035, d=0.048, cap=STEEL)
    save("gun_repeater", bm, (0, 0.68, z))


def build_officer():
    """Officer's sidearm: small, polished, long thin barrel."""
    bm = bmesh.new()
    z = 0.034
    add_box(bm, BLACK, (0.027, 0.140, 0.032), (0, 0.030, 0.030), bevel=0.006, segs=2)
    add_box(bm, STEEL, (0.0285, 0.080, 0.014), (0, 0.026, 0.036), bevel=0.003)
    ycyl(bm, STEEL, 0.0095, 0.095, 0.245, z=z, segs=20)
    ycyl(bm, BLACK, 0.0125, 0.106, 0.150, z=z, segs=20)
    ycyl(bm, BLACK, 0.0125, 0.222, 0.250, z=z, segs=20)
    ycyl(bm, RED, 0.0055, 0.2495, 0.2510, z=z, segs=12)
    add_box(bm, STEEL, (0.012, 0.110, 0.006), (0, 0.030, 0.049), bevel=0.002)
    add_box(bm, BLACK, (0.003, 0.010, 0.012), (0, 0.238, 0.050), bevel=0.001)
    for sx in (-1, 1):
        add_box(bm, RED, (0.0015, 0.020, 0.004), (sx * 0.0145, 0.076, 0.026), bevel=0.0004)
    trigger(bm, 0.024, 0.014, 0.025)
    grip(bm, BLACK, 0.096, 16, y=-0.016, z=0.020, w=0.029, d=0.042, cap=STEEL)
    save("gun_officer", bm, (0, 0.25, z))


def build_scout():
    """Scout trooper's hold-out blaster: stubby barrel under a long top sight."""
    bm = bmesh.new()
    z = 0.032
    add_box(bm, WHITE, (0.030, 0.120, 0.034), (0, 0.034, 0.028), bevel=0.006)
    add_box(bm, BLACK, (0.032, 0.060, 0.016), (0, 0.040, 0.022), bevel=0.003)
    ycyl(bm, IRON, 0.0135, 0.090, 0.205, z=z, segs=20)
    for k in range(4):
        ycyl(bm, BLACK, 0.0165, 0.112 + k * 0.016, 0.119 + k * 0.016, z=z, segs=20)
    ycyl(bm, STEEL, 0.0175, 0.188, 0.210, z=z, segs=20)
    ycyl(bm, RED, 0.0070, 0.2095, 0.2110, z=z, segs=12)
    scope(bm, 0.050, 0.070, 0.130, 0.0115, RED)
    add_box(bm, BLACK, (0.020, 0.040, 0.046), (0, 0.086, 0.000), bevel=0.004)
    trigger(bm, 0.026, 0.012, 0.024)
    grip(bm, BLACK, 0.092, 16, y=-0.016, z=0.020, w=0.029, d=0.042, cap=STEEL)
    save("gun_scout", bm, (0, 0.21, z))


def build_magma():
    """Magma trooper's heat blaster: glowing coil chamber, heat shield, fuel bottle, wide nozzle."""
    bm = bmesh.new()
    z = 0.040
    add_box(bm, IRON, (0.054, 0.210, 0.066), (0, 0.030, 0.032), bevel=0.010, segs=2)
    add_box(bm, STEEL, (0.058, 0.090, 0.026), (0, 0.020, 0.040), bevel=0.004)
    ycyl(bm, AMBER, 0.0240, 0.136, 0.360, z=z, segs=20)                    # glowing core inside the cage
    for k in range(7):
        ycyl(bm, IRON, 0.0330, 0.142 + k * 0.033, 0.156 + k * 0.033, z=z, segs=22)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        ycyl(bm, STEEL, 0.0050, 0.130, 0.372, x=math.cos(a) * 0.033, z=z + math.sin(a) * 0.033, segs=8)
    ycyl(bm, IRON, 0.0340, 0.360, 0.400, r2=0.0280, z=z, segs=24)
    ycyl(bm, IRON, 0.0280, 0.400, 0.470, r2=0.0440, z=z, segs=24)
    ycyl(bm, BLACK, 0.0380, 0.4695, 0.4715, z=z, segs=22)
    ycyl(bm, AMBER, 0.0180, 0.4710, 0.4725, z=z, segs=16)
    ycyl(bm, RUST, 0.0290, 0.110, 0.300, z=z - 0.074, segs=20)             # fuel bottle, also the fore grip
    ycyl(bm, BRASS, 0.0305, 0.150, 0.162, z=z - 0.074, segs=20)
    ycyl(bm, BRASS, 0.0305, 0.250, 0.262, z=z - 0.074, segs=20)
    sweep(bm, BLACK, [(0, 0.300, z - 0.074), (0.020, 0.340, z - 0.070), (0.034, 0.372, z - 0.030), (0.026, 0.385, z)], [0.0070] * 4, 8)
    sweep(bm, IRON, [(0, -0.070, 0.040), (0, -0.150, 0.036), (0, -0.215, 0.010)], [0.0150, 0.0140, 0.0140], 12)
    soft(bm, BLACK, (0.044, 0.030, 0.110), (0, -0.224, -0.006))
    add_box(bm, IRON, (0.012, 0.130, 0.014), (0, 0.040, 0.076), bevel=0.003)
    trigger(bm, 0.026, 0.004, 0.028)
    grip(bm, BLACK, 0.104, 15, y=-0.022, z=0.006, w=0.035, d=0.046, cap=STEEL)
    save("gun_magma", bm, (0, 0.47, z))


def build_ringsaber():
    """The Inquisitor's double-bladed saber: a guard ring around the grip and a red blade on both sides."""
    bm = bmesh.new()
    for y0, y1, r, m in ((-0.110, 0.110, 0.0165, BLACK), (-0.135, -0.105, 0.0200, STEEL), (0.105, 0.135, 0.0200, STEEL), (-0.150, -0.133, 0.0170, IRON), (0.133, 0.150, 0.0170, IRON)):
        ycyl(bm, m, r, y0, y1, segs=20)
    for k in range(9):
        ycyl(bm, IRON, 0.0185, -0.086 + k * 0.020, -0.078 + k * 0.020, segs=20)
    add_torus(bm, IRON, 0.128, 0.0125, (0, 0, 0), (0, 90, 0), 44, 10)
    for k in range(12):
        a = math.tau * k / 12
        add_box(bm, STEEL, (0.030, 0.034, 0.010), (0, math.cos(a) * 0.128, math.sin(a) * 0.128), (math.degrees(a) + 90, 0, 0), bevel=0.002)
    for s in (-1, 1):
        ycyl(bm, RED, 0.0125, min(s * 0.148, s * 0.98), max(s * 0.148, s * 0.98), segs=14)
        add_sphere(bm, RED, 0.0125, (0, s * 0.98, 0), (1, 2.2, 1), segs=14, rings=8)
    save("saber_inquisitor", bm, (0, 0.98, 0))


def lathe(bm, prof, segs=32, slant=0.0):
    """Turned part along Y through (y, radius, material of the band that starts here). slant tips every ring past Y 0.15 over."""
    rings = [[bm.verts.new((math.cos(a) * r, y + (slant * math.sin(a) if y > 0.15 else 0.0), math.sin(a) * r))
              for a in (math.tau * k / segs for k in range(segs))] for y, r, _m in prof]
    for (a, b, p) in zip(rings, rings[1:], prof):
        for k in range(segs):
            f = bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
            f.material_index, f.smooth = p[2], True
    for ring, m in ((rings[0], prof[0][2]), (rings[-1], prof[-1][2])):
        bm.faces.new(ring).material_index = m


def build_hilt():
    """The hero's lightsaber. Pommel at Y -0.17, blade leaves the emitter at Y 0.16, control box on +Z (faces the hero).
    The hand closes around Y -0.05..0.04; the Studio puts its kyber upgrade on the control box and its crossguard on the emitter."""
    bm = bmesh.new()
    # pommel: domed cap, three cooling fins, brass collar
    lathe(bm, [(-0.170, 0.0110, STEEL), (-0.1685, 0.0150, STEEL), (-0.165, 0.0178, STEEL), (-0.158, 0.0190, STEEL), (-0.1535, 0.0190, IRON), (-0.1525, 0.0150, IRON),
               (-0.1500, 0.0150, STEEL), (-0.1490, 0.0200, STEEL), (-0.1455, 0.0200, IRON), (-0.1445, 0.0150, IRON), (-0.1420, 0.0150, STEEL), (-0.1410, 0.0200, STEEL),
               (-0.1375, 0.0200, IRON), (-0.1365, 0.0150, IRON), (-0.1340, 0.0150, STEEL), (-0.1330, 0.0200, STEEL), (-0.1240, 0.0200, STEEL), (-0.1225, 0.0186, BRASS),
               (-0.1180, 0.0186, BRASS), (-0.1165, 0.0174, BLACK), (-0.1150, 0.0165, BLACK)])
    # belt ring on its lug
    add_box(bm, STEEL, (0.010, 0.009, 0.010), (0, -0.129, -0.0225), bevel=0.0015)
    add_torus(bm, STEEL, 0.0088, 0.0016, (0, -0.129, -0.0335), (0, 90, 0), 24, 8)
    # grip: dark core with seven ribs, each capped by a steel pin
    lathe(bm, [(-0.1155, 0.0160, BLACK), (0.0420, 0.0160, BLACK)])
    for k in range(7):
        a = math.tau * k / 7 - math.pi / 2
        c, s = math.cos(a), math.sin(a)
        loft(bm, BLACK, [((c * 0.0172, y, s * 0.0172), (-s * w, 0, c * w), (c * h, 0, s * h)) for y, w, h in
                         ((-0.1140, 0.0030, 0.0020), (-0.1110, 0.0046, 0.0036), (0.0040, 0.0046, 0.0036), (0.0070, 0.0030, 0.0020))], segs=12)
        for y in (-0.1040, -0.0030):
            add_cyl(bm, STEEL, 0.0017, 0.0020, (c * 0.0209, y, s * 0.0209), (0, 90 - math.degrees(a), 0), 10)
    # clamp band with its screw, carrying the control box
    lathe(bm, [(0.0085, 0.0180, STEEL), (0.0100, 0.0206, STEEL), (0.0180, 0.0206, IRON), (0.0188, 0.0192, IRON), (0.0218, 0.0192, STEEL), (0.0226, 0.0206, STEEL),
               (0.0420, 0.0206, STEEL), (0.0435, 0.0180, STEEL)])
    add_box(bm, IRON, (0.0175, 0.0360, 0.0100), (0, 0.0270, 0.0225), bevel=0.0018, segs=2)
    add_box(bm, STEEL, (0.0130, 0.0300, 0.0020), (0, 0.0270, 0.0278), bevel=0.0007)
    add_cyl(bm, RED, 0.0030, 0.0030, (0, 0.0370, 0.0292), segs=16)
    add_torus(bm, BRASS, 0.0036, 0.0008, (0, 0.0370, 0.0288), maj_segs=18, min_segs=6)
    for k in range(3):
        add_box(bm, BRASS, (0.0085, 0.0018, 0.0014), (0, 0.0165 + k * 0.0042, 0.0290), bevel=0.0004)
    for sx in (-1, 1):
        xcyl(bm, BRASS, 0.0042, sx * 0.0195, sx * 0.0232, y=0.0315, segs=18)
        xcyl(bm, IRON, 0.0020, sx * 0.0230, sx * 0.0236, y=0.0315, segs=6)
    # kyber chamber: glowing core behind four steel bars
    lathe(bm, [(0.0430, 0.0180, BRASS), (0.0470, 0.0180, IRON), (0.0480, 0.0120, IRON), (0.0500, 0.0095, CYAN), (0.0720, 0.0095, IRON), (0.0740, 0.0120, IRON), (0.0750, 0.0180, BRASS), (0.0790, 0.0180, BRASS)])
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        add_box(bm, STEEL, (0.0052, 0.0300, 0.0070), (math.cos(a) * 0.0142, 0.0610, math.sin(a) * 0.0142), (0, 90 - math.degrees(a), 0), bevel=0.0010)
    # stepped neck
    lathe(bm, [(0.0785, 0.0165, STEEL), (0.0800, 0.0202, STEEL), (0.0880, 0.0202, STEEL), (0.0905, 0.0150, BRASS), (0.0930, 0.0128, BRASS), (0.0960, 0.0128, BRASS),
               (0.0965, 0.0142, BRASS), (0.0985, 0.0142, BRASS), (0.0990, 0.0128, BRASS), (0.1020, 0.0128, BRASS), (0.1025, 0.0142, BRASS), (0.1045, 0.0142, BRASS),
               (0.1050, 0.0128, BRASS), (0.1080, 0.0130, STEEL), (0.1140, 0.0205, STEEL), (0.1165, 0.0218, STEEL)])
    # emitter shroud, cut at a slant, with its bore
    lathe(bm, [(0.1160, 0.0205, STEEL), (0.1175, 0.0216, STEEL), (0.1210, 0.0216, IRON), (0.1218, 0.0200, IRON), (0.1240, 0.0200, STEEL), (0.1248, 0.0212, STEEL), (0.1560, 0.0218, STEEL),
               (0.1570, 0.0208, STEEL), (0.1569, 0.0192, IRON), (0.1440, 0.0186, BLACK)], slant=-0.0085)
    lathe(bm, [(0.1300, 0.0170, BLACK), (0.1440, 0.0175, BLACK), (0.1445, 0.0120, BRASS), (0.1490, 0.0112, BRASS), (0.1495, 0.0098, BLACK), (0.1450, 0.0080, CYAN)])
    for k in range(6):
        a = math.tau * k / 6 + math.pi / 6
        add_box(bm, BLACK, (0.0044, 0.0170, 0.0016), (math.cos(a) * 0.0213, 0.1360, math.sin(a) * 0.0213), (0, 90 - math.degrees(a), 0), bevel=0.0006)
    obj = finalize_mesh("LightsaberHiltV2", bm, mats(), uv_scale=3.0)
    obj.data.set_sharp_from_angle(angle=math.radians(35))
    export_glb(os.path.join(MODELS, "weapons", "lightsaber_hilt.glb"))


def build_z6():
    """The hero's machine gun: six spinning barrels (own node "Barrels", origin on the axis), brass gas cylinder at the back,
    feed hose, fore grip for the left hand (empty "ForeGrip"). Low top, so it does not cover the view."""
    z, front = 0.056, 0.740
    bm = bmesh.new()
    # housing, waisted towards the grip
    sec = lambda y, w, h, dz=0.0: ((0, y, z + dz), (w, 0, 0), (0, 0, h))
    loft(bm, IRON, [sec(-0.128, 0.030, 0.034), sec(-0.120, 0.037, 0.042), sec(-0.040, 0.041, 0.046), sec(0.010, 0.044, 0.050), sec(0.030, 0.050, 0.056, -0.002),
                    sec(0.150, 0.050, 0.056, -0.002), sec(0.166, 0.045, 0.050)], 0.50, 32)
    for sx in (-1, 1):
        soft(bm, WOOD, (0.022, 0.108, 0.046), (sx * 0.0445, 0.090, z - 0.004), edge=0.006)          # wooden side panels, like the DL-44 grip
        add_box(bm, BRASS, (0.006, 0.122, 0.0035), (sx * 0.0500, 0.090, z + 0.022), bevel=0.001)
        add_box(bm, BRASS, (0.006, 0.122, 0.0035), (sx * 0.0500, 0.090, z - 0.030), bevel=0.001)
        for k in range(5):                                                                             # cooling slots behind the panel
            add_box(bm, BLACK, (0.0040, 0.0055, 0.040), (sx * 0.0405, -0.082 + k * 0.0125, z), (14, 0, 0), bevel=0.0012)
        add_box(bm, CYAN, (0.0030, 0.004, 0.016), (sx * 0.0430, 0.004, z + 0.006), bevel=0.0008)
        for y, dz in ((0.043, 0.0), (0.137, 0.0)):
            xcyl(bm, STEEL, 0.0050, sx * 0.050, sx * 0.0570, y=y, z=z + dz - 0.004, segs=12)
            xcyl(bm, BLACK, 0.0022, sx * 0.0565, sx * 0.0573, y=y, z=z + dz - 0.004, segs=6)
    # low sight rail with a notch and a folding front post
    add_box(bm, BLACK, (0.018, 0.176, 0.010), (0, 0.020, z + 0.051), bevel=0.002)
    for k in range(11):
        add_box(bm, STEEL, (0.021, 0.0075, 0.005), (0, -0.056 + k * 0.0152, z + 0.0575), bevel=0.0010)
    for sx in (-1, 1):
        add_box(bm, IRON, (0.004, 0.010, 0.015), (sx * 0.0065, -0.072, z + 0.062), bevel=0.001)
    # bearing collar the barrels turn in
    lathe_at(bm, z, [(0.160, 0.044, IRON), (0.164, 0.060, IRON), (0.168, 0.0635, STEEL), (0.182, 0.0635, BLACK), (0.184, 0.0590, BLACK), (0.190, 0.0590, BRASS),
                     (0.192, 0.0625, BRASS), (0.202, 0.0625, IRON), (0.205, 0.0560, BLACK), (0.2055, 0.030, BLACK)], 40)
    for k in range(10):
        a = math.tau * (k + 0.5) / 10
        add_cyl(bm, BRASS, 0.0034, 0.0030, (math.cos(a) * 0.0637, 0.175, z + math.sin(a) * 0.0637), (0, 90 - math.degrees(a), 0), 10)
    # electric motor beside the collar, drives the barrels
    lathe_at(bm, z + 0.016, [(0.076, 0.010, BLACK), (0.078, 0.0165, STEEL), (0.086, 0.0165, IRON), (0.088, 0.0150, IRON), (0.150, 0.0150, STEEL), (0.152, 0.0170, STEEL), (0.162, 0.0170, STEEL), (0.166, 0.010, STEEL)], 24, x=0.060)
    for k in range(6):
        ycyl(bm, BRASS, 0.0158, 0.096 + k * 0.009, 0.0995 + k * 0.009, x=0.060, z=z + 0.016, segs=24)
    # tibanna cylinder lying behind the grip, in a cradle
    cy = z + 0.004
    lathe_at(bm, cy, [(-0.262, 0.006, STEEL), (-0.260, 0.018, STEEL), (-0.254, 0.022, STEEL), (-0.248, 0.022, IRON), (-0.246, 0.034, BRASS), (-0.240, 0.0400, BRASS), (-0.232, 0.0425, BRASS),
                      (-0.154, 0.0425, BRASS), (-0.146, 0.0400, IRON), (-0.140, 0.034, IRON), (-0.120, 0.030, IRON)], 36)
    for y in (-0.224, -0.166):
        lathe_at(bm, cy, [(y - 0.007, 0.0420, BLACK), (y - 0.006, 0.0452, BLACK), (y + 0.006, 0.0452, BLACK), (y + 0.007, 0.0420, BLACK)], 36)
        add_box(bm, STEEL, (0.014, 0.010, 0.006), (0, y, cy + 0.0465), bevel=0.0015)
    for sx in (-1, 1):                                                                                 # gas level windows
        add_box(bm, IRON, (0.0045, 0.036, 0.013), (sx * 0.0420, -0.195, cy), bevel=0.0015)
        add_box(bm, CYAN, (0.0035, 0.028, 0.0055), (sx * 0.0435, -0.195, cy), bevel=0.0010)
    add_box(bm, IRON, (0.020, 0.110, 0.010), (0, -0.160, cy - 0.046), bevel=0.003)                     # cradle and butt pad
    lathe_at(bm, cy, [(-0.284, 0.022, LEATHER), (-0.281, 0.030, LEATHER), (-0.274, 0.033, LEATHER), (-0.266, 0.031, STEEL), (-0.262, 0.020, STEEL)], 28)
    # ribbed feed hose from the cylinder to the breech
    path = [(-0.026, -0.244, cy - 0.006), (-0.066, -0.214, cy - 0.026), (-0.078, -0.110, cy - 0.046), (-0.074, 0.000, cy - 0.046), (-0.048, 0.052, cy - 0.036)]
    sweep(bm, BLACK, path, [0.0085] * 5, 14)
    sp, _ = smooth_path([Vector(p) for p in path], [1.0] * 5)
    total = sum((b - a).length for a, b in zip(sp, sp[1:]))
    walked, nxt = 0.0, 0.010
    for a, b in zip(sp, sp[1:]):
        while nxt <= walked + (b - a).length and nxt < total - 0.008:
            p, d = a.lerp(b, (nxt - walked) / (b - a).length), (b - a).normalized()
            rot = d.to_track_quat('Z', 'Y').to_euler()
            add_torus(bm, STEEL, 0.0088, 0.0016, p, tuple(math.degrees(r) for r in rot), 14, 6)
            nxt += 0.0085
        walked += (b - a).length
    add_sphere(bm, BRASS, 0.0135, path[-1])
    add_sphere(bm, BRASS, 0.0125, path[0])
    # fore grip for the left hand, close enough for the third-person arm to reach
    soft(bm, IRON, (0.030, 0.096, 0.020), (0, 0.140, z - 0.062), edge=0.005)
    add_cyl(bm, LEATHER, 0.0165, 0.098, (0, 0.152, z - 0.118), (-8, 0, 0), 20, r2=0.0150)
    for k in range(6):
        add_torus(bm, BLACK, 0.0164, 0.0016, (0, 0.1555 - k * 0.0021, z - 0.086 - k * 0.0135), (-8, 0, 0), 20, 6)
    add_cyl(bm, BRASS, 0.0182, 0.008, (0, 0.1450, z - 0.169), (-8, 0, 0), 20)
    trigger(bm, 0.020, -0.002, 0.030)
    grip(bm, LEATHER, 0.108, 14, y=-0.026, z=0.006, w=0.034, d=0.048)
    body = finalize_mesh("blaster_z6", bm, mats(), uv_scale=3.0)
    # the barrel cluster, around its own origin
    bb = bmesh.new()
    y0 = 0.196
    for k in range(6):
        a = math.tau * k / 6
        x, h = math.cos(a) * 0.0355, math.sin(a) * 0.0355
        lathe_at(bb, h, [(y0, 0.0120, IRON), (0.420, 0.0120, IRON), (0.424, 0.0135, STEEL), (0.436, 0.0135, STEEL), (0.440, 0.0110, IRON), (0.700, 0.0110, STEEL), (0.703, 0.0135, STEEL),
                         (front - 0.002, 0.0135, STEEL), (front, 0.0122, STEEL), (front - 0.001, 0.0085, BLACK), (front - 0.022, 0.0080, BLACK)], 18, x=x)
        for j in range(7):                                                                             # cooling fins on each barrel
            ycyl(bb, IRON, 0.0146, 0.258 + j * 0.021, 0.2625 + j * 0.021, x=x, z=h, segs=18)
    ycyl(bb, STEEL, 0.0130, y0, 0.690, segs=18)
    lathe(bb, [(0.690, 0.0130, BRASS), (0.700, 0.0150, BRASS), (0.712, 0.0090, BRASS), (0.716, 0.0030, BRASS)], 18)
    for y, r, m in ((0.246, 0.0545, STEEL), (0.476, 0.0520, STEEL), (0.664, 0.0520, BRASS)):             # clamps that hold the six together
        lathe(bb, [(y, 0.0200, m), (y + 0.0005, r - 0.002, m), (y + 0.002, r, m), (y + 0.014, r, m), (y + 0.0155, r - 0.002, m), (y + 0.016, 0.0200, m)], 40)
        for k in range(6):
            a = math.tau * (k + 0.5) / 6
            add_cyl(bb, BLACK, 0.0036, 0.0030, (math.cos(a) * r, y + 0.008, math.sin(a) * r), (0, 90 - math.degrees(a), 0), 10)
    barrels = finalize_mesh("Barrels", bb, mats(), uv_scale=3.0, loc=(0, 0, z))
    for name, at in (("Muzzle", (0, front, z)), ("ForeGrip", (0, 0.152, z - 0.118))):
        spot = bpy.data.objects.new(name, None)
        spot.location = at
        bpy.context.scene.collection.objects.link(spot)
    for o in (body, barrels):
        o.data.set_sharp_from_angle(angle=math.radians(35))
    bpy.ops.object.select_all(action='SELECT')
    export_glb(os.path.join(MODELS, "weapons", "blaster_z6.glb"))


def lathe_at(bm, z, prof, segs=32, x=0.0):
    """lathe() around an axis moved to (x, z)."""
    n = len(bm.verts)
    lathe(bm, prof, segs)
    bm.verts.ensure_lookup_table()
    for v in bm.verts[n:]:
        v.co.x += x
        v.co.z += z


BUILD = {"z6": build_z6, "hilt": build_hilt, "scout": build_scout, "magma": build_magma, "ringsaber": build_ringsaber, "dl44": build_dl44, "e11s": build_e11s, "dlt19x": build_dlt19x, "scrap": build_scrap,
         "raider": build_raider, "poacher": build_poacher, "repeater": build_repeater, "officer": build_officer}

if __name__ == "__main__":
    for name in [a for a in sys.argv[1:] if a in BUILD] or BUILD:
        clear_scene()
        BUILD[name]()
    print("BLASTERS_OK")
