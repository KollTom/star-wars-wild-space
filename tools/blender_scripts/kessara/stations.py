# Things heroes use in the towns of Ignis Prime and Virelia: bounty board, sabacc table, ship broker's desk.
# All face +z and stand at 0; call them inside at(). The mission table and the mirror are models of their own
# (scripts/worlds/town_stations.gd).
from contextlib import contextmanager
import kit
from kit import *

INK = (0.13, 0.10, 0.10)
PAPER = (0.90, 0.80, 0.62)
SEAL = (0.62, 0.16, 0.10)
BLUEPRINT = (0.20, 0.34, 0.44)


@contextmanager
def apart(seed, spend=0):
    """Random numbers of its own inside; the shared row then moves on by `spend`, so that what is built after keeps its place."""
    state = kit.rng.getstate()
    kit.rng.seed(seed)
    yield
    kit.rng.setstate(state)
    for _ in range(spend):
        kit.rng.random()


def turned(deg):
    a = math.radians(deg)
    return np.array([[math.cos(a), math.sin(a), 0], [-math.sin(a), math.cos(a), 0], [0, 0, 1]])


def sheet(x, y, z, w, h, kind, side=1, tint=PAPER):
    """Pinned paper; side -1 = on the back of a board."""
    tilt = turned(rng.uniform(-5, 5)) * (1 if side == 1 else np.array([[-1], [1], [-1]]))
    c = np.array([x, y, z])

    def put(mat, px, py, sx, sy, col, lift=0.006, lean=0.0):
        ax = turned(lean) @ tilt
        block(mat, c + np.array([px, py, lift]) @ tilt, (sx, sy, 0.008), ax, 0, col)
    put("clay", 0, 0, w, h, jit(tint, 0.08), 0)
    put("metal", 0, h * 0.44, 0.035, 0.035, (0.75, 0.62, 0.40), 0.014, 45)
    if kind == "wanted":  # portrait, name bar, reward
        put("clay", 0, h * 0.33, w * 0.78, h * 0.09, SEAL)
        put("clay", 0, h * 0.02, w * 0.70, h * 0.44, (0.66, 0.54, 0.38))
        put("clay", 0, -h * 0.11, w * 0.50, h * 0.17, INK, 0.012)
        head, tall = w * rng.uniform(0.24, 0.29), rng.uniform(1.0, 1.25)
        for lean in (0, 30, 60):  # three turned squares read as a round head
            put("clay", 0, h * 0.09, head * 0.86, head * 0.86 * (tall if lean == 0 else 1), INK, 0.012 + lean * 0.00002, lean)
        put("clay", 0, h * 0.00, head * 0.45, h * 0.12, INK, 0.0115)
        for s in (-1, 1):  # sloping shoulders
            put("clay", s * w * 0.15, -h * 0.04, w * 0.24, h * 0.09, INK, 0.0118, -s * 24)
        if rng.random() < 0.5:  # montrals, horns or a helmet crest
            for s in (-1, 1):
                put("clay", s * w * 0.14, h * 0.14, w * 0.07, h * 0.20, INK, 0.013, s * 25)
        put("clay", 0, -h * 0.28, w * 0.62, h * 0.05, INK)
        put("copper", 0, -h * 0.39, w * 0.44, h * 0.08, (1.0, 0.86, 0.50))
    elif kind == "ship":  # blueprint: hull from above with wings and engines
        pale = (0.80, 0.92, 0.96)
        put("clay", 0, 0.02, w * 0.10, h * 0.66, pale)
        put("clay", 0, -h * 0.05, w * 0.72, h * 0.10, pale, 0.007)
        for s in (-1, 1):
            put("clay", s * w * 0.18, -h * 0.13, w * 0.34, h * 0.07, pale, 0.008, s * 28)
            put("clay", s * w * 0.13, -h * 0.24, w * 0.08, h * 0.16, pale, 0.009)
        put("clay", -w * 0.26, h * 0.38, w * 0.34, h * 0.05, pale)
    else:  # written notice
        for i in range(5):
            ln = rng.uniform(0.45, 0.78)
            put("clay", -w * (0.78 - ln) / 2, h * (0.26 - i * 0.13), w * ln, h * 0.035, INK)
        put("clay", w * 0.26, -h * 0.38, w * 0.16, w * 0.16, SEAL, 0.01, 45)


def bounty_board(post, plank, iron, top=2.7):
    """2.6 wide, readable from both sides: wanted sheets in front, notices behind. The roof is up to the caller."""
    for s in (-1, 1):
        beam("wood", (s * 1.25, -0.2, 0), (s * 1.25, top, 0), 0.2, tint=post, col=True)
        block("stone", (s * 1.25, 0.12, 0), (0.46, 0.34, 0.46), None, 0.06, (0.5, 0.47, 0.44), 0.02, True)
        block("metal", (s * 1.25, 0.34, 0), (0.25, 0.10, 0.25), None, 0.02, iron)
        for f in (-1, 1):
            beam("wood", (s * 1.25, 0.25, f * 0.5), (s * 1.25, 1.0, f * 0.07), 0.11, tint=post, col=True)
        for y in (0.86, 2.28):
            block("metal", (s * 1.16, y, 0), (0.34, 0.12, 0.27), None, 0.02, iron)
    block(None, (0, 1.58, 0), (2.5, 1.66, 0.16), col=True)
    for i in range(6):
        block("wood", (0, 0.89 + i * 0.275, 0), (2.44, 0.262, 0.12), None, 0.02, jit(plank, 0.16), 0.006)
    for y in (0.72, 2.45):
        beam("wood", (-1.2, y, 0), (1.2, y, 0), 0.24, 0.13, post, 0.03)
    for x in (-0.42, 0.42):  # battens at the back
        beam("wood", (x, 0.76, -0.08), (x, 2.4, -0.08), 0.10, 0.05, post, 0.01)
    for i in range(10):
        big = i in (2, 7)
        sheet(-0.90 + (i % 5) * 0.45 + rng.uniform(-.03, .03), 2.02 - (i // 5) * 0.68 + rng.uniform(-.05, .05), 0.068 + (0.008 if i % 2 else 0), 0.42 if big else 0.36, 0.60 if big else 0.50, "note" if i in (4, 5) else "wanted")
    for i in range(6):
        sheet((-0.84, 0, 0.84)[i % 3] + rng.uniform(-.06, .06), 1.94 - (i // 3) * 0.66 + rng.uniform(-.05, .05), -0.068, 0.44, 0.52, "wanted" if i == 4 else "note", -1)
    block("wood", (0, 0.62, 0.17), (1.7, 0.05, 0.30), None, 0.01, plank, 0, True)  # shelf with a holo puck and a mug
    for s in (-1, 1):
        beam("metal", (s * 0.7, 0.42, 0.06), (s * 0.7, 0.60, 0.26), 0.05, tint=iron)
    lathe("metal", (0.45, 0.645, 0.18), [(0.11, 0), (0.12, 0.03), (0.07, 0.05)], 12, iron)
    lathe("cyan", (0.45, 0.70, 0.18), [(0.05, 0), (0.05, 0.01)], 10)
    lathe("clay", (-0.5, 0.645, 0.18), [(0.05, 0), (0.06, 0.06), (0.05, 0.12), (0.04, 0.12)], 9, (0.55, 0.34, 0.24))
    for s in (-1, 1):
        beam("metal", (s * 1.25, 2.38, 0.08), (s * 1.25, 2.50, 0.40), 0.05, tint=iron)
        lantern((s * 1.25, 2.20, 0.40), 0.7)


def sabacc_table(r, h, wood, trim, seats=5, stools=None):
    """Card table with cloth, hands, chips and the holo-pot; stools: seat height, None if they already stand there."""
    lathe("metal", (0, 0, 0), [(r * 0.52, 0), (r * 0.50, 0.05), (r * 0.22, 0.14), (r * 0.17, 0.30)], 16, trim)
    lathe("wood", (0, 0, 0), [(r * 0.15, 0.28), (r * 0.20, 0.42), (r * 0.14, 0.55), (r * 0.30, h - 0.15), (r * 0.62, h - 0.10)], 12, wood)
    for i in range(4):
        a = math.tau * i / 4 + 0.4
        beam("wood", (math.cos(a) * r * 0.16, 0.34, math.sin(a) * r * 0.16), (math.cos(a) * r * 0.60, h - 0.10, math.sin(a) * r * 0.60), 0.08, 0.10, wood, 0.02)
    lathe("wood", (0, 0, 0), [(r * 0.90, h - 0.12), (r * 0.98, h - 0.10), (r, h - 0.03), (r * 0.98, h)], 30, wood)
    lathe("copper", (0, 0, 0), [(r * 1.0, h - 0.085), (r * 1.022, h - 0.07), (r * 1.022, h - 0.045), (r, h - 0.03)], 30, (1.0, 0.82, 0.60))
    lathe("copper", (0, 0, 0), [(r * 0.84, h), (r * 0.83, h + 0.008)], 30, (1.0, 0.82, 0.60))
    lathe("cloth_teal", (0, 0, 0), [(r * 0.80, h), (r * 0.80, h + 0.013)], 30)
    lathe(None, (0, 0, 0), [(r, 0), (r, h)], 12, col=True)
    t = h + 0.014
    lathe("metal", (0, t, 0), [(0.25, 0), (0.25, 0.035), (0.20, 0.06), (0.13, 0.06)], 8, trim)
    lathe("cyan", (0, t + 0.055, 0), [(0.12, 0), (0.12, 0.012)], 16)
    for k, (rr, y) in enumerate(((0.13, 0.20), (0.20, 0.40))):  # light rings of the pot
        for i in range(20):
            a, b = math.tau * i / 20, math.tau * (i + 1) / 20
            beam("cyan", (math.cos(a) * rr, t + y, math.sin(a) * rr), (math.cos(b) * rr, t + y, math.sin(b) * rr), 0.010, bevel=0)
    for i in range(3):  # the three open cards float in it
        a = math.tau * i / 3 + 0.3
        block("cyan", (math.cos(a) * 0.09, t + 0.30, math.sin(a) * 0.09), (0.085, 0.13, 0.006), yaw_axes(90 - math.degrees(a)), 0)
    suit = (SEAL, (0.12, 0.34, 0.36), INK)
    for i in range(seats):
        a = math.tau * i / seats + 0.5
        d, q = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
        face = 90 - math.degrees(a)
        for k in range(3):  # a fan of cards
            p = d * r * 0.62 + q * (k - 1) * 0.075 + np.array([0, t + 0.004 + k * 0.004, 0])
            ax = yaw_axes(face + (k - 1) * 14)
            block("bone", p, (0.105, 0.006, 0.16), ax, 0, (0.95, 0.90, 0.78))
            block("clay", p + np.array([0, 0.004, 0]), (0.06, 0.004, 0.10), ax, 0, suit[(i + k) % 3])
        for k in range(rng.randint(2, 4)):  # credits
            p = d * (r * 0.47 + rng.uniform(-.05, .05)) + q * rng.uniform(0.16, 0.34) * rng.choice((-1, 1))
            lathe("copper", (p[0], t, p[2]), [(0.032, 0), (0.032, rng.uniform(0.02, 0.10))], 10, rng.choice(((1.0, 0.80, 0.42), (0.85, 0.86, 0.90), (0.95, 0.50, 0.32))))
        if i % 2 == 0:
            p = d * r * 0.72 - q * 0.30
            lathe("clay", (p[0], h, p[2]), [(0.045, 0), (0.055, 0.05), (0.048, 0.12), (0.036, 0.12)], 10, rng.choice(((0.42, 0.46, 0.46), (0.60, 0.34, 0.24))))
        if stools:
            p = d * (r + 0.55)
            lathe("wood", (p[0], 0, p[2]), [(0.22, 0), (0.10, 0.14), (0.10, stools - 0.14), (0.21, stools - 0.06)], 10, wood)
            lathe("cloth_rust", (p[0], stools - 0.06, p[2]), [(0.22, 0), (0.23, 0.04), (0.17, 0.08)], 12)
            lathe(None, (p[0], 0, p[2]), [(0.2, 0), (0.2, stools)], 7, col=True)


def broker_desk(wood, post, iron, cloth="cloth_teal"):
    """Ship broker: counter under an awning, wall of ship plans, a freighter as a hologram over the counter."""
    awning([(-2.0, 3.2, -1.1), (2.0, 3.2, -1.1), (-2.1, 2.55, 1.2), (2.1, 2.55, 1.2)], cloth, 0.2, 9, 6)
    for x in (-1.95, 1.95):
        beam("wood", (x, -0.1, -1.05), (x, 3.25, -1.05), 0.15, tint=post, col=True)
        beam("wood", (x, -0.1, 1.15), (x, 2.65, 1.15), 0.15, tint=post, col=True)
        beam("wood", (x, 2.95, -1.05), (x, 2.45, 1.15), 0.10, tint=post)
        beam("wood", (x, 2.2, -1.05), (x, 2.86, -0.45), 0.08, tint=post)
    block("wood", (0, 0.47, 0), (2.8, 0.94, 0.78), None, 0.03, post, 0, True)  # panelled counter
    for s in (-1, 1):
        for i in range(4):
            block("wood", (-1.02 + i * 0.68, 0.50, s * 0.40), (0.56, 0.62, 0.05), None, 0.02, jit(wood, 0.12))
        block("copper", (0, 0.88, s * 0.40), (2.84, 0.05, 0.05), None, 0.01, (1.0, 0.82, 0.60))
        block("metal", (0, 0.07, s * 0.40), (2.86, 0.14, 0.06), None, 0.02, iron)
        block("wood", (s * 1.42, 0.50, 0), (0.05, 0.62, 0.56), None, 0.02, jit(wood, 0.12))
    for i in range(3):
        block("wood", (0, 0.985, -0.32 + i * 0.32), (3.05, 0.08, 0.31), None, 0.02, jit(wood, 0.10))
    block(None, (0, 0.985, 0), (3.05, 0.08, 0.95), col=True)
    # hologram: projector and a small freighter with cockpit, wings and two engines
    lathe("metal", (0.35, 1.025, 0), [(0.36, 0), (0.36, 0.06), (0.28, 0.11), (0.16, 0.11)], 16, iron)
    lathe("cyan", (0.35, 1.13, 0), [(0.15, 0), (0.15, 0.012)], 16)
    with at((0.35, 1.58, 0), 24):
        for (p, s, ax) in (((0, 0, 0), (0.20, 0.10, 0.62), None), ((0, 0.01, 0.40), (0.13, 0.08, 0.22), None), ((0, 0.075, 0.24), (0.10, 0.05, 0.16), None),
                           ((-0.30, 0, -0.14), (0.46, 0.022, 0.26), yaw_axes(-20)), ((0.30, 0, -0.14), (0.46, 0.022, 0.26), yaw_axes(20)),
                           ((0, 0.14, -0.26), (0.02, 0.20, 0.14), None)):
            block("cyan", p, s, ax, 0.012)
        for s in (-1, 1):
            block("cyan", (s * 0.16, 0, -0.30), (0.10, 0.10, 0.26), None, 0.02)
            beam("cyan", (s * 0.52, 0, -0.30), (s * 0.52, 0, 0.14), 0.022, bevel=0)
    # data pad, ledger, tools and a spare part
    tilt = np.array([[1, 0, 0], [0, 0.82, -0.57], [0, 0.57, 0.82]])
    block("metal", (-0.62, 1.17, 0.10), (0.48, 0.34, 0.05), tilt, 0.02, iron)
    block("amber", np.array([-0.62, 1.17, 0.10]) + np.array([0, 0, 0.03]) @ tilt, (0.40, 0.26, 0.01), tilt, 0)
    for i in range(4):
        block("clay", np.array([-0.66 + (i % 2) * 0.05, 1.17, 0.10]) + np.array([0, 0.08 - i * 0.05, 0.037]) @ tilt, (0.26, 0.014, 0.004), tilt, 0, INK)
    block("clay", (-1.18, 1.05, 0.02), (0.34, 0.05, 0.26), yaw_axes(14), 0.01, SEAL)
    block("bone", (-1.18, 1.08, 0.02), (0.31, 0.015, 0.23), yaw_axes(14), 0, (0.92, 0.85, 0.70))
    lathe("metal", (1.15, 1.025, 0.08), [(0.15, 0), (0.15, 0.10), (0.10, 0.14), (0.10, 0.24), (0.13, 0.27), (0.05, 0.30)], 12, (0.70, 0.66, 0.62))
    lathe("copper", (1.15, 1.10, 0.08), [(0.165, 0), (0.165, 0.03)], 12, (1, 0.8, 0.5))
    # wall of plans, and a shelf of parts under it
    block("wood", (0, 1.95, -1.06), (3.6, 1.10, 0.08), None, 0.02, wood, 0, True)
    for y in (1.38, 2.52):
        beam("wood", (-1.9, y, -1.05), (1.9, y, -1.05), 0.14, 0.10, post, 0.02)
    for i in range(5):
        sheet(-1.38 + i * 0.69, 1.96 + rng.uniform(-.03, .03), -1.012, 0.58, 0.82 if i % 2 else 0.72, "ship", tint=BLUEPRINT if i != 3 else (0.34, 0.26, 0.20))
    for i in range(4):
        sheet(-1.2 + i * 0.8 + rng.uniform(-.1, .1), 1.95, -1.108, 0.46, 0.60, "note", -1)
    block("wood", (0, 0.75, -1.02), (3.6, 0.06, 0.42), None, 0.01, wood, 0, True)
    for i in range(7):
        x = -1.5 + i * 0.5
        if i % 3 == 1:
            lathe("metal", (x, 0.78, -1.0), [(0.13, 0), (0.13, 0.16), (0.07, 0.20), (0.07, 0.30)], 10, jit((0.62, 0.58, 0.56), 0.15))
        else:
            block("metal", (x, 0.90, -1.0), (0.32, 0.24, 0.26), yaw_axes(rng.uniform(-14, 14)), 0.03, jit(rng.choice((iron, (0.50, 0.34, 0.25), (0.40, 0.44, 0.38))), 0.1))
    lantern((0, 2.72, 0.35), 0.85)
