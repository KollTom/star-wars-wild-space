# The other places of Virelia, and the loose things of the open land.
from places_kit import *
from places_city import balustrade, creeper, lamp_shrine
from places_ruins import roots, vault, vista


# ---------------------------------------------------------------- loose models (origin on the ground)
def bits():
    bm.gy = lambda x, z: 0.0
    with group("rocks_a"):
        for i, (x, z, s) in enumerate(((0, 0, 1.5), (1.7, 0.6, 0.9), (-1.2, 1.3, 0.7), (0.9, -1.4, 0.6), (2.4, 1.8, 0.4))):
            boulder("ra%d" % i, (x, s * 0.22, z), (s * 1.2, s * 0.85, s), 40 + i, 2, paint="moss")
        block("stone", (0.4, -0.1, 0.2), (0.6, 0.3, 0.5), None, 0.05, GREY)
    with group("rocks_b"):
        block("stone", (0.4, -0.1, 0.2), (0.6, 0.3, 0.5), None, 0.05, GREY)  # without any block a group gets no colours
        for i, (x, z, s, h) in enumerate(((0, 0, 1.0, 2.1), (1.2, -0.5, 0.8, 1.4), (-0.9, 0.7, 0.75, 1.0), (0.4, 1.4, 0.6, 0.5))):
            boulder("rb%d" % i, (x, h * 0.42, z), (s, h, s * 0.8), 60 + i, 2, paint="moss")
    with group("ruin_a"):  # broken gate
        for s, h in ((-1, 6), (1, 4)):
            for k in range(h):
                block("stone", (s * 2.5 + rng.uniform(-.07, .07), 0.35 + k * 0.92, rng.uniform(-.07, .07)), (1.6, 0.88, 1.5), yaw_axes(rng.uniform(-4, 4)), 0.10, moss_jit(GREY, 0.08, 0.2), 0.04, True)
        block("stone", (-2.3, 6.1, 0), (2.6, 0.9, 1.9), yaw_axes(3), 0.12, moss_jit(PALE_G, share=0.4), 0.05, True)
        for k in range(3):  # what is left of its arch
            t = math.pi - (k + 0.5) * 0.42
            block("stone", (math.cos(t) * 2.0, 4.2 + math.sin(t) * 1.7, 0), (0.9, 0.85, 1.2), [(math.cos(t), math.sin(t), 0), (-math.sin(t), math.cos(t), 0), (0, 0, 1)], 0.08, moss_jit(PALE_G), 0.03)
        ax = [Vector((0.80, 0.56, 0.2)).normalized(), Vector((-0.57, 0.82, 0)).normalized(), Vector((-0.16, -0.11, 0.98)).normalized()]
        block("stone", (0.9, 1.0, 1.8), (5.2, 1.1, 1.3), ax, 0.12, moss_jit(GREY, share=0.3), 0.05, True)
        rune(-2.5, 2.7, 0.80, 0, 0.8, 0)
        rune(2.5, 1.7, 0.80, 0, 0.6, 2)
        for x, z, s in ((3.9, 1.5, 0.9), (4.6, -0.7, 0.6), (0.2, -1.9, 0.8), (-3.9, 1.7, 0.7), (1.9, 3.3, 0.6)):
            block("stone", (x, s * 0.35, z), (s * 1.5, s, s), yaw_axes(rng.uniform(0, 90)), 0.1, moss_jit(GREY, share=0.4), 0.06, True)
        creeper(-2.5, 5.6, 0.85, 0, 1.6, 3.2)
        creeper(-1.4, 5.7, 1.0, 10, 1.6, 2.2, "moss")
    with group("ruin_b"):  # two walls with a window and a tilted pillar
        wall((-4.2, 0), (2.6, 0.3), -0.8, 3.6, 0.9, 0.8, broken=0.45, top=False, col=False)
        wall((2.6, 0.3), (3.4, -4.4), -0.8, 2.4, 0.9, 0.8, broken=0.5, top=False, col=False)
        block(None, (-0.8, 0.5, 0.1), (6.8, 2.6, 0.9), yaw_axes(-2.5), col=True)
        block(None, (3.0, 0.3, -2.0), (0.9, 2.2, 4.6), yaw_axes(-9), col=True)
        pointed(-2.2, 0.4, 0.5, -2, 1.3, 2.8, "dark", 0.34)
        tube("stone", (-2.6, 0.3, 3.4), (1.6, 0.9, 3.0), [(0.55, 0), (0.55, 0.46), (0.48, 0.5), (0.55, 0.54), (0.55, 1)], 10, moss_jit(PALE_G), True)
        for x, z, s in ((4.6, 0.8, 0.8), (1.2, 1.9, 0.5), (-4.9, 1.2, 0.7), (0.6, -2.0, 0.7)):
            block("stone", (x, s * 0.35, z), (s * 1.5, s, s), yaw_axes(rng.uniform(0, 90)), 0.1, moss_jit(GREY, share=0.4), 0.06, True)
        creeper(1.0, 3.2, 0.7, -2, 2.4, 2.6)
    with group("ruin_c"):  # leaning sign stone among small ones
        ax = [Vector((0.98, -0.18, 0)), Vector((0.18, 0.97, 0.12)).normalized(), Vector((0, -0.12, 0.99)).normalized()]
        monolith(0, -0.5, 0, 4.6, 1.7, 0.9, ax, 3)
        monolith(2.6, -0.3, 0.7, 1.8, 0.9, 0.7, yaw_axes(20), 4)
        monolith(-2.1, -0.3, 1.2, 1.2, 0.8, 0.6, yaw_axes(-30), 5)
        for i in range(7):
            a = i * 0.9
            block("stone", (math.cos(a) * rng.uniform(1.6, 3.2), 0.02, 1.6 + math.sin(a) * 1.8), (rng.uniform(0.9, 1.5), 0.22, rng.uniform(0.8, 1.2)), yaw_axes(rng.uniform(0, 90)), 0.06, moss_jit(PALE_G, share=0.4), 0.04)
    with group("crystals"):
        crystals(0, 0, 1.25, 0.0, 8)
    with group("waystone"):  # lamp stone beside the paths
        lathe("stone", (0, -0.4, 0), [(0.55, 0), (0.50, 0.55), (0.34, 0.65), (0.27, 1.5), (0.42, 1.62), (0.42, 1.75)], 6, moss_jit(GREY, share=0), True)
        lathe("glow", (0, 1.35, 0), [(0.2, 0), (0.24, 0.42)], 6)
        for i in range(3):
            a = math.tau * i / 3
            beam("stone", (math.cos(a) * 0.33, 1.3, math.sin(a) * 0.33), (math.cos(a) * 0.33, 1.85, math.sin(a) * 0.33), 0.12, tint=GREY_D, bevel=0)
        lathe("stone", (0, 1.8, 0), [(0.62, 0), (0.62, 0.10), (0.12, 0.52), (0.05, 0.75)], 6, moss_jit(PALE_G, share=0.4))


def monolith(x, y, z, h, w, d, axes=None, seed=0, signs=True):
    """Tall sign stone: chiselled sides, slanting mossy head."""
    axes = np.eye(3) if axes is None else np.asarray([tuple(a) for a in axes], float)
    r = np.random.default_rng(seed)
    n = 9
    rows = max(5, round(h / 1.1))
    vs = []
    off = r.uniform(0.82, 1.14, (3, n))
    for j in range(rows + 1):
        t = j / rows
        taper = 1.06 - 0.26 * t - 0.42 * max(0, t - 0.86) / 0.14
        for i in range(n):
            a = math.tau * i / n
            q = off[min(2, int(t * 3)), i] * taper
            sx, sz = np.sign(math.cos(a)) * abs(math.cos(a)) ** 0.6, np.sign(math.sin(a)) * abs(math.sin(a)) ** 0.6
            yy = h * t + (0.10 * h * sx * (t > 0.85)) + r.uniform(-.05, .05) * (0 < j < rows)
            vs.append(np.array([x, y, z]) + np.array([sx * w / 2 * q, yy, sz * d / 2 * q]) @ axes)
    fs = [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(rows) for i in range(n)]
    fs += [tuple(range(n)), tuple((rows * n + i) for i in reversed(range(n)))]
    t = np.array([jit(MOSS if j > rows - 2 or (j < 1) else GREY, 0.09) for j in range(rows + 1) for i in range(n)])
    bk("stone").add(vs, fs, t)
    COL.add(vs, fs, (1, 1, 1))
    if signs:
        c = np.array([x, y, z])
        yaw = math.degrees(math.atan2(-axes[0][2], axes[0][0]))
        for k in range(3 if h > 8 else 2):
            p = c + np.array([0, h * (0.30 + 0.20 * k), d / 2 * (1.0 - 0.10 * k) + 0.02]) @ axes
            rune(p[0], p[1], p[2], yaw, w * 0.30, seed + k, tint=(0.30, 0.32, 0.27))


# ---------------------------------------------------------------- Mistwood: village in the trees (picture 4)
def hut(x, y, z, yaw, w=4.6, d=3.8, lit=True, room=None):
    """Small thatched hut on a deck. room: name of its interior in places_rooms.HOUSES."""
    import places_rooms  # builds on places_ruins, which needs places_kit
    with at((x, y, z), yaw):
        hw, hd = w / 2, d / 2
        top = 3.1 if room else 2.3  # one has to get through under the eaves
        side = 1 if room else -1  # with a room the door is on the right, clear of the roots of the tree
        gate = (1.8, 1.3, 2.1)
        if room:
            places_rooms.house_shell(w, d, top, 0, 0, 0, gate, d * 0.52, room)
        else:
            gridbox("plaster", (-hw, 0, -hd), (hw, top, hd), 1.6, LIME, 0, True)
        for sx in (-1, 1):
            for sz in (-1, 1):
                beam("wood", (sx * hw, 0, sz * hd), (sx * hw, top + 0.1, sz * hd), 0.22, tint=OAK_D, bevel=0)
        for s in (-1, 1):
            beam("wood", (-hw, 0.1, s * (hd + 0.02)), (hw, 0.1, s * (hd + 0.02)), 0.2, tint=OAK_D, bevel=0)
            if room and s > 0:
                places_rooms.split_beam(lambda q, yy: (q, yy, hd + 0.02), w - 0.2, 0.1, gate)
            beam("wood", (-hw, top - 0.05, s * (hd + 0.02)), (hw, top - 0.05, s * (hd + 0.02)), 0.2, tint=OAK_D, bevel=0)
        shingles(-hw, hw, -hd, hd, top, d * 0.52, 0.75, THATCH)
        if room:
            places_rooms.open_door(side * w * 0.2, hd, 0, gate, 1.05, 1.95, lit, room)
        else:
            ip.door(-w * 0.2, 0, hd + 0.06, 0, 1.05, 1.95, lit)
        window(-side * w * 0.25, 1.35, hd + 0.05, 0, 0.8, 0.8)
        window(-hw - 0.05, 1.35, 0, -90, 0.8, 0.8)
        window(hw + 0.05, 1.35, 0, 90, 0.8, 0.8)
        ip.pipe([(hw - 0.8, top + 0.3, -hd * 0.4), (hw - 0.8, top + 2.9, -hd * 0.4)], 0.14, OAK_D)


T_L, T_C, T_M, T_R, T_B, T_1, T_2 = (-19, 6), (-3, -24), (17, -6), (38, 15), (-39, 31), (-46, -18), (44, -30)


def mistwood():
    g = 7.6
    for (x, z), s in ((T_L, 1.0), (T_C, 1.0), (T_M, 1.2), (T_R, 1.0), (T_B, 1.0), (T_1, 0.8), (T_2, 0.8)):
        plant("giantv", x, z, s, y=g - 0.1)
    # Heights of the decks above the sea, low and high ones
    L1, L2, C2, M1, M2, R1, R2, B1, A1, D2 = g + 9, g + 17, g + 17, g + 8.6, g + 17, g + 7, g + 15, g + 5, g + 10, g + 15
    ang = lambda a, b: math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))  # noqa: E731

    def link(p, rp, yp, q, rq, yq, sag=1.0):
        a = rot(ang(p, q), rp - 0.15, p)
        b = rot(ang(q, p), rq - 0.15, q)
        rope_bridge((a[0], yp, a[1]), (b[0], yq, b[1]), 1.7, sag)
    a_LC, a_LM, a_LB, a_L1 = (ang(T_L, q) for q in (T_C, T_M, T_B, T_1))
    # left tree: workshop deck and dwelling deck, stairs from the ground
    deck(*T_L, L1, 2.6, 8.6, [(a_LM, 9), (a_LB, 9), (a_L1, 9), (100, 14), (70, 14)])
    e = spiral(*T_L, 9.5, g, L1, 100 - 200, 200 / 360, 1.8, 2.6)
    e = spiral(*T_L, 9.5, L1, L2, 70, 200 / 360, 1.8, 2.6)
    deck(*T_L, L2, 2.4, 8.6, [(a_LC, 9), (e, 14)])
    for deg, r, yaw in ((205, 5.6, 65), (330, 5.6, -60)):
        x, z = rot(deg, r, T_L)
        hut(x, L2, z, yaw, 4.4, 3.6)
    for deg in (180, 20):  # open workshops
        x, z = rot(deg, 5.6, T_L)
        with at((x, L1, z), -deg + 90):
            for sx in (-1, 1):
                for sz in (-1, 1):
                    beam("wood", (sx * 2.1, 0, sz * 1.5), (sx * 2.1, 2.5, sz * 1.5), 0.18, tint=OAK_D, col=True)
            shingles(-2.1, 2.1, -1.5, 1.5, 2.5, 1.2, 0.6, THATCH)
            block("wood", (0, 0.45, -0.7), (3.2, 0.9, 0.8), None, 0.04, OAK, 0.01, True)
            crate(-1.4, 0, 0.9, 0.6)
            barrel(1.4, 0, 0.8, 0.8)
    # tree with the long winding stair
    s = spiral(*T_C, 6.4, g, C2, 80, 1.7, 1.8, 2.4)
    deck(*T_C, C2, 2.4, 5.6, [(ang(T_C, T_L), 12), (ang(T_C, T_M), 12), (s, 24)])
    # market tree
    deck(*T_M, M1, 3.0, 11.0, [(ang(T_M, T_L), 8), (ang(T_M, T_R), 8), (110, 9)], 20)
    b, t = rot(110, 24.5, T_M), rot(110, 10.9, T_M)
    steps(b, t, gy(*b), M1, 2.6, True, wood=True)
    for i in range(10):  # patched tent round the trunk
        a0, a1 = math.tau * i / 10, math.tau * (i + 1) / 10
        P = lambda a, r, y: (T_M[0] + math.cos(a) * r, y, T_M[1] + math.sin(a) * r)  # noqa: E731
        awning([P(a0, 2.6, M1 + 5.6), P(a1, 2.6, M1 + 5.6), P(a0, 9.4, M1 + 2.7 + 0.25 * (i % 2)), P(a1, 9.4, M1 + 2.7 + 0.25 * ((i + 1) % 2))], ("cloth_ochre", "cloth_teal", "cloth_rust", "cloth_ochre", "cloth_plum")[i % 5], 0.25, 4, 4)
        q = P(a0, 9.3, M1)
        beam("wood", q, (q[0], M1 + 2.9, q[2]), 0.13, tint=OAK_D, col=True)
        if i not in (3, 8):
            am = (a0 + a1) / 2
            c = P(am, 6.6, M1)
            with at(c, 90 - math.degrees(am)):
                block("wood", (0, 0.45, 0), (2.8, 0.9, 0.8), None, 0.04, OAK, 0.01, True)
                goods(-1.3, 0, 0.98, 0, np.eye(3), np.zeros(3), kit.FRUIT)
                goods(0, 1.3, 0.98, 0, np.eye(3), np.zeros(3), kit.FRUIT)
                for k in range(3):
                    beam("wood", (-0.9 + k * 0.9, 2.9, -0.4), (-0.9 + k * 0.9, 2.5, -0.4), 0.03, tint=OAK_D, bevel=0)
                    lathe("clay", (-0.9 + k * 0.9, 1.95, -0.4), [(0.03, 0), (0.12, 0.2), (0.05, 0.55)], 6, jit(rng.choice(kit.FRUIT), 0.1))
        if i % 3 == 0:
            q = P(a0 + 0.3, 9.9, M1)
            barrel(*q, 0.9)
    deck(*T_M, M2, 2.8, 8.2, [(ang(T_M, T_C), 9), (ang(T_M, T_R), 9), (ang(T_M, T_2), 9)])
    for deg, yaw in ((130, -35), (330, 125 + 180)):
        x, z = rot(deg, 5.4, T_M)
        hut(x, M2, z, yaw, 4.6, 3.6)
    # right tree
    deck(*T_R, R1, 2.6, 8.2, [(ang(T_R, T_M), 9), (150, 12)])
    spiral(*T_R, 9.1, g, R1, 150 - 170, 170 / 360, 1.8, 2.6)
    x, z = rot(290, 5.4, T_R)
    hut(x, R1, z, 200, 5.0, 4.0)
    deck(*T_R, R2, 2.4, 8.0, [(ang(T_R, T_M), 9)])
    x, z = rot(20, 5.3, T_R)
    hut(x, R2, z, 250, 5.0, 4.0)
    # near left tree
    deck(*T_B, B1, 2.6, 9.2, [(ang(T_B, T_L), 8), (60, 13)])
    b, t = rot(60, 18.0, T_B), rot(60, 9.1, T_B)
    steps(b, t, gy(*b), B1, 2.4, True, wood=True)
    x, z = rot(215, 5.9, T_B)
    hut(x, B1, z, 65, 6.0, 4.8, room="mistwood_hut")
    for k in range(3):
        q = rot(120 + k * 12, 7.4, T_B)
        barrel(q[0], B1, q[1], 1.0)
    # trees behind
    deck(*T_1, A1, 2.0, 6.8, [(ang(T_1, T_L), 11)])
    x, z = rot(200, 4.4, T_1)
    hut(x, A1, z, 60, 4.2, 3.4)
    deck(*T_2, D2, 2.0, 6.8, [(ang(T_2, T_M), 11)])
    x, z = rot(0, 4.4, T_2)
    hut(x, D2, z, -90, 4.2, 3.4)
    # bridges
    link(T_L, 8.6, L1, T_M, 11.0, M1, 1.5)
    link(T_B, 9.2, B1, T_L, 8.6, L1, 0.8)
    link(T_L, 8.6, L2, T_C, 5.6, C2, 0.9)
    link(T_C, 5.6, C2, T_M, 8.2, M2, 0.9)
    link(T_M, 8.2, M2, T_R, 8.0, R2, 0.9)
    link(T_M, 11.0, M1, T_R, 8.2, R1, 0.5)
    link(T_1, 6.8, A1, T_L, 8.6, L1, 1.0)
    link(T_2, 6.8, D2, T_M, 8.2, M2, 1.0)
    # rope with a pulley from the high deck to its post
    p = Vector((*rot(48, 8.4, T_L), 0))
    top, foot = Vector((p.x, L2 + 1.6, p.y)), Vector((9, g + 4.2, 37))
    beam("wood", top, foot, 0.05, tint=(0.70, 0.56, 0.38), bevel=0)
    beam("wood", (9, g - 0.5, 37), (9, g + 4.6, 37), 0.5, tint=OAK_D, bevel=0.08, col=True)
    for i in range(5):
        block("wood", (9, g + 0.45, 35.4 + i * 0.8), (3.6, 0.16, 0.76), None, 0.02, jit(OAK, 0.12))
    block(None, (9, g + 0.2, 37), (3.6, 0.6, 4.0), col=True)
    for s in (-1, 1):
        beam("wood", (9 + s * 1.6, g + 0.5, 38.4), (9, g + 3.6, 37), 0.09, tint=(0.70, 0.56, 0.38), bevel=0)
    # ground: gardens, sheds, washing line, lamps
    for x, z, w, d, yaw, rows, f in ((-9, 20, 6.5, 4.5, -12, 4, True), (3, 8, 5.5, 4, 10, 3, True), (27, 30, 7.5, 5, -14, 4, True), (37, 38, 6, 4, -14, 3, True), (-27, -14, 5, 3.5, 20, 3, False)):
        bed(x, z, w, d, yaw, rows, fence_=f)
    cottage(-14, g, -12, 40, 5.0, 4.0, 1, THATCH, porch=False, chimney=False)
    cottage(3, g, -8, 20, 5.0, 4.0, 1, THATCH, porch=False, chimney=True)
    cottage(31, g, -16, -40, 5.0, 4.0, 1, SHINGLE, porch=False, chimney=False)
    for s in (0, 1):
        beam("wood", (24 + s * 5, g, 8 + s * 1), (24 + s * 5, g + 2.4, 8 + s * 1), 0.14, tint=OAK_D, col=True)
    beam("wood", (24, g + 2.2, 8), (29, g + 2.2, 9), 0.03, tint=(0.7, 0.6, 0.45), bevel=0)
    for i, c in enumerate(("cloth_plum", "cloth_teal", "cloth_ochre", "cloth_rust")):
        kit.banner(24.8 + i * 1.1, g + 2.15, 8.15 + i * 0.22, -11, 1.1, 0.75, c)
    for i, (x, z) in enumerate(((-2, 2), (10, 22), (-24, 22), (20, 42), (-6, 40), (28, -2), (6, -16))):
        lamp(x, z, rng.uniform(0, 360), None, i % 2 == 0)
    for x, z in ((-28, 12), (-26, 14), (25, 3), (14, 6), (-33, 40)):
        (barrel if rng.random() < 0.5 else crate)(x, g, z, 0.9)
    fire(22, 10)
    for x, z, s in ((-34, 6, 1.0), (50, 4, 0.9), (-12, 46, 0.9), (48, 34, 1.0), (30, -40, 0.8), (-30, -34, 1.1), (12, -38, 0.7)):
        plant("shrub", x, z, s)


# ---------------------------------------------------------------- Mirror lagoon (picture 3)
def lagoon():
    for deg, r, s in ((200, 34, 4.4), (243, 33, 5.2), (283, 33.5, 7.0), (325, 35, 5.6), (5, 37, 3.0), (150, 35, 2.8), (175, 36.5, 1.6), (30, 34.5, 1.6), (262, 36, 2.0), (305, 36.5, 2.2)):
        x, z = rot(deg, r)
        crystals(x, z, s, max(gy(x, z), 1.2) - 0.1, 9 if s > 2 else 6)
        for k in range(4):  # rocks along the bank under them
            q = rot(deg + rng.uniform(-9, 9), r - rng.uniform(2.5, 5.0))
            w = rng.uniform(1.2, 2.4)
            boulder("lg%d_%d" % (deg, k), (q[0], 0.7, q[1]), (w * 1.2, w * 0.7, w), deg * 5 + k, 2, True, "wet")
        LANTERNS.append(Vector((x, 4.5, z)))
    # Stone pier
    a, b = Vector((-7.0, 1.55, 35.0)), Vector((-3.0, 1.55, 14.0))
    d = (b - a).normalized()
    s = d.cross(UP)
    n = 11
    for i in range(n):
        for k in range(3):
            p = a + d * ((b - a).length * (i + 0.5) / n) + s * ((k - 1) * 1.55)
            block("stone", p - UP * 0.2, ((b - a).length / n - 0.05, 0.42, 1.5), [d, UP, s], 0.06, moss_jit(PALE_G, 0.08, 0.25), 0.02)
    block(None, (a + b) / 2 - UP * 0.25, ((b - a).length, 0.5, 4.7), [d, UP, s], col=True)
    for t in (0.0, 0.33, 0.66, 1.0):
        for sg in (-1, 1):
            p = a.lerp(b, t) + s * sg * 2.6
            block("stone", p - UP * 0.4, (1.1, 3.4 if t in (0.0, 1.0) else 2.9, 1.1), [d, UP, s], 0.12, moss_jit(GREY, 0.07, 0.25), 0.03, True)
            block("stone", p + UP * (1.45 if t in (0.0, 1.0) else 1.2), (1.3, 0.3, 1.3), [d, UP, s], 0.09, moss_jit(PALE_G, share=0.5))
    e = a - d * 4.4
    steps((e.x, e.z), (a.x, a.z), gy(e.x, e.z) - 0.05, 1.55, 4.6, False)
    for deg, k, s in ((222, "gianta", 1.0), (172, "giantb", 1.2), (318, "gianta", 1.2), (352, "giantb", 1.0), (264, "giantb", 1.2), (112, "gianta", 0.8), (28, "giantb", 1.2)):
        x, z = rot(deg, 47 + (deg % 7))
        plant(k, x, z, s)
        if deg != 112:
            for i in range(6):  # roots over the bank into the water
                a = deg + rng.uniform(-13, 13)
                P = [(*rot(deg + (a - deg) * 0.25, 45.5 + deg % 7), 2.6), (*rot(a, 40), 1.9 + rng.uniform(0, 1.0)), (*rot(a + rng.uniform(-3, 3), 35.5), 1.5 + rng.uniform(0, .8)), (*rot(a + rng.uniform(-5, 5), 31.5), 0.5), (*rot(a + rng.uniform(-6, 6), 29), -1.2)]
                roots([(p[0], max(p[2], gy(p[0], p[1]) + 0.2) if k < 3 else p[2], p[1]) for k, p in enumerate(P)], rng.uniform(0.35, 0.6), 0.10)
    ring = ((204, 53), (190, 61), (236, 57), (250, 63), (276, 56), (292, 62), (304, 52), (334, 58), (344, 63), (6, 55), (14, 63), (38, 60), (160, 58), (148, 52), (130, 60), (54, 55), (176, 66), (222, 68), (264, 70), (318, 66), (0, 70))
    for i, (deg, r_) in enumerate(ring):  # a dense, dark wood all round
        x, z = rot(deg, r_)
        c_ = vland.CENTRES["crystal_lagoon"]
        if vland.road_mask(np.array([x + c_[0]]), np.array([z + c_[1]]), 4.0)[0] < 0.05 and math.hypot(x + 28, z - 50) > 9:
            plant(("gianta", "giantb", "tree")[i % 3], x, z, (1.2, 1.0, 1.1)[i % 3])
    for a, b, h0, h1 in ((222, 264, 15, 13), (264, 318, 14, 16), (318, 352, 16, 12), (172, 222, 12, 15), (352, 388, 13, 14)):  # long vines from tree to tree
        p, q = Vector((rot(a, 45)[0], h0, rot(a, 45)[1])), Vector((rot(b, 45)[0], h1, rot(b, 45)[1]))
        for k in range(3):
            sag = rng.uniform(3.5, 7.5)
            o = rng.uniform(-1.5, 1.5)
            L_ = [p.lerp(q, t) - UP * (sag * 4 * t * (1 - t) + o * t) for t in np.linspace(0, 1, 9)]
            roots([tuple(v) for v in L_], 0.09, 0.07, 4)
            for t in (0.2, 0.36, 0.5, 0.64, 0.8):
                v = p.lerp(q, t) - UP * (sag * 4 * t * (1 - t) + o * t)
                creeper(v.x, v.y, v.z, rng.uniform(0, 180), rng.uniform(1.4, 2.4), rng.uniform(2.0, 4.0), "vine", 0.0)
    for i in range(44):
        x, z = rot(rng.uniform(0, 360), rng.uniform(37, 46))
        if not (60 < math.degrees(math.atan2(z, x)) % 360 < 125):
            plant(rng.choice(("shrub", "shrub", "rocks_a")), x, z, rng.uniform(0.6, 1.1))
    lamp(-13, 38, 30)
    lamp(1, 38, 150, light=False)


# ---------------------------------------------------------------- High Elder Monoliths (picture 6)
def monoliths():
    y = 24.0
    n = 9
    for i in range(n):
        deg = 62 + 180 / n + 360 * i / n
        x, z = rot(deg, 1.0)
        x, z = x * 20, z * 17
        h = (9.5, 12, 8.5, 14.5, 16, 15, 12.5, 9.5, 8.0)[i]
        yaw = 90 - math.degrees(math.atan2(-z, -x))
        monolith(x, y - 0.7, z, h, 3.4, 2.0, yaw_axes(yaw), i)
        for k in range(2):
            q = rot(deg + (13 if k else -14), 1.0)
            if rng.random() < 0.75:
                monolith(q[0] * 20.5, y - 0.4, q[1] * 17.5, rng.uniform(1.4, 3.0), 1.3, 1.0, yaw_axes(yaw + 20 * k), i + k, False)
    for i in range(30):  # worn flags of the circle
        q = rot(i * 47, rng.uniform(1.5, 14))
        block("stone", (q[0], y + 0.10, q[1]), (rng.uniform(1.2, 2.2), 0.2, rng.uniform(1.0, 1.8)), yaw_axes(rng.uniform(0, 90)), 0.06, moss_jit(PALE_G, share=0.45), 0.03)
    lathe("stone", (0, y, 0), [(2.6, 0), (2.6, 0.35), (2.2, 0.5)], 14, moss_jit(PALE_G, share=0), True)
    rune(0.0, y + 0.9, 0.0, 0, 0.7, 2)
    b, t = (27.0, 47.0), (14.0, 24.5)
    steps(b, t, gy(*b), y + 0.1, 5.4)
    for i in range(1, 8):  # heavy piers carry the stair
        k = i / 8
        px, pz, py = b[0] + (t[0] - b[0]) * k, b[1] + (t[1] - b[1]) * k, gy(*b) + (y + 0.1 - gy(*b)) * k - 0.9
        ax = yaw_axes(90 - math.degrees(math.atan2(t[1] - b[1], t[0] - b[0])))
        low = gy(px, pz) - 1
        if py - low > 1.5:
            for q in range(max(1, round((py - low) / 1.7))):
                h_ = (py - low) / max(1, round((py - low) / 1.7))
                block("stone", (px, low + h_ * (q + 0.5), pz), (5.9 + 0.12 * (q % 2), h_ - 0.04, 3.6), ax, 0.12, moss_jit(GREY_D if q % 3 else GREY, 0.08, 0.3), 0.04, True)
    for x, z in ((21.5, 47.5), (32.5, 45.0)):
        lamp_shrine(x, gy(x, z) + 0.2, z, 0.8)
    for deg in range(0, 360, 24):
        if abs(deg - 62) < 24:
            continue
        q = rot(deg, 1.0)
        plant(rng.choice(("shrub", "shrub", "rocks_b", "shrub")), q[0] * rng.uniform(43, 50), q[1] * rng.uniform(37, 44), rng.uniform(0.8, 1.5))
    for x, z, k, s in ((-56, 26, "gianta", 1.2), (60, 16, "giantb", 1.2), (-50, -34, "giantb", 1.2), (8, -54, "gianta", 1.2), (52, -30, "gianta", 1.0)):
        plant(k, x, z, s)


# ---------------------------------------------------------------- Emerald terraces (picture 2)
def factor(a):
    return 1 + 0.05 * math.sin(a * 5 + 0.6) + 0.03 * math.sin(a * 9)


def tp(deg, r):
    """Point on the terraced hill: r counts in the stretched distance of virelia_land.town_r."""
    a = math.radians(deg)
    q = r / factor(a)
    return math.cos(a) * q, math.sin(a) * q


def crop_rows(d0, d1, r0, r1, y, rows):
    """Curved green rows along a terrace, with a fence outside."""
    for k in range(rows):
        r = r0 + (r1 - r0) * (k + 0.5) / rows
        n = max(3, round(math.radians(d1 - d0) * r / 0.95))
        for i in range(n):
            x, z = tp(d0 + (d1 - d0) * (i + 0.5) / n, r)
            plant("crop", x, z, rng.uniform(1.1, 1.6), y=y + 0.18)
        m = max(2, round(n / 3))
        for i in range(m):
            a, b = tp(d0 + (d1 - d0) * i / m, r), tp(d0 + (d1 - d0) * (i + 1) / m, r)
            beam("clay", (a[0], y + 0.08, a[1]), (b[0], y + 0.08, b[1]), 0.85, 0.34, (0.33, 0.235, 0.16), 0.08)
    m = max(2, round((d1 - d0) / 7))
    timber_rail([(p[0], y, p[1]) for p in (tp(d0 + (d1 - d0) * i / m, r1 + 0.9) for i in range(m + 1))], 0.95)


def terraces():
    Y = [s[1] for s in vland.TOWN_STEPS]
    R = [s[0] for s in vland.TOWN_STEPS]
    ways = {0: (8, 62), 1: (30, 88), 2: (46, 104), 3: (40, 92)}  # stairs down from each terrace
    for i in range(4):  # stone retaining walls
        r = R[i]
        n = round(r * 3.0 / 4.2)
        for k in range(n):
            d0, d1 = -46 + 180 * k / n, -46 + 180 * (k + 1) / n
            mid = (d0 + d1) / 2
            if any(abs(mid - w) < 190 / r + 90 / n for w in ways[i]):
                continue
            a, b = tp(d0 - 0.3, r + 0.3), tp(d1 + 0.3, r + 0.3)
            q = tp(mid, r + 4)
            wall(a, b, max(min(gy(*q), Y[i] - 2), Y[i + 1]) - 0.8, Y[i] + 0.25, 1.3, 0.95, (0.60, 0.57, 0.47))
            if rng.random() < 0.3:
                o = tp(mid, r + 1.35)
                creeper(o[0], Y[i] + 0.3, o[1], 90 - mid, 2.8, min(3.4, Y[i] - Y[i + 1]), "vine", 0.15)
        for w in ways[i]:
            run = (Y[i] - Y[i + 1]) * 1.75
            steps(tp(w, r + run - 1), tp(w, r - 1.2), Y[i + 1], Y[i], 3.6)
            for s in (-1, 1):
                q = tp(w + s * 200 / r, r - 2.0)
                lamp(q[0], q[1], rng.uniform(0, 360), Y[i], s > 0)
    # Manor with its watch tower on top
    cottage(-6, Y[0], -8, 38, 13, 8.5, 2, chimney=True, rise=0.5, stone=1.4, room="ranger_lodge")
    with at((-6, Y[0], -8), 38):
        cottage(5.2, 0, 4.6, 0, 6.5, 6.5, 2, chimney=False, porch=False, rise=0.62, stone=1.4)
        cottage(-9.6, 0, 1.0, 0, 6.0, 5.5, 1, chimney=False, rise=0.5)
        gridbox("stone", (7.4, -1.5, -8.2), (11.6, 11.0, -4.0), 1.6, GREY, 0.08, True)
        for k in range(12):
            for sx in (7.4, 11.6):
                for sz in (-8.2, -4.0):
                    block("stone", (sx, -0.2 + k * 0.95, sz), (0.9 if k % 2 else 0.6, 0.88, 0.6 if k % 2 else 0.9), None, 0.07, moss_jit(PALE_G), 0.02)
        block("wood", (9.5, 11.1, -6.1), (6.2, 0.25, 6.2), None, 0.04, OAK_D, 0, True)
        for sx in (-1, 1):
            for sz in (-1, 1):
                beam("wood", (9.5 + sx * 2.6, 11.1, -6.1 + sz * 2.6), (9.5 + sx * 2.6, 14.4, -6.1 + sz * 2.6), 0.28, tint=OAK_D, bevel=0)
        timber_rail([(9.5 + a * 2.8, 11.2, -6.1 + b * 2.8) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))])
        for s in range(4):  # hipped roof
            ax = yaw_axes(90 * s)
            for k in range(5):
                w, t = 7.4 * (1 - k / 5.2), k / 5
                c = np.array([0, 14.5 + k * 0.52 + 0.2, 3.5 * (1 - t) - 0.35]) @ ax + np.array([9.5, 0, -6.1])
                n2 = Vector((0, 0.8, 0.6))
                block("wood", c, (w, 0.10, 0.92), [Vector(np.array([1, 0, 0]) @ ax), Vector(np.array(n2) @ ax), Vector(np.array([0, -0.6, 0.8]) @ ax)], 0, jit(SHINGLE, 0.1))
        for q in (7.36, 11.64):
            window(q, 7.5, -6.1, -90 if q < 9 else 90, 0.8, 1.1, False)
        window(9.5, 7.5, -3.95, 0, 0.8, 1.1, False)
    for i in range(12):  # fence on the hill top
        d0, d1 = -44 + i * 14, -44 + (i + 1) * 14
        if not any(d0 - 4 < w < d1 + 4 for w in ways[0]):
            timber_rail([(p[0], Y[0], p[1]) for p in (tp(d0, 25.3), tp(d1, 25.3))])
    garland((-14, Y[0] + 4.5, 6), (-25, Y[0] + 3.5, 14), 7)
    garland((6, Y[0] + 6, -14), (18, Y[0] + 5, -12), 6)
    # Speeder terrace of old concrete in the west
    with at((-34, 0, 16), 12):
        gridbox("bone", (-11, 6.5, -8), (11, 12.6, 8), 2.4, (0.62, 0.62, 0.58), 0.0, True)
        for s in (-1, 1):
            for k in range(6):
                block("bone", (-9.2 + k * 3.66, 11.6, s * 8.05), (3.3, 1.9, 0.6), None, 0.10, jit((0.56, 0.57, 0.53), 0.06))
        block("bone", (0, 13.2, -7.6), (22, 1.2, 0.7), None, 0.1, (0.60, 0.60, 0.56), 0, True)
        for x in (-6, 0, 6):
            for s in (-1, 1):
                block("clay", (x + s * 1.9, 12.64, 1), (0.16, 0.03, 9), None, 0, (0.86, 0.66, 0.26))
        for x, z in ((8, -5), (6.4, -5.6), (8.6, -3.4), (-9, -5.8)):
            crate(x, 12.6, z, 1.1, rng.uniform(0, 30), "metal" if x < 0 else "wood")
    a, b = Vector((-22, 12.6, 13)), Vector((-15, 13.0, 10))
    steps((-15.0, 10.0), (-22.6, 13.0), 13.0, 12.6, 4.5, False)
    # Landing pad beside the lake
    px, pz = 55, -19
    lathe("bone", (px, -4, pz), [(6.5, 0), (6.5, 7.2), (10.2, 8.6), (10.2, 9.6), (9.9, 9.7)], 28, (0.62, 0.62, 0.57), True)
    n = 32
    for rr, w in ((7.6, 0.3), (3.8, 0.2)):
        v = [(px + math.cos(math.tau * i / n) * q, 5.74, pz + math.sin(math.tau * i / n) * q) for i in range(n) for q in (rr, rr + w)]
        bk("clay").add(v, [(2 * i, 2 * i + 1, (2 * i + 3) % (2 * n), (2 * i + 2) % (2 * n)) for i in range(n)], (0.86, 0.60, 0.26))
    for i in range(12):
        q = rot(i * 30, 9.7, (px, pz))
        lathe("glow", (q[0], 5.7, q[1]), [(0.14, 0), (0.16, 0.15), (0.04, 0.3)], 6)
    q = rot(150, 16.5, (px, pz))
    p = rot(150, 9.6, (px, pz))
    steps(q, p, gy(*q), 5.7, 3.4)
    # Market on the second terrace
    for d, r, cloth in ((50, 32, "cloth_rust"), (72, 32.5, "cloth_ochre"), (80, 40.5, "cloth_teal"), (52, 41, "cloth_ochre"), (40, 33, "cloth_teal"), (22, 40, "cloth_rust"), (100, 34, "cloth_plum")):
        x, z = tp(d, r)
        stall(x, Y[1], z, 90 - d + (180 if r > 38 else 0), cloth, 4.0)
    for d, r in ((45, 38), (60, 34), (90, 39), (30, 31), (15, 34)):
        x, z = tp(d, r)
        (barrel if d % 2 else crate)(x, Y[1], z, 0.9)
    crop_rows(-38, 2, 30, 44, Y[1], 5)
    crop_rows(106, 128, 30, 44, Y[1], 5)
    # Third terrace: thatched houses, fields
    x, z = tp(14, 57)
    cottage(x, Y[2], z, 60, 6.5, 5.2, 1, THATCH, porch=False)
    crop_rows(42, 76, 50, 65, Y[2], 5)
    x, z = tp(104 + 12, 58)
    cottage(x, Y[2], z, -30, 9, 7, 2)
    x, z = tp(133, 56)
    cottage(x, Y[2], z, -45, 9, 6.5, 1)
    for d, r_, yaw, w, dd_, fl, roof, i in ((-14, 57, -60, 9, 7, 2, SHINGLE, 2), (-34, 57, -100, 8, 6, 1, THATCH, 2), (30, 59, 50, 8, 6.5, 2, SHINGLE, 2), (36, 80, 40, 9, 7, 2, THATCH, 3), (0, 80, 80, 9, 7, 1, SHINGLE, 3),
                                             (128, 79, -40, 9, 7, 2, SHINGLE, 3), (102, 82, -10, 8, 6, 1, THATCH, 3), (110, 100, -20, 10, 7, 2, SHINGLE, 4), (126, 103, -36, 8, 6, 1, THATCH, 4), (-18, 41, -70, 7, 5.5, 1, THATCH, 1), (66, 104, 14, 9, 7, 2, SHINGLE, 4)):
        x, z = tp(d, r_)
        cottage(x, Y[i], z, 90 - d if yaw is None else yaw, w * 1.1, dd_ * 1.1, fl, roof, chimney=roof is SHINGLE)
        for k in range(3):
            q = rot(k * 47 + d, w * 0.5 + 3.4, (x, z))
            (barrel if k % 2 else crate)(q[0], Y[i], q[1], 0.8)
    for d in range(-40, 134, 9):  # lamps, haystacks and poles of beans along the way of every terrace
        for i in (1, 2, 3):
            if (d + i * 7) % 4 == 0 and not any(abs(d - w) < 8 for w in ways[i]):
                x, z = tp(d, R[i] - 2.5)
                lamp(x, z, rng.uniform(0, 360), Y[i], False)
    for d, i in ((44, 3), (50, 3), (118, 2), (124, 2), (-22, 2), (-26, 3)):
        x, z = tp(d, R[i] - 6)
        for k in range(5):
            q = (x + k * 1.5 - 3, z + (k % 2) * 0.9)
            for t in range(3):
                e = rot(t * 120, 0.5, q)
                beam("wood", (e[0], Y[i], e[1]), (q[0], Y[i] + 2.1, q[1]), 0.06, tint=OAK, bevel=0)
            plant("crop", q[0], q[1], 1.9, y=Y[i])
    # Fourth terrace
    x, z = tp(114, 79)
    cottage(x, Y[3], z, -24, 9, 7, 2, THATCH)
    crop_rows(8, 28, 71, 88, Y[3], 6)
    crop_rows(-36, -8, 71, 88, Y[3], 6)
    crop_rows(54, 78, 71, 88, Y[3], 6)
    for d in (125, 131):
        x, z = tp(d, 78)
        bed(x, z, 6, 4, -d, 3, fence_=True)
    # Quay with piers, cranes and boats
    x, z = tp(60, 99)
    cottage(x, Y[4], z, 30, 7, 5.5, 1, THATCH, porch=False)
    x, z = tp(75, 100)
    stall(x, Y[4], z, 0, "cloth_rust", 5.0)
    for d0 in range(-2, 56, 6):  # quay wall and flags
        a, b = tp(d0, 109), tp(d0 + 6.2, 109)
        wall(a, b, vland.LOW - 1.8, Y[4] + 0.05, 1.6, 0.9, GREY)
        for k in range(4):
            p0, p1 = tp(d0 + 1.5, 94 + k * 4), tp(d0 + 4.5, 94 + k * 4)
            for q in (p0, p1):
                block("stone", (q[0], Y[4] + 0.02, q[1]), (rng.uniform(2.4, 3.6), 0.2, rng.uniform(2.2, 3.2)), yaw_axes(-d0 + rng.uniform(-9, 9)), 0.05, moss_jit(PALE_G, 0.08, 0.2), 0.03)
    for d, L, w in ((8, 23, 4.0), (24, 21, 4.6), (39, 24, 4.0)):
        a, b = tp(d, 108.5), tp(d, 108.5 + L)
        A, B_ = Vector((a[0], Y[4] - 0.35, a[1])), Vector((b[0], Y[4] - 0.35, b[1]))
        dd = (B_ - A).normalized()
        s = dd.cross(UP)
        n = round((B_ - A).length / 0.55)
        for i in range(n):
            block("wood", A + dd * ((B_ - A).length * (i + 0.5) / n), ((B_ - A).length / n - 0.03, 0.14, w + rng.uniform(-.12, .12)), [dd, UP, s], 0, jit(OAK, 0.16))
        block(None, (A + B_) / 2 - UP * 0.2, ((B_ - A).length, 0.5, w), [dd, UP, s], col=True)
        for i in range(5):
            for sg in (-1, 1):
                p = A.lerp(B_, i / 4) + s * sg * (w / 2 - 0.1)
                beam("wood", p - UP * 5.0, p + UP * (1.0 if i % 2 == 0 else 0.1), 0.34, tint=OAK_D, bevel=0.04)
        for k, (t, sg) in enumerate(((0.45, 1), (0.8, -1))):
            p = A.lerp(B_, t) + s * sg * (w / 2 + 1.7)
            boat(p.x, vland.LOW + 0.05, p.z, math.degrees(math.atan2(-dd.z, dd.x)) + rng.uniform(-8, 8), rng.uniform(0.85, 1.1), k == 0 and d == 24)
        for k in range(3):
            q = A.lerp(B_, rng.uniform(0.5, 0.95)) + s * rng.uniform(-1.2, 1.2)
            crate(q.x, Y[4] - 0.28, q.z, 0.7, rng.uniform(0, 40))
    for d, yaw in ((16, -10), (32, -30)):
        x, z = tp(d, 105.5)
        wood_crane(x, Y[4], z, yaw)
    for d, r in ((20, 100), (46, 103), (12, 98), (50, 97)):
        x, z = tp(d, r)
        crate(x, Y[4], z, 1.0, rng.uniform(0, 50))
        barrel(x + 1.2, Y[4], z + 0.4)
    # Mill stream down the terraces
    dg = 95.5
    prev = 24.5
    for i in range(5):
        r0, r1 = prev, R[i] + 0.8
        y = Y[i] + 0.25
        if i:
            a, b = tp(dg, r0), tp(dg, r1)
        else:
            a, b = tp(dg, 20), tp(dg, r1)
        stream((a[0], y, a[1]), (b[0], y, b[1]), 2.2)
        if i < 4:
            f = tp(dg, r1 + 1.0)
            stream((b[0], y, b[1]), (f[0], Y[i + 1] + 0.25, f[1]), 2.0, True)
            prev = r1 + 0.9
    for d, r, i in ((96, 37, 1), (95, 60, 2), (95, 82, 3)):  # small bridges
        x, z = tp(dg, r)
        for k in range(9):
            t = (k - 4) / 4.5
            block("wood", (x + math.cos(math.radians(dg + 90)) * t * 2.9, Y[i] + 0.62 + 0.55 * math.cos(t * 1.4), z + math.sin(math.radians(dg + 90)) * t * 2.9), (0.68, 0.14, 2.6), yaw_axes(-(dg + 90)), 0, jit(OAK, 0.14))
        block(None, (x, Y[i] + 0.85, z), (5.4, 0.4, 2.6), yaw_axes(-(dg + 90)), col=True)
        for s in (-1, 1):
            q = [Vector((x, 0, z)) + Vector((math.cos(math.radians(dg + 90)), 0, math.sin(math.radians(dg + 90)))) * t * 2.9 + Vector((math.cos(math.radians(dg)), 0, math.sin(math.radians(dg)))) * s * 1.25 + UP * (Y[i] + 0.65 + 0.55 * math.cos(t * 1.4)) for t in (-1, -0.5, 0, 0.5, 1)]
            timber_rail(q, 0.9, 3, col=False)
    # Two giants above the manor, smaller trees by the water
    for x, z, k, s in ((-12, -31, "gianta", 1.2), (-60, -36, "gianta", 1.2), (4, -44, "giantb", 1.2), (20, -34, "gianta", 1.0), (-46, 34, "giantb", 1.2), (-52, -6, "giantb", 1.0)):
        plant(k, x, z, s)
    for d, r in ((-24, 96), (2, 100), (-40, 58), (110, 104), (128, 98), (84, 104)):
        x, z = tp(d, r)
        plant("tree", x, z, 0.75)
    for i in range(40):
        d = rng.uniform(-44, 132)
        i_ = rng.randrange(4)
        if any(abs(d - w) < 9 for w in ways[i_]) or abs(d - dg) < 6:
            continue
        x, z = tp(d, R[i_] + 2.4)
        plant("shrub", x, z, rng.uniform(0.45, 0.8), y=Y[i_ + 1])


def stream(a, b, w, fall=False):
    """Channel of water between stone edges, or a fall. The vertex colour tells the water shader foam, flow and depth."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    f = Vector((d.x, 0, d.z)).normalized()
    s = f.cross(UP)
    n = max(4, round((b - a).length / 0.8))
    v, t = [], []
    for i in range(n + 1):
        q = i / n
        p = a.lerp(b, q)
        if fall:
            p = Vector((a.x + (b.x - a.x) * q ** 0.5, a.y + (b.y - a.y) * q ** 1.7, a.z + (b.z - a.z) * q ** 0.5))
        for k in range(4):
            v.append(p + s * w * (k / 3 - 0.5) + UP * 0.12)
            t.append((0.75 if fall else 0.10 + 0.5 * (q < 0.2), 0.5 + f.x * 0.5, 0.5 + f.z * 0.5))
    bk("water").add(v, [(i * 4 + k, (i + 1) * 4 + k, (i + 1) * 4 + k + 1, i * 4 + k + 1) for i in range(n) for k in range(3)], t)
    if not fall:
        m = max(1, round((b - a).length / 1.4))
        for sg in (-1, 1):
            for i in range(m):
                p = a.lerp(b, (i + 0.5) / m) + s * sg * (w / 2 + 0.3)
                block("stone", p, ((b - a).length / m - 0.04, 0.85, 0.65), [f, UP, s], 0.08, moss_jit(GREY, 0.08, 0.3), 0.02)
        block(None, (a + b) / 2 - UP * 0.2, ((b - a).length, 0.3, w + 1.2), [f, UP, s], col=True)


def boat(x, y, z, yaw, s=1.0, mast=False):
    ax = yaw_axes(yaw)
    c = np.array([x, y, z])
    st = np.linspace(-1, 1, 9)
    V = []
    for t in st:
        w = 1.05 * (1 - abs(t) ** 2.6)
        rise = 0.35 * t * t
        V.append([(t * 3.0, 0.55 + rise, w), (t * 2.85, 0.05 + rise * 0.6, w * 0.75), (t * 2.6, -0.28 + rise * 0.5, 0), (t * 2.85, 0.05 + rise * 0.6, -w * 0.75), (t * 3.0, 0.55 + rise, -w)])
    v = [c + (np.array(p) * s) @ ax for r_ in V for p in r_]
    f = [(i * 5 + k, i * 5 + k + 1, (i + 1) * 5 + k + 1, (i + 1) * 5 + k) for i in range(8) for k in range(4)]
    bk("wood").add(v + v, f + [tuple(q + len(v) for q in reversed(p)) for p in f], OAK_D, [(p[0], p[1]) for p in v] * 2)
    for i in range(8):
        for k in (0, 4):
            beam("wood", v[i * 5 + k], v[(i + 1) * 5 + k], 0.10 * s, tint=OAK, bevel=0)
    for t in (-0.45, 0.1, 0.55):
        block("wood", c + (np.array([t * 3, 0.42, 0]) * s) @ ax, (0.35 * s, 0.07, 1.75 * s), ax, 0, OAK)
    if mast:
        block("wood", c + np.array([0.4, 0.75, 0]) @ ax, (1.6, 0.7, 1.0), ax, 0.04, jit(LIME))
        beam("wood", c, c + np.array([0, 3.6, 0]), 0.12, tint=OAK_D)


def wood_crane(x, y, z, yaw):
    with at((x, y, z), yaw):
        block("wood", (0, 0.2, 0), (2.4, 0.4, 2.4), None, 0.05, OAK_D, 0, True)
        beam("wood", (0, 0.2, 0), (0, 4.4, 0), 0.4, tint=OAK_D, col=True)
        beam("wood", (-0.6, 1.4, 0), (5.2, 6.0, 0), 0.3, tint=OAK, bevel=0.04)
        beam("wood", (0, 4.3, 0), (5.0, 5.9, 0), 0.08, tint=(0.7, 0.56, 0.38), bevel=0)
        for s in (-1, 1):
            beam("wood", (-1.0, 0.4, s * 0.9), (0, 3.0, 0), 0.18, tint=OAK_D, bevel=0)
        lathe("wood", (0.9, 1.0, 0), [(0.45, 0), (0.45, 0.5)], 10, OAK_D)
        beam("wood", (5.1, 5.9, 0), (5.1, 2.6, 0), 0.06, tint=(0.7, 0.56, 0.38), bevel=0)
        block("wood", (5.1, 2.2, 0), (0.9, 0.8, 0.9), None, 0.04, OAK)


def column_(x, y, z, r, h, broken=False):
    n = max(2, round(h / 1.4))
    for i in range(n):
        lathe("stone", (x + rng.uniform(-.04, .04), y + i * h / n, z + rng.uniform(-.04, .04)), [(r * 0.96, 0), (r, 0.06), (r, h / n - 0.10), (r * 0.94, h / n - 0.02)], 10, moss_jit(PALE_G, 0.07, 0.12))
    lathe("stone", (x, y - 0.5, z), [(r * 1.5, 0), (r * 1.5, 0.8), (r * 1.12, 1.0)], 10, moss_jit(GREY_D, 0.05, 0.2))
    if not broken:
        block("stone", (x, y + h + 0.25, z), (r * 3.0, 0.6, r * 3.0), None, 0.1, moss_jit(PALE_G, share=0.3), 0.03)
    lathe(None, (x, y - 0.5, z), [(r * 1.1, 0), (r * 1.1, h + 0.5)], 8, col=True)


# ---------------------------------------------------------------- Starlight observatory (picture 7)
def observatory():
    y = 35.0
    lathe("flag", (0, 30.5, 0), [(29.0, 0), (28.4, 3.4), (28.4, 4.44)], 48, GREY, True)
    lathe("stone", (0, 33.9, 0), [(29.3, 0), (29.3, 0.5), (28.9, 0.6)], 48, PALE_G)
    floor("flag", [rot(a, 28.4) for a in range(0, 360, 10)], y, 3.0, (0.98, 0.98, 0.90), 0.5)
    # star ring in the floor
    def ring_(r0, r1, h, t, n=56):
        v = [(math.cos(math.tau * i / n) * r, y + h, math.sin(math.tau * i / n) * r) for i in range(n) for r in (r0, r1)]
        bk("clay").add(v, [(2 * i, 2 * i + 1, (2 * i + 3) % (2 * n), (2 * i + 2) % (2 * n)) for i in range(n)], t)
    ring_(7.0, 17.4, 0.03, (0.63, 0.61, 0.50))
    for r in (7.1, 11.2, 14.4, 17.2):
        ring_(r, r + 0.18, 0.06, (0.36, 0.36, 0.30))
    for i in range(24):
        a = 15 * i
        p, q = rot(a, 14.6), rot(a, 17.2)
        beam("clay", (p[0], y + 0.05, p[1]), (q[0], y + 0.05, q[1]), 0.12, 0.04, (0.36, 0.36, 0.30), 0)
        c = rot(a + 7.5, 15.9)
        for k in range(2):
            u = rng.uniform(0, 180)
            block("clay", (c[0], y + 0.06, c[1]), (1.5, 0.04, 0.16), yaw_axes(u), 0, (0.36, 0.36, 0.30))
    for i in range(8):
        p, q = rot(45 * i, 7.2), rot(45 * i + 135, 7.2)
        a, b = rot(45 * i, 11.2), rot(45 * i + 45, 7.2)
        beam("clay", (p[0], y + 0.05, p[1]), (a[0], y + 0.05, a[1]), 0.12, 0.04, (0.36, 0.36, 0.30), 0)
        beam("clay", (a[0], y + 0.05, a[1]), (b[0], y + 0.05, b[1]), 0.12, 0.04, (0.36, 0.36, 0.30), 0)
    # Crystal on its base
    for r, h0, h1 in ((5.0, 0, 0.8), (4.1, 0.8, 1.8), (3.5, 1.8, 2.8)):
        lathe("stone", (0, y + h0, 0), [(r, 0), (r, h1 - h0 - 0.15), (r - 0.2, h1 - h0)], 8, moss_jit(GREY if h0 else PALE_G, share=0), True)
    for i in range(8):
        a = 45 * i + 22.5
        p, q = rot(a, 4.7), rot(a, 3.0)
        beam("stone", (p[0], y, p[1]), (q[0], y + 5.0, q[1]), 1.0, 1.1, moss_jit(GREY_D, 0.05, 0), 0.12)
    tube("crystal", (0, y + 2.4, 0), (0, y + 25.5, 0), [(3.0, 0), (4.0, 0.24), (3.7, 0.55), (2.7, 0.80), (0.05, 1)], 8, (0.75, 1.0, 0.95), True)
    lathe("beam", (0, y + 12, 0), [(2.6, 0), (2.0, 42), (1.4, 90)], 14, (0.45, 1.0, 0.92))
    LANTERNS.append(Vector((0, y + 7, 6)))
    # Balustrade with standing and broken columns
    way = 215
    n = 16
    for i in range(n):
        d0, d1 = way + 11.25 + 360 * i / n - 22.5 / 1, way + 11.25 + 360 * (i + 1) / n - 22.5
        a, b = rot(d0, 27.2), rot(d1, 27.2)
        mid = (d0 + d1) / 2
        if abs((mid - way + 180) % 360 - 180) > 6:
            balustrade(a, b, y)
        full = i in (5, 6, 7, 10, 11, 12)
        gridbox("stone", (a[0] - 0.95, y - 0.5, a[1] - 0.95), (a[0] + 0.95, y + 1.6, a[1] + 0.95), 1.2, GREY, 0, True)
        if i not in (0, 1):
            column_(a[0], y + 1.6, a[1], 0.95, 9.0 if full else rng.uniform(2.6, 6.5), not full)
        else:
            lamp_shrine(a[0], y + 1.6, a[1], 0.7)
            LANTERNS.append(Vector((a[0], y + 4.0, a[1])))
        if full and i in (5, 6, 10, 11):
            m = Vector(((a[0] + b[0]) / 2, y + 11.7, (a[1] + b[1]) / 2))
            dd, out = seg_axes(a, b)
            block("stone", m, (math.dist(a, b) + 1.8, 1.3, 2.2), [dd, (0, 1, 0), out], 0.12, moss_jit(PALE_G, share=0.35), 0.04)
            creeper(m.x, m.y + 0.2, m.z, 90 - mid + 180, 3.4, 3.4, "moss", 0.95)
    b = rot(way, 54.0)
    t = rot(way, 28.0)
    steps(b, t, gy(*b), y, 7.4, False)
    dd, out = seg_axes(b, t)
    y0 = gy(*b)
    for s in (-1, 1):  # stone rails and side walls of the stair
        for k in range(12):
            q = (k + 0.5) / 12
            p = Vector((b[0], y0, b[1])).lerp(Vector((t[0], y, t[1])), q) + Vector(out) * s * 4.1
            g = min(gy(p.x, p.z), p.y - 1) - 1.5
            if not (3 < k < 7):
                gridbox("stone", (p.x - 1.25, g, p.z - 1.25), (p.x + 1.25, p.y - 0.5, p.z + 1.25), 1.8, jit(GREY_D, 0.06))
            sl = (Vector((t[0], y, t[1])) - Vector((b[0], y0, b[1]))).normalized()
            up = Vector(out).cross(sl)
            up = up if up.y > 0 else -up
            block("stone", p + UP * 1.15, (2.65, 0.28, 0.7), [sl, up, out], 0.06, moss_jit(PALE_G, share=0.3))
            block("stone", p - UP * 0.2, (2.65, 0.6, 0.9), [sl, up, out], 0.06, moss_jit(GREY, share=0.2))
            for j in (-0.8, 0, 0.8):
                lathe("stone", p + sl * j, [(0.2, 0), (0.12, 0.2), (0.19, 0.5), (0.12, 0.8), (0.18, 1.05)], 6, jit(PALE_G, 0.07))
        L = Vector((t[0], y, t[1])) - Vector((b[0], y0, b[1]))
        block(None, Vector((b[0], y0, b[1])) + L / 2 + Vector(out) * s * 4.1 + UP * 0.6, (L.length, 1.6, 0.7), [L.normalized(), Vector(out).cross(L.normalized()), out], col=True)
        q = Vector((b[0], y0, b[1])) + Vector(out) * s * 4.2
        block("stone", q + UP * 0.9, (1.3, 3.2, 1.3), [dd, (0, 1, 0), out], 0.12, moss_jit(PALE_G), 0.03, True)
        lamp_post(q.x - dd.x * 1.6, gy(q.x, q.z), q.z - dd.z * 1.6, 90 * s + 40, True)
    for d, r in ((60, 20), (120, 22), (300, 21), (20, 22), (160, 21), (260, 22), (340, 20)):  # seats and bowls
        x, z = rot(d, r)
        if d % 40 == 0:
            lathe("stone", (x, y, z), [(0.8, 0), (0.4, 0.4), (0.4, 0.8), (1.1, 1.3), (1.15, 1.5), (0.9, 1.4)], 12, moss_jit(PALE_G), True)
        else:
            block("stone", (x, y + 0.45, z), (2.2, 0.9, 1.0), yaw_axes(rng.uniform(0, 180)), 0.1, moss_jit(GREY), 0.03, True)
    for d, r in ((195, 44), (244, 41), (170, 42), (130, 42), (95, 41), (60, 44), (20, 42), (330, 42)):
        x, z = rot(d, r)
        plant("treeb" if d % 4 else "pine", x, z, 0.75 if d % 4 else 0.7)


REGIONS = {"mistwood_village": mistwood, "crystal_lagoon": lagoon, "elder_ruins": monoliths, "emerald_outpost": terraces, "sunken_vault": vault, "starlight_ridge": observatory, "vista": vista}
