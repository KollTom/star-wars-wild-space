"""
Star Wars: Wild Space - the astromech and the power droid, in their old shapes and colours but with real panels, vents, joints and hoses.
Run: python3 tools/blender_scripts/build_droids.py [astromech|gonk]      (needs bpy, numpy)

The game relies on: front along -Z in Godot (+Y here), the bones Root/Body/Dome and Root/Body/Leg.L/Leg.R, the clips "idle" and "walk".
Also makes textures/characters/droid_worn_*.png, plain scuffed paint without drawn panel lines, because the panels are modelled.
"""
import math
import os
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_enemies as E
from build_enemies import Body, mat, ahl

R, B, D = {"Root": 1.0}, {"Body": 1.0}, {"Dome": 1.0}
WORN = "droid_worn"


# ---------------------------------------------------------------- paint

def paint(n=512):
    rng = np.random.default_rng(7)
    f = np.hypot(np.fft.fftfreq(n)[:, None] * n, np.fft.fftfreq(n)[None] * n)

    def noise(lo, power, stretch=1):
        s = np.fft.fft2(rng.standard_normal((n, n)))
        g = np.hypot(np.fft.fftfreq(n)[:, None] * n * stretch, np.fft.fftfreq(n)[None] * n)
        x = np.fft.ifft2(s * (g > lo) / np.maximum(g, 1) ** power).real
        return (x - x.mean()) / x.std()
    step = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)
    grime, streak, chips = noise(1, 1.6), noise(3, 1.3, 0.22), noise(10, 1.0)
    shade = 0.93 - 0.05 * step(grime, 0.2, 2.2) - 0.09 * step(streak, 0.9, 2.6)
    chip = step(chips + 0.5 * grime, 2.35, 2.55)
    col = shade[..., None] * np.array([1.0, 0.985, 0.955]) * (1 - 0.42 * chip[..., None] * np.array([1.0, 1.05, 1.1]))
    height = 0.25 * noise(2, 1.8) - 1.2 * chip
    gy, gx = (np.roll(height, -1, i) - np.roll(height, 1, i) for i in (0, 1))
    nrm = np.stack([-gx * 0.35, gy * 0.35, np.ones_like(gx)], -1)
    nrm = nrm / np.linalg.norm(nrm, axis=-1, keepdims=True) * 0.5 + 0.5
    for name, a in (("albedo", col), ("normal", nrm)):
        img = bpy.data.images.new(f"{WORN}_{name}", n, n)
        if name == "normal":
            img.colorspace_settings.name = 'Non-Color'
        img.pixels.foreach_set(np.dstack([a, np.ones((n, n))]).astype(np.float32)[::-1].ravel())
        img.filepath_raw, img.file_format = os.path.join(E.TEX, f"{WORN}_{name}.png"), 'PNG'
        img.save()
        bpy.data.images.remove(img)


# ---------------------------------------------------------------- panels

def plate(b, m, at, u, v, h=0.007, nu=1, nv=1, w=B, bevel=0.0035, base=-0.004):
    """A raised panel on a surface: at(u, v) gives point and outward normal. Leave gaps between plates, they become the panel lines."""
    bm, idx = b.bm, b.ids[m]
    us, vs = [u[0] + (u[1] - u[0]) * i / nu for i in range(nu + 1)], [v[0] + (v[1] - v[0]) * i / nv for i in range(nv + 1)]
    pu = (at(u[1], v[0])[0] - at(u[0], v[0])[0]).length or 1.0
    pv = (at(u[0], v[1])[0] - at(u[0], v[0])[0]).length or 1.0
    du, dv = (u[1] - u[0]) * min(0.3, bevel / pu), (v[1] - v[0]) * min(0.3, bevel / pv)

    def vert(uu, vv, hh):
        p, n = at(uu, vv)
        x = bm.verts.new(p + n * hh)
        b.vw.append((x, w))
        return x
    clampu = lambda x: min(max(x, min(u) + abs(du)), max(u) - abs(du))
    clampv = lambda x: min(max(x, min(v) + abs(dv)), max(v) - abs(dv))
    top = [[vert(clampu(x), clampv(y), h) for y in vs] for x in us]
    faces = [(top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]) for i in range(nu) for j in range(nv)]
    rim = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    loops = [[top[i][j] for i, j in rim]] + [[vert(us[i], vs[j], hh) for i, j in rim] for hh in (h - bevel, base)]
    for a, c in zip(loops, loops[1:]):
        faces += [(a[i], c[i], c[(i + 1) % len(a)], a[(i + 1) % len(a)]) for i in range(len(a))]
    for f in faces:
        f = bm.faces.new(f)
        f.material_index, f.smooth = idx, True


def drum(r):
    """Upright cylinder: degrees to the right of the front, height."""
    return lambda a, z: (Vector((math.sin(math.radians(a)) * r, math.cos(math.radians(a)) * r, z)), Vector((math.sin(math.radians(a)), math.cos(math.radians(a)), 0)))


def cupola(r, rz, z0):
    def at(a, e):
        a, e = math.radians(a), math.radians(e)
        d = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
        return Vector((d.x * r, d.y * r, z0 + d.z * rz)), Vector((d.x / r, d.y / r, d.z / rz)).normalized()
    return at


def wall(origin, right, up=(0, 0, 1)):
    """Flat face; the normal is up x right... pointing away from the body for the walls used here."""
    o, x, y = Vector(origin), Vector(right).normalized(), Vector(up).normalized()
    n = x.cross(y)
    return lambda u, v: (o + x * u + y * v, n)


def turn_to(n):
    """Euler degrees that point a cylinder (Z) along n."""
    return tuple(math.degrees(a) for a in Vector((0, 0, 1)).rotation_difference(Vector(n)).to_euler())


def knob(b, m, at, u, v, r, h, w=B, segs=10, r2=None):
    p, n = at(u, v)
    b.cyl(m, r, h, p + n * h * 0.5, w, turn_to(n), segs, r2)


def grille(b, frame, slat, dark, at, u, v, n, w=B, h=0.010, across=False):
    """Recessed vent: dark back, frame and slanted-looking slats."""
    gu, gv = 0.10 * (u[1] - u[0]), 0.10 * (v[1] - v[0])
    seg = max(1, round((at(u[1], v[0])[0] - at(u[0], v[0])[0]).length / 0.035)) if not across else 1
    plate(b, frame, at, u, v, h * 0.75, seg, 1, w)
    plate(b, dark, at, (u[0] + gu * 0.7, u[1] - gu * 0.7), (v[0] + gv * 0.7, v[1] - gv * 0.7), h * 0.80, seg, 1, w, 0.001)
    lo, hi = (v[0] + gv, v[1] - gv) if not across else (u[0] + gu, u[1] - gu)
    d = (hi - lo) / n
    for i in range(n):
        s = (lo + d * (i + 0.18), lo + d * (i + 0.74))
        plate(b, slat, at, *(((u[0] + gu, u[1] - gu), s) if not across else (s, (v[0] + gv, v[1] - gv))), h * 1.25, seg, 1, w, 0.0016)


# ---------------------------------------------------------------- skeleton, clips, export

def rig(name, bones):
    data = bpy.data.armatures.new(name)
    arm = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    for n, head, tail, parent in bones:
        eb = data.edit_bones.new(n)
        eb.head, eb.tail = head, tail
        if parent:
            eb.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    for pb in arm.pose.bones:
        pb.rotation_mode = 'QUATERNION'
    return arm


def pose(arm, spec):
    """spec: bone -> (degrees about X, Y, Z of the world, and an optional shift)."""
    for pb in arm.pose.bones:
        rest = pb.bone.matrix_local.to_quaternion()
        rot, move = spec.get(pb.name, ((0, 0, 0), (0, 0, 0)))
        q = Quaternion((0, 0, 1), math.radians(rot[2])) @ Quaternion((1, 0, 0), math.radians(rot[0])) @ Quaternion((0, 1, 0), math.radians(rot[1]))
        pb.rotation_quaternion = rest.inverted() @ q @ rest
        pb.location = rest.inverted() @ Vector(move)


def ship(arm, b, mesh_name, file, idle, walk):
    bpy.context.scene.render.fps = 30
    E.cast.key_npc_action(arm, "idle", idle, pose)
    E.cast.key_npc_action(arm, "walk", walk, pose)
    pose(arm, {})
    mesh = ahl.finalize_mesh_with_smooth_weights(mesh_name, b.bm, b.mats, b.vw, arm, uv_scale=1.35)
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh.data)
    bm.free()
    mesh.data.set_sharp_from_angle(angle=math.radians(32))
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    ahl.export_glb_webp(os.path.join(E.ROOT, "models", "characters", file + ".glb"), anims=True)
    print("TRIS", file, sum(len(p.vertices) - 2 for p in mesh.data.polygons))


# ---------------------------------------------------------------- astromech

def build_astromech():
    m = {"white": mat("AstroWhite", (0.66, 0.645, 0.60), 0.42, 0.10, WORN), "blue": mat("AstroBlue", (0.085, 0.205, 0.40), 0.40, 0.22, WORN), "dark": mat("AstroDark", (0.060, 0.063, 0.074), 0.52, 0.45, WORN), "steel": mat("AstroSteel", (0.50, 0.51, 0.53), 0.30, 0.90, WORN),
         "gap": mat("AstroGap", (0.018, 0.019, 0.022), 0.75), "eye": mat("AstroEye", (0.24, 0.84, 1.0), 0.2, glow=3.2), "red": mat("AstroLampRed", (1.0, 0.10, 0.05), 0.3, glow=2.0), "amber": mat("AstroLampAmber", (1.0, 0.62, 0.16), 0.3, glow=1.6), "lens": mat("AstroLens", (0.010, 0.012, 0.020), 0.06, 0.2)}
    arm = rig("AstroArmature", [("Root", (0, 0, 0), (0, 0.34, 0), None), ("Body", (0, 0, 0.34), (0, 0, 0.78), "Root"), ("Dome", (0, 0, 0.78), (0, 0, 1.22), "Body")])
    b = Body(m)
    side = lambda a0, a1: max(1, round(abs(a1 - a0) / 8))
    # Barrel: a dark core, everything on it is a panel
    b.tube(["dark", "dark", "steel", "steel", "gap", "gap", "gap"], [((0, 0, z), r, r, B) for z, r in ((0.232, 0.150), (0.250, 0.200), (0.272, 0.236), (0.290, 0.252), (0.294, 0.247), (0.780, 0.247), (0.782, 0.10))], 40)
    for i in range(6):
        a = math.radians(30 + i * 60)
        b.box("steel", (0.018, 0.070, 0.010), (math.sin(a) * 0.165, math.cos(a) * 0.165, 0.238), B, (0, 0, -math.degrees(a)), 0.003)
    at = drum(0.247)
    def panel(m, a0, a1, z0, z1, h=0.008):
        plate(b, m, at, (a0 + 0.55, a1 - 0.55), (z0 + 0.0022, z1 - 0.0022), h, side(a0, a1))
    # Front: the blue panel, now two doors, two vents and the utility arms under the blue ring
    panel("white", -24, 24, 0.300, 0.392)
    panel("blue", -20, 0, 0.400, 0.500, 0.013)
    panel("blue", 0, 20, 0.400, 0.500, 0.013)
    for s in (-1, 1):
        panel("white", *sorted((s * 20, s * 24)), 0.392, 0.640)
        knob(b, "steel", at, s * 3.4, 0.452, 0.0065, 0.020, segs=10)
        grille(b, "blue", "blue", "gap", at, tuple(sorted((s * 1.0, s * 19.4))), (0.506, 0.562), 4, h=0.014)
        plate(b, "blue", at, tuple(sorted((s * 1.0, s * 19.4))), (0.570, 0.632), 0.013, 3)
        plate(b, "steel", at, tuple(sorted((s * 3.2, s * 16.8))), (0.588, 0.614), 0.019, 2)
        # Sides of the front: a tall door, a round socket and a small lower hatch
        panel("white", *sorted((s * 24, s * 62)), 0.468, 0.640)
        plate(b, "white", at, tuple(sorted((s * 29, s * 42))), (0.490, 0.618), 0.013, 2)
        plate(b, "blue", at, tuple(sorted((s * 46, s * 57))), (0.566, 0.618), 0.013, 2)
        knob(b, "steel", at, s * 51.5, 0.520, 0.023, 0.014, segs=18)
        knob(b, "gap", at, s * 51.5, 0.520, 0.016, 0.0165, segs=16)
        knob(b, "steel", at, s * 51.5, 0.520, 0.006, 0.019, segs=8)
        panel("white", *sorted((s * 24, s * 62)), 0.300, 0.460)
        grille(b, "white", "steel", "gap", at, tuple(sorted((s * 30, s * 56))), (0.330, 0.400), 4, h=0.012)
        panel("white", *sorted((s * 62, s * 118)), 0.300, 0.640)
        for z0, z1 in ((0.300, 0.420), (0.420, 0.540), (0.540, 0.640)):
            panel("white", *sorted((s * 118, s * 158)), z0, z1)
        plate(b, "blue", at, tuple(sorted((s * 124, s * 152))), (0.438, 0.522), 0.013, 3)
        knob(b, "steel", at, s * 138, 0.590, 0.015, 0.014, segs=14)
        for z in (0.312, 0.450, 0.628):
            for a in (27, 59, 121, 155):
                knob(b, "steel", at, s * a, z, 0.0032, 0.0105, segs=6)
    # Back: door with a radiator and the charging socket
    panel("white", 158, 202, 0.300, 0.420)
    panel("white", 158, 202, 0.420, 0.640)
    grille(b, "blue", "dark", "gap", at, (163, 197), (0.505, 0.625), 7, h=0.014)
    for a in (171, 189):
        knob(b, "steel", at, a, 0.460, 0.019, 0.016, segs=16)
        knob(b, "gap", at, a, 0.460, 0.012, 0.0185, segs=12)
    plate(b, "steel", at, (167, 193), (0.325, 0.395), 0.012, 3)
    plate(b, "gap", at, (170, 190), (0.334, 0.386), 0.0125, 3, bevel=0.0005)
    for i in range(3):
        knob(b, ("red", "amber", "eye")[i], at, 174 + i * 6, 0.360, 0.0055, 0.016, segs=8)
    # Blue ring of eight pieces with bolts, white collar above
    for i in range(8):
        plate(b, "blue", at, (i * 45 - 22.0, i * 45 + 22.0), (0.643, 0.717), 0.019, 6)
        for a in (-18, 18):
            knob(b, "steel", at, i * 45 + a, 0.680, 0.0045, 0.0215, segs=6)
        plate(b, "white", at, (i * 45 + 0.6, i * 45 + 44.4), (0.722, 0.772), 0.008, 6)
    # Dome
    b.tube(["steel", "steel", "steel", "gap"], [((0, 0, z), r, r, D) for z, r in ((0.780, 0.236), (0.783, 0.253), (0.796, 0.253), (0.800, 0.240))], 40)
    dome = cupola(0.243, 0.222, 0.800)
    b.tube("gap", [(Vector((0, 0, dome(0, e)[0].z)), dome(0, e)[0].y, dome(0, e)[0].y, D) for e in (0, 12, 25, 38, 50, 62, 74, 84)], 36)
    def scale(m, a0, a1, e0, e1, h=0.008):
        g = 0.55 / max(0.25, math.cos(math.radians((e0 + e1) / 2)))
        plate(b, m, dome, (a0 + g, a1 - g), (e0 + 0.5, e1 - 0.5), h, side(a0, a1) + 1, max(1, round((e1 - e0) / 8)), D)
    for i in range(8):
        scale("blue", i * 45, i * 45 + 45, 1, 13, 0.014)
    ring = [("white", 20, 50), ("blue", 50, 80), ("white", 80, 112), ("blue", 112, 140), ("white", 140, 164), ("blue", 164, 196), ("white", 196, 220), ("blue", 220, 248), ("white", 248, 280), ("blue", 280, 310), ("white", 310, 340)]
    for c, a0, a1 in ring:
        scale(c, a0, a1, 13, 40)
    scale("white", -20, 20, 38, 44)
    for a0, a1 in ((20, 50), (310, 340)):
        scale("white", a0, a1, 40, 44)
    for i in range(6):
        scale("blue" if i % 2 else "white", i * 60 - 14, i * 60 + 14, 44, 70, 0.010)
        scale("white", i * 60 + 14, i * 60 + 46, 44, 70)
        if i in (1, 2, 3, 4, 5) and not i == 1:
            scale("white", 50 + (i - 2) * 65, 50 + (i - 1) * 65, 40, 44)
    b.tube(["blue", "blue", "steel", "steel", "white", "white"], [((0, 0, z), r, r, D) for z, r in ((1.008, 0.080), (1.021, 0.077), (1.023, 0.060), (1.026, 0.056), (1.027, 0.046), (1.034, 0.030))], 24)
    # Eye: hood, bezel, glass and the glowing pupil
    scale("blue", -20, 20, 13, 38, 0.010)
    e = lambda x, y, z: Vector((x, 0.215 + y, 0.888 + z))
    b.box("dark", (0.112, 0.090, 0.098), e(0, 0, 0), D, (8, 0, 0), 0.012, 0.88, 2)
    b.box("steel", (0.120, 0.050, 0.010), e(0, 0.026, 0.050), D, (8, 0, 0), 0.004)
    d = Vector((0, 1, 0.10)).normalized()
    c = e(0, 0.043, 0.002)
    for col, r, h in (("steel", 0.040, 0.016), ("gap", 0.034, 0.022), ("lens", 0.031, 0.026)):
        b.cyl(col, r, h, c + d * h * 0.5, D, turn_to(d), 24)
    b.ball("eye", (0.021, 0.021, 0.012), c + d * 0.026, D, turn_to(d), 18, 10)
    b.ball("white", (0.004, 0.004, 0.002), c + d * 0.0375 + Vector((0.007, 0, 0.008)), D, turn_to(d), 6, 4)
    # Logic displays, status lamp and two projectors with their collars
    for a, e0, n in ((-35, 20, 4), (180, 19, 6)):
        wide = n * 2.1
        plate(b, "steel", dome, (a - wide, a + wide), (e0, e0 + 13), 0.013, 3, 1, D)
        plate(b, "gap", dome, (a - wide + 1.4, a + wide - 1.4), (e0 + 1.4, e0 + 11.6), 0.0135, 3, 1, D, 0.0005)
        for i in range(n):
            for j in range(3):
                plate(b, ("eye", "white", "amber", "eye", "red")[(i * 2 + j * 3 + n) % 5], dome, (a - wide + 2.2 + i * (2 * wide - 3.4) / n, a - wide + 4.0 + i * (2 * wide - 3.4) / n), (e0 + 2.4 + j * 3.1, e0 + 4.2 + j * 3.1), 0.0160, 1, 1, D, 0.0006)
    knob(b, "steel", dome, 27, 21, 0.011, 0.013, D, 12)
    knob(b, "red", dome, 27, 21, 0.007, 0.016, D, 10)
    for a, el in ((35, 30), (142, 27)):
        p, n = dome(a, el)
        for col, r, h in (("steel", 0.026, 0.014), ("white", 0.021, 0.024), ("steel", 0.013, 0.044), ("lens", 0.009, 0.046)):
            b.cyl(col, r, h, p + n * h * 0.5, D, turn_to(n), 16)
    # Side legs: shoulder joint, strut with a blue inlay, pistons, ankle and hose down to the foot
    for s in (-1, 1):
        x = s * 0.310
        out = lambda *p: Vector((s * p[0], p[1], p[2]))
        b.cyl("steel", 0.060, 0.050, out(0.262, 0, 0.605), R, (0, 90, 0), 24)
        b.cyl("white", 0.084, 0.074, out(0.312, 0, 0.605), R, (0, 90, 0), 32)
        b.cyl("blue", 0.062, 0.012, out(0.352, 0, 0.605), R, (0, 90, 0), 28)
        b.cyl("steel", 0.040, 0.020, out(0.354, 0, 0.605), R, (0, 90, 0), 24)
        b.cyl("dark", 0.024, 0.026, out(0.355, 0, 0.605), R, (0, 90, 0), 6)
        for i in range(6):
            a = math.tau * (i + 0.5) / 6
            b.cyl("steel", 0.006, 0.008, out(0.361, math.cos(a) * 0.052, 0.605 + math.sin(a) * 0.052), R, (0, 90, 0), 6)
        b.box("white", (0.070, 0.142, 0.300), out(0.312, 0, 0.462), R, (0, 0, 0), 0.012, 1.0, 2)
        b.box("dark", (0.060, 0.120, 0.090), out(0.312, 0, 0.300), R, (0, 0, 0), 0.008)
        face = wall(out(0.347, 0, 0), (0, s, 0))
        plate(b, "blue", face, (-0.048, 0.048), (0.405, 0.512), 0.007, w=R)
        plate(b, "gap", face, (-0.014, 0.014), (0.420, 0.497), 0.0075, w=R, bevel=0.0005)
        for i in range(4):
            plate(b, "steel", face, (-0.011, 0.011), (0.425 + i * 0.018, 0.436 + i * 0.018), 0.010, w=R, bevel=0.001)
        plate(b, "white", face, (-0.052, 0.052), (0.330, 0.396), 0.006, w=R)
        for y in (-0.044, 0.044):
            for z in (0.340, 0.386):
                b.cyl("steel", 0.0045, 0.006, out(0.354, y, z), R, (0, 90, 0), 6)
        for y in (-0.040, 0.040):
            b.cyl("steel", 0.014, 0.130, out(0.335, y, 0.285), R, segs=12)
            b.cyl("dark", 0.019, 0.050, out(0.335, y, 0.318), R, segs=12)
        b.box("white", (0.094, 0.190, 0.110), out(0.316, 0, 0.196), R, (0, 0, 0), 0.014, 0.74, 2)
        b.cyl("steel", 0.026, 0.108, out(0.316, 0, 0.205), R, (0, 90, 0), 18)
        b.cyl("dark", 0.013, 0.114, out(0.316, 0, 0.205), R, (0, 90, 0), 6)
        b.rope("dark", [out(0.300, -0.058, 0.410), out(0.300, -0.092, 0.385), out(0.301, -0.106, 0.345), out(0.306, -0.112, 0.270), out(0.312, -0.114, 0.190), out(0.314, -0.106, 0.120)], 0.0105, R)
        for z in (0.330, 0.240):
            b.cyl("steel", 0.0140, 0.012, out(0.303 + (0.330 - z) * 0.05, -0.109, z), R, segs=10)
        foot(b, x, 0.020, 0.140, 0.400, 0.150)
    # Middle leg, leaning forward
    b.tube(["steel", "white", "white", "white", "white"], [((0, 0.128, 0.330), 0.040, 0.036, R), ((0, 0.140, 0.300), 0.040, 0.036, R), ((0, 0.146, 0.292), 0.046, 0.042, R), ((0, 0.200, 0.150), 0.042, 0.038, R), ((0, 0.214, 0.100), 0.036, 0.032, R)], 4, lambda a, rx, ry: (math.cos(a + math.pi / 4) * rx * 1.35, math.sin(a + math.pi / 4) * ry * 1.35))
    for s in (-1, 1):
        b.cyl("steel", 0.0095, 0.170, (s * 0.052, 0.172, 0.215), R, (22, 0, 0), 10)
        b.cyl("dark", 0.0145, 0.070, (s * 0.052, 0.155, 0.258), R, (22, 0, 0), 10)
    b.cyl("steel", 0.022, 0.112, (0, 0.206, 0.140), R, (0, 90, 0), 16)
    foot(b, 0, 0.225, 0.118, 0.250, 0.118)
    turn = lambda f, a, bend=0.0: (f, {"Dome": ((0, 0, a), (0, 0, 0)), "Body": ((bend, 0, 0), (0, 0, 0))})
    idle = [turn(0, 0), turn(14, 0), turn(24, 34, 0.6), turn(52, 34), turn(60, 22), turn(78, 22), turn(92, -40, -0.6), turn(122, -40), turn(140, 0), turn(150, 0)]
    walk = [(f, {"Body": ((-2.0 + p, r, 0), (0, 0, z)), "Dome": ((0, 0, a), (0, 0, 0))}) for f, p, r, z, a in ((0, 0, 0.8, 0, 0), (6, 0.7, 0, 0.003, 7), (12, 0, -0.8, 0, 0), (18, 0.7, 0, 0.003, -7), (24, 0, 0.8, 0, 0))]
    ship(arm, b, "DroidAstromechV2", "droid_astromech", idle, walk)


def foot(b, x, y, wide, long, high):
    """Drive unit: sloped housing with side covers, steel skirt and the wheels under it."""
    b.box("dark", (wide * 0.94, long * 0.96, high * 0.34), (x, y, high * 0.30), R, (0, 0, 0), 0.010)
    b.box("dark", (wide * 0.96, long, high * 0.60), (x, y, high * 0.68), R, (0, 0, 0), 0.016, 0.72, 2)
    b.box("steel", (wide * 1.02, long * 1.02, high * 0.075), (x, y, high * 0.42), R, (0, 0, 0), 0.004)
    for t in (-0.32, 0.32):
        b.cyl("gap", high * 0.27, wide * 0.80, (x, y + long * t, high * 0.27), R, (0, 90, 0), 16)
        for s in (-1, 1):
            b.cyl("steel", high * 0.13, wide * 0.99, (x, y + long * t, high * 0.27), R, (0, 90, 0), 10)
    for s in (-1, 1):
        b.box("white", (0.012, long * 0.44, high * 0.26), (x + s * wide * 0.455, y, high * 0.66), R, (0, s * -9, 0), 0.004)
        b.box("blue", (0.014, long * 0.30, high * 0.07), (x + s * wide * 0.458, y, high * 0.66), R, (0, s * -9, 0), 0.002)
        b.box("steel", (wide * 0.24, 0.010, high * 0.20), (x + s * wide * 0.20, y + long * 0.452, high * 0.72), R, (18, 0, 0), 0.003)


# ---------------------------------------------------------------- power droid

def build_gonk():
    m = {"hull": mat("GonkHull", (0.60, 0.575, 0.51), 0.52, 0.15, WORN), "amber": mat("GonkAmber", (0.66, 0.29, 0.060), 0.48, 0.12, WORN), "dark": mat("GonkDark", (0.070, 0.070, 0.078), 0.55, 0.45, WORN), "steel": mat("GonkSteel", (0.46, 0.46, 0.47), 0.34, 0.90, WORN),
         "gap": mat("GonkGap", (0.020, 0.019, 0.019), 0.8), "rubber": mat("GonkRubber", (0.035, 0.034, 0.036), 0.85), "lamp": mat("GonkLamp", (1.0, 0.72, 0.24), 0.2, glow=3.0), "red": mat("GonkLampRed", (1.0, 0.10, 0.05), 0.3, glow=2.0), "green": mat("GonkLampGreen", (0.20, 1.0, 0.30), 0.3, glow=1.4)}
    arm = rig("GonkArmature", [("Root", (0, 0, 0), (0, 0.42, 0), None), ("Body", (0, 0, 0.42), (0, 0, 0.84), "Root"), ("Leg.L", (-0.2, 0, 0.42), (-0.2, 0, 0), "Root"), ("Leg.R", (0.2, 0, 0.42), (0.2, 0, 0), "Root")])
    b = Body(m)
    # Hull: a dark core, corner posts, and panels on every side
    b.box("gap", (0.594, 0.474, 0.330), (0, 0, 0.605), B, bevel=0.01)
    b.box("gap", (0.570, 0.454, 0.320), (0, 0, 0.950), B, bevel=0.01)
    b.box("dark", (0.560, 0.440, 0.050), (0, 0, 0.425), B, (0, 0, 0), 0.012)
    for x in (-1, 1):
        for y in (-1, 1):
            b.box("hull", (0.050, 0.050, 0.342), (x * 0.285, y * 0.225, 0.605), B, bevel=0.014, segs=2)
            b.box("hull", (0.046, 0.046, 0.306), (x * 0.274, y * 0.217, 0.962), B, bevel=0.014, segs=2)
            for z in (0.450, 0.735):
                b.cyl("steel", 0.0065, 0.008, (x * 0.285, y * 0.252, z), B, (90, 0, 0), 6)
    # Four walls of each half: point u to the right as seen from outside
    low = {"front": (wall((0, 0.237, 0), (-1, 0, 0)), 0.258), "back": (wall((0, -0.237, 0), (1, 0, 0)), 0.258), "right": (wall((0.297, 0, 0), (0, 1, 0)), 0.198), "left": (wall((-0.297, 0, 0), (0, -1, 0)), 0.198)}
    top = {"front": (wall((0, 0.227, 0), (-1, 0, 0)), 0.248), "back": (wall((0, -0.227, 0), (1, 0, 0)), 0.248), "right": (wall((0.285, 0, 0), (0, 1, 0)), 0.191), "left": (wall((-0.285, 0, 0), (0, -1, 0)), 0.191)}
    f, w = low["front"]
    plate(b, "hull", f, (-w, -0.004), (0.444, 0.590), 0.012)
    plate(b, "hull", f, (0.004, w), (0.444, 0.590), 0.012)
    plate(b, "hull", f, (-w, w), (0.598, 0.702), 0.012)
    for u in (-0.200, -0.055):          # power sockets the droid is named for
        knob(b, "steel", f, u + 0.0, 0.516, 0.047, 0.020, segs=24)
        knob(b, "gap", f, u, 0.516, 0.037, 0.023, segs=20)
        knob(b, "amber", f, u, 0.516, 0.024, 0.027, segs=16)
        knob(b, "steel", f, u, 0.516, 0.008, 0.032, segs=8)
    grille(b, "hull", "steel", "gap", f, (0.030, 0.232), (0.466, 0.568), 5, h=0.020)
    plate(b, "dark", f, (-0.235, 0.020), (0.618, 0.682), 0.017)
    for i, c in enumerate(("green", "green", "lamp", "red", "green")):
        plate(b, c, f, (-0.222 + i * 0.030, -0.202 + i * 0.030), (0.640, 0.660), 0.021, bevel=0.002)
    for i in range(3):
        knob(b, "steel", f, -0.055 + i * 0.026, 0.650, 0.009, 0.027, segs=10)
    plate(b, "amber", f, (0.050, 0.232), (0.618, 0.682), 0.017)
    for u in (0.066, 0.216):
        knob(b, "steel", f, u, 0.650, 0.006, 0.021, segs=6)
    k, w = low["back"]
    plate(b, "hull", k, (-w, w), (0.444, 0.702), 0.012)
    grille(b, "dark", "steel", "gap", k, (-0.205, 0.205), (0.474, 0.672), 9, h=0.024)
    for side in ("left", "right"):
        g, w = low[side]
        plate(b, "hull", g, (-w, -0.056), (0.444, 0.702), 0.012)
        plate(b, "hull", g, (0.056, w), (0.444, 0.702), 0.012)
        plate(b, "hull", g, (-0.048, 0.048), (0.444, 0.530), 0.010)
        for u in (-0.128, 0.128):
            plate(b, "hull", g, (u - 0.050, u + 0.050), (0.474, 0.560), 0.018)
            plate(b, "steel", g, (u - 0.022, u + 0.022), (0.590, 0.604), 0.024, bevel=0.002)
            for i in range(3):
                plate(b, "gap", g, (u - 0.036, u + 0.036), (0.632 + i * 0.018, 0.641 + i * 0.018), 0.0125, bevel=0.0005)
        g, w = top[side]
        plate(b, "hull", g, (-w, -0.056), (0.832, 1.095), 0.012)
        plate(b, "hull", g, (0.056, w), (0.832, 1.095), 0.012)
        plate(b, "hull", g, (-0.048, 0.048), (1.030, 1.095), 0.010)
        plate(b, "amber", g, (0.076, 0.176), (0.985, 1.070), 0.018)
        grille(b, "hull", "dark", "gap", g, (-0.178, -0.074), (0.880, 1.040), 6, h=0.018)
        # Coolant tank in the notch, clamps and a hose down into the hull
        s = 1 if side == "right" else -1
        b.cyl("dark", 0.042, 0.400, (s * 0.336, 0, 0.785), B, segs=20)
        b.ball("dark", (0.042, 0.042, 0.026), (s * 0.336, 0, 0.985), B, segs=20, rings=8)
        b.ball("dark", (0.042, 0.042, 0.026), (s * 0.336, 0, 0.585), B, segs=20, rings=8)
        for z in (0.640, 0.930):
            b.cyl("steel", 0.0455, 0.026, (s * 0.336, 0, z), B, segs=20)
            b.box("steel", (0.060, 0.034, 0.022), (s * 0.312, 0, z), B, bevel=0.003)
        b.cyl("steel", 0.014, 0.030, (s * 0.336, 0, 1.016), B, segs=10)
        b.rope("rubber", [(s * 0.336, 0, 1.026), (s * 0.336, 0.020, 1.052), (s * 0.330, 0.052, 1.058), (s * 0.316, 0.078, 1.040), (s * 0.286, 0.084, 1.024)], 0.010, B)
        b.rope("rubber", [(s * 0.336, 0, 0.566), (s * 0.342, 0.020, 0.530), (s * 0.342, 0.055, 0.500), (s * 0.330, 0.086, 0.490), (s * 0.296, 0.090, 0.490)], 0.012, B)
    # Amber belt: eight pieces with bolts
    b.box("gap", (0.622, 0.496, 0.090), (0, 0, 0.770), B, bevel=0.012)
    for sx, sy, half in ((0, 1, 0.322), (0, -1, 0.322), (1, 0, 0.258), (-1, 0, 0.258)):
        g = wall((sx * 0.308, sy * 0.245, 0), (-sy, sx, 0))
        for u0, u1 in ((-half + 0.002, -0.052), (0.052, half - 0.002)):
            plate(b, "amber", g, (u0, u1), (0.718, 0.822), 0.014)
            for u in (u0 + 0.022, u1 - 0.022):
                for z in (0.736, 0.804):
                    knob(b, "steel", g, u, z, 0.0060, 0.0185, segs=6)
        if sy:
            plate(b, "amber", g, (-0.048, 0.048), (0.718, 0.822), 0.014)
            plate(b, "steel", g, (-0.030, 0.030), (0.744, 0.796), 0.019)
    # Face: recessed dark panel, two lamps in bezels, speaker slots
    f, w = top["front"]
    plate(b, "hull", f, (-w, -0.164), (0.832, 1.095), 0.012)
    plate(b, "hull", f, (0.164, w), (0.832, 1.095), 0.012)
    plate(b, "hull", f, (-0.160, 0.160), (1.046, 1.095), 0.012)
    for u0, u1, z0, z1 in ((-0.160, 0.160, 1.022, 1.042), (-0.160, 0.160, 0.832, 0.848), (-0.160, -0.144, 0.852, 1.018), (0.144, 0.160, 0.852, 1.018)):
        plate(b, "steel", f, (u0, u1), (z0, z1), 0.030, bevel=0.003)
    plate(b, "dark", f, (-0.143, 0.143), (0.849, 1.021), 0.014)
    for u, half, high in ((-0.080, 0.045, 0.030), (0.070, 0.026, 0.026)):
        plate(b, "steel", f, (u - half - 0.013, u + half + 0.013), (0.950 - high - 0.013, 0.950 + high + 0.013), 0.026, bevel=0.004)
        plate(b, "gap", f, (u - half - 0.004, u + half + 0.004), (0.950 - high - 0.004, 0.950 + high + 0.004), 0.0265, bevel=0.0005)
        plate(b, "lamp", f, (u - half, u + half), (0.950 - high, 0.950 + high), 0.034, bevel=0.006)
    for i in range(7):
        plate(b, "gap", f, (-0.066 + i * 0.020, -0.056 + i * 0.020), (0.862, 0.892), 0.0150, bevel=0.0005)
    for u, c in ((-0.120, "red"), (0.120, "green")):
        knob(b, c, f, u, 0.877, 0.0065, 0.020, segs=8)
    k, w = top["back"]
    plate(b, "hull", k, (-w, -0.004), (0.832, 1.095), 0.012)
    plate(b, "hull", k, (0.004, w), (0.832, 1.095), 0.012)
    for u in (-0.126, 0.126):
        plate(b, "hull", k, (u - 0.085, u + 0.085), (0.870, 1.058), 0.019)
        plate(b, "steel", k, (u - 0.036, u + 0.036), (0.955, 0.972), 0.028, bevel=0.003)
    # Lid with hatch, carrying rails, vent stack and the antenna
    b.box("hull", (0.560, 0.446, 0.034), (0, 0, 1.118), B, (0, 0, 0), 0.012, 0.96, 2)
    lid = wall((0, 0, 1.133), (1, 0, 0), (0, 1, 0))
    plate(b, "hull", lid, (-0.110, 0.110), (-0.120, 0.150), 0.014)
    plate(b, "steel", lid, (-0.034, 0.034), (0.108, 0.124), 0.022, bevel=0.003)
    for u in (-0.094, 0.094):
        for v in (-0.104, 0.134):
            knob(b, "steel", lid, u, v, 0.006, 0.018, segs=6)
    grille(b, "dark", "steel", "gap", lid, (0.140, 0.245), (-0.140, 0.140), 8, h=0.014)
    for y in (-0.196, 0.196):
        b.rope("steel", [(-0.120, y, 1.128), (-0.116, y, 1.158), (-0.090, y, 1.166), (0.090, y, 1.166), (0.116, y, 1.158), (0.120, y, 1.128)], 0.0085, B)
    b.cyl("dark", 0.034, 0.030, (-0.180, -0.120, 1.145), B, segs=16)
    b.cyl("steel", 0.020, 0.030, (-0.180, -0.120, 1.170), B, segs=12)
    b.cyl("dark", 0.0095, 0.210, (-0.180, -0.120, 1.270), B, segs=8, r2=0.007)
    for z in (1.215, 1.300):
        b.cyl("steel", 0.0130, 0.010, (-0.180, -0.120, z), B, segs=10)
    b.cyl("steel", 0.0045, 0.060, (-0.180, -0.120, 1.395), B, segs=6)
    b.ball("red", (0.011, 0.011, 0.013), (-0.180, -0.120, 1.428), B, segs=10, rings=6)
    # Legs: rubber bellows between steel plates, pistons behind, wide jointed feet
    square = lambda a, rx, ry: (math.copysign(abs(math.cos(a)) ** 0.45, math.cos(a)) * rx, math.copysign(abs(math.sin(a)) ** 0.45, math.sin(a)) * ry)
    for s, n in ((-1, "Leg.L"), (1, "Leg.R")):
        w = {n: 1.0}
        x = s * 0.200
        b.box("dark", (0.186, 0.256, 0.036), (x, 0, 0.396), w, bevel=0.008)
        rings = []
        for i in range(8):
            z = 0.372 - i * 0.026
            rings += [((x, 0, z), 0.076, 0.108, w), ((x, 0, z - 0.013), 0.064, 0.096, w)]
        b.tube("rubber", rings, 24, square)
        b.box("dark", (0.172, 0.236, 0.050), (x, 0, 0.152), w, (0, 0, 0), 0.010)
        b.box("steel", (0.180, 0.244, 0.012), (x, 0, 0.172), w, bevel=0.003)
        for y in (-0.128, 0.128):
            for dx in (-0.045, 0.045):
                b.cyl("steel", 0.0085, 0.230, (x + dx, y, 0.275), w, segs=10)
                b.cyl("dark", 0.0135, 0.110, (x + dx, y, 0.335), w, segs=10)
        b.cyl("steel", 0.022, 0.196, (x, 0, 0.140), w, (0, 90, 0), 16)
        b.box("dark", (0.170, 0.280, 0.050), (x, 0.014, 0.110), w, (0, 0, 0), 0.012, 0.90, 2)
        b.box("dark", (0.216, 0.350, 0.056), (x, 0.040, 0.062), w, (0, 0, 0), 0.014, 0.93, 2)
        b.box("rubber", (0.222, 0.362, 0.034), (x, 0.040, 0.0175), w, bevel=0.006)
        b.box("steel", (0.190, 0.050, 0.030), (x, 0.196, 0.062), w, (-14, 0, 0), 0.006)
        for dx in (-0.070, 0, 0.070):
            b.box("gap", (0.012, 0.050, 0.006), (x + dx, 0.180, 0.090), w, bevel=0.001)
            b.cyl("steel", 0.0070, 0.008, (x + dx, -0.085, 0.092), w, segs=6)
        for e in (-1, 1):
            b.box("amber", (0.006, 0.120, 0.020), (x + e * 0.107, 0.040, 0.064), w, bevel=0.001)
    idle = [(f, {"Body": ((p, r, y), (0, 0, z))}) for f, p, r, y, z in ((0, 0, 0, 0, 0), (24, 0.8, 0.8, 1.5, -0.008), (48, 0, 0, 0, 0), (72, -0.6, -0.8, -1.5, -0.008), (96, 0, 0, 0, 0))]
    walk = []
    for i in range(9):
        t = math.sin(i / 8 * math.tau)
        c = math.cos(i / 8 * math.tau)
        walk.append((i * 4, {"Leg.R": ((t * 11, 0, 0), (0, 0, max(0.0, c) * 0.045)), "Leg.L": ((-t * 11, 0, 0), (0, 0, max(0.0, -c) * 0.045)), "Body": ((1.5, -c * 3.5, -t * 3.0), (0, 0, 0.010 * abs(c)))}))
    ship(arm, b, "DroidGonkV2", "droid_gonk", idle, walk)


BUILD = {"astromech": build_astromech, "gonk": build_gonk}

if __name__ == "__main__":
    paint()
    for name in [a for a in sys.argv[1:] if a in BUILD] or BUILD:
        ahl.clear_scene()
        BUILD[name]()
    print("DROIDS_OK")
