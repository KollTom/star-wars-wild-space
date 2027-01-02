"""
Plans the sandcrawler's way over Kessera and writes it into scripts/jawas/crawler_route.gd. Run it whenever the land
changes:  python3 tools/jawas/plan_route.py [--picture out.png]      (needs numpy, and godot in the PATH)

1. route_planner.gd loads the world and measures where there is room, and picks the stops and their order.
2. Here the way is searched with the crawler's heading in mind, so that no curve is sharper than about 20 m.
"""
import heapq
import json
import math
import os
import re
import subprocess
import sys

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
FILE = os.path.join(ROOT, "scripts", "jawas", "crawler_route.gd")
WORLD, HALF, OUT_STEP = 1440.0, 720.0, 4.0
TURNS, STEP = 16, 8.0      # headings, metres per move: 8 m for 22.5 degrees is a curve of 20 m
FINE = 360                 # cells of the search


def survey():
    r = subprocess.run(["godot", "--headless", "--fixed-fps", "60", "--path", ROOT, "--script", "res://tools/jawas/plan_route.gd"], capture_output=True, text=True, timeout=300)
    m = re.search(r"SURVEY_OK (.+)", r.stdout)
    assert m, r.stdout[-3000:] + r.stderr[-3000:]
    print("\n".join(l for l in r.stdout.splitlines() if re.match("SURVEY free|CONN|STOPS|NOWHERE", l)))
    return json.load(open(m.group(1).strip()))


def wrap(v):
    return (v + HALF) % WORLD - HALF


class Land:
    def __init__(self, d):
        self.n, self.cell = d["n"], d["cell"]
        self.gap = np.array(d["gap"]).reshape(self.n, self.n)
        self.cost = 1 + np.array(d["slope"]).reshape(self.n, self.n) * 1.2 + np.maximum(0, 6 - self.gap) * 0.8
        self.used = np.zeros((self.n, self.n))

    def at(self, x, z):
        return int((z + HALF) % WORLD / self.cell) % self.n, int((x + HALF) % WORLD / self.cell) % self.n


def search(land, start, goal, heading=None):
    """start: (x, z, k); goal: (x, z). heading: the one to arrive with. Returns the states on the way, not wrapped."""
    bits = lambda s: (int((s[0] + HALF) % WORLD * FINE / WORLD), int((s[1] + HALF) % WORLD * FINE / WORLD), s[2])
    far = lambda s: math.hypot(wrap(s[0] - goal[0]), wrap(s[1] - goal[1]))
    turn = math.tau / TURNS
    near = 3.5 if heading is not None else 7.0
    came = {bits(start): None}
    todo = [(far(start), 0.0, start, None)]
    done = {}
    while todo:
        _, g, s, prev = heapq.heappop(todo)
        b = bits(s)
        if b in done:
            continue
        done[b] = (s, prev)
        if g > 20 and far(s) < near and (heading is None or s[2] == heading):
            out = []
            while b is not None:
                out.append(done[b][0])
                b = done[b][1]
            return out[::-1]
        for t in (0, -1, 1):
            k = (s[2] + t) % TURNS
            mid = (s[2] + t * 0.5) * turn
            q = (s[0] + math.sin(mid) * STEP, s[1] + math.cos(mid) * STEP, k)
            if bits(q) in done:
                continue
            c = land.at(q[0], q[1])
            h = land.at((s[0] + q[0]) / 2, (s[1] + q[1]) / 2)
            if land.gap[c] < 0.9 or land.gap[h] < 0.9:
                continue
            n = g + STEP * (land.cost[c] + land.used[c]) + abs(t) * 2.5
            heapq.heappush(todo, (n + far(q), n, q, b))
    return None


def main():
    d = survey()
    land = Land(d)
    stops = d["stops"]
    way, marks = [], []
    best = None
    for k in range(0, TURNS, 2):     # heading at the first stop
        r = search(land, (stops[0][0], stops[0][1], k), stops[1][:2])
        if r and (best is None or len(r) < len(best)):
            best = r
    state = first = best[0]
    for i, stop in enumerate(stops):
        last = i == len(stops) - 1
        leg = search(land, state, first[:2] if last else stops[i + 1][:2], first[2] if last else None)
        assert leg, "no way from %s" % stop[2]
        marks.append((len(way), stop[2]))
        way += leg[:-1]
        state = leg[-1]
        for s in leg[3:-3]:          # the next leg rather takes another way
            z, x = land.at(s[0], s[1])
            for dz in range(-4, 5):
                for dx in range(-4, 5):
                    land.used[(z + dz) % land.n, (x + dx) % land.n] = 3.0
    # The end meets the beginning, maybe on the other side of the world
    p = np.array([(s[0], s[1]) for s in way])
    over = np.array([round((state[0] - first[0]) / WORLD), round((state[1] - first[1]) / WORLD)]) * WORLD
    miss = p[0] + over - np.array(state[:2])
    p += miss * (np.arange(len(p)) / len(p))[:, None]
    loop = lambda a: np.concatenate([a[-12:] - over, a, a[:12] + over])
    w = np.array([1, 4, 6, 4, 1.0])
    for _ in range(3):
        q = loop(p)
        p = sum(q[12 + o:12 + o + len(p)] * w[o + 2] for o in range(-2, 3)) / w.sum()
    q = np.concatenate([p, p[:1] + over])
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))])
    n = round(s[-1] / OUT_STEP)
    t = np.arange(n) * s[-1] / n
    out = np.stack([np.interp(t, s, q[:, 0]), np.interp(t, s, q[:, 1])], 1)
    at = [(round(s[i] / s[-1] * n) % n * OUT_STEP, name) for i, name in marks]
    # Report
    e = np.concatenate([out[-3:] - over, out, out[:3] + over])
    a, b = e[3:-3] - e[:-6], e[6:] - e[3:-3]
    ang = np.abs((np.arctan2(b[:, 0], b[:, 1]) - np.arctan2(a[:, 0], a[:, 1]) + np.pi) % (2 * np.pi) - np.pi)
    gaps = np.array([land.gap[land.at(x, z)] for x, z in out])
    print("ROUTE %d m, sharpest curve %.0f m, tight points %d, stops %s" % (n * OUT_STEP, (12 / np.maximum(ang, 1e-3)).min(), (gaps < 1).sum(), at))
    out = wrap(out)
    txt = open(FILE, encoding="utf-8").read()
    rows = [", ".join("Vector2(%.1f, %.1f)" % tuple(v) for v in out[i:i + 12]) for i in range(0, n, 12)]
    mid = "# --- planned ---\nconst PATH: PackedVector2Array = [\n" + "".join("\t%s,\n" % r for r in rows) + "]\nconst STOPS: Array = [%s]\n" % ", ".join('[%.1f, "%s"]' % m for m in at)
    txt = txt[:txt.index("# --- planned ---")] + mid + txt[txt.index("# --- end ---"):]
    open(FILE, "w", encoding="utf-8", newline="\n").write(txt)
    if "--picture" in sys.argv:
        from PIL import Image
        im = np.zeros((land.n, land.n, 3), np.uint8)
        im[..., 2] = np.where(land.gap < 0.9, 110, 40)
        im[..., 0] = im[..., 1] = np.where(land.gap < 0.9, 20, 90)
        for x, z in out:
            im[land.at(x, z)] = (255, 230, 0)
        for m, _ in at:
            im[land.at(*out[int(m / OUT_STEP)])] = (0, 255, 0)
        Image.fromarray(im).resize((960, 960), 0).save(sys.argv[sys.argv.index("--picture") + 1])


main()
