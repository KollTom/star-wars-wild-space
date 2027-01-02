# What is behind the doors of Virelia: the temple of Sylvan Spire, and five timber houses.
from places_inside import *


# ---------------------------------------------------------------- temple, outside shell
def shell(w, d, y, h, inner, above, arch):
    """Hollow storey of the spire: outer faces as before, solid walls, a roof ring, a foot that leaves the door open."""
    hw, hd, (ix, iz), t = w / 2, d / 2, inner, 0.10
    lean = lambda v: t * (v - y) / h  # noqa: E731
    hole = [arch_pts(arch[0], arch[1], 0, arch[2])] if arch else []
    for s in (-1, 1):
        plate("flag", [(-hw, y), (hw, y), (hw - t, y + h), (-hw + t, y + h)], hole if s > 0 else [], lambda u, v, s=s: (u, v, s * (hd - lean(v))), (0, 0, s), 2.2, GREY, True)
        plate("flag", [(-hd, y), (hd, y), (hd - t, y + h), (-hd + t, y + h)], [], lambda u, v, s=s: (s * (hw - lean(v)), v, u), (s, 0, 0), 2.2, GREY)
        box_col(*((-hw, y, -hd, -ix, y + h, hd) if s < 0 else (ix, y, -hd, hw, y + h, hd)))
    box_col(-hw, y, -hd, hw, y + h, -iz)
    a = (arch[0] / 2, arch[2], arch[2] + arch[1]) if arch else (0, y + h, y + h)
    for x0, x1 in ((-hw, -a[0]), (a[0], hw)):
        box_col(x0, y, iz, x1, y + h, hd)
    if arch:
        box_col(-a[0], a[2], iz, a[0], y + h, hd)
        box_col(-a[0], y, iz, a[0], a[1] - 0.01, hd + 0.3)
        reveal(hole[0][1:] + hole[0][:1], lambda u, v: (u, v, hd - lean(v)), lambda u, v: (u, v, iz), GREY)
    mid = [rect(-above[0] - 0.5, -above[1] - 0.5, above[0] + 0.5, above[1] + 0.5)] if above else []
    plate("flag", rect(-hw + t, -hd + t, hw - t, hd - t), mid, lambda u, v: (u, y + h, v), (0, 1, 0), 2.2, GREY)
    ring_col(-hw, -hd, hw, hd, y + h - 0.2, y + h, (-above[0] - 0.5, -above[1] - 0.5, above[0] + 0.5, above[1] + 0.5) if above else None)
    # foot of the walls
    W, D, c = w / 2 + 0.45, d / 2 + 0.45, y + 0.35
    gap = a[0] + 0.15 if arch and arch[2] < y + 0.8 else 0
    for x0, x1, z0, z1 in ((-W, W, -D, -hd + 0.4), (-W, -hw + 0.4, -D, D), (hw - 0.4, W, -D, D), (-W, -gap, hd - 0.4, D), (gap, W, hd - 0.4, D)):
        block("stone", ((x0 + x1) / 2, c, (z0 + z1) / 2), (x1 - x0, 1.0, z1 - z0), None, 0.14, GREY_D, 0.0)


# ---------------------------------------------------------------- temple, rooms. 0 = terrace, storeys at 0.6, 12.1 and 22.7
HALL, GALLERY, ARCHIVE, UPPER, GUEST = 0.6, 6.2, 12.1, 17.0, 22.7


def room_walls(ix, iz, y0, y1, front=None, col_step=1.6, tint=GREY, mat="flag"):
    """Inner faces of a room; front: outline of an opening in the +z wall."""
    for s in (-1, 1):
        plate(mat, rect(-ix, y0, ix, y1), [front] if front and s > 0 else [], lambda u, v, s=s: (u, v, s * iz), (0, 0, -s), col_step, tint, bool(front) and s > 0)
        plate(mat, rect(-iz, y0, iz, y1), [], lambda u, v, s=s: (s * ix, v, u), (-s, 0, 0), col_step, tint)


def dado(a, b, y, out, h=1.0, thick=0.14):
    """Row of big stones along the foot of a wall with a moulding on top. out: where the room is (x, z)."""
    L = math.dist(a, b)
    d = Vector((b[0] - a[0], 0, b[1] - a[1])) / L
    o = Vector((out[0], 0, out[1]))
    n = max(1, round(L / 1.35))
    for i in range(n):
        p = Vector((a[0], y + h / 2, a[1])) + d * (L * (i + 0.5) / n) + o * thick / 2
        block("stone", p, (L / n - 0.04, h, thick), [d, UP, d.cross(UP)], 0.03, moss_jit(GREY_D, 0.07, 0.05))
    block("stone", Vector((a[0], y + h + 0.06, a[1])) + d * L / 2 + o * (thick / 2 + 0.03), (L, 0.13, thick + 0.10), [d, UP, d.cross(UP)], 0.03, jit(PALE_G, 0.04))


def edge(a, b, y, thick=0.5, tint=PALE_G):
    """Stone rim of a gallery."""
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    n = max(1, round(L / 1.5))
    for i in range(n):
        block("stone", Vector((a[0], y - thick / 2 - 0.02, a[1])) + d * (L * (i + 0.5) / n), (L / n - 0.03, thick + 0.08, 0.34), [d, UP, out], 0.05, moss_jit(tint, 0.05, 0.08))


def rib(z, hx, spring, apex, top, side, ix, thick=0.55):
    """Pointed arch across the hall with the wall above it; over the galleries it leaves an opening up to side."""
    curve = [(hx * q, spring + (apex - spring) * math.sin(0.40 * math.pi * (1 - abs(q))) / math.sin(0.40 * math.pi)) for q in np.linspace(-1, 1, 15)]
    out = [(-ix, top), (-ix, side), (-hx - 0.7, side), (-hx - 0.7, spring), *curve, (hx + 0.7, spring), (hx + 0.7, side), (ix, side), (ix, top)]
    for s in (-1, 1):
        plate("flag", out, [], lambda u, v, s=s: (u, v, z + s * thick / 2), (0, 0, s), 1.3, GREY)
        for a, b in zip(curve, curve[1:]):
            m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            dd = np.array([b[0] - a[0], b[1] - a[1], 0]) / math.dist(a, b)
            block("stone", (m[0], m[1] + 0.13, z + s * (thick / 2 + 0.03)), (math.dist(a, b) + 0.03, 0.34, 0.16), [dd, (-dd[1], dd[0], 0), (0, 0, 1)], 0.03, jit(PALE_G, 0.05))
    under = [(-ix, side), (-hx - 0.7, side), (-hx - 0.7, spring), *curve, (hx + 0.7, spring), (hx + 0.7, side), (ix, side)]
    for a, b in zip(under, under[1:]):
        v = [(a[0], a[1], z - thick / 2), (b[0], b[1], z - thick / 2), (b[0], b[1], z + thick / 2), (a[0], a[1], z + thick / 2)]
        k = bk("stone")
        k.sheets.add(len(k.f))
        k.add(v, [(0, 1, 2, 3)], jit(GREY, 0.05))


def ramp_sides(a, b, width, rails=(-1, 1)):
    """Balustrades of a flight; rails: -1 left and 1 right when looking up it."""
    d, out = seg_axes((a[0], a[2]), (b[0], b[2]))
    for s in rails:
        o = out * s * (width / 2 + 0.02)
        balus(Vector(a) + o + UP * 0.05, Vector(b) + o + UP * 0.05)


def flight(a, b, width, rails=(-1, 1), solid=None, tint=GREY):
    steps((a[0], a[2]), (b[0], b[2]), a[1], b[1], width, False, tint)
    d, _ = seg_axes((a[0], a[2]), (b[0], b[2]))
    block(None, (a[0], a[1], a[2] + d[2] * 0.17), (width, 0.2, 0.34), col=True)  # or the nose of the first step counts as a gap (bake_solid_parts.gd)
    ramp_sides(a, b, width, rails)
    if solid is not None:
        under_stair(a, b, width, solid, tint)


def temple():
    with group(kit.GROUP[1] + "_in_temple1"):
        hall()
    with group(kit.GROUP[1] + "_in_temple2"):
        archive()
    with group(kit.GROUP[1] + "_in_temple3"):
        guest_room()
    steps((0, 11.2), (0, 9.4), 0, HALL, 3.3, False)
    for s in (-1, 1):  # two stone lanterns with fire beside the door
        block("stone", (s * 2.3, 0.5, 10.3), (0.8, 1.1, 0.8), None, 0.08, moss_jit(GREY_D), 0.02, True)
        lathe("stone", (s * 2.3, 1.05, 10.3), [(0.3, 0), (0.22, 0.12), (0.45, 0.35), (0.48, 0.45), (0.3, 0.42)], 10, jit(PALE_G))
        lathe("glow", (s * 2.3, 1.42, 10.3), [(0.20, 0), (0.24, 0.16), (0.10, 0.42), (0.01, 0.62)], 7)
    veil("temple1", 2.565, 5.52, (0, HALL, 8.3), "veil")
    veil("temple3", 3.24, 6.24, (0, GUEST + 0.13, 3.85), "gloom")
    shade("temple", [(10.9, 8.4, -0.3, 11.2, (0, 1.3, 6.1)), (7.4, 5.65, 11.2, 21.2, None), (4.7, 3.7, 21.2, 30.8, (0, 1.6, 29.0))])


def veil(room, w, h, pos, mat):
    """Sheet in a doorway that hides the room from afar and clears when somebody comes near (virelia_veil.gdshader)."""
    with group(kit.GROUP[1] + "_door_" + room):
        plate(mat, arch_pts(w, h), [], lambda u, v: (pos[0] + u, pos[1] + v, pos[2]), (0, 0, 1), 0.8)


def shade(name, boxes):
    """Keeps the sun out of the rooms: boxes inside the walls that only cast a shadow. (half x, half z, y0, y1, door: middle, half width, top)"""
    with group(kit.GROUP[1] + "_shade_" + name):
        for hx, hz, y0, y1, door_ in boxes:
            hole = [rect(door_[0] - door_[1], y0 + 0.05, door_[0] + door_[1], door_[2])] if door_ else []
            for s in (-1, 1):
                plate("dark", rect(-hx, y0, hx, y1), hole if s > 0 else [], lambda u, v, s=s, hz=hz: (u, v, s * hz), (0, 0, s), 9)
                plate("dark", rect(-hz, y0, hz, y1), [], lambda u, v, s=s, hx=hx: (s * hx, v, u), (s, 0, 0), 9)
            plate("dark", rect(-hx, -hz, hx, hz), [], lambda u, v, y1=y1: (u, y1, v), (0, 1, 0), 9)


def hall():
    """Hall of lanterns: the great crystal in its basin, the nine and the empty tenth place, one lantern for each of the
    sixty, and the corner where the people of the Meridian Star live."""
    ix, iz, top = 10.2, 7.7, 10.9
    door_ = arch_pts(2.565, 5.52, 0, HALL)
    room_walls(ix, iz, HALL, top, door_)
    slab("flag", -ix, -iz, ix, iz, HALL, 0.5, [], (0.94, 0.95, 0.86), 1.2)
    slab("flag", -1.2825, iz, 1.2825, 9.3, HALL, 0.5, [], (0.94, 0.95, 0.86), 0.9)
    hole = (-4.5, -5.05, 1.4, -2.75)  # stair to the archive
    plate("flag", rect(-ix, -iz, ix, iz), [rect(*hole)], lambda u, v: (u, top, v), (0, -1, 0), 1.6, GREY_D, True)
    reveal(rect(*hole), lambda u, v: (u, ARCHIVE, v), lambda u, v: (u, top, v), GREY, True, True)
    pointed(0, HALL, iz - 0.02, 180, 2.565, 5.52, sill=False)
    take_back("dark")
    # paving: rings round the basin, a carpet from the door
    cz = 0.4
    for r0, r1, n, t in ((2.75, 3.25, 26, PALE_G), (3.28, 3.48, 40, DARK_S)):
        for i in range(n):
            a = math.tau * (i + 0.5) / n
            block("stone", (math.cos(a) * (r0 + r1) / 2, HALL - 0.02, cz + math.sin(a) * (r0 + r1) / 2), (r1 - r0 - 0.03, 0.08, math.tau * (r0 + r1) / 2 / n - 0.03), yaw_axes(-math.degrees(a)), 0.0, jit(t, 0.06))
    rug(0, HALL, 5.85, 0, 2.0, 4.4)
    # basin
    for i in range(14):
        a = math.tau * (i + 0.5) / 14
        block("stone", (math.cos(a) * 2.25, HALL + 0.28, cz + math.sin(a) * 2.25), (0.56, 0.58, math.tau * 2.25 / 14 - 0.02), yaw_axes(-math.degrees(a)), 0.07, moss_jit(PALE_G, 0.06, 0.15), 0.01)
        if i % 2:
            rune(math.cos(a) * 2.54, HALL + 0.28, cz + math.sin(a) * 2.54, 90 - math.degrees(a), 0.15, i, tint=GREY_D)
    lathe(None, (0, HALL, cz), [(2.55, 0), (2.55, 0.58)], 14, col=True)
    n = 24
    ring = [(math.cos(math.tau * i / n) * r, HALL + 0.42, cz + math.sin(math.tau * i / n) * r) for r in (0.9, 2.1) for i in range(n)]
    bk("pool").add(ring, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], (0.02, 0.5, 0.5))
    crystals(0, cz, 1.55, HALL + 0.35, 9, 0.35, False)
    lathe(None, (0, HALL + 0.5, cz), [(1.35, 0), (0.9, 1.6), (0.5, 3.4)], 10, col=True)  # nobody gets in between the crystals
    for i in range(7):
        a = i * 0.9 + 0.3
        block("stone", (math.cos(a) * 0.85, HALL + 0.42, cz + math.sin(a) * 0.85), (0.5, 0.4, 0.45), yaw_axes(i * 50), 0.12, moss_jit(GREY_D, 0.08, 0.5), 0.05)
    lamp_at(0, HALL + 3.4, cz + 1.2, "teal")
    # first flight along the west wall, second one across the back
    a, b = (-9.05, HALL, 6.0), (-9.05, GALLERY, -2.8)
    flight(a, b, 2.3, (1,), HALL)
    a2, b2 = (-7.2, GALLERY, -3.9), (1.4, ARCHIVE, -3.9)
    steps((a2[0], a2[2]), (b2[0], b2[2]), a2[1], b2[1], 2.2, False)
    for s in (-1, 1):  # its rails end at the ceiling
        k = 0.60
        m = tuple(a2[i] + (b2[i] - a2[i]) * k for i in range(3))
        o = Vector((0, 0.05, s * 1.05))
        balus(Vector(a2) + o, Vector(m) + o)
    for x in (-3.4, 0.9):  # pillars that carry it
        yy = GALLERY + (x - a2[0]) / 8.6 * 5.9 - 1.42
        column(x, HALL, yy, -3.9, 0.40)
    # galleries
    for q in ((-ix, -iz, -7.2, -2.8), (-7.2, -iz, ix, -5.1), (7.4, -5.1, ix, iz)):
        slab("flag", *q, GALLERY, 0.5, [], (0.90, 0.90, 0.80), 1.4, ("wood", OAK_D))
    edge((-7.1, -5.1), (7.4, -5.1), GALLERY)
    edge((7.4, -5.1), (7.4, iz), GALLERY)
    edge((-ix + 2.3, -2.8), (-7.1, -2.8), GALLERY)
    balus((-7.75, GALLERY, -2.72), (-7.25, GALLERY, -2.72), ends=False)
    balus((-6.9, GALLERY, -5.18), (7.3, GALLERY, -5.18))
    for z0, z1 in ((-4.85, 0.15), (1.05, 4.35), (5.25, 7.5)):
        balus((7.45, GALLERY, z0), (7.45, GALLERY, z1))
    for x in (-5.0, 3.6):
        column(x, HALL, GALLERY - 0.5, -5.35, 0.34)
    column(7.3, HALL, GALLERY - 0.5, -5.2, 0.40)
    for z in (0.6, 4.8):
        column(7.35, HALL, GALLERY - 0.5, z, 0.42)
        column(-7.45, HALL, 7.3, z, 0.42)
        block("stone", (7.42, (GALLERY + 7.3) / 2, z), (0.72, 7.3 - GALLERY, 0.72), None, 0.06, jit(PALE_G, 0.05), 0, True)
        rib(z, 7.05, 7.3, 10.55, top, 9.6, ix)
    for x in np.arange(-9.2, 10, 1.3):  # beams under the back gallery
        beam("wood", (x, GALLERY - 0.62, -iz), (x, GALLERY - 0.62, -5.1 if x > -7 else -2.9), 0.2, 0.24, OAK_D, 0.02)
    for z in np.arange(-4.2, 7.6, 1.3):
        beam("wood", (7.5, GALLERY - 0.62, z), (ix, GALLERY - 0.62, z), 0.2, 0.24, OAK_D, 0.02)
    for s, z0, z1 in ((1, -iz, iz),):
        dado((ix, z0), (ix, z1), HALL, (-1, 0))
    dado((-7.8, iz), (-1.75, iz), HALL, (0, -1))
    dado((1.75, iz), (ix, iz), HALL, (0, -1))
    for x in (-4.6, 4.6):  # windows beside the door
        glass(x, 2.35, iz - 0.02, 180, 1.75, 4.3)
    for z in (-2.3, 2.7):
        glass(ix - 0.02, 7.15, z, -90, 1.5, 3.0)
    for s in (-1, 1):
        with at((0, 0, iz - 0.1), 180):
            key_frieze(s * 1.9, s * 9.6, 7.4, 0.62, 0.04, 0.10)
    with at((0, 0, iz), 180):
        block("stone", (0, 8.35, 0.1), (20, 0.24, 0.34), None, 0.05, PALE_G)
        block("stone", (0, 7.2, 0.1), (20, 0.18, 0.26), None, 0.04, PALE_G)
        curl(0, 9.6, 0.62, 0.05, 0.16)
    for z, m in ((2.7, "cloth_teal"), (-1.2, "cloth_plum"), (-5.3, "cloth_teal")):  # hangings over the stair
        banner(-ix + 0.12, 10.3, z, 90, 2.6, 1.7, m)
    # the nine, and the place that stays empty
    for i in range(10):
        x = -9.0 + i * 2.0
        niche(x, HALL, -iz, 1.25, 3.6)
        if i < 9:
            teacher(x, HALL, -iz + 0.72, 0, i)
        else:
            block("stone", (x, HALL + 0.22, -iz + 0.72), (1.05, 0.46, 0.95), None, 0.06, moss_jit(GREY_D, 0.05, 0.1), 0, True)
            small_lantern(x, HALL + 0.45, -iz + 0.75, False, 1.5)
            for k in range(9):  # what people leave there
                p = (x + rng.uniform(-.42, .42), HALL + 0.46, -iz + 0.72 + rng.uniform(-.3, .4))
                if k % 3 == 0:
                    candle(*p, rng.uniform(0.08, 0.16))
                elif k % 3 == 1:
                    gem(Vector(p), Vector(p) + Vector((0.03, 0.14, 0.02)), 0.035)
                else:
                    lathe("clay", p, [(0.02, 0), (0.06, 0.03), (0.05, 0.06), (0.01, 0.05)], 6, rng.choice(((0.86, 0.70, 0.66), (0.90, 0.86, 0.70), (0.66, 0.60, 0.84))))
    # sixty lanterns on the flank of the stair: forty burn
    with at((-7.9, 0, 0), 90):  # here x runs along -z, the room is +z
        spots = []
        for r in range(8):
            yy = 1.35 + r * 0.56
            x0 = -6.0 + (yy + 0.75 - HALL) / 5.6 * 8.8
            q = [x for x in np.arange(2.55, x0, -0.36) if min(abs(x + 0.6), abs(x + 4.8)) > 0.58]
            if q:
                block("stone", ((q[0] + q[-1]) / 2, yy - 0.05, 0.14), (q[0] - q[-1] + 0.4, 0.09, 0.28), None, 0.02, jit(PALE_G, 0.05))
                spots += [(x, yy) for x in q]
        spots = spots[:60]
        dark = set(rng.sample(range(len(spots)), 20))
        for i, (x, yy) in enumerate(spots):
            small_lantern(x, yy, 0.15, i not in dark, 1.3)
        print("LANTERNS of the sixty", len(spots))
    block("wood", (-7.0, HALL + 0.55, 2.7), (0.42, 1.1, 0.42), None, 0.03, OAK_D, 0, True)  # book with the names
    block("wood", (-6.95, HALL + 1.16, 2.7), (0.62, 0.05, 0.72), [(0.94, -0.34, 0), (0.34, 0.94, 0), (0, 0, 1)], 0.01, OAK)
    for s in (-1, 1):
        block("clay", (-6.94, HALL + 1.21, 2.7 + s * 0.155), (0.42, 0.05, 0.30), [(0.94, -0.34, 0), (0.34, 0.94, 0), (0, 0, 1)], 0.01, CREAM)
    spot(-6.1, HALL, 2.7, -90, "Book of names")
    # children's corner: cushions round a low table
    rug(-4.6, HALL, 4.6, 12, 3.2, 2.8, "cloth_rust", "cloth_ochre")
    lathe("wood", (-4.6, HALL, 4.6), [(0.30, 0), (0.12, 0.08), (0.12, 0.28), (0.5, 0.32), (0.52, 0.38)], 14, jit(OAK))
    for i in range(6):
        a = math.tau * i / 6 + 0.3
        cushion_seat(-4.6 + math.cos(a) * 1.05, HALL + 0.02, 4.6 + math.sin(a) * 0.95, 0.30, rng.choice(((0.34, 0.50, 0.48), (0.62, 0.36, 0.26), (0.66, 0.54, 0.28))))
        if i % 2:
            gem(Vector((-4.6 + math.cos(a) * 0.3, HALL + 0.38, 4.6 + math.sin(a) * 0.3)), Vector((-4.6 + math.cos(a) * 0.3, HALL + 0.52, 4.6 + math.sin(a) * 0.3)), 0.04)
        if i in (0, 2, 4):
            spot(-4.6 + math.cos(a) * 1.05, HALL, 4.6 + math.sin(a) * 0.95, -90 - math.degrees(a), "Cushion at the children's table", "sit")
    survivors()
    for x, z in ((-3.6, 2.4), (3.9, 2.4), (4.2, -2.6)):
        hang(x, 5.2, z, top, 1.9)
    lamp_at(4.0, 4.0, 1.6, "warm")
    lamp_at(-5.6, 3.4, 2.4, "warm")
    lamp_at(0.5, 3.0, -5.9, "soft")
    hang(8.9, 8.6, -5.6, top, 1.4, "warm")
    spot(0, HALL, 3.6, 180, "Before the crystal")
    spot(-2.6, HALL, -3.0 - 2.6, 180, "Before the nine")
    spot(8.2, HALL, -5.6, 180, "At the empty tenth place")
    spot(8.9, GALLERY, 6.4, 180, "Gallery")
    spot(0, 0, 12.6, 0, "Temple door", "door")
    chest(9.5, GALLERY, 7.1, -90)  # upstairs, for pilgrims
    spot(9.5, GALLERY, 6.9, -90, "Pilgrims' chest", "use")
    stool(9.6, GALLERY, 2.6)
    stool(9.6, GALLERY, -2.3)
    shelf(9.99, GALLERY, 0.2, -90, 2.0, 2.4, 5)


def survivors():
    """Kitchen and bunks of the people from the Meridian Star, under the east gallery."""
    hearth(10.18, HALL, 5.3, -90, 2.3, True, 4.9)
    wall_shelf(10.06, HALL + 1.75, 3.2, -90, 1.5)
    wall_shelf(10.06, HALL + 2.3, 3.2, -90, 1.5)
    block("wood", (9.75, HALL + 0.45, 3.2), (0.7, 0.9, 1.7), None, 0.03, jit(OAK_D, 0.06), 0, True)
    block("wood", (9.72, HALL + 0.93, 3.2), (0.82, 0.07, 1.8), None, 0.02, jit(OAK, 0.06))
    goods(-0.5, 0.35, HALL + 1.03, 0.0, yaw_axes(-90), np.array([9.7, 0, 3.3]), [(0.62, 0.40, 0.22), (0.48, 0.52, 0.28)], 0.06)
    barrel(9.75, HALL, 7.2, 0.85)
    barrel(9.0, HALL, 7.25, 0.7)
    herbs((9.9, HALL + 3.3, 2.3), (9.9, HALL + 3.3, 4.0))
    long_table(4.75, HALL, 4.9, 90, 3.2)
    for s in (-1, 1):
        for q in (-1.1, 0, 1.1):
            if (s, q) != (1, 0):
                setting(4.75 + s * 0.27, HALL + 0.805, 4.9 + q)
            spot(4.75 + s * 0.855, HALL, 4.9 + q, -90 * s, "Bench of the survivors' table", "sit")
    candle(4.75, HALL + 0.805, 4.45, 0.2)
    candle(4.72, HALL + 0.805, 5.5, 0.12)
    spot(8.4, HALL, 5.3, 90, "Temple kitchen", "work")
    for z in (-3.6, -1.1):
        sleeper(9.62, HALL, z, 0, (0.40, 0.50, 0.46), True)
    for z, t in ((-4.9, 0.55), (0.35, 0.6)):
        crate(9.7, HALL, z, t, rng.uniform(-8, 8))
    small_lantern(9.7, HALL + 0.6, 0.35, True, 1.2)
    rack(10.1, HALL + 1.9, 1.35, -90, 1.6)
    spot(8.6, HALL, -2.3, 90, "Bunks of the survivors", "lie")
    # bags that came off the ship
    for x, z, r in ((9.1, 0.1, 0.24), (9.15, 0.62, 0.19)):
        lathe("clay", (x, HALL, z), [(r * 0.9, 0), (r * 1.1, r * 0.6), (r * 0.8, r * 1.4), (r * 0.25, r * 1.7), (r * 0.35, r * 1.95)], 9, jit((0.50, 0.42, 0.32), 0.15), wobble=0.08)


def archive():
    """Everybody who ever came down to Virelia stands in the books of this room."""
    ix, iz, top = 6.8, 5.05, 21.3
    hole = (-4.5, -iz, 1.4, -2.75)
    room_walls(ix, iz, ARCHIVE, top)
    slab("wood", -ix, -iz, ix, iz, ARCHIVE, 0.1, [hole], OAK, 0.9)
    ring_col(-ix, -iz, ix, iz, ARCHIVE - 0.8, ARCHIVE, hole)
    up = (-2.9, -3.05, 2.8, -0.9)  # stair to the guest room
    plate("flag", rect(-ix, -iz, ix, iz), [rect(*up)], lambda u, v: (u, top, v), (0, -1, 0), 1.6, GREY_D, True)
    reveal(rect(*up), lambda u, v: (u, GUEST, v), lambda u, v: (u, top, v), GREY, True, True)
    balus((-4.62, ARCHIVE, -2.66), (1.3, ARCHIVE, -2.66))
    balus((-4.62, ARCHIVE, -iz + 0.1), (-4.62, ARCHIVE, -2.66), ends=False)
    # two flights with a walk of books between them
    flight((5.8, ARCHIVE, 3.6), (5.8, UPPER, -2.85), 2.0, (-1,), ARCHIVE)
    for q in ((4.75, -iz, ix, -2.85), (-4.8, -iz, 4.75, -3.05), (-ix, -iz, -4.8, -0.9)):
        slab("wood", *q, UPPER, 0.4, [], OAK, 0.9, ("wood", OAK_D))
    edge((4.75, -3.05), (-4.8, -3.05), UPPER, 0.4)
    edge((-4.8, -0.9), (-ix, -0.9), UPPER, 0.4)
    c, d = (-4.8, UPPER, -1.97), (2.8, GUEST, -1.97)
    steps((c[0], c[2]), (d[0], d[2]), c[1], d[1], 1.9, False)
    for s in (-1, 1):
        o = Vector((0, 0.05, s * 0.92))
        balus(Vector(c) + o, Vector(c).lerp(Vector(d), 0.60) + o)
    balus((-4.3, UPPER, -3.0), (4.72, UPPER, -3.0))
    balus((4.72, UPPER, -3.0), (4.72, UPPER, -2.85), ends=False)
    balus((-ix + 0.1, UPPER, -0.95), (-4.85, UPPER, -0.95))
    for x, z, y1 in ((4.75, -3.05, UPPER - 0.4), (-4.9, -1.0, UPPER - 0.4), (1.9, -1.97, UPPER + (1.9 + 4.8) / 7.6 * 5.7 - 1.42)):
        column(x, ARCHIVE, y1, z, 0.30)
    for x in np.arange(-6, 6.6, 1.2):
        beam("wood", (x, UPPER - 0.5, -iz), (x, UPPER - 0.5, -3.0 if x > -4.8 else -0.9), 0.16, 0.2, OAK_D, 0.02)
    # roof beams
    for z in (1.0, 3.6):
        beam("wood", (-ix, top - 0.25, z), (ix, top - 0.25, z), 0.34, 0.42, OAK_D, 0.04)
        for s in (-1, 1):
            beam("wood", (s * ix, top - 2.3, z), (s * (ix - 2.0), top - 0.4, z), 0.24, tint=OAK_D, bevel=0.03)
    for a, b, o in (((-ix, -0.8), (-ix, iz), (1, 0)), ((-ix, iz), (ix, iz), (0, -1)), ((1.5, -iz), (ix, -iz), (0, 1))):
        dado(a, b, ARCHIVE, o, 0.35)
    glass(0, 13.0, iz - 0.02, 180, 2.5, 5.6)
    for x in (-5.35, 5.35):
        glass(x, 14.0 if x < 0 else 17.0, iz - 0.02, 180, 1.2, 3.0)
    glass(-ix + 0.02, 17.4, 2.2, 90, 1.5, 3.0)
    # books from floor to gallery
    for x in (-3.35, 2.45):
        shelf(x, ARCHIVE, iz - 0.02, 180, 1.7, 3.9, 8)
    for z in (0.5, 2.25, 4.0):
        shelf(-ix + 0.02, ARCHIVE, z, 90, 1.7, 3.9, 8)
    for x in (-3.9, -1.9, 0.1, 2.1, 4.1):
        shelf(x, UPPER, -iz + 0.02, 0, 1.8, 2.9, 6, 0.38)
    with at((-ix + 0.5, ARCHIVE, 1.38), 90):  # ladder on the west shelves
        for s in (-1, 1):
            beam("wood", (s * 0.24, 0, 0.75), (s * 0.24, 4.0, 0.06), 0.07, tint=OAK, bevel=0.01)
        for i in range(11):
            t = (i + 0.7) / 12
            beam("wood", (-0.24, 4.0 * t, 0.75 - 0.69 * t), (0.24, 4.0 * t, 0.75 - 0.69 * t), 0.045, tint=OAK_D, bevel=0)
        block(None, (0, 2.0, 0.42), (0.6, 4.0, 0.72), col=True)
    # reading table with open books, lamps and a ball of brass rings
    rug(-0.6, ARCHIVE, 1.9, 0, 4.6, 3.2, "cloth_plum", "cloth_ochre")
    long_table(-0.6, ARCHIVE, 1.9, 0, 3.0, 1.15, False)
    for x in (-1.6, 0.35):
        for s in (-1, 1):
            block("clay", (x + s * 0.135, ARCHIVE + 0.835, 2.1), (0.26, 0.045, 0.36), yaw_axes(4), 0.01, CREAM)
            stool(x, ARCHIVE, 1.9 + s * 0.95)
            spot(x, ARCHIVE, 1.9 + s * 0.95, 180 if s > 0 else 0, "Stool at the reading table", "sit")
        block("clay", (x, ARCHIVE + 0.815, 2.1), (0.58, 0.02, 0.42), yaw_axes(4), 0, (0.42, 0.16, 0.13))
    for i in range(4):
        block("clay", (-0.9 + rng.uniform(-.02, .02), ARCHIVE + 0.84 + i * 0.065, 1.55), (0.34, 0.06, 0.26), yaw_axes(rng.uniform(-14, 14)), 0.005, jit(rng.choice(BOOKS), 0.15))
    small_lantern(-0.6, ARCHIVE + 0.805, 2.25, True, 1.5)
    p = Vector((-0.1, ARCHIVE + 1.42, 1.62))
    lathe("copper", (p.x, ARCHIVE + 0.805, p.z), [(0.16, 0), (0.05, 0.05), (0.03, 0.2), (0.05, 0.24)], 10, BRASS)
    for r, tilt in ((0.36, 0), (0.31, 62), (0.26, 118)):
        t = math.radians(tilt)
        u, v = Vector((math.cos(t), math.sin(t) * 0.8, math.sin(t) * 0.6)).normalized(), Vector((0, 0.35, -0.94)).normalized()
        for i in range(18):
            a, b = (p + (u * math.cos(math.tau * k / 18) + v * math.sin(math.tau * k / 18)) * r for k in (i, i + 1))
            beam("copper", a, b, 0.022, tint=BRASS, bevel=0)
    gem(p - UP * 0.10, p + UP * 0.12, 0.06)
    # the book of arrivals on its stand
    with at((3.1, ARCHIVE, 1.0), -60):
        block("stone", (0, 0.5, 0), (0.5, 1.0, 0.5), None, 0.06, jit(PALE_G), 0, True)
        block("wood", (0, 1.08, 0.02), (1.0, 0.06, 0.66), [(1, 0, 0), (0, 0.91, 0.41), (0, -0.41, 0.91)], 0.02, OAK_D)
        for s in (-1, 1):
            block("clay", (s * 0.22, 1.15, 0.03), (0.42, 0.09, 0.56), [(1, 0, 0), (0, 0.91, 0.41), (0, -0.41, 0.91)], 0.02, CREAM)
        candle(0.45, 1.16, -0.18, 0.16)
        spot(0, 0, 1.0, 180, "Book of arrivals", "work")
    hang(-0.6, 16.6, 1.9, top, 2.0, "warm")
    hang(-5.8, 15.6, -2.0 + 0.3, UPPER - 0.4, 1.2, "warm")
    hang(5.6, 20.2, -4.0, top, 1.3, "warm")
    hang(3.0, 15.4, -4.0, UPPER - 0.4, 1.2)
    hang(-5.8, 20.0, -2.6, top, 1.3, "warm")
    lamp_at(0, 15.6, 3.9, "day")
    spot(-5.4, ARCHIVE, 3.2, -90, "Shelves of the archive", "work")
    spot(0.1, UPPER, -3.9, 180, "Walk of books", "work")


def guest_room():
    """The tenth place once more: a made bed, a laid table and an unlit lantern for whoever is still on the way."""
    ix, iz, top = 4.1, 3.1, 30.3
    up = (-2.9, -3.05, 2.8, -0.9)
    sill = GUEST + 0.13
    arch = arch_pts(3.24, 6.24, 0, sill)
    room_walls(ix, iz, GUEST, top, arch, 1.2, LIME, "plaster")
    slab("wood", -ix, -iz, ix, iz, GUEST, 0.1, [up], OAK, 0.8)
    ring_col(-ix, -iz, ix, iz, GUEST - 0.8, GUEST, up)
    plate("wood", rect(-ix, -iz, ix, iz), [], lambda u, v: (u, top, v), (0, -1, 0), 1.4, OAK_D, True)
    for z in (-1.6, 0, 1.6):
        beam("wood", (-ix, top - 0.15, z), (ix, top - 0.15, z), 0.26, 0.34, OAK_D, 0.03)
    balus((-2.95, GUEST, -0.80), (2.7, GUEST, -0.80))
    balus((-2.98, GUEST, -iz + 0.1), (-2.98, GUEST, -0.80), ends=False)
    pointed(0, sill, iz - 0.02, 180, 3.24, 6.24, "dark", 0.34, False)
    take_back("dark")
    slab("flag", -1.62, iz - 0.15, 1.62, 4.55, sill, 0.3, [], PALE_G, 0.9)
    balus((-1.5, sill, 4.25), (1.5, sill, 4.25), ends=False)
    for s in (-1, 1):
        dado((s * ix, -iz), (s * ix, iz), GUEST, (-s, 0), 0.35)
    glass(-ix + 0.02, 24.6, 1.5, 90, 1.2, 2.9)
    glass(ix - 0.02, 24.6, 1.5, -90, 1.2, 2.9)
    sleeper(-3.45, GUEST, 1.75, 180, (0.30, 0.50, 0.50), False, False)
    spot(-2.5, GUEST, 1.6, -90, "Guest bed", "use")
    rug(-0.3, GUEST, 0.9, 0, 3.0, 2.6, "cloth_teal", "cloth_ochre")
    for s in (-1, 1):
        block("wood", (-3.55, GUEST + 0.28, 0.35), (0.5, 0.56, 0.5), None, 0.02, jit(OAK_D), 0, s > 0)
    small_lantern(-3.55, GUEST + 0.56, 0.35, True, 1.3)
    with at((3.3, GUEST, 1.55), 0):  # table for one
        lathe("wood", (0, 0, 0), [(0.28, 0), (0.07, 0.1), (0.07, 0.68), (0.45, 0.72), (0.47, 0.78)], 14, jit(OAK))
        block(None, (0, 0.39, 0), (0.8, 0.78, 0.8), col=True)
        setting(-0.08, 0.785, 0.05)
        lathe("clay", (0.22, 0.785, -0.22), [(0.05, 0), (0.07, 0.08), (0.035, 0.18), (0.05, 0.22)], 8, (0.28, 0.46, 0.43))
        for k in range(5):
            beam("clay", (0.22, 0.96, -0.22), (0.22 + math.cos(k * 1.3) * 0.12, 1.28 + 0.04 * (k % 2), -0.22 + math.sin(k * 1.3) * 0.12), 0.012, tint=(0.4, 0.5, 0.25), bevel=0)
            lathe("clay", (0.22 + math.cos(k * 1.3) * 0.12, 1.27 + 0.04 * (k % 2), -0.22 + math.sin(k * 1.3) * 0.12), [(0.01, 0), (0.045, 0.03), (0.03, 0.06)], 6, (0.88, 0.80, 0.90))
        stool(-0.75, 0, 0.05)
        spot(-0.75, 0, 0.05, 90, "The laid table", "sit")
    chest(3.55, GUEST, 2.65, -90 - 0, 0.9)
    spot(3.4, GUEST, 2.6, -90, "Gift for whoever arrives", "use")
    for i in range(13):  # lanterns under the roof, one of them dark
        a, r = i * 2.4, 0.55 + 0.19 * i
        x, z = math.cos(a) * min(r, 2.9), 0.9 + math.sin(a) * min(r, 1.7)
        hang(x, 27.2 + (i * 7 % 13) * 0.17, z, top, 0.9, None, i != 6)
    hang(0, sill + 5.0, 3.55, sill + 6.1, 1.5, None, False)
    lamp_at(0, 26.6, 0.9, "warm")
    lamp_at(-3.0, 24.0, 0.8, "warm")
    lamp_at(0, 25.4, 2.7, "day")
    spot(0, sill, 3.6, 0, "Balcony of the spire")


# ---------------------------------------------------------------- timber houses
GATE = (1.5, 2.45)  # width and height of an open house door
STEP = 0.10         # floor of a room above the foot of its house
WALL = 0.28


def house_shell(w, d, top, base, stone, out, gate, rise, name):
    """Hollow timber house: outer faces as gridbox() draws them, with an open door; walls, floor, roof and light shade inside.
    out: how far the stone foot stands out."""
    hw, hd = w / 2, d / 2
    dx, dw, dh = gate
    a, b = dx - dw / 2, dx + dw / 2
    tie = rise * (1 - (hd - WALL) / hd)
    with hollow(volumes(hw - WALL + 0.1, hd - WALL + 0.1, top, rise - tie, name)), stations.apart(710):
        for lo, hi, o, mat, step, tint in ((-base, stone, out, "stone", 1.5, GREY), (stone, top, 0.0, "plaster", 2.0, LIME)):
            if hi <= lo:
                continue
            W, D = hw + o, hd + o
            for s in (-1, 1):
                plate(mat, rect(-D, lo, D, hi), [], lambda u, v, s=s, W=W: (s * W, v, u), (s, 0, 0), step, tint)
            plate(mat, rect(-W, lo, W, hi), [], lambda u, v, D=D: (u, v, -D), (0, 0, -1), step, tint)
            y0, y1 = max(lo, 0), min(hi, dh)
            front = [(-W, lo), (W, lo), (W, hi), (-W, hi)]
            if mat == "stone":
                front = [(-W, lo), (W, lo), (W, hi), (b, hi), (b, y0), (a, y0), (a, hi), (-W, hi)]
            else:
                front = [(-W, lo), (a, lo), (a, y1), (b, y1), (b, lo), (W, lo), (W, hi), (-W, hi)]
            plate(mat, front, [], lambda u, v, D=D: (u, v, D), (0, 0, 1), step, tint)
            if mat == "stone":  # top of the foot
                for q in (rect(-W, -D, W, -hd), rect(-W, -hd, -hw, hd), rect(hw, -hd, W, hd), rect(-W, hd, a, D), rect(b, hd, W, D)):
                    plate(mat, q, [], lambda u, v, hi=hi: (u, hi, v), (0, 1, 0), step, tint)
        ix, iz = hw - WALL, hd - WALL
        reveal([(a, 0), (a, dh), (b, dh), (b, 0)], lambda u, v: (u, v, hd + out), lambda u, v: (u, v, iz), OAK_D, False, False, "wood")
        box_col(-hw - out, -base, -hd - out, -ix, top, hd + out)
        box_col(ix, -base, -hd - out, hw + out, top, hd + out)
        box_col(-hw, -base, -hd - out, hw, top, -iz)
        box_col(-hw, -base, iz, a, top, hd + out)
        box_col(b, -base, iz, hw, top, hd + out)
        box_col(a, dh, iz, b, top, hd + out)
        box_col(a, -base, iz, b, STEP, hd + out)
        for s in (-1, 1):  # gables
            v = [(s * q, yy, zz) for q in (hw, ix) for yy, zz in ((top, -hd), (top, hd), (top + rise, 0))]
            COL.add(v, [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], (1, 1, 1))
        with group(kit.GROUP[1] + "_in_" + name):
            plate("plaster", [(-ix, STEP), (a, STEP), (a, dh), (b, dh), (b, STEP), (ix, STEP), (ix, top), (-ix, top)], [], lambda u, v: (u, v, iz), (0, 0, -1), 1.0, LIME)
            plate("plaster", rect(-ix, STEP, ix, top), [], lambda u, v: (u, v, -iz), (0, 0, 1), 1.0, LIME)
            for s in (-1, 1):
                plate("plaster", [(-iz, STEP), (iz, STEP), (iz, top), (0, top + rise - tie), (-iz, top)], [], lambda u, v, s=s: (s * ix, v, u), (-s, 0, 0), 1.0, LIME)
                plate("wood", rect(-ix, 0, ix, iz), [], lambda u, v, s=s: (u, top + (rise - tie) * (1 - v / iz), s * v), (0, -1, 0), 1.2, OAK_D, False, 0.08)
                beam("wood", (-ix, top, s * (iz - 0.09)), (ix, top, s * (iz - 0.09)), 0.18, 0.22, OAK_D, 0.02)
                for x0, x1 in ((-ix, a - 0.1), (b + 0.1, ix)) if s > 0 else ((-ix, ix),):  # boards along the foot of the walls
                    block("wood", ((x0 + x1) / 2, STEP + 0.11, s * (iz - 0.03)), (x1 - x0, 0.22, 0.06), None, 0.01, jit(OAK_D, 0.06))
                block("wood", (s * (ix - 0.03), STEP + 0.11, 0), (0.06, 0.22, 2 * iz), None, 0.01, jit(OAK_D, 0.06))
            planks(-ix, -iz, ix, iz, STEP)
            block("wood", (dx, STEP - 0.04, hd - 0.05 + out / 2), (dw, 0.10, 0.5 + out), None, 0.01, jit(OAK, 0.06))
            n = max(3, round(2 * ix / 1.9))
            for i in range(n + 1):  # rafters and posts
                x = -ix + 0.09 + (2 * ix - 0.18) * i / n
                for s in (-1, 1):
                    beam("wood", (x, top - 0.02, s * (iz - 0.05)), (x, top + rise - tie - 0.12, 0), 0.15, 0.17, jit(OAK_D, 0.08), 0.02)
                    if not (s > 0 and a - 0.12 < x < b + 0.12):
                        beam("wood", (x, STEP, s * (iz - 0.06)), (x, top, s * (iz - 0.06)), 0.16, tint=jit(OAK_D, 0.1), bevel=0.01)
            beam("wood", (-ix, top + rise - tie - 0.14, 0), (ix, top + rise - tie - 0.14, 0), 0.2, 0.24, OAK_D, 0.02)
        shade(name, [(hw - 0.1, hd - 0.1, STEP - 0.3, top, (dx, dw / 2, dh))])
        with group(kit.GROUP[1] + "_in_" + name):
            HOUSES[name](ix, iz, top, rise - tie)


def volumes(x, z, top, rise, name):
    """Air of a house as convex pieces for hollow()."""
    def box(x0, z0, x1, z1, y):
        v = [(a, b, c) for a in (x0, x1) for b in (STEP + 0.02, y) for c in (z0, z1)]
        return v, kit.BOX_F
    if name == "ranger_lodge":
        return [box(-x, -z, 1.68, z, 5.45), box(1.66, -z, x, 1.12, 5.45)]
    lo, hi = STEP + 0.02, top - 0.02
    v = [(s * x, *q) for s in (-1, 1) for q in ((lo, -z), (lo, z), (hi, z), (hi + rise, 0), (hi, -z))]
    return [(v, [(0, 1, 2), (5, 6, 7), (0, 1, 5), (1, 2, 6), (2, 3, 7), (3, 4, 8), (4, 0, 9)])]


def planks(x0, z0, x1, z1, y, col=True, across=False):
    """Floor boards of a house."""
    L, W = (z1 - z0, x1 - x0) if across else (x1 - x0, z1 - z0)
    n = max(1, round(W / 0.30))
    for i in range(n):
        q, m = (i + 0.5) * W / n, max(2, math.ceil(L / 2.6))  # short ones: the shader bends the ground down with the distance
        cut = [0] + [(k + rng.uniform(-0.35, 0.35)) * L / m for k in range(1, m)] + [L]
        for a, b in zip(cut, cut[1:]):
            m = (a + b) / 2
            p = (x0 + q, y - 0.03, z0 + m) if across else (x0 + m, y - 0.03, z0 + q)
            block("wood", p, (b - a - 0.012, 0.06, W / n - 0.014), [(0, 0, 1), UP, (-1, 0, 0)] if across else None, 0, jit(OAK, 0.14))
    plate("dark", rect(x0, z0, x1, z1), [], lambda u, v: (u, y - 0.045, v), (0, 1, 0), 1.3)
    if col:
        box_col(x0, y - 0.3, z0, x1, y, z1)


def split_beam(P, L, y, gate):
    """Foot beam of the front wall, left open at the door."""
    take_back("wood")
    with stations.apart(711):
        for a, b in ((-L / 2 - 0.1, gate[0] - gate[1] / 2), (gate[0] + gate[1] / 2, L / 2 + 0.1)):
            beam("wood", P(a, y), P(b, y), 0.2, 0.2, OAK_D, 0)


def open_door(x, hd, out, gate, w, h, light, name):
    """In place of ip.door(): frame, lantern and a leaf that stands open into the room."""
    with group("tmp"):  # the closed door draws the same random numbers and sets the same lamp
        ip.door(x, 0, hd + 0.06, 0, w, h, light)
    for k in [k for k in B if k[0] == "tmp"]:
        del B[k]
    dx, dw, dh = gate
    with stations.apart(712):
        for s in (-1, 1):
            block("wood", (dx + s * (dw / 2 + 0.10), dh / 2 + 0.05, hd + 0.06 + out / 2), (0.22, dh + 0.1, 0.28 + out), None, 0.03, jit(OAK_D, 0.06))
        block("wood", (dx, dh + 0.12, hd + 0.08 + out / 2), (dw + 0.7, 0.26, 0.34 + out), None, 0.03, jit(OAK_D, 0.06))
        if light:
            beam("wood", (dx + dw / 2 + 0.45, 2.25, hd), (dx + dw / 2 + 0.45, 2.25, hd + 0.50), 0.07, tint=OAK_D, bevel=0.01)
            lantern((dx + dw / 2 + 0.45, 2.20, hd + 0.42), 1.0)
        with group(kit.GROUP[1] + "_in_" + name):
            iz = hd - WALL
            right = name in ("ranger_lodge", "mistwood_hut")
            with at((dx + (dw / 2 - 0.13 if right else 0.03 - dw / 2), STEP, iz - 0.02), 94 if right else 86):  # leaf: x runs into the room
                for i in range(5):
                    block("wood", ((i + 0.5) * dw / 5, dh / 2 - 0.05, 0.05), (dw / 5 - 0.01, dh - 0.14, 0.07), None, 0.01, jit(OAK, 0.1))
                for yy in (0.35, dh - 0.55):
                    for q in (0.005, 0.095):
                        block("metal", (dw * 0.42, yy, q), (dw * 0.8, 0.09, 0.02), None, 0, kit.IRON)
                lathe("metal", (dw - 0.14, 1.05, 0.13), [(0.03, 0), (0.05, 0.03), (0.03, 0.07)], 7, BRASS)
                block(None, (dw / 2, dh / 2, 0.05), (dw, dh, 0.1), col=True)
        with group(kit.GROUP[1] + "_door_" + name):
            plate("gloom", rect(dx - dw / 2, 0.02, dx + dw / 2, dh), [], lambda u, v: (u, v, hd - 0.02), (0, 0, 1), 0.8)
        spot(dx, 0, hd + 1.6 + (1.8 if out else 0), 0, name.replace("_", " ").capitalize(), "door", name)


def casement(x, y, z, yaw, w=1.1, h=1.05, shut=False):
    """Window of a house from inside: four panes, or boards nailed over them, and a sill with a pot."""
    with at((x, y, z), yaw):
        o = rng.uniform(0, 9)

        def view(u, v):  # leaves and meadow under a pale sky
            t = v / h + 0.5 + 0.13 * math.sin(u * 8 + o) + 0.09 * math.sin(u * 21 + o * 3 + v * 9)
            a = max(0, min(1, (t - 0.50) / 0.22))
            k = 0.85 + 0.30 * math.sin(u * 17 + o) * math.sin(v * 19 + o * 2)
            return tuple(k * ((1 - a) * g + a * sky) for g, sky in zip((0.13, 0.30, 0.08), (0.52, 0.72, 0.66)))
        plate("pane", rect(-w / 2, -h / 2, w / 2, h / 2), [], lambda u, v: (u, v, 0.02), (0, 0, 1), 0.07, view)
        for s in (-1, 1):
            block("wood", (s * (w / 2 + 0.05), 0, 0.05), (0.12, h + 0.22, 0.12), None, 0.01, OAK_D)
            block("wood", (0, s * (h / 2 + 0.05), 0.05), (w + 0.2, 0.12, 0.12), None, 0.01, OAK_D)
        if shut:
            for i in range(5):
                block("wood", ((i - 2) * w / 5, 0, 0.05), (w / 5 - 0.012, h, 0.05), None, 0.01, jit(OAK, 0.14))
            for s in (-1, 1):
                block("wood", (0, s * h * 0.27, 0.085), (w * 0.94, 0.09, 0.03), None, 0.01, OAK_D)
        else:
            block("wood", (0, 0, 0.04), (0.05, h, 0.05), None, 0, OAK_D)
            block("wood", (0, 0, 0.04), (w, 0.05, 0.05), None, 0, OAK_D)
        block("wood", (0, -h / 2 - 0.10, 0.14), (w + 0.35, 0.06, 0.28), None, 0.01, jit(OAK, 0.08))
        q = rng.uniform(-0.3, 0.3)
        lathe("clay", (q, -h / 2 - 0.07, 0.15), [(0.06, 0), (0.09, 0.12), (0.10, 0.14), (0.08, 0.13)], 8, (0.62, 0.38, 0.26))
        for i in range(7):
            a = i * 2.4
            beam("leaf", (q, -h / 2 + 0.05, 0.15), (q + math.cos(a) * 0.10, -h / 2 + 0.20 + 0.03 * (i % 3), 0.15 + math.sin(a) * 0.07), 0.05, 0.02, jit((0.36, 0.52, 0.24), 0.15), 0)


def bar(x, z, yaw, w, y=STEP):
    """Counter with a foot rail; guests stand at +z."""
    with at((x, y, z), yaw):
        block("wood", (0, 0.50, 0), (w, 1.0, 0.56), None, 0.02, OAK_D, 0, True)
        n = round(w / 0.5)
        for i in range(n):
            block("wood", (-w / 2 + (i + 0.5) * w / n, 0.52, 0.30), (w / n - 0.05, 0.78, 0.05), None, 0.02, jit(OAK, 0.1))
        block("wood", (0, 1.05, 0.02), (w + 0.16, 0.08, 0.80), None, 0.02, jit(OAK, 0.06), 0, True)
        beam("copper", (-w / 2, 0.18, 0.44), (w / 2, 0.18, 0.44), 0.05, tint=BRASS, bevel=0.01)
        for q in (-w * 0.30, w * 0.12, w * 0.33):
            lathe("clay", (q, 1.09, 0.1 + rng.uniform(-.1, .1)), [(0.045, 0), (0.055, 0.08), (0.05, 0.13), (0.04, 0.12)], 9, jit((0.30, 0.46, 0.43), 0.2))
        lathe("copper", (-w * 0.08, 1.09, -0.05), [(0.10, 0), (0.17, 0.08), (0.17, 0.20), (0.08, 0.27), (0.03, 0.30), (0.04, 0.34)], 12, BRASS)
        beam("copper", (-w * 0.08 + 0.14, 1.22, -0.05), (-w * 0.08 + 0.30, 1.34, -0.05), 0.035, tint=BRASS, bevel=0)


def hanging(x, y, z, w, h):
    """Woven picture on the back wall: the great tree with its lanterns."""
    plate("cloth_teal", rect(x - w / 2, y - h, x + w / 2, y), [], lambda u, v: (u, v, z), (0, 0, 1), 0.3)
    for a, b, c, d in ((0, 0.04, w, 0.10), (0, h - 0.07, w, 0.14)):
        plate("cloth_ochre", rect(x - c / 2, y - b - d / 2, x + c / 2, y - b + d / 2), [], lambda u, v: (u, v, z + 0.006), (0, 0, 1), 0.3)
    beam("cloth_rust", (x, y - h + 0.15, z + 0.008), (x, y - h * 0.48, z + 0.008), 0.11, 0.012, (1, 1, 1), 0)
    for q, t, e in ((-0.30, 0.44, 0.17), (0, 0.34, 0.24), (0.30, 0.44, 0.17), (-0.15, 0.26, 0.16), (0.17, 0.25, 0.16)):
        plate("cloth_ochre", [(x + q * w / 1.15 + e * math.cos(a), y - h * t + e * 0.8 * math.sin(a)) for a in np.linspace(0, math.tau, 13)[:-1]], [], lambda u, v, e=e: (u, v, z + 0.010 + e * 0.01), (0, 0, 1), 0.3)
        lathe("glow", (x + q * w / 1.15, y - h * t - e * 0.9, z + 0.02), [(0.012, 0), (0.022, 0.02), (0.008, 0.045)], 6)
    beam("wood", (x - w / 2 - 0.1, y + 0.02, z + 0.02), (x + w / 2 + 0.1, y + 0.02, z + 0.02), 0.06, tint=OAK_D, bevel=0)


def canopy_inn(ix, iz, top, rise):
    """Inn under the northern tree of Sylvan Spire: tea, soup and a table for cards."""
    hearth(-ix, STEP, -1.15, 90, 2.0, True, 3.6)
    bar(2.35, -1.25, 0, 3.4)
    for x in (1.35, 3.15):
        for yy in (1.35, 1.95, 2.5):
            wall_shelf(x, yy, -iz + 0.02, 0, 1.6)
        barrel(x - 0.35, STEP, -iz + 0.45, 0.9)
        barrel(x + 0.5, STEP, -iz + 0.42, 0.75)
    for q in (1.0, 2.1, 3.3):
        stool(q, STEP, -0.35, 1.0)
        spot(q, STEP, -0.35, 180, "Stool at the bar", "sit")
    spot(2.3, STEP, -2.0, 0, "Behind the bar", "work")
    with at((2.85, STEP, 1.75)):
        stations.sabacc_table(0.85, 0.80, OAK, kit.IRON, 4)
    for i in range(4):
        a = math.tau * i / 4 + 0.5
        q = (2.85 + math.cos(a) * 1.22, 1.75 + math.sin(a) * 1.0)
        stool(q[0], STEP, q[1])
        spot(q[0], STEP, q[1], -90 - math.degrees(a), "Stool at the card table", "sit")
    long_table(-2.5, STEP, -2.25, 0, 2.2, 0.85)
    for q in (-3.1, -2.5, -1.9):
        setting(q, STEP + 0.805, -2.05)
        spot(q, STEP, -1.45, 180, "Bench of the inn", "sit")
    candle(-2.2, STEP + 0.805, -2.3)
    rug(-2.2, STEP, 0.55, 0, 2.6, 1.9, "cloth_rust", "cloth_ochre")
    casement(ix - 0.02, 1.85, 0.2, -90)
    casement(-ix + 0.02, 1.85, 1.7, 90)
    casement(2.4, 1.95, iz - 0.02, 180)
    casement(-2.5, 1.95, -iz + 0.02, 0)
    rack(-3.9, 1.95, iz - 0.02, 180, 1.2)
    shelf(0.55, STEP, iz - 0.02, 180, 1.3, 1.25, 3, 0.34)  # take what you need, leave what you can
    spot(0.55, STEP, iz - 1.0, 0, "Travellers' shelf", "use")
    for z in (-1.2, 1.2):  # tie beams with lanterns and herbs
        beam("wood", (-ix, top + 0.15, z), (ix, top + 0.15, z), 0.2, 0.24, OAK_D, 0.02)
    herbs((0.9, top, -1.2), (3.8, top, -1.2), 10)
    hang(2.85, 3.0, 1.2, top + 0.05, 1.3, "warm")
    hang(-2.4, 3.0, 1.2, top + 0.05, 1.3, "warm")
    hang(1.2, 3.0, -1.2, top + 0.05, 1.0)
    lamp_at(2.3, 2.5, -2.1, "warm")
    hanging(-0.35, 2.95, -iz + 0.06, 1.15, 1.5)
    spot(-2.2, STEP, 0.6, -90, "Before the fire")


def shoes(x, y, z, yaw, tint):
    """A pair of small shoes."""
    with at((x, y, z), yaw):
        for s in (-1, 1):
            block("clay", (s * 0.048, 0.02, 0.02), (0.07, 0.04, 0.17), None, 0.015, tint)
            block("clay", (s * 0.048, 0.055, -0.03), (0.066, 0.07, 0.08), None, 0.015, tint)


def mistwing(p, yaw, s, tint):
    """Paper animal on a thread."""
    with at(p, yaw):
        block("clay", (0, 0, 0), (0.07 * s, 0.07 * s, 0.46 * s), None, 0.02, tint)
        for q in (-1, 1):
            v = [(0, 0.02, 0.14 * s), (q * 0.52 * s, 0.16 * s, 0.02), (q * 0.36 * s, 0.08 * s, -0.16 * s), (0, 0.02, -0.12 * s)]
            k = bk("clay")
            for f in ((0, 1, 2, 3), (3, 2, 1, 0)):
                k.sheets.add(len(k.f))
                k.add(v, [f], jit(tint, 0.1))


def childrens_house(ix, iz, top, rise):
    """Where the children of the Meridian Star sleep and learn."""
    tints = ((0.34, 0.50, 0.48), (0.62, 0.40, 0.28), (0.66, 0.54, 0.28), (0.44, 0.34, 0.50))
    for i, x in enumerate((0.85, 2.15, 3.45)):  # beds with their heads to the back wall
        sleeper(x + 0.25, STEP, -iz + 1.08, 0, tints[i], i == 2)
    for x in (0.45, 1.75):
        block("wood", (x + 0.02, STEP + 0.2, -iz + 0.25), (0.26, 0.4, 0.36), None, 0.02, jit(OAK, 0.1), 0, True)
    small_lantern(1.77, STEP + 0.4, -iz + 0.25, True, 1.1)
    spot(1.75, STEP, -0.6, 180, "Children's beds", "lie")
    # shelf with the shoes that were in the hold of the Meridian Star: forty pairs
    with at((-2.0, 0, -iz + 0.02), 0):
        w = 3.3
        for r in range(4):
            yy = STEP + 0.12 + r * 0.38
            block("wood", (0, yy, 0.16), (w, 0.04, 0.32), None, 0.01, jit(OAK, 0.08))
            for i in range(10):
                shoes(-w / 2 + (i + 0.5) * w / 10, yy + 0.02, 0.17, rng.uniform(-8, 8), jit(rng.choice(((0.50, 0.30, 0.20), (0.32, 0.38, 0.42), (0.62, 0.46, 0.28), (0.56, 0.24, 0.20), (0.36, 0.42, 0.28))), 0.12))
        for s in (-1, 0, 1):
            block("wood", (s * (w / 2 - 0.02), STEP + 0.72, 0.16), (0.05, 1.44, 0.33), None, 0.01, OAK_D)
        block("wood", (0, STEP + 1.47, 0.16), (w + 0.1, 0.05, 0.36), None, 0.01, jit(OAK, 0.08))
        box_col(-w / 2, STEP, 0, w / 2, STEP + 1.5, 0.34)
        for i in range(5):  # toys on top
            q = -1.3 + i * 0.62
            if i % 2:
                block("wood", (q, STEP + 1.56, 0.16), (0.14, 0.14, 0.14), yaw_axes(i * 20), 0.01, jit(tints[i % 4], 0.1))
            else:
                mistwing((q, STEP + 1.60, 0.16), 90 + i * 25, 0.5, (0.80, 0.84, 0.76))
    spot(-2.0, STEP, -2.1, 180, "Shelf of the forty pairs of shoes")
    # low table with drawings
    rug(-2.3, STEP, 0.45, 0, 3.4, 2.6, "cloth_ochre", "cloth_teal")
    block("wood", (-2.3, STEP + 0.40, 0.45), (1.7, 0.06, 0.9), None, 0.02, jit(OAK, 0.05))
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam("wood", (-2.3 + sx * 0.72, STEP, 0.45 + sz * 0.34), (-2.3 + sx * 0.72, STEP + 0.38, 0.45 + sz * 0.34), 0.08, tint=OAK_D, bevel=0.01)
    block(None, (-2.3, STEP + 0.21, 0.45), (1.7, 0.43, 0.9), col=True)
    for i in range(6):
        block("clay", (-2.95 + i * 0.26, STEP + 0.435, 0.45 + rng.uniform(-.25, .25)), (0.20, 0.006, 0.27), yaw_axes(rng.uniform(-25, 25)), 0, jit(CREAM, 0.05))
        beam("clay", (-2.9 + i * 0.25, STEP + 0.45, 0.25 + 0.06 * i), (-2.82 + i * 0.25, STEP + 0.45, 0.30 + 0.06 * i), 0.014, tint=tints[i % 4], bevel=0)
    for i, (x, z) in enumerate(((-3.45, 0.45), (-2.75, 1.25), (-1.85, 1.25), (-1.15, 0.45))):
        cushion_seat(x, STEP + 0.02, z, 0.28, tints[i])
        spot(x, STEP, z, math.degrees(math.atan2(-2.3 - x, 0.45 - z)), "Cushion at the drawing table", "sit")
    # drawings on the wall: a ship, a star, trees, people holding hands
    for i in range(7):
        with at((-ix + 0.05, 1.35 + 0.42 * (i % 2), -1.9 + i * 0.33), 90):
            stations.sheet(0, 0, 0, 0.30, 0.36, "ship" if i in (1, 4) else "note", tint=CREAM if i % 3 else (0.66, 0.78, 0.74))
    rug(1.35, STEP, 0.75, 12, 2.3, 1.5, "cloth_rust", "cloth_ochre")
    with at((1.35, STEP + 0.03, 0.75), 24):  # the Meridian Star, out of firewood and a broken stool
        block("wood", (0, 0.20, 0), (1.05, 0.20, 0.26), None, 0.05, jit(OAK, 0.06))
        block("wood", (0.60, 0.18, 0), (0.26, 0.13, 0.18), None, 0.04, jit(OAK, 0.06))
        block("clay", (0.18, 0.34, 0), (0.30, 0.10, 0.18), None, 0.02, tints[0])
        block("glow", (0.335, 0.34, 0), (0.01, 0.04, 0.13), None, 0)
        for s in (-1, 1):
            block("wood", (-0.22, 0.20, s * 0.30), (0.46, 0.04, 0.36), yaw_axes(s * 14), 0.01, jit(OAK_D, 0.1))
            lathe("wood", (-0.34, 0.11, s * 0.44), [(0.05, 0), (0.065, 0.02), (0.065, 0.20), (0.05, 0.22)], 8, tints[1])
            block("wood", (0.25, 0.05, s * 0.10), (0.05, 0.12, 0.05), None, 0, OAK_D)
            block("wood", (-0.35, 0.05, s * 0.10), (0.05, 0.12, 0.05), None, 0, OAK_D)
        for i in range(4):
            block("clay", (-0.42 + i * 0.16, 0.305, 0.0), (0.10, 0.012, 0.16), None, 0, tints[i])
        block(None, (0, 0.2, 0), (1.3, 0.4, 0.5), col=True)
    spot(1.0, STEP, 1.5, 155, "Toy starship", "work")
    chest(3.9, STEP, 1.1, -90, 0.95, True)
    for i in range(6):  # toys in and around the chest
        block("wood", (3.72 + rng.uniform(-.1, .2), STEP + 0.50, 1.1 + (i - 2.5) * 0.13), (0.11, 0.11, 0.11), yaw_axes(rng.uniform(0, 90)), 0.01, jit(tints[i % 4], 0.1))
    spot(3.0, STEP, 1.1, 90, "Toy chest", "use")
    lathe("wood", (2.0, STEP, 1.7), [(0.02, 0), (0.06, 0.05), (0.10, 0.12), (0.03, 0.15), (0.015, 0.22)], 9, (0.66, 0.36, 0.26))
    shelf(2.4, STEP, iz - 0.02, 180, 1.5, 1.25, 3, 0.34)
    casement(ix - 0.02, 1.85, -0.2, -90)
    casement(2.4, 2.1, iz - 0.02, 180, 1.1, 0.95)
    for z in (-1.2, 1.2):
        beam("wood", (-ix, top + 0.15, z), (ix, top + 0.15, z), 0.2, 0.24, OAK_D, 0.02)
    for i, (x, yy, z) in enumerate(((-2.9, 3.3, 0.4), (-2.0, 3.7, 0.9), (-2.4, 4.1, 0.0), (-1.3, 3.5, 0.2), (1.2, 3.8, -0.6), (2.6, 3.5, -0.9), (0.4, 4.3, 0.3))):
        mistwing((x, yy, z), i * 53, 1.1, ((0.84, 0.88, 0.80), (0.58, 0.78, 0.74), (0.86, 0.72, 0.46))[i % 3])
        beam("clay", (x, yy, z), (x, top + rise * (1 - abs(z) / iz), z), 0.008, tint=CREAM, bevel=0)
    hang(-2.3, 3.0, 1.2, top + 0.05, 1.2, "warm")
    hang(1.8, 3.0, -1.2, top + 0.05, 1.1, "warm")
    lamp_at(0.6, 2.2, 1.6, "day")


def lantern_workshop(ix, iz, top, rise):
    """Here every lantern of the town is made: glass, brass, and one more for somebody who is still expected."""
    hearth(ix, STEP, -0.4, -90, 2.1, False, 3.6)
    spot(ix - 2.0, STEP, -0.4, 90, "Glass furnace", "work")
    lathe("metal", (ix - 0.7, STEP, -2.1), [(0.22, 0), (0.28, 0.1), (0.28, 0.42), (0.24, 0.45)], 10, (0.34, 0.31, 0.30), True)  # quench tub
    for i in range(3):
        beam("metal", (ix - 0.12 - i * 0.05, STEP, -2.55 - i * 0.12), (ix - 0.06, STEP + 1.7, -2.5 - i * 0.14), 0.03, tint=kit.IRON, bevel=0)
    # work table with half-made lanterns
    long_table(-0.3, STEP, -0.75, 0, 2.9, 1.05, False)
    for i, x in enumerate((-1.45, -1.0, -0.5, 0.15, 0.65)):
        small_lantern(x, STEP + 0.805, -0.95 + 0.1 * (i % 2), i in (1, 4), 1.5)
    for i in range(6):
        block("teal" if i % 2 else "pane", (-0.1 + i * 0.16, STEP + 0.815 + 0.004 * i, -0.42), (0.14, 0.008, 0.20), yaw_axes(rng.uniform(-20, 20)), 0, rng.choice(((0.9, 0.6, 0.25), (0.3, 0.7, 0.6), (0.8, 0.85, 0.6))))
    for i in range(4):
        beam("copper", (-1.5 + i * 0.13, STEP + 0.82, -0.5), (-1.42 + i * 0.15, STEP + 0.82, -0.28), 0.022, tint=BRASS, bevel=0)
    for x in (-1.0, 0.4):
        stool(x, STEP, 0.15)
        spot(x, STEP, 0.15, 180, "Stool at the work table", "sit")
    # finished ones on the back wall
    for x in (-3.9, -2.2, -0.5, 1.2):
        for yy in (1.25, 1.85, 2.45):
            wall_shelf(x, yy, -iz + 0.02, 0, 1.6, "lanterns")
    block("wood", (-2.2, STEP + 0.42, -iz + 0.34), (5.0, 0.84, 0.62), None, 0.02, OAK_D, 0, True)
    block("wood", (-2.2, STEP + 0.88, -iz + 0.36), (5.1, 0.07, 0.72), None, 0.02, jit(OAK, 0.06))
    for i in range(7):
        x = -4.4 + i * 0.72
        if i % 3 == 0:
            barrel(x, STEP + 0.91, -iz + 0.36, 0.32)
        else:
            small_lantern(x, STEP + 0.915, -iz + 0.34, i == 4, 1.8)
    for i in range(3):
        crate(ix - 0.5 - (i % 2) * 0.1, STEP + (0.62 if i == 2 else 0), iz - 0.55 - (0.0 if i == 2 else i * 0.75), 0.6, rng.uniform(-8, 8))
    shelf(-ix + 0.02, STEP, -0.9, 90, 1.6, 2.1, 4, 0.40, 0.35)
    casement(-ix + 0.02, 1.85, 1.0, 90)
    casement(2.6, 1.95, iz - 0.02, 180)
    casement(0.9, 1.95, iz - 0.02, 180)
    for z in (-1.2, 1.2):
        beam("wood", (-ix, top + 0.15, z), (ix, top + 0.15, z), 0.2, 0.24, OAK_D, 0.02)
    for i in range(11):  # a sky of lanterns, one unlit
        x, z = -4.4 + i * 0.88, (-1.2, 1.2)[i % 2]
        hang(x, top - 0.02 - 0.16 * (i * 5 % 4), z, top + 0.05, 0.75 + 0.12 * (i % 3), None, i != 5)
    lamp_at(-2.6, 2.3, 0.3, "warm")
    lamp_at(0.9, 2.4, 0.9, "warm")
    lamp_at(-2.2, 1.9, -2.1, "warm")
    spot(-3.4, STEP, 2.0, 0, "Workbench of the lantern maker", "work")
    spot(-2.4, STEP, -2.0, 180, "Shelves of finished lanterns", "work")


def mistwood_hut(ix, iz, top, rise):
    """Dov Marrin's room: no view of the sky, and a table laid for two."""
    sleeper(0.56 - ix, STEP, -iz + 1.12, 0, (0.40, 0.46, 0.52))
    spot(1.6 - ix, STEP, -0.9, -90, "Bed in the hut", "use")
    hearth(0.55, STEP, -iz, 0, 1.7, True, 3.6)
    with at((-1.45, STEP, 1.05)):
        lathe("wood", (0, 0, 0), [(0.28, 0), (0.07, 0.1), (0.07, 0.68), (0.45, 0.72), (0.47, 0.78)], 14, jit(OAK))
        block(None, (0, 0.39, 0), (0.8, 0.78, 0.8), col=True)
        setting(0.15, 0.785, 0.1)
        setting(-0.22, 0.785, -0.1, True, False)
        candle(0.0, 0.785, -0.22)
    for x, z, yaw in ((-0.65, 1.05, -90), (-1.45, 0.25, 0)):  # two stools: one for a brother
        stool(x, STEP, z)
        spot(x, STEP, z, yaw, "Table for two", "sit")
    chest(ix - 0.5, STEP, -1.0, -90, 0.8)
    wall_shelf(ix - 0.02, 1.5, -1.1, -90, 1.3)
    wall_shelf(ix - 0.02, 1.95, -1.1, -90, 1.3)
    barrel(ix - 0.42, STEP, -iz + 0.42, 0.7)
    rug(-0.2, STEP, -0.1, 0, 1.6, 1.2, "cloth_teal", "cloth_ochre")
    casement(-ix + 0.02, 1.45, 1.0, 90, 0.8, 0.7, True)
    rack(-0.35, 1.75, iz - 0.02, 180, 1.1)
    herbs((-2.3, top + 0.10, 0.6), (2.2, top + 0.10, 0.6), 10)
    for i in range(4):  # carved figures he made: two boys, again and again
        for q in (-0.045, 0.045):
            block("wood", (-ix + 0.16, 1.30, -1.5 + i * 0.28 + q), (0.06, 0.15 - 0.03 * (q > 0), 0.055), None, 0.015, jit(OAK, 0.1))
            lathe("wood", (-ix + 0.16, 1.37 - 0.015 * (q > 0), -1.5 + i * 0.28 + q), [(0.02, 0), (0.03, 0.03), (0.02, 0.06)], 7, jit(OAK, 0.1))
    block("wood", (-ix + 0.14, 1.20, -1.08), (0.24, 0.05, 1.3), None, 0.01, OAK_D)
    hang(-0.3, top + 0.55, 0.0, top + rise - 0.15, 1.1, "warm")


def ranger_lodge(ix, iz, top, rise):
    """Two floors round a tall fire. The corner behind x 1.7, z 1.1 belongs to the east wing."""
    cx, cz, up, ceil_ = 1.7, 1.1, 2.95, 5.45
    plate("plaster", rect(cz, STEP, iz, ceil_), [], lambda u, v: (cx, v, u), (-1, 0, 0), 0.9, LIME)
    plate("plaster", rect(cx, STEP, ix, ceil_), [], lambda u, v: (u, v, cz), (0, 0, -1), 0.9, LIME)
    box_col(cx, STEP - 0.2, cz, ix, ceil_, iz)
    plate("wood", rect(-ix, -iz, ix, iz), [], lambda u, v: (u, ceil_, v), (0, -1, 0), 1.0, OAK, True, 0.08)
    for x in np.arange(-5.4, 6, 1.55):
        beam("wood", (x, ceil_ - 0.10, -iz), (x, ceil_ - 0.10, iz if x < cx else cz), 0.18, 0.22, OAK_D, 0.02)
    for z in (cz + 0.06,):
        beam("wood", (cx - 0.06, STEP, z - 0.12), (cx - 0.06, ceil_, z - 0.12), 0.22, tint=OAK_D, bevel=0.02)
    # gallery along the back and over the east side
    for q, across in (((-ix, -iz, ix, -1.9), False), ((cx, -1.9, ix, cz), False)):
        planks(*q, up, True, across)
        plate("wood", rect(*q), [], lambda u, v: (u, up - 0.10, v), (0, -1, 0), 1.0, OAK_D)
    for x in np.arange(-5.8, 6, 1.2):
        beam("wood", (x, up - 0.18, -iz), (x, up - 0.18, -1.9 if x < cx else cz), 0.13, 0.17, OAK_D, 0.01)
    beam("wood", (-ix, up - 0.16, -1.88), (cx, up - 0.16, -1.88), 0.22, 0.28, OAK_D, 0.02)
    beam("wood", (cx, up - 0.16, -1.9), (cx, up - 0.16, cz), 0.22, 0.28, OAK_D, 0.02)
    for x, z in ((-4.45, -1.88), (-1.4, -1.88), (1.7, -1.88)):
        beam("wood", (x, STEP, z), (x, up - 0.2, z), 0.24, tint=OAK_D, bevel=0.03, col=True)
        for s in (-1, 1):
            beam("wood", (x, up - 0.85, z), (x + s * 0.6, up - 0.25, z), 0.12, tint=OAK_D, bevel=0.01)
    timber_rail([(-4.5, up, -1.88), (1.7, up, -1.88)], gap=1.5)
    timber_rail([(1.7, up, -1.88), (1.7, up, cz - 0.1)], gap=1.5)
    # stair along the west wall
    steps((-5.45, 2.75), (-5.45, -1.9), STEP, up, 1.45, False, wood=True)
    beam("wood", (-4.70, STEP - 0.15, 2.75), (-4.70, up - 0.2, -1.9), 0.10, 0.30, OAK_D, 0.01)
    timber_rail([(-4.70, STEP + 0.1, 2.6), (-4.70, up, -1.9)], gap=1.5)
    plate("wood", [(-1.4, STEP), (1.9, STEP), (1.9, up - 0.35), (-1.9 + 3.35, up - 0.6)], [], lambda u, v: (-4.72, v, -u), (1, 0, 0), 0.8, OAK_D, True, 0.08)
    for i in range(8):  # nobody under it
        z = 2.0 - i * 3.9 / 8
        box_col(-ix, STEP, z - 3.9 / 8, -4.75, STEP + (2.75 - z) / 4.65 * (up - STEP) - 0.12, z)
    # fire, table, map corner
    hearth(cx, STEP, 2.55, -90, 2.2, True, 5.3)
    with at((cx - 0.5, 0, 2.55), -90):  # horns over the fire
        for s in (-1, 1):
            tube("bone", Vector((s * 0.12, 3.05, 0.1)), Vector((s * 0.75, 3.35, 0.25)), [(0.07, 0), (0.06, 0.5), (0.04, 0.9), (0.0, 1)], 7, (0.86, 0.80, 0.66))
            tube("bone", Vector((s * 0.70, 3.33, 0.25)), Vector((s * 0.85, 3.80, 0.32)), [(0.045, 0), (0.035, 0.5), (0.0, 1)], 6, (0.86, 0.80, 0.66))
    long_table(-1.9, STEP, 0.15, 0, 2.6, 0.95)
    for q in (-2.8, -1.9, -1.0):
        for s in (-1, 1):
            if (q, s) != (-1.9, 1):
                setting(q, STEP + 0.805, 0.15 + s * 0.24)
            spot(q, STEP, 0.15 + s * 0.855, 180 if s > 0 else 0, "Long table of the lodge", "sit")
    candle(-2.3, STEP + 0.805, 0.15, 0.2)
    rug(0.0 - 0.35, STEP, 2.55, 0, 1.5, 2.2, "cloth_rust", "cloth_ochre")
    with at((-1.1 - 0.35, STEP, -iz + 0.24)):
        stations.bounty_board(OAK_D, OAK, kit.IRON, 2.5)
    spot(-1.45, STEP, -2.5, 180, "Bounty board of the rangers")
    spot(4.0, STEP, 0.25, 180, "Map table of the rangers", "work")
    # painted map of the whole land on the corner wall, with a pin for every place the rangers watch
    mx, my, mw, mh = 3.95, 1.72, 2.5, 1.7

    def land(u, v):  # u runs to the west, because the map looks at -z
        q = (-(u - mx) / mw * vland.W, -(v - my) / mh * vland.W)
        y = float(vland.sample(bm.HM, *(np.array([k]) for k in q))[0])
        if y < 0:
            return (0.30, 0.66, 0.68) if y > -6 else (0.20, 0.50, 0.58)
        k = min(1, y / 70)
        edge = 0.82 if y < 1.5 else 1
        return tuple(edge * ((1 - k) * a + k * b) for a, b in zip((0.72, 0.78, 0.42), (1.0, 0.92, 0.72)))
    plate("clay", rect(mx - mw / 2, my - mh / 2, mx + mw / 2, my + mh / 2), [], lambda u, v: (u, v, cz - 0.04), (0, 0, -1), 0.045, land)
    for s in (-1, 1):
        block("wood", (mx, my + s * (mh / 2 + 0.03), cz - 0.05), (mw + 0.2, 0.09, 0.08), None, 0.01, OAK_D)
        block("wood", (mx + s * (mw / 2 + 0.03), my, cz - 0.05), (0.09, mh + 0.1, 0.08), None, 0.01, OAK_D)
    for px, pz in list(bm.CENTRES.values()):
        lathe("glow" if (px, pz) == tuple(vland.TOWN) else "clay", (mx - px / vland.W * mw, my - pz / vland.W * mh - 0.02, cz - 0.07), [(0.012, 0), (0.026, 0.02), (0.012, 0.045)], 7, (0.72, 0.18, 0.12))
    rug(4.0, STEP, -0.9, 0, 3.4, 2.4, "cloth_teal", "cloth_rust")
    for i in range(5):  # rifles and staffs in a rack
        x = 1.0 + i * 0.16
        beam("wood" if i % 2 else "metal", (x, STEP + 0.1, -iz + 0.24), (x, STEP + 1.65, -iz + 0.10), 0.05, 0.08, kit.IRON if i % 2 == 0 else OAK, 0.01)
    block("wood", (1.32, STEP + 0.08, -iz + 0.22), (0.95, 0.16, 0.34), None, 0.02, OAK_D)
    block("wood", (1.32, STEP + 1.15, -iz + 0.08), (0.95, 0.10, 0.12), None, 0.02, OAK_D)
    box_col(0.84, STEP, -iz, 1.8, STEP + 1.7, -iz + 0.4)
    shelf(5.3, STEP, -iz + 0.02, 0, 1.6, 2.2, 4, 0.40, 0.6)
    rack(0.5, 1.95, iz - 0.02, 180, 1.4)
    casement(ix - 0.02, 1.75, -0.8, -90)
    casement(-3.2, 1.75, -iz + 0.02, 0)
    casement(-3.2, 4.25, -iz + 0.02, 0)
    casement(3.2, 4.25, -iz + 0.02, 0)
    casement(ix - 0.02, 4.25, 0, -90)
    casement(-3.25, 4.25, iz - 0.02, 180)
    casement(-ix + 0.02, 4.25, 0.4, 90)
    # upstairs: bunks, a desk, the rangers' locker
    for z in (-0.05,):
        for x in (2.55, 4.0, 5.45):
            sleeper(x, up, z, 180, rng.choice(((0.38, 0.46, 0.34), (0.50, 0.40, 0.30))), False, False)
    spot(3.25, up, -1.6, 0, "Bunks of the rangers", "lie")
    chest(-5.5, up, -iz + 0.5, 0, 1.0)
    spot(-5.5, up, -2.7, 180, "Rangers' locker", "use")
    block("wood", (-0.2, up + 0.74, -iz + 0.42), (1.7, 0.07, 0.72), None, 0.02, jit(OAK, 0.05))
    for s in (-1, 1):
        block("wood", (-0.2 + s * 0.68, up + 0.36, -iz + 0.42), (0.28, 0.72, 0.62), None, 0.02, OAK_D)
    box_col(-1.05, up, -iz, 0.65, up + 0.78, -iz + 0.78)
    for i in range(3):
        block("clay", (-0.6 + i * 0.34, up + 0.782, -iz + 0.42), (0.28, 0.008, 0.38), yaw_axes(rng.uniform(-18, 18)), 0, jit(CREAM, 0.05))
    small_lantern(0.45, up + 0.775, -iz + 0.3, True, 1.5)
    stool(-0.2, up, -iz + 0.92)
    spot(-0.2, up, -iz + 0.92, 180, "Desk of the captain", "sit")
    shelf(5.2, up, -iz + 0.02, 0, 1.6, 2.1, 4, 0.36)
    hang(-1.9, 3.6, 0.15, ceil_ - 0.2, 1.7, "warm")
    hang(-2.9, 2.55, -2.9, up - 0.25, 0.9)
    hang(3.9, 2.55, -1.2, up - 0.25, 1.0, "warm")
    hang(3.9, 5.1, -1.6, ceil_ - 0.2, 0.9, "warm")
    lamp_at(-2.6, 4.6, -2.6, "warm")
    lamp_at(-3.0, 3.6, 2.9, "day")


HOUSES = {f.__name__: f for f in (canopy_inn, childrens_house, lantern_workshop, mistwood_hut, ranger_lodge)}
