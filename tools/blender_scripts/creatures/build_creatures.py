"""Builds the animals: python tools/blender_scripts/creatures/build_creatures.py [bantha|scurrier|massiff|cindermaw ...]
Clip names are the same for all: idle walk run graze rest alert attack hit die, for animals to ride also jump, spit for the Cindermaw, soar and dive for the Ashwing (its run is flapping), and curl for the Slagback (its run is rolling). creature_catalog.gd holds their speeds.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from creature_lib import Creature, ease, gait, membrane, noise_tone, shape, srgb, wave  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402  (comes with bpy, so after creature_lib)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/creatures")


def eyes_only(nodes, links, col, at, skin):
    """Glow of everything painted in the ember yellow #ffb02e, and nothing else."""
    sep = nodes.new("ShaderNodeSeparateColor"); links.new(col, sep.inputs[0])
    m = nodes.new("ShaderNodeMath"); m.operation = "SUBTRACT"; links.new(sep.outputs[0], m.inputs[0]); links.new(sep.outputs[2], m.inputs[1])
    r = nodes.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value = .82; r.inputs["From Max"].default_value = .92; links.new(m.outputs[0], r.inputs["Value"])
    mix = nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; links.new(r.outputs[0], mix.inputs["Factor"])
    mix.inputs["A"].default_value = (0, 0, 0, 1); mix.inputs["B"].default_value = (1.0, 0.36, 0.05, 1)
    return mix.outputs["Result"]


def leap(t, tail):
    """Crouch, off the ground with the legs tucked in, stretched out for the landing. The game moves the body up."""
    crouch, air, reach = ease(t, 0, .12) - ease(t, .12, .24), ease(t, .14, .34) - ease(t, .62, .9), ease(t, .5, .8)
    return {"shift": (0, 0, -0.22 * crouch), "feet": {
        "_b.L": (-0.42 * air, 0.34 * air), "_b.R": (-0.34 * air, 0.30 * air), "_f.L": (0.30 * air + 0.2 * reach * air, 0.42 * air), "_f.R": (0.20 * air + 0.2 * reach * air, 0.36 * air)}, "pose": {
        "body": (-5 * crouch + 9 * air - 12 * reach * air, 0, 0), "neck": (10 * air, 0, 0), "head": (-4 * air, 0, 0), "tail1": (-26 * air, 0, 0), "tail2": (-12 * air, 0, 0), **({} if air > 0 else tail)}}


def bantha():
    fur, dark, belly, skin, horn = "#7a5138", "#553626", "#613f2c", "#a5836a", "#cdb490"
    bones = {
        "body": (None, (0, -1.0, 1.55), (0, 0.2, 1.65)),
        "chest": ("body", (0, 0.2, 1.65), (0, 0.95, 1.75)),
        "neck": ("chest", (0, 0.95, 1.75), (0, 1.35, 1.72)),
        "head": ("neck", (0, 1.35, 1.72), (0, 2.05, 1.40)),
        "jaw": ("head", (0, 1.50, 1.38), (0, 2.0, 1.22)),
        "tail1": ("body", (0, -1.45, 1.70), (0, -1.75, 1.20)),
        "tail2": ("tail1", (0, -1.75, 1.20), (0, -1.85, 0.55)),
        "thigh.L": ("body", (0.42, -1.0, 1.35), (0.46, -0.88, 0.72)),
        "shin_b.L": ("thigh.L", (0.46, -0.88, 0.72), (0.46, -1.0, 0.10)),
        "arm.L": ("chest", (0.42, 0.68, 1.35), (0.46, 0.60, 0.72)),
        "shin_f.L": ("arm.L", (0.46, 0.60, 0.72), (0.46, 0.68, 0.10)),
    }
    shapes = [
        shape("body", (0, -1.05, 1.62), (0, -0.1, 1.66), 0.62, 0.68, fur, sx=0.92),
        shape("body", (0, -0.75, 1.28), (0, 0.1, 1.24), 0.50, 0.54, belly, sx=1.05),
        shape("chest", (0, 0.0, 1.70), (0, 0.65, 1.84), 0.68, 0.60, fur, sx=0.95),
        shape("chest", (0, 0.35, 2.05), (0, 0.75, 2.10), 0.36, 0.34, fur),
        shape("neck", (0, 0.85, 1.80), (0, 1.35, 1.80), 0.52, 0.44, fur),
        shape("head", (0, 1.40, 1.80), (0, 1.62, 1.66), 0.40, 0.34, dark),
        shape("head", (0, 1.72, 1.58), (0, 2.08, 1.42), 0.30, 0.22, skin, k=0.09, sx=1.25),
        shape("head", (0, 1.62, 1.88), (0, 1.80, 1.76), 0.16, 0.12, dark, k=0.08, sx=1.9),
        shape("jaw", (0, 1.62, 1.36), (0, 1.96, 1.26), 0.17, 0.12, skin, k=0.05, sx=1.45),
        shape("tail1", (0, -1.50, 1.66), (0, -1.76, 1.20), 0.20, 0.14, fur),
        shape("tail2", (0, -1.76, 1.20), (0, -1.86, 0.62), 0.14, 0.20, dark),
        shape("thigh.L", (0.40, -1.0, 1.40), (0.46, -0.88, 0.74), 0.36, 0.25, belly),
        shape("shin_b.L", (0.46, -0.88, 0.72), (0.46, -0.98, 0.22), 0.24, 0.22, dark),
        shape("shin_b.L", (0.46, -0.96, 0.14), (0.46, -0.84, 0.12), 0.24, 0.19, skin, k=0.06),
        shape("arm.L", (0.40, 0.70, 1.40), (0.46, 0.60, 0.74), 0.35, 0.25, belly),
        shape("shin_f.L", (0.46, 0.60, 0.72), (0.46, 0.68, 0.22), 0.24, 0.22, dark),
        shape("shin_f.L", (0.46, 0.70, 0.14), (0.46, 0.82, 0.12), 0.24, 0.19, skin, k=0.06),
    ]
    c = Creature("Bantha", bones, shapes, 0.045, 0.16, 2600)
    # horns: out from the skull, down and around, tips forward
    cy, cz = 1.30, 1.62
    path, rad = [], []
    for i in range(15):
        a = math.radians(105 - i * 27)
        r = 0.44 - i * 0.012
        path.append((0.28 + 0.046 * i, cy + r * math.cos(a) * 0.95, cz + r * math.sin(a)))
        rad.append(0.165 * (1 - i / 15.5) + 0.014 * (i % 2))
    c.spike("head", path, rad, ("#7d6248", horn), seg=8)
    c.spike("head", [(-x, y, z) for x, y, z in path], rad, ("#7d6248", horn), seg=8)
    for s in (-1, 1):
        c.ball("head", (0.325 * s, 1.86, 1.70), 0.062, "#1a0f0a")
        c.ball("head", (0.365 * s, 1.90, 1.725), 0.016, "#fff2d8", seg=6)
        c.ball("head", (0.13 * s, 2.29, 1.46), 0.036, "#3b241b", seg=6, scale=(1, 0.5, 1))
        for lg, y0 in (("shin_b", -0.62), ("shin_f", 1.02)):
            for dx in (-0.13, 0.0, 0.13):
                b = "%s.%s" % (lg, "L" if s > 0 else "R")
                w = "R" if s < 0 else "L"
                pts = [((0.46 + dx) * s, y0 - 0.10 - abs(dx) * 0.4, 0.09), ((0.46 + dx * 1.1) * s, y0 + 0.03 - abs(dx) * 0.4, 0.07), ((0.46 + dx * 1.15) * s, y0 + 0.10 - abs(dx) * 0.4, 0.01)]
                v0 = len(c.parts)
                c.spike(b, pts, [0.07, 0.06], ("#4a3528", "#2c1f18"), seg=5)
                if w == "L":  # hard() mirrors .L parts, the right side is made by its own pass
                    del c.parts[v0 + 1:]
    torso = lambda v, n: (v[:, 1] > -1.62) & (v[:, 1] < 1.45) & (v[:, 2] > 1.0) & (n[:, 2] < 0.80) & (n[:, 2] > -0.55)
    c.locks(torso, 210, 0.60, 0.17, seed=3, lift=0.045, min_gap=0.14)
    skirt = lambda v, n: (abs(v[:, 1] + 0.15) < 1.25) & (v[:, 2] > 0.85) & (v[:, 2] < 1.45) & (abs(n[:, 0]) > 0.35)
    c.locks(skirt, 110, 0.66, 0.17, seed=5, lift=0.03, min_gap=0.11, tip_dark=0.6)
    c.locks(lambda v, n: (v[:, 1] > 1.25) & (v[:, 1] < 1.62) & (v[:, 2] > 1.9), 22, 0.32, 0.13, seed=7, lift=0.05, min_gap=0.08, sweep=(0, 0.8, -1))
    c.locks(lambda v, n: (v[:, 1] > 1.40) & (v[:, 1] < 1.95) & (v[:, 2] < 1.32), 22, 0.42, 0.13, seed=8, lift=0.02, min_gap=0.07, sweep=(0, 0.05, -1))
    c.locks(lambda v, n: (v[:, 1] < -1.6) & (v[:, 2] < 1.1), 18, 0.36, 0.14, seed=9, lift=0.05, min_gap=0.08)
    c.saddle(-0.10, 1.55, 0.085, "#8c3b2a", 66)
    for x in (-1, 1):
        c.block("body", (0.93 * x, -0.42, 1.62), (0.20, 0.42, 0.40), "#7a5636", (0, 8 * x, 0), 0.25)
        c.block("body", (1.03 * x, -0.42, 1.74), (0.06, 0.44, 0.20), "#54371f", (0, 8 * x, 0), 0.1)
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    walk_off = dict(zip(legs, (0.0, 0.5, 0.25, 0.75)))
    run_off = dict(zip(legs, (0.0, 0.12, 0.48, 0.60)))
    still = {lg: (0, 0) for lg in legs}

    def tail(t, amp=8, n=1):
        return {"tail1": (2, amp * wave(t, n), 0), "tail2": (4, amp * 1.4 * wave(t, n, -0.12), 0)}

    c.clip("idle", 4.0, lambda t: {"shift": (0, 0, 0.012 * wave(t)), "feet": still, "pose": {
        "neck": (-4 + 2 * wave(t), 5 * wave(t), 0), "head": (-6 + 2 * wave(t, 1, .1), 4 * wave(t, 1, -.1), 0), "jaw": (-3 - 3 * wave(t, 4), 0, 0), **tail(t)}})
    c.clip("walk", 1.9, lambda t: {"shift": (0.03 * wave(t), 0, 0.025 * wave(t, 2)), "feet": gait(t, walk_off, 0.95, 0.66, 0.18), "pose": {
        "body": (0.8 * wave(t, 2, .1), 0, 2.2 * wave(t)), "neck": (-5 + 3 * wave(t, 2, .2), 2 * wave(t), 0), "head": (-3 + 3 * wave(t, 2, .05), 0, 0), **tail(t, 7)}})
    c.clip("run", 0.8, lambda t: {"shift": (0, 0, 0.09 * wave(t, 1, .1)), "feet": gait(t, run_off, 1.75, 0.40, 0.34), "pose": {
        "body": (-4.5 * wave(t, 1, .0), 0, 0), "chest": (4 * wave(t, 1, .2), 0, 0), "neck": (-9 + 7 * wave(t, 1, .35), 0, 0), "head": (-5 + 5 * wave(t, 1, .2), 0, 0),
        "tail1": (-32 + 8 * wave(t), 0, 0), "tail2": (-14 + 10 * wave(t, 1, -.2), 0, 0)}})
    c.clip("graze", 3.6, lambda t: {"shift": (0, 0.0, -0.05), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.16, 0), "_f.R": (-0.12, 0)}, "pose": {
        "body": (-4, 0, 0), "chest": (-9, 0, 0), "neck": (-42 + 2 * wave(t, 2), 9 * wave(t), 0), "head": (-22 + 3 * wave(t, 2, .2), 5 * wave(t, 1, .1), 0), "jaw": (-6 - 6 * wave(t, 6), 0, 0), **tail(t, 10)}})
    lying = {"_b.L": (0.48, -0.02), "_b.R": (0.48, -0.02), "_f.L": (0.42, -0.02), "_f.R": (0.34, -0.02)}
    c.clip("rest", 5.0, lambda t: {"shift": (0, 0, -0.80 + 0.015 * wave(t)), "feet": lying, "pose": {
        "neck": (-12 + 1.5 * wave(t), 6 * wave(t), 0), "head": (-2, 5 * wave(t, 1, .1), 0), "jaw": (-3 - 3 * wave(t, 5), 0, 0), "tail1": (-38, 5 * wave(t), 0), "tail2": (-22, 8 * wave(t), 0)}})
    c.clip("alert", 2.4, lambda t: {"shift": (0, 0, 0.01 * wave(t)), "feet": still, "pose": {
        "chest": (3, 0, 0), "neck": (13, 3 * wave(t), 0), "head": (4, 3 * wave(t, 1, .1), 0), **tail(t, 3, 2)}})

    c.clip("jump", 0.9, lambda t: leap(t, tail(t, 4)), loop=False)

    def toss(t):
        dip, up = ease(t, 0, .4) - ease(t, .4, .58), ease(t, .42, .62) - ease(t, .7, 1)
        return {"shift": (0, 0.22 * up - 0.10 * dip, -0.08 * dip), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.1 * up, 0.16 * up), "_f.R": (0, 0)}, "pose": {
            "body": (-3 * dip + 5 * up, 0, 0), "neck": (-32 * dip + 26 * up, 10 * up, 0), "head": (-18 * dip + 24 * up, 0, 14 * up), "jaw": (-12 * up, 0, 0), **tail(t, 14)}}
    c.clip("attack", 1.1, toss, loop=False)
    c.clip("hit", 0.45, lambda t: {"shift": (0, -0.08 * math.sin(math.pi * t), -0.05 * math.sin(math.pi * t)), "feet": still, "pose": {
        "body": (0, 0, 4 * math.sin(math.pi * t)), "neck": (12 * math.sin(math.pi * t), 14 * math.sin(math.pi * t), 0), "head": (10 * math.sin(math.pi * t), 0, 0)}}, loop=False)

    def fall(t):
        k, r = ease(t, 0, .45), ease(t, .3, .85)
        return {"shift": (0.35 * r, 0, -0.62 * k - 0.20 * r), "pose": {
            "body": (0, 0, 74 * r), "neck": (-26 * k, 0, 0), "head": (-10 * k, 0, 0), "jaw": (-14 * r, 0, 0), "tail1": (-10 * r, 10 * r, 0),
            "thigh.L": (34 * k, 0, 0), "thigh.R": (26 * k, 0, 0), "shin_b.L": (-62 * k, 0, 0), "shin_b.R": (-40 * k, 0, 0),
            "arm.L": (-30 * k, 0, 0), "arm.R": (-14 * k, 0, 0), "shin_f.L": (46 * k, 0, 0), "shin_f.R": (28 * k, 0, 0)}}
    c.clip("die", 1.7, fall, loop=False)

    def paint(nodes, links, col, at):
        col = noise_tone(nodes, links, col, at, 9.0, (1, 1, 0.12), 0.62, 1.36)
        return noise_tone(nodes, links, col, at, 1.3, (1, 1, 1), 0.86, 1.14)
    c.finish(os.path.join(OUT, "bantha.glb"), 1024, paint)


def scurrier():
    fur, back, pale, skin = "#a8794c", "#6d4a30", "#d9b98c", "#b98a72"
    bones = {
        "body": (None, (0, -0.16, 0.24), (0, 0.0, 0.26)),
        "chest": ("body", (0, 0.0, 0.26), (0, 0.13, 0.27)),
        "neck": ("chest", (0, 0.13, 0.27), (0, 0.20, 0.32)),
        "head": ("neck", (0, 0.20, 0.32), (0, 0.34, 0.30)),
        "tail1": ("body", (0, -0.24, 0.24), (0, -0.42, 0.22)),
        "tail2": ("tail1", (0, -0.42, 0.22), (0, -0.62, 0.26)),
        "ear.L": ("head", (0.05, 0.20, 0.385), (0.10, 0.17, 0.46)),
        "thigh.L": ("body", (0.075, -0.17, 0.22), (0.09, -0.08, 0.13)),
        "shin_b.L": ("thigh.L", (0.09, -0.08, 0.13), (0.09, -0.17, 0.02)),
        "arm.L": ("chest", (0.055, 0.10, 0.20), (0.06, 0.07, 0.11)),
        "shin_f.L": ("arm.L", (0.06, 0.07, 0.11), (0.06, 0.12, 0.02)),
    }
    shapes = [
        shape("body", (0, -0.17, 0.25), (0, -0.02, 0.27), 0.115, 0.10, fur),
        shape("body", (0, -0.15, 0.32), (0, 0.02, 0.33), 0.055, 0.05, back),
        shape("body", (0, -0.12, 0.19), (0, 0.04, 0.20), 0.07, 0.06, pale),
        shape("chest", (0, 0.0, 0.27), (0, 0.12, 0.27), 0.095, 0.075, fur),
        shape("chest", (0, 0.11, 0.21), (0, 0.13, 0.24), 0.05, 0.05, pale),
        shape("neck", (0, 0.12, 0.28), (0, 0.20, 0.32), 0.065, 0.058, fur),
        shape("head", (0, 0.21, 0.335), (0, 0.27, 0.325), 0.070, 0.055, fur),
        shape("head", (0, 0.27, 0.31), (0, 0.345, 0.295), 0.042, 0.022, pale, k=0.02),
        shape("tail1", (0, -0.25, 0.245), (0, -0.42, 0.22), 0.045, 0.024, back),
        shape("tail2", (0, -0.42, 0.22), (0, -0.54, 0.235), 0.022, 0.030, back),
        shape("tail2", (0, -0.55, 0.24), (0, -0.62, 0.265), 0.042, 0.018, pale),
        shape("ear.L", (0.05, 0.20, 0.385), (0.088, 0.175, 0.445), 0.020, 0.030, skin, k=0.015, sx=1.0),
        shape("thigh.L", (0.07, -0.15, 0.225), (0.09, -0.08, 0.135), 0.066, 0.036, fur),
        shape("shin_b.L", (0.09, -0.08, 0.13), (0.09, -0.17, 0.04), 0.032, 0.020, back),
        shape("shin_b.L", (0.09, -0.17, 0.022), (0.095, -0.04, 0.018), 0.022, 0.020, skin, k=0.02),
        shape("arm.L", (0.055, 0.10, 0.21), (0.06, 0.07, 0.115), 0.036, 0.022, fur),
        shape("shin_f.L", (0.06, 0.07, 0.11), (0.06, 0.115, 0.03), 0.020, 0.016, back),
        shape("shin_f.L", (0.06, 0.12, 0.018), (0.062, 0.155, 0.015), 0.018, 0.014, skin, k=0.015),
    ]
    c = Creature("Scurrier", bones, shapes, 0.0085, 0.028, 1500)
    for s in (-1, 1):
        c.ball("head", (0.052 * s, 0.268, 0.348), 0.019, "#120a08")
        c.ball("head", (0.062 * s, 0.280, 0.357), 0.0055, "#fff6e0", seg=6)
        c.spike("head", [(0.025 * s, 0.235, 0.39), (0.032 * s, 0.215, 0.425), (0.052 * s, 0.185, 0.455), (0.060 * s, 0.150, 0.468)], [0.012, 0.010, 0.007], ("#5a4636", "#e2cfa8"), seg=5)
        c.spike("head", [(0.008 * s, 0.352, 0.278), (0.008 * s, 0.355, 0.262)], [0.006], ("#efe2c4", "#efe2c4"), seg=4)
    c.ball("head", (0, 0.366, 0.300), 0.012, "#3a201c", seg=6)
    c.locks(lambda v, n: (v[:, 1] < 0.18) & (v[:, 1] > -0.27) & (n[:, 2] > 0.35) & (abs(v[:, 0]) < 0.05), 26, 0.075, 0.040, seed=2, lift=0.02, sweep=(0, -1, 0.05), min_gap=0.022)
    c.locks(lambda v, n: v[:, 1] < -0.50, 16, 0.085, 0.030, seed=4, lift=0.012, sweep=(0, -1, 0.1), min_gap=0.012)
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}

    def ears(t, n=2, base=0):
        return {"ear.L": (base + 9 * wave(t, n), 0, 6 * wave(t, n, .2)), "ear.R": (base + 9 * wave(t, n, .3), 0, -6 * wave(t, n, .1))}

    c.clip("idle", 2.4, lambda t: {"shift": (0, 0, 0.003 * wave(t, 3)), "feet": still, "pose": {
        "neck": (6 * wave(t), 14 * wave(t), 0), "head": (4 * wave(t, 6), 10 * wave(t, 1, -.1), 0), "tail1": (-10, 12 * wave(t), 0), "tail2": (-16, 16 * wave(t, 1, -.15), 0), **ears(t)}})
    c.clip("walk", 0.55, lambda t: {"shift": (0, 0, 0.012 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .3, .8))), 0.17, 0.55, 0.035), "pose": {
        "body": (3 * wave(t, 2), 4 * wave(t), 0), "neck": (3 * wave(t, 2, .3), -4 * wave(t), 0), "tail1": (-14, 8 * wave(t), 0), "tail2": (-20, 10 * wave(t, 1, -.2), 0)}})
    c.clip("run", 0.34, lambda t: {"shift": (0, 0, 0.045 + 0.045 * wave(t, 1, -.05)), "feet": gait(t, dict(zip(legs, (0, .06, .5, .58))), 0.44, 0.34, 0.075), "pose": {
        "body": (-15 * wave(t, 1, .0), 0, 0), "chest": (17 * wave(t, 1, .12), 0, 0), "neck": (-6 - 8 * wave(t, 1, .1), 0, 0), "head": (2, 0, 0),
        "tail1": (-24 + 16 * wave(t), 0, 0), "tail2": (-10 + 20 * wave(t, 1, -.2), 0, 0), "ear.L": (55, 0, 0), "ear.R": (55, 0, 0)}})
    c.clip("graze", 1.6, lambda t: {"shift": (0, 0, -0.02), "feet": {"_b.L": (0.02, 0), "_b.R": (0.02, 0), "_f.L": (0.03 + .012 * wave(t, 6), 0.012 + .012 * wave(t, 6)), "_f.R": (0.03 - .012 * wave(t, 6), 0.012 - .012 * wave(t, 6))}, "pose": {
        "body": (-6, 0, 0), "chest": (-16, 0, 0), "neck": (-28, 0, 0), "head": (-18 + 7 * wave(t, 8), 0, 0), "tail1": (-26, 6 * wave(t), 0), "tail2": (-22, 10 * wave(t), 0), **ears(t, 3)}})
    # Upright like a sentry, front paws tucked in
    up = {"_b.L": (0.055, 0), "_b.R": (0.055, 0)}

    def sentry(t):
        d = {"shift": (0, -0.025, 0.02 + 0.003 * wave(t, 4)), "feet": {**up, "_f.L": (0, 0), "_f.R": (0, 0)}, "pose": {
            "body": (58, 0, 0), "chest": (14, 0, 0), "neck": (-22, 16 * wave(t), 0), "head": (-44, 24 * wave(t, 1, -.06), 0), "tail1": (-66, 5 * wave(t), 0), "tail2": (4, 9 * wave(t), 0), **ears(t, 3, -12)}}
        d["feet"]["_f.L"] = (0.03, 0.34)
        d["feet"]["_f.R"] = (0.03, 0.34)
        return d
    c.clip("alert", 2.2, sentry)
    c.clip("rest", 3.0, lambda t: {"shift": (0, 0, -0.085 + 0.004 * wave(t)), "feet": {"_b.L": (0.05, 0), "_b.R": (0.05, 0), "_f.L": (0.05, 0), "_f.R": (0.05, 0)}, "pose": {
        "neck": (-20, 0, 0), "head": (6, 0, 0), "tail1": (0, 40, 0), "tail2": (0, 50, 0)}})
    c.clip("attack", 0.5, lambda t: {"shift": (0, 0.05 * math.sin(math.pi * t), 0.02 * math.sin(math.pi * t)), "feet": still, "pose": {"neck": (-14 * math.sin(math.pi * t), 0, 0), "head": (20 * math.sin(math.pi * t), 0, 0)}}, loop=False)
    c.clip("hit", 0.3, lambda t: {"shift": (0, -0.03 * math.sin(math.pi * t), 0.04 * math.sin(math.pi * t)), "feet": still, "pose": {"body": (14 * math.sin(math.pi * t), 0, 12 * math.sin(math.pi * t))}}, loop=False)

    def fall(t):
        r = ease(t, .05, .6)
        return {"shift": (0.05 * r, 0, 0.06 * math.sin(math.pi * min(1, t * 1.6)) - 0.145 * r), "pose": {
            "body": (0, 0, 88 * r), "neck": (16 * r, 0, 0), "head": (12 * r, 0, 0), "tail1": (0, 14 * r, 0), "tail2": (0, 20 * r, 0),
            "thigh.L": (-34 * r, 0, 0), "thigh.R": (-20 * r, 0, 0), "shin_b.L": (24 * r, 0, 0), "shin_b.R": (14 * r, 0, 0), "arm.L": (30 * r, 0, 0), "arm.R": (18 * r, 0, 0)}}
    c.clip("die", 0.8, fall, loop=False)

    def paint(nodes, links, col, at):
        col = noise_tone(nodes, links, col, at, 90.0, (1, 0.14, 1), 0.66, 1.32)
        return noise_tone(nodes, links, col, at, 12.0, (1, 1, 1), 0.88, 1.12)
    c.finish(os.path.join(OUT, "scurrier.glb"), 512, paint)


def massiff():
    hide, back, pale, claw = "#7b7358", "#4a4438", "#b8a37c", "#2a231d"
    bones = {
        "body": (None, (0, -0.55, 0.68), (0, 0.0, 0.72)),
        "chest": ("body", (0, 0.0, 0.72), (0, 0.45, 0.74)),
        "neck": ("chest", (0, 0.45, 0.76), (0, 0.72, 0.86)),
        "head": ("neck", (0, 0.72, 0.86), (0, 1.12, 0.80)),
        "jaw": ("head", (0, 0.76, 0.76), (0, 1.08, 0.68)),
        "tail1": ("body", (0, -0.72, 0.68), (0, -0.98, 0.60)),
        "tail2": ("tail1", (0, -0.98, 0.60), (0, -1.26, 0.60)),
        "thigh.L": ("body", (0.17, -0.52, 0.62), (0.21, -0.40, 0.36)),
        "shin_b.L": ("thigh.L", (0.21, -0.40, 0.36), (0.22, -0.60, 0.05)),
        "arm.L": ("chest", (0.20, 0.36, 0.60), (0.24, 0.28, 0.34)),
        "shin_f.L": ("arm.L", (0.24, 0.28, 0.34), (0.24, 0.38, 0.05)),
    }
    shapes = [
        shape("body", (0, -0.58, 0.68), (0, -0.05, 0.70), 0.19, 0.20, hide),
        shape("body", (0, -0.55, 0.80), (0, 0.0, 0.84), 0.10, 0.11, back),
        shape("body", (0, -0.35, 0.58), (0, 0.1, 0.56), 0.14, 0.17, pale),
        shape("chest", (0, 0.0, 0.70), (0, 0.38, 0.72), 0.22, 0.25, hide),
        shape("chest", (0, 0.05, 0.86), (0, 0.42, 0.92), 0.12, 0.13, back),
        shape("chest", (0, 0.30, 0.56), (0, 0.46, 0.62), 0.17, 0.15, pale),
        shape("neck", (0, 0.42, 0.80), (0, 0.72, 0.86), 0.20, 0.165, hide),
        shape("head", (0, 0.74, 0.88), (0, 0.86, 0.87), 0.165, 0.150, hide, sx=1.15),
        shape("head", (0, 0.88, 0.84), (0, 1.12, 0.79), 0.110, 0.080, hide, k=0.05, sx=1.30),
        shape("head", (0.06, 0.82, 0.975), (0.10, 0.94, 0.93), 0.045, 0.035, back, k=0.03),
        shape("head", (-0.06, 0.82, 0.975), (-0.10, 0.94, 0.93), 0.045, 0.035, back, k=0.03),
        shape("jaw", (0, 0.80, 0.735), (0, 1.09, 0.685), 0.085, 0.060, pale, k=0.02, sx=1.40),
        shape("tail1", (0, -0.72, 0.68), (0, -0.98, 0.60), 0.115, 0.070, hide),
        shape("tail2", (0, -0.98, 0.60), (0, -1.26, 0.60), 0.068, 0.022, back),
        shape("thigh.L", (0.15, -0.52, 0.64), (0.21, -0.40, 0.37), 0.150, 0.080, hide),
        shape("shin_b.L", (0.21, -0.40, 0.36), (0.22, -0.59, 0.14), 0.072, 0.048, hide),
        shape("shin_b.L", (0.22, -0.59, 0.12), (0.22, -0.50, 0.05), 0.050, 0.055, back),
        shape("arm.L", (0.18, 0.36, 0.64), (0.24, 0.28, 0.35), 0.140, 0.080, hide),
        shape("shin_f.L", (0.24, 0.28, 0.34), (0.24, 0.37, 0.12), 0.075, 0.052, hide),
        shape("shin_f.L", (0.24, 0.38, 0.09), (0.24, 0.46, 0.05), 0.055, 0.058, back),
    ]
    c = Creature("Massiff", bones, shapes, 0.020, 0.06, 2400)
    spine = [("head", 0.76, 1.02, .07), ("neck", 0.66, 1.02, .12), ("neck", 0.52, 1.01, .16), ("chest", 0.38, 1.03, .20), ("chest", 0.23, 1.00, .21), ("chest", 0.08, 0.97, .19),
             ("body", -0.07, 0.94, .17), ("body", -0.22, 0.92, .15), ("body", -0.37, 0.90, .13), ("body", -0.52, 0.88, .11), ("body", -0.66, 0.82, .10), ("tail1", -0.80, 0.75, .08), ("tail1", -0.92, 0.70, .07), ("tail2", -1.04, 0.655, .055)]
    for b, y, z, h in spine:
        c.spike(b, [(0, y, z - .04), (0, y - h * .25, z + h * .5), (0, y - h * .75, z + h)], [h * .34, h * .22], (back, "#cbb78c"), seg=6, flat=0.45)
    for s in (-1, 1):
        for i, y in enumerate((0.34, 0.18, 0.02, -0.14, -0.32)):
            h = 0.085 - i * 0.009
            c.spike("chest" if y > 0 else "body", [(0.12 * s, y, 0.915 - i * .016), (0.155 * s, y - h * .3, 0.955 - i * .016), (0.18 * s, y - h, 0.975 - i * .016)], [h * .34, h * .22], (back, "#a8966f"), seg=5)
        c.ball("head", (0.136 * s, 0.930, 0.900), 0.038, "#e0a02c")
        c.ball("head", (0.159 * s, 0.946, 0.903), 0.020, "#0c0806", seg=6)
        c.ball("head", (0.045 * s, 1.195, 0.815), 0.012, "#1c1613", seg=6)
        for i, y in enumerate((1.150, 1.085, 1.02, 0.955)):
            x = 0.075 + i * 0.022
            c.spike("jaw", [(x * s * .95, y - .02, 0.715), (x * s, y - .02, 0.775 if i == 0 else 0.752)], [0.013], ("#e8dcbc", "#fff6dc"), seg=4)
            c.spike("head", [(x * s, y + .012, 0.765), (x * s, y + .012, 0.700 if i == 0 else 0.722)], [0.013], ("#e8dcbc", "#fff6dc"), seg=4)
        side = "L" if s > 0 else "R"
        for lg, y0 in (("shin_b", -0.45), ("shin_f", 0.51)):
            for dx in (-0.042, 0.0, 0.042):
                n = len(c.parts)
                x = (0.22 if lg == "shin_b" else 0.24) + dx
                c.spike("%s.%s" % (lg, side), [(x * s, y0 - .02, 0.045), (x * s * 1.03, y0 + .035, 0.035), (x * s * 1.05, y0 + .075, 0.005)], [0.020, 0.014], (claw, "#6b5b48"), seg=5)
                del c.parts[n + 1:]
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}

    def tail(t, amp=10, n=1, lift=0):
        return {"tail1": (-lift, amp * wave(t, n), 0), "tail2": (-lift, amp * 1.5 * wave(t, n, -.15), 0)}

    c.clip("idle", 3.0, lambda t: {"shift": (0, 0, 0.008 * wave(t, 2)), "feet": still, "pose": {
        "neck": (3 * wave(t), 12 * wave(t), 0), "head": (-3 + 3 * wave(t, 2), 9 * wave(t, 1, -.1), 0), "jaw": (-7 - 5 * wave(t, 5), 0, 0), **tail(t)}})
    c.clip("walk", 0.95, lambda t: {"shift": (0, 0, -0.02 + 0.014 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .25, .75))), 0.56, 0.6, 0.10), "pose": {
        "body": (1.5 * wave(t, 2), 4 * wave(t), 2 * wave(t)), "chest": (0, -5 * wave(t), 0), "neck": (-9 + 3 * wave(t, 2, .2), -2 * wave(t), 0), "head": (5, 0, 0), "jaw": (-3, 0, 0), **tail(t, 11)}})
    c.clip("run", 0.46, lambda t: {"shift": (0, 0, 0.05 * wave(t, 1, -.02)), "feet": gait(t, dict(zip(legs, (0, .10, .48, .60))), 1.20, 0.34, 0.20), "pose": {
        "body": (-9 * wave(t, 1, .02), 0, 0), "chest": (11 * wave(t, 1, .15), 0, 0), "neck": (-12 - 7 * wave(t, 1, .12), 0, 0), "head": (10 + 3 * wave(t), 0, 0), "jaw": (-14, 0, 0),
        "tail1": (-16 + 12 * wave(t), 0, 0), "tail2": (-6 + 14 * wave(t, 1, -.2), 0, 0)}})
    # Feeding: head down, tearing sideways
    c.clip("graze", 1.6, lambda t: {"shift": (0, 0, -0.07), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.10, 0), "_f.R": (0.02, 0)}, "pose": {
        "body": (-7, 0, 0), "chest": (-14, 0, 0), "neck": (-38 + 6 * wave(t, 2), 9 * wave(t, 2, .1), 0), "head": (-6 + 7 * wave(t, 2, .2), 14 * wave(t, 2), 9 * wave(t, 4)), "jaw": (-9 - 9 * wave(t, 4), 0, 0), **tail(t, 6)}})
    c.clip("rest", 4.0, lambda t: {"shift": (0, 0, -0.40 + 0.010 * wave(t)), "feet": {"_b.L": (0.30, 0), "_b.R": (0.30, 0), "_f.L": (0.30, -0.02), "_f.R": (0.26, -0.02)}, "pose": {
        "chest": (4, 0, 0), "neck": (-20, 8 * wave(t), 0), "head": (6, 6 * wave(t, 1, .1), 0), "tail1": (-14, 30, 0), "tail2": (0, 38, 0)}})
    # Threat: low on the front legs, teeth out
    c.clip("alert", 1.4, lambda t: {"shift": (0, -0.05, -0.12 + 0.006 * wave(t, 6)), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.10, 0), "_f.R": (0.05, 0)}, "pose": {
        "body": (-5, 0, 0), "chest": (-6, 0, 0), "neck": (-6 + 1.5 * wave(t, 6), 3 * wave(t), 0), "head": (16, 0, 0), "jaw": (-20 - 4 * wave(t, 3), 0, 0), **tail(t, 5, 2, 12)}})

    def bite(t):
        crouch, leap = ease(t, 0, .35) - ease(t, .35, .5), ease(t, .36, .52) - ease(t, .72, 1)
        return {"shift": (0, -0.12 * crouch + 0.20 * leap, -0.14 * crouch + 0.10 * leap), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.30 * leap, 0.20 * leap), "_f.R": (0.24 * leap, 0.16 * leap)}, "pose": {
            "body": (12 * leap - 4 * crouch, 0, 0), "neck": (-10 * crouch + 8 * leap, 0, 0), "head": (14 * crouch + 8 * leap, 0, 12 * leap), "jaw": (-34 * (ease(t, .1, .4) - ease(t, .52, .6)), 0, 0), **tail(t, 4, 1, 14)}}
    c.clip("attack", 0.85, bite, loop=False)
    c.clip("hit", 0.35, lambda t: {"shift": (0, -0.07 * math.sin(math.pi * t), -0.05 * math.sin(math.pi * t)), "feet": still, "pose": {
        "body": (0, 0, 9 * math.sin(math.pi * t)), "neck": (0, 26 * math.sin(math.pi * t), 0), "head": (12 * math.sin(math.pi * t), 0, 0), "jaw": (-22 * math.sin(math.pi * t), 0, 0)}}, loop=False)

    def fall(t):
        r = ease(t, .1, .7)
        return {"shift": (0.12 * r, 0, -0.44 * r), "pose": {
            "body": (0, 0, 82 * r), "neck": (10 * r, 0, 0), "head": (-8 * r, 0, 0), "jaw": (-16 * r, 0, 0), "tail1": (0, 12 * r, 0),
            "thigh.L": (-26 * r, 0, 0), "thigh.R": (-10 * r, 0, 0), "shin_b.L": (30 * r, 0, 0), "arm.L": (24 * r, 0, 0), "arm.R": (10 * r, 0, 0), "shin_f.L": (-24 * r, 0, 0)}}
    c.clip("die", 1.1, fall, loop=False)

    def paint(nodes, links, col, at):
        # dark bands over the back, scales everywhere
        sep = nodes.new("ShaderNodeSeparateXYZ"); links.new(at, sep.inputs[0])
        wv = nodes.new("ShaderNodeTexWave"); wv.bands_direction = "Y"
        wv.inputs["Scale"].default_value = 1.9; wv.inputs["Distortion"].default_value = 3.0; wv.inputs["Detail Scale"].default_value = 2.0
        links.new(at, wv.inputs["Vector"])
        high = nodes.new("ShaderNodeMapRange"); high.inputs["From Min"].default_value = 0.55; high.inputs["From Max"].default_value = 0.80; high.inputs["To Max"].default_value = 0.42
        links.new(sep.outputs["Z"], high.inputs["Value"])
        band = nodes.new("ShaderNodeMapRange"); band.inputs["From Min"].default_value = 0.55; band.inputs["From Max"].default_value = 0.72
        links.new(wv.outputs[0], band.inputs["Value"])
        mul = nodes.new("ShaderNodeMath"); mul.operation = "MULTIPLY"; links.new(high.outputs[0], mul.inputs[0]); links.new(band.outputs[0], mul.inputs[1])
        inv = nodes.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1.0; links.new(mul.outputs[0], inv.inputs[1])
        vm = nodes.new("ShaderNodeVectorMath"); vm.operation = "SCALE"; links.new(col, vm.inputs[0]); links.new(inv.outputs[0], vm.inputs["Scale"])
        vo = nodes.new("ShaderNodeTexVoronoi"); vo.inputs["Scale"].default_value = 42.0; links.new(at, vo.inputs["Vector"])
        sc = nodes.new("ShaderNodeMapRange"); sc.inputs["From Max"].default_value = 0.6; sc.inputs["To Min"].default_value = 1.18; sc.inputs["To Max"].default_value = 0.66
        links.new(vo.outputs["Distance"], sc.inputs["Value"])
        v2 = nodes.new("ShaderNodeVectorMath"); v2.operation = "SCALE"; links.new(vm.outputs[0], v2.inputs[0]); links.new(sc.outputs[0], v2.inputs["Scale"])
        return noise_tone(nodes, links, v2.outputs[0], at, 4.0, (1, 1, 1), 0.84, 1.16)
    c.finish(os.path.join(OUT, "massiff.glb"), 1024, paint)


def cindermaw():
    """The beast of Ignis Prime from Tom's picture: heavy, plated, four horns, embers under the skin."""
    hide, plate, belly, horn, claw = "#66534f", "#40332f", "#84604f", "#c2a67c", "#8a7354"
    bones = {
        "body": (None, (0, -1.05, 1.45), (0, 0.15, 1.52)),
        "chest": ("body", (0, 0.15, 1.52), (0, 0.95, 1.50)),
        "neck": ("chest", (0, 0.95, 1.52), (0, 1.55, 1.50)),
        "head": ("neck", (0, 1.55, 1.50), (0, 2.55, 1.28)),
        "jaw": ("head", (0, 1.78, 1.24), (0, 2.50, 1.06)),
        "tail1": ("body", (0, -1.45, 1.45), (0, -2.25, 1.22)),
        "tail2": ("tail1", (0, -2.25, 1.22), (0, -3.05, 1.08)),
        "tail3": ("tail2", (0, -3.05, 1.08), (0, -3.85, 1.12)),
        "thigh.L": ("body", (0.50, -1.08, 1.35), (0.64, -0.86, 0.74)),
        "shin_b.L": ("thigh.L", (0.64, -0.86, 0.74), (0.66, -1.08, 0.12)),
        "arm.L": ("chest", (0.58, 0.72, 1.35), (0.74, 0.56, 0.72)),
        "shin_f.L": ("arm.L", (0.74, 0.56, 0.72), (0.76, 0.72, 0.12)),
    }
    shapes = [
        shape("body", (0, -1.15, 1.48), (0, -0.1, 1.50), 0.58, 0.64, hide),
        shape("body", (0, -0.9, 1.20), (0, 0.2, 1.14), 0.44, 0.50, belly, sx=1.05),
        shape("body", (0, -1.1, 1.78), (0, 0.1, 1.90), 0.34, 0.38, plate),
        shape("chest", (0, 0.0, 1.52), (0, 0.80, 1.50), 0.66, 0.62, hide, sx=1.05),
        shape("chest", (0, 0.25, 1.96), (0, 0.80, 1.94), 0.38, 0.36, plate),
        shape("chest", (0, 0.5, 1.12), (0, 0.95, 1.18), 0.42, 0.38, belly),
        shape("neck", (0, 0.95, 1.58), (0, 1.55, 1.54), 0.55, 0.44, hide),
        shape("neck", (0, 1.0, 1.24), (0, 1.55, 1.26), 0.36, 0.28, belly),
        shape("head", (0, 1.58, 1.56), (0, 1.86, 1.52), 0.40, 0.36, hide, sx=1.12),
        shape("head", (0, 1.95, 1.46), (0, 2.42, 1.28), 0.29, 0.20, hide, k=0.10, sx=1.30),
        shape("head", (0.24, 1.78, 1.76), (0.27, 2.10, 1.62), 0.11, 0.08, plate, k=0.07),
        shape("head", (-0.24, 1.78, 1.76), (-0.27, 2.10, 1.62), 0.11, 0.08, plate, k=0.07),
        shape("head", (0.34, 1.70, 1.32), (0.30, 1.98, 1.26), 0.17, 0.12, hide, k=0.08),
        shape("head", (-0.34, 1.70, 1.32), (-0.30, 1.98, 1.26), 0.17, 0.12, hide, k=0.08),
        shape("jaw", (0, 1.82, 1.14), (0, 2.42, 1.02), 0.19, 0.13, belly, k=0.04, sx=1.55),
        shape("tail1", (0, -1.45, 1.46), (0, -2.25, 1.22), 0.46, 0.28, hide),
        shape("tail2", (0, -2.25, 1.22), (0, -3.05, 1.08), 0.27, 0.16, hide),
        shape("tail3", (0, -3.05, 1.08), (0, -3.85, 1.12), 0.155, 0.045, plate),
        shape("thigh.L", (0.46, -1.08, 1.36), (0.64, -0.86, 0.80), 0.42, 0.28, hide),
        shape("shin_b.L", (0.64, -0.86, 0.74), (0.66, -1.05, 0.26), 0.25, 0.20, hide),
        shape("shin_b.L", (0.66, -1.05, 0.16), (0.67, -0.84, 0.12), 0.22, 0.20, plate, k=0.06),
        shape("arm.L", (0.52, 0.74, 1.42), (0.74, 0.56, 0.78), 0.44, 0.29, hide),
        shape("shin_f.L", (0.74, 0.56, 0.72), (0.76, 0.70, 0.26), 0.27, 0.22, hide),
        shape("shin_f.L", (0.76, 0.72, 0.16), (0.77, 0.94, 0.12), 0.23, 0.21, plate, k=0.06),
    ]
    c = Creature("Cindermaw", bones, shapes, 0.042, 0.13, 3300)
    # Plates over the back like roof tiles, the middle row stands up as a comb
    rows = [("neck", 1.40, 1.96, .25), ("neck", 1.14, 2.08, .30), ("chest", 0.86, 2.22, .36), ("chest", 0.56, 2.28, .40), ("chest", 0.26, 2.28, .38), ("body", -0.04, 2.25, .32), ("body", -0.34, 2.21, .28),
            ("body", -0.64, 2.16, .28), ("body", -0.94, 2.09, .28), ("body", -1.22, 2.00, .27), ("tail1", -1.50, 1.87, .26), ("tail1", -1.78, 1.70, .24), ("tail1", -2.06, 1.57, .22), ("tail2", -2.32, 1.45, .19),
            ("tail2", -2.58, 1.35, .17), ("tail2", -2.84, 1.28, .15), ("tail3", -3.08, 1.23, .13), ("tail3", -3.32, 1.20, .11), ("tail3", -3.54, 1.18, .09)]
    lo, hi = plate, "#7d6660"
    for b, y, z, h in rows:
        saddle_here = -0.75 < y < 0.40
        if not saddle_here:
            c.spike(b, [(0, y + h * .4, z - h * .35), (0, y - h * .15, z + h * .16), (0, y - h * .95, z + h * .72)], [h * .55, h * .42], (lo, hi), seg=6, flat=0.85)
        if y < -2.9:
            continue
        # half width of the trunk there: how far the side plates sit from the middle
        wide = 0.74 if y > -1.3 else max(0.24, 0.74 + (y + 1.3) * 0.36)
        for s in (-1, 1):
            for n, (ax, drop, k) in enumerate(((0.50, 0.17, .95), (0.86, 0.46, .85))):
                if saddle_here or (n == 1 and (y < -2.1 or y > 1.2)):
                    continue
                x0, z0, r = ax * wide, z - drop * wide * 1.15, h * k
                c.spike(b, [(x0 * s, y + r * .45, z0 - r * .22), ((x0 + r * .20) * s, y - r * .15, z0 + r * .10), ((x0 + r * .42) * s, y - r * .95, z0 + r * .30)], [r * .52, r * .42], (lo, hi), seg=6, flat=0.95)
    # Horns: one on the nose, two long ones sweeping back and out, short ones on the cheeks
    c.spike("head", [(0, 2.34, 1.42), (0, 2.42, 1.62), (0, 2.41, 1.80), (0, 2.33, 1.96)], [.115, .085, .05], ("#6b5640", horn), seg=7)
    for s in (-1, 1):
        c.spike("head", [(.24 * s, 1.72, 1.80), (.36 * s, 1.64, 1.98), (.46 * s, 1.62, 2.18), (.50 * s, 1.72, 2.40), (.47 * s, 1.90, 2.56)], [.135, .115, .085, .05], ("#6b5640", horn), seg=8)
        for (x, y, z), d, r in (((.44, 1.62, 1.42), (.20, -.10, .06), .075), ((.44, 1.76, 1.24), (.17, -.04, -.04), .062), ((.36, 1.92, 1.13), (.12, .0, -.08), .05)):
            c.spike("head", [(x * s, y, z), ((x + d[0] * .5) * s, y + d[1] * .3, z + d[2] * .5), ((x + d[0]) * s, y + d[1], z + d[2] + .02)], [r, r * .7], ("#6b5640", horn), seg=6)
        c.ball("head", (0.335 * s, 2.01, 1.565), 0.070, "#ffb02e")
        c.ball("head", (0.382 * s, 2.030, 1.570), 0.022, "#140a06", seg=6, scale=(.7, .6, 1.5))
        c.ball("head", (0.12 * s, 2.585, 1.33), 0.034, "#120b0b", seg=6, scale=(1, .6, 1))
        for i, y in enumerate((2.50, 2.38, 2.26, 2.14, 2.02)):
            x = 0.165 + i * 0.040
            big = i in (0, 2)
            c.spike("jaw", [(x * s, y - .02, 1.09), (x * 1.06 * s, y, 1.27 if big else 1.19)], [.034 if big else .024], ("#cdb68c", "#f4e6c4"), seg=5)
            c.spike("head", [(x * s, y + .05, 1.20), (x * 1.05 * s, y + .05, 1.04 if i == 1 else 1.11)], [.03 if i == 1 else .023], ("#cdb68c", "#f4e6c4"), seg=5)
        c.spike("jaw", [(.10 * s, 2.40, .94), (.12 * s, 2.44, .85), (.13 * s, 2.42, .76)], [.05, .035], ("#6b5640", horn), seg=5)
        side = "L" if s > 0 else "R"
        for lg, x0, y0, n in (("shin_b", .67, -.72, 3), ("shin_f", .77, 1.05, 4)):
            for j in range(n):
                dx = (j - (n - 1) / 2) * 0.115
                k = len(c.parts)
                x = x0 + dx
                c.spike("%s.%s" % (lg, side), [(x * s, y0 - abs(dx) * .4, .12), ((x + dx * .2) * s, y0 + .11 - abs(dx) * .4, .11), ((x + dx * .3) * s, y0 + .22 - abs(dx) * .4, .012)], [.085, .066], ("#6a543f", "#c0a67c"), seg=5)
                del c.parts[k + 1:]
        for lg, pts in (("shin_f", ((.98, .50, .74), (1.12, .40, .80))), ("shin_f", ((.97, .58, .52), (1.09, .50, .56)))):
            k = len(c.parts)
            c.spike("%s.%s" % (lg, side), [(pts[0][0] * s, pts[0][1], pts[0][2]), (pts[1][0] * s, pts[1][1], pts[1][2])], [.07], ("#4b3c30", horn), seg=5)
            del c.parts[k + 1:]
    c.saddle(-0.12, 1.50, 0.05, "#7d6248", 60)
    for x in (-1, 1):
        c.block("body", (0.80 * x, -0.50, 1.62), (0.24, 0.44, 0.44), "#6f5233", (0, 6 * x, 0), 0.25)
        c.block("body", (0.92 * x, -0.50, 1.76), (0.06, 0.46, 0.22), "#4a331f", (0, 6 * x, 0), 0.1)
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}
    off = dict(zip(legs, (0.0, 0.5, 0.25, 0.75)))

    def tail(t, amp=7, n=1, lift=0):
        return {"tail1": (-lift, amp * wave(t, n), 0), "tail2": (-lift, amp * 1.3 * wave(t, n, -.14), 0), "tail3": (-lift, amp * 1.6 * wave(t, n, -.28), 0)}

    c.clip("idle", 4.4, lambda t: {"shift": (0, 0, 0.014 * wave(t, 2)), "feet": still, "pose": {
        "neck": (-3 + 2 * wave(t, 2), 9 * wave(t), 0), "head": (-3 + 2 * wave(t, 2, .1), 7 * wave(t, 1, -.1), 0), "jaw": (-3 - 2 * wave(t, 2), 0, 0), **tail(t)}})
    c.clip("walk", 1.7, lambda t: {"shift": (0.035 * wave(t), 0, 0.022 * wave(t, 2)), "feet": gait(t, off, 1.05, 0.64, 0.20), "pose": {
        "body": (0.8 * wave(t, 2, .1), 3 * wave(t), 2.4 * wave(t)), "chest": (0, -4 * wave(t), 0), "neck": (-6 + 2.5 * wave(t, 2, .2), -2 * wave(t), 0), "head": (-2 + 2 * wave(t, 2), 0, 0), "jaw": (-2, 0, 0), **tail(t, 10)}})
    c.clip("run", 0.66, lambda t: {"shift": (0, 0, 0.10 * wave(t, 1, .02)), "feet": gait(t, dict(zip(legs, (0, .12, .48, .60))), 1.95, 0.37, 0.36), "pose": {
        "body": (-6 * wave(t, 1, .0), 0, 0), "chest": (7 * wave(t, 1, .15), 0, 0), "neck": (-9 - 5 * wave(t, 1, .15), 0, 0), "head": (6 + 3 * wave(t), 0, 0), "jaw": (-9 - 4 * wave(t), 0, 0),
        "tail1": (-13 + 7 * wave(t), 0, 0), "tail2": (-3 + 9 * wave(t, 1, -.18), 0, 0), "tail3": (9 * wave(t, 1, -.34), 0, 0)}})
    # Eating: crunches warm slag from the ground
    c.clip("graze", 2.6, lambda t: {"shift": (0, 0, -0.10), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.20, 0), "_f.R": (-0.08, 0)}, "pose": {
        "body": (-6, 0, 0), "chest": (-11, 0, 0), "neck": (-26 + 4 * wave(t, 2), 8 * wave(t), 0), "head": (-14 + 4 * wave(t, 2, .2), 6 * wave(t, 2), 0), "jaw": (-11 - 9 * wave(t, 4), 0, 0), **tail(t, 6)}})
    lying = {"_b.L": (0.44, -0.02), "_b.R": (0.44, -0.02), "_f.L": (0.52, -0.02), "_f.R": (0.42, -0.02)}
    c.clip("rest", 5.6, lambda t: {"shift": (0, 0, -0.74 + 0.016 * wave(t)), "feet": lying, "pose": {
        "neck": (-13 + 1.5 * wave(t), 10, 0), "head": (4, 6, 0), "jaw": (-1, 0, 0), "tail1": (4, 14, 0), "tail2": (5, 20, 0), "tail3": (3, 24, 0)}})
    # Threat: head low, horns forward, jaws open so that the embers show
    c.clip("alert", 2.0, lambda t: {"shift": (0, -0.05, -0.12 + 0.008 * wave(t, 4)), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.18, 0), "_f.R": (0.05, 0)}, "pose": {
        "body": (-3, 0, 0), "chest": (-3, 0, 0), "neck": (-9 + 1.5 * wave(t, 2), 4 * wave(t), 0), "head": (6, 3 * wave(t, 1, .1), 0), "jaw": (-15 - 4 * wave(t, 2), 0, 0), **tail(t, 12, 1, 6)}})

    def gore(t):
        dip, up = ease(t, 0, .4) - ease(t, .4, .56), ease(t, .42, .6) - ease(t, .7, 1)
        return {"shift": (0, 0.30 * up - 0.12 * dip, -0.10 * dip), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (0.16 * up, 0.16 * up), "_f.R": (0, 0)}, "pose": {
            "body": (-4 * dip + 5 * up, 0, 0), "neck": (-22 * dip + 22 * up, 12 * up, 0), "head": (-18 * dip + 20 * up, 0, 12 * up), "jaw": (-16 * up, 0, 0), **tail(t, 10)}}
    c.clip("attack", 1.0, gore, loop=False)

    def spit(t):
        draw, out = ease(t, 0, .42) - ease(t, .42, .54), ease(t, .43, .55) - ease(t, .72, 1)
        return {"shift": (0, -0.16 * draw + 0.14 * out, 0.02 * draw), "feet": still, "pose": {
            "chest": (4 * draw - 3 * out, 0, 0), "neck": (22 * draw - 8 * out, 0, 0), "head": (-14 * draw + 9 * out, 0, 0), "jaw": (-6 * draw - 32 * out, 0, 0), **tail(t, 5)}}
    c.clip("spit", 0.8, spit, loop=False)
    c.clip("jump", 0.9, lambda t: leap(t, tail(t, 4)), loop=False)
    c.clip("hit", 0.45, lambda t: {"shift": (0, -0.08 * math.sin(math.pi * t), -0.05 * math.sin(math.pi * t)), "feet": still, "pose": {
        "body": (0, 0, 4 * math.sin(math.pi * t)), "neck": (8 * math.sin(math.pi * t), 15 * math.sin(math.pi * t), 0), "head": (10 * math.sin(math.pi * t), 0, 0), "jaw": (-16 * math.sin(math.pi * t), 0, 0)}}, loop=False)

    def fall(t):
        k, r = ease(t, 0, .45), ease(t, .3, .85)
        return {"shift": (0.40 * r, 0, -0.60 * k - 0.16 * r), "pose": {
            "body": (0, 0, 70 * r), "neck": (-20 * k, 0, 0), "head": (-8 * k, 0, 0), "jaw": (-16 * r, 0, 0), "tail1": (-6 * r, 12 * r, 0), "tail2": (0, 14 * r, 0),
            "thigh.L": (30 * k, 0, 0), "thigh.R": (24 * k, 0, 0), "shin_b.L": (-56 * k, 0, 0), "shin_b.R": (-38 * k, 0, 0),
            "arm.L": (-28 * k, 0, 0), "arm.R": (-14 * k, 0, 0), "shin_f.L": (42 * k, 0, 0), "shin_f.R": (26 * k, 0, 0)}}
    c.clip("die", 1.7, fall, loop=False)

    def node(nodes, kind, **inputs):
        n = nodes.new(kind)
        for k, v in inputs.items():
            n.inputs[k.replace("_", " ")].default_value = v
        return n

    def paint(nodes, links, col, at):
        # pebbled scales, larger on the shoulders
        vo = node(nodes, "ShaderNodeTexVoronoi", Scale=15.0); links.new(at, vo.inputs["Vector"])
        sc = node(nodes, "ShaderNodeMapRange", From_Max=0.62, To_Min=1.42, To_Max=0.60); links.new(vo.outputs["Distance"], sc.inputs["Value"])
        v2 = nodes.new("ShaderNodeVectorMath"); v2.operation = "SCALE"; links.new(col, v2.inputs[0]); links.new(sc.outputs[0], v2.inputs["Scale"])
        return noise_tone(nodes, links, v2.outputs[0], at, 2.6, (1, 1, 1), 0.80, 1.22)

    def glow(nodes, links, col, at, skin):
        """Cracks on the flanks, slits along the neck, and the eyes."""
        def math_(op, a, b):
            m = nodes.new("ShaderNodeMath"); m.operation = op; m.use_clamp = op == "MULTIPLY"
            for i, q in enumerate((a, b)):
                if isinstance(q, (int, float)):
                    m.inputs[i].default_value = q
                else:
                    links.new(q, m.inputs[i])
            return m.outputs[0]
        sep = nodes.new("ShaderNodeSeparateXYZ"); links.new(at, sep.inputs[0])
        x, y, z = math_("ABSOLUTE", sep.outputs["X"], 0), sep.outputs["Y"], sep.outputs["Z"]

        def between(v, a, b, soft=0.12):
            lo = node(nodes, "ShaderNodeMapRange", From_Min=a - soft, From_Max=a + soft); links.new(v, lo.inputs["Value"])
            up = node(nodes, "ShaderNodeMapRange", From_Min=b - soft, From_Max=b + soft, To_Min=1.0, To_Max=0.0); links.new(v, up.inputs["Value"])
            return math_("MULTIPLY", lo.outputs[0], up.outputs[0])
        nz = node(nodes, "ShaderNodeTexNoise", Scale=3.0); links.new(at, nz.inputs["Vector"])
        warp = nodes.new("ShaderNodeVectorMath"); warp.operation = "MULTIPLY_ADD"
        links.new(nz.outputs["Color"], warp.inputs[0]); warp.inputs[1].default_value = (0.35, 0.35, 0.35); links.new(at, warp.inputs[2])
        vo = node(nodes, "ShaderNodeTexVoronoi", Scale=2.1); vo.feature = "DISTANCE_TO_EDGE"; links.new(warp.outputs[0], vo.inputs["Vector"])
        crack = node(nodes, "ShaderNodeMapRange", From_Min=0.006, From_Max=0.034, To_Min=1.0, To_Max=0.0); links.new(vo.outputs[0], crack.inputs["Value"])
        flank = math_("MULTIPLY", between(y, -1.35, 0.75, .2), between(z, 0.85, 1.55, .12))
        flank = math_("MULTIPLY", flank, between(x, 0.36, 3.0, .05))
        legs_ = math_("MULTIPLY", math_("MULTIPLY", between(z, 0.35, 1.1, .1), between(x, 0.75, 2.0, .06)), 0.55)
        # only in places, so that the hide stays dark
        n2 = node(nodes, "ShaderNodeTexNoise", Scale=1.7); links.new(at, n2.inputs["Vector"])
        some = node(nodes, "ShaderNodeMapRange", From_Min=0.44, From_Max=0.60); links.new(n2.outputs[0], some.inputs["Value"])
        cracks = math_("MULTIPLY", math_("MULTIPLY", crack.outputs[0], some.outputs[0]), math_("MAXIMUM", flank, legs_))
        tilt = nodes.new("ShaderNodeVectorMath"); tilt.operation = "DOT_PRODUCT"; tilt.inputs[1].default_value = (0, 1, 0.35); links.new(at, tilt.inputs[0])
        slant = tilt.outputs["Value"]
        fr = math_("PINGPONG", slant, 0.075)
        slit = node(nodes, "ShaderNodeMapRange", From_Min=0.046, From_Max=0.064); links.new(fr, slit.inputs["Value"])
        slits = math_("MULTIPLY", slit.outputs[0], math_("MULTIPLY", between(y, 1.02, 1.56, .04), math_("MULTIPLY", between(z, 1.10, 1.62, .08), between(x, 0.22, 2.0, .05))))
        heat = math_("MULTIPLY", math_("MAXIMUM", cracks, slits), skin)
        ramp = nodes.new("ShaderNodeValToRGB"); links.new(heat, ramp.inputs[0])
        e = ramp.color_ramp.elements
        e[0].position, e[0].color = 0.05, (0, 0, 0, 1)
        e[1].position, e[1].color = 1.0, (1.0, 0.42, 0.07, 1)
        m = e.new(0.45); m.color = (0.85, 0.09, 0.01, 1)
        # eyes: the painted colour itself, nothing else on the animal is that yellow
        sc = nodes.new("ShaderNodeSeparateColor"); links.new(col, sc.inputs[0])
        eye = math_("MULTIPLY", between(sc.outputs[0], 0.90, 2.0, .04), between(sc.outputs[2], -1.0, 0.10, .02))
        add = nodes.new("ShaderNodeMix"); add.data_type = "RGBA"
        links.new(eye, add.inputs["Factor"]); links.new(ramp.outputs[0], add.inputs["A"]); add.inputs["B"].default_value = (1.0, 0.45, 0.05, 1)
        return add.outputs["Result"]
    c.finish(os.path.join(OUT, "cindermaw.glb"), 1024, paint, glow)


def lava_flea():
    # A six-legged jumper of Ignis Prime: cinder-coloured armour plates, glowing seams, huge folded hind legs
    plate, dark, belly, ember = "#4a3a38", "#2a2122", "#8a4a30", "#ff7a22"
    bones = {
        "body": (None, (0, -0.55, 0.95), (0, 0.0, 1.02)),
        "chest": ("body", (0, 0.0, 1.02), (0, 0.45, 0.98)),
        "head": ("chest", (0, 0.45, 0.98), (0, 0.95, 0.82)),
        "tail1": ("body", (0, -0.55, 0.95), (0, -1.05, 0.80)),
        "feeler.L": ("head", (0.10, 0.82, 1.00), (0.34, 1.30, 1.30)),
        "thigh.L": ("body", (0.30, -0.40, 0.90), (0.62, -0.95, 1.50)),
        "shin_b.L": ("thigh.L", (0.62, -0.95, 1.50), (0.66, -0.55, 0.05)),
        "arm.L": ("chest", (0.28, 0.02, 0.85), (0.62, 0.02, 0.95)),
        "shin_m.L": ("arm.L", (0.62, 0.02, 0.95), (0.74, 0.16, 0.04)),
        "upper.L": ("chest", (0.22, 0.38, 0.85), (0.46, 0.55, 0.92)),
        "shin_f.L": ("upper.L", (0.46, 0.55, 0.92), (0.50, 0.78, 0.04)),
    }
    shapes = [
        shape("body", (0, -0.50, 0.98), (0, 0.0, 1.05), 0.36, 0.38, plate),
        shape("body", (0, -0.45, 0.78), (0, 0.10, 0.80), 0.24, 0.24, belly),
        shape("chest", (0, 0.05, 1.04), (0, 0.42, 1.00), 0.36, 0.27, plate),
        shape("head", (0, 0.52, 0.98), (0, 0.80, 0.90), 0.23, 0.17, dark),
        shape("head", (0, 0.80, 0.84), (0, 1.00, 0.70), 0.12, 0.05, belly, k=0.04),
        shape("tail1", (0, -0.60, 0.94), (0, -1.05, 0.78), 0.29, 0.10, plate),
        shape("thigh.L", (0.28, -0.42, 0.92), (0.60, -0.92, 1.46), 0.17, 0.085, plate),
        shape("shin_b.L", (0.62, -0.95, 1.48), (0.66, -0.58, 0.08), 0.075, 0.042, dark),
        shape("shin_b.L", (0.66, -0.60, 0.07), (0.67, -0.34, 0.045), 0.055, 0.035, dark, k=0.04),
        shape("arm.L", (0.26, 0.02, 0.86), (0.60, 0.02, 0.94), 0.10, 0.055, plate),
        shape("shin_m.L", (0.62, 0.02, 0.94), (0.74, 0.16, 0.05), 0.050, 0.030, dark),
        shape("upper.L", (0.20, 0.38, 0.86), (0.45, 0.55, 0.91), 0.085, 0.048, plate),
        shape("shin_f.L", (0.46, 0.55, 0.91), (0.50, 0.78, 0.05), 0.045, 0.028, dark),
    ]
    c = Creature("LavaFlea", bones, shapes, 0.026, 0.07, 2600)
    # overlapping back plates with ember light in the gaps
    for i, (y, z, r) in enumerate([(-0.86, 0.95, 0.20), (-0.62, 1.10, 0.27), (-0.34, 1.20, 0.33), (-0.04, 1.24, 0.35), (0.26, 1.18, 0.31)]):
        bone = "tail1" if i == 0 else "chest" if i == 4 else "body"
        c.ball(bone, (0, y, z), r, "#5b4640" if i % 2 else "#4c3b38", seg=12, scale=(1.12, 0.62, 0.55))
        c.ball(bone, (0, y - 0.13, z - 0.04), r * 0.93, ember, seg=12, scale=(1.12, 0.18, 0.52))
        c.spike(bone, [(0, y - 0.05, z + r * 0.45), (0, y - 0.16, z + r * 0.45 + 0.10), (0, y - 0.30, z + r * 0.45 + 0.13)], [0.05, 0.03], ("#3a2d2c", "#c98a52"), seg=5)
    for s in (-1, 1):
        c.ball("head", (0.165 * s, 0.72, 1.00), 0.062, "#160b08", seg=10)
        c.ball("head", (0.190 * s, 0.75, 1.025), 0.018, "#ffd9a0", seg=6)
        c.spike("head", [(0.05 * s, 0.94, 0.74), (0.09 * s, 1.03, 0.62), (0.03 * s, 1.07, 0.54)], [0.030, 0.018], ("#2a1d1a", "#e0b27a"), seg=5)
    c.spike("feeler.L", [(0.10, 0.80, 1.02), (0.20, 1.02, 1.22), (0.34, 1.26, 1.28), (0.44, 1.46, 1.20)], [0.022, 0.015, 0.009], (dark, ember), seg=5)
    for b, p, q in (("shin_b.L", (0.625, -0.90, 1.20), (0.625, -1.06, 1.12)), ("shin_b.L", (0.64, -0.80, 0.80), (0.64, -0.95, 0.72)), ("thigh.L", (0.60, -0.92, 1.52), (0.62, -1.02, 1.66))):
        c.spike(b, [p, q], [0.035], ("#3a2d2c", "#c98a52"), seg=5)
    legs = ("_b.L", "_b.R", "_m.L", "_m.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}

    def feel(t, n=2, base=0):
        return {"feeler.L": (base + 12 * wave(t, n), 9 * wave(t, 1, .2), 0), "feeler.R": (base + 12 * wave(t, n, .3), -9 * wave(t, 1, .1), 0)}

    c.clip("idle", 2.6, lambda t: {"shift": (0, 0, 0.012 * wave(t, 2)), "feet": still, "pose": {"head": (3 * wave(t, 2), 9 * wave(t), 0), "tail1": (4 * wave(t, 2, .2), 0, 0), **feel(t)}})
    c.clip("walk", 0.7, lambda t: {"shift": (0, 0, 0.02 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .5, 0, .1, .6))), 0.50, 0.6, 0.12), "pose": {"head": (3 * wave(t, 2), 0, 0), "tail1": (0, 5 * wave(t), 0), **feel(t, 2)}})

    # A run is a row of leaps: push off, fly with the legs folded back, land in front
    def leap(t):
        up = max(0.0, math.sin(math.pi * min(1.0, max(0.0, (t - .22) / .6))))
        down = 1.0 - ease(t, 0, .22) + ease(t, .82, 1)
        feet = {}
        for lg in legs:
            back = lg.startswith("_b")
            on_ground = 0.55 * (1 - 2 * ease(t, 0, .25)) if t < .25 else 0
            swing = -0.55 + 1.1 * ease(t, .3, .9) if t >= .25 else on_ground
            feet[lg] = (swing * (1.0 if back else 0.6), 0.55 * up)
        return {"shift": (0, 0, 0.75 * up - 0.16 * down), "feet": feet, "pose": {"body": (14 * math.cos(math.pi * t) * (0.3 + 0.7 * up), 0, 0), "head": (-8 * up, 0, 0), "tail1": (-12 * up, 0, 0), **feel(t, 1, -26)}}
    c.clip("run", 0.62, leap)
    c.clip("graze", 1.8, lambda t: {"shift": (0, 0, -0.10), "feet": still, "pose": {"body": (-7, 0, 0), "chest": (-10, 0, 0), "head": (-26 + 6 * wave(t, 5), 8 * wave(t), 0), **feel(t, 4, -18)}})
    c.clip("alert", 1.6, lambda t: {"shift": (0, 0, -0.06), "feet": still, "pose": {"body": (8, 0, 0), "head": (10, 16 * wave(t), 0), "tail1": (-8, 0, 0), **feel(t, 6, 18)}})
    c.clip("rest", 3.2, lambda t: {"shift": (0, 0, -0.46 + 0.008 * wave(t)), "feet": still, "pose": {"head": (-12, 0, 0), **feel(t, 1, -34)}})
    c.clip("attack", 0.7, lambda t: {"shift": (0, 0.30 * math.sin(math.pi * t), 0.10 * math.sin(math.pi * t)), "feet": still, "pose": {"body": (12 * math.sin(math.pi * t), 0, 0), "head": (-22 * math.sin(math.pi * t), 0, 0)}}, loop=False)
    c.clip("hit", 0.35, lambda t: {"shift": (0, -0.10 * math.sin(math.pi * t), -0.08 * math.sin(math.pi * t)), "feet": still, "pose": {"body": (0, 0, 8 * math.sin(math.pi * t)), "head": (14 * math.sin(math.pi * t), 0, 0)}}, loop=False)

    def fall(t):
        r = ease(t, .1, .75)
        return {"shift": (0, 0, -0.52 * r), "pose": {"body": (0, 0, 150 * r), "head": (-20 * r, 0, 0), "thigh.L": (-50 * r, 0, 0), "thigh.R": (-38 * r, 0, 0), "shin_b.L": (50 * r, 0, 0), "shin_b.R": (40 * r, 0, 0),
            "arm.L": (0, 0, -40 * r), "arm.R": (0, 0, 40 * r), "upper.L": (0, 0, -30 * r), "upper.R": (0, 0, 30 * r)}}
    c.clip("die", 1.2, fall, loop=False)

    def paint(nodes, links, col, at):
        col = noise_tone(nodes, links, col, at, 26.0, (1, 1, 1), 0.70, 1.28)
        return noise_tone(nodes, links, col, at, 5.0, (1, 1, 1), 0.84, 1.16)
    c.finish(os.path.join(OUT, "lava_flea.glb"), 1024, paint)


def ashwing():
    """Glider of Ignis Prime: rides the hot air over the lava on wide skin wings, long tail with a rudder, embers in the wing roots."""
    hide, back, belly, skin, bill = "#5d5557", "#383135", "#a5785c", "#8d4a34", "#cbb086"
    bones = {
        "body": (None, (0, -0.28, 0.62), (0, 0.10, 0.66)),
        "chest": ("body", (0, 0.10, 0.66), (0, 0.42, 0.70)),
        "neck": ("chest", (0, 0.42, 0.72), (0, 0.80, 0.84)),
        "head": ("neck", (0, 0.80, 0.84), (0, 1.35, 0.80)),
        "jaw": ("head", (0, 0.86, 0.78), (0, 1.32, 0.74)),
        "tail1": ("body", (0, -0.42, 0.62), (0, -0.90, 0.60)),
        "tail2": ("tail1", (0, -0.90, 0.60), (0, -1.40, 0.60)),
        "tail3": ("tail2", (0, -1.40, 0.60), (0, -1.95, 0.60)),
        "wing1.L": ("chest", (0.17, 0.34, 0.74), (0.72, 0.48, 0.78)),
        "wing2.L": ("wing1.L", (0.72, 0.48, 0.78), (1.32, 0.40, 0.78)),
        "wing3.L": ("wing2.L", (1.32, 0.40, 0.78), (2.20, -0.12, 0.76)),
        "thigh.L": ("body", (0.13, -0.26, 0.56), (0.18, -0.12, 0.32)),
        "shin_b.L": ("thigh.L", (0.18, -0.12, 0.32), (0.18, -0.24, 0.05)),
    }
    shapes = [
        shape("body", (0, -0.36, 0.63), (0, 0.06, 0.66), 0.15, 0.20, hide),
        shape("body", (0, -0.30, 0.57), (0, 0.08, 0.56), 0.11, 0.14, belly),
        shape("chest", (0, 0.06, 0.66), (0, 0.36, 0.70), 0.21, 0.19, hide, sx=1.12),
        shape("chest", (0, 0.10, 0.54), (0, 0.36, 0.60), 0.15, 0.13, belly),
        shape("chest", (0, 0.0, 0.80), (0, 0.34, 0.85), 0.09, 0.08, back),
        shape("neck", (0, 0.42, 0.72), (0, 0.80, 0.86), 0.125, 0.085, hide),
        shape("neck", (0, 0.44, 0.65), (0, 0.80, 0.79), 0.085, 0.055, belly),
        shape("head", (0, 0.83, 0.87), (0, 0.98, 0.86), 0.098, 0.082, hide),
        shape("head", (0, 0.98, 0.855), (0, 1.06, 0.845), 0.066, 0.052, hide),
        shape("tail1", (0, -0.44, 0.63), (0, -0.90, 0.60), 0.115, 0.060, hide),
        shape("tail2", (0, -0.90, 0.60), (0, -1.40, 0.60), 0.056, 0.034, back),
        shape("tail3", (0, -1.40, 0.60), (0, -1.92, 0.60), 0.033, 0.016, back),
        shape("wing1.L", (0.13, 0.32, 0.74), (0.72, 0.48, 0.78), 0.095, 0.050, hide),
        shape("wing2.L", (0.72, 0.48, 0.78), (1.32, 0.40, 0.78), 0.047, 0.034, back),
        shape("wing3.L", (1.32, 0.40, 0.78), (2.16, -0.10, 0.76), 0.030, 0.012, back),
        shape("thigh.L", (0.11, -0.26, 0.56), (0.18, -0.12, 0.33), 0.095, 0.045, hide),
        shape("shin_b.L", (0.18, -0.12, 0.32), (0.18, -0.23, 0.08), 0.036, 0.024, back),
        shape("shin_b.L", (0.18, -0.24, 0.035), (0.18, -0.12, 0.028), 0.030, 0.024, bill, k=0.02),
    ]
    c = Creature("Ashwing", bones, shapes, 0.019, 0.055, 2300)

    # Wing skin: four long finger bones hold it, the back edge hangs in scallops between them
    cols = ((back, "#6b3a2c"), (hide, skin), (skin, "#a8563a"), (hide, skin))
    xs = (0.10, 0.30, 0.52, 0.74, 0.94, 1.14, 1.34, 1.56, 1.78, 2.00, 2.20)

    def front(x):
        if x < .72: return .32 + (x - .13) * .27
        if x < 1.32: return .48 - (x - .72) * .133
        return .40 - (x - 1.32) * .591

    def rear(x):
        f = -0.52 + 0.16 * x if x < 1.3 else -0.312 - (x - 1.3) * -0.20
        scallop = 0.10 * abs(math.sin(math.pi * (x - .1) / 0.52))
        return min(f + scallop, front(x) - 0.02)

    def held(x):
        """Which finger moves the skin at this distance from the body"""
        a = ease(x, .10, .34); b = ease(x, .60, .86); d = ease(x, 1.20, 1.46)
        return {"chest": 1 - a, "wing1.L": a * (1 - b), "wing2.L": b * (1 - d), "wing3.L": d}
    rows = []
    for i in range(6):
        q = i / 5
        row = []
        for x in xs:
            fy, ry = front(x), rear(x)
            y = fy + (ry - fy) * q
            wgt = held(x)
            if x < .32 and q > .55:   # the inner back corner hangs on the hip
                wgt["body"] = wgt.pop("chest") + .001; wgt["chest"] = 0.0
            row.append(((x, y, .775 - 0.05 * q * (1 - x / 2.4) - 0.10 * (1 - ease(x, .1, .4)) * q), wgt, cols[min(3, int(q * 3.99))] if q > 0 else cols[0]))
        rows.append(row)
    for s in (1, -1):
        membrane(c, s, rows, 0.016, 0.035)
        side = "L" if s > 0 else "R"
        # finger bones under the skin, from the wrist to the back edge
        for (x0, y0), x1, b in (((.72, .46), .62, "wing1"), ((.72, .46), 1.14, "wing2"), ((1.30, .38), 1.62, "wing3"), ((1.30, .38), 1.92, "wing3")):
            k = len(c.parts)
            y1 = rear(x1)
            c.spike("%s.%s" % (b, side), [(x0 * s, y0, .775), ((x0 + (x1 - x0) * .5) * s, y0 + (y1 - y0) * .45, .772), (x1 * s, y1 - .03, .745)], [.021, .015], (back, "#6d5a50"), seg=5)
            del c.parts[k + 1:]
        # a hooked thumb at the wrist, to stand on when the wings are folded
        for b, x, y in (("wing2", 1.32, .42),):
            k = len(c.parts)
            c.spike("%s.%s" % (b, side), [(x * s, y, .78), ((x + .03) * s, y + .09, .78), ((x + .02) * s, y + .15, .73)], [.022, .015], ("#5b4a3c", bill), seg=5)
            del c.parts[k + 1:]
        c.ball("head", (.073 * s, .955, .895), .022, "#ffb02e")
        c.ball("head", (.088 * s, .965, .896), .0085, "#140a06", seg=6, scale=(.7, .6, 1.4))
        for j in range(3):
            k = len(c.parts)
            dx = (j - 1) * .035
            c.spike("shin_b.%s" % side, [((.18 + dx * .4) * s, -.14, .035), ((.18 + dx) * s, -.07, .035), ((.18 + dx * 1.3) * s, -.02, .004)], [.016, .012], ("#5b4a3c", bill), seg=5)
            del c.parts[k + 1:]
    # The bill is hard, so that it opens without stretching the skin
    c.spike("head", [(0, 0.98, .852), (0, 1.10, .848), (0, 1.26, .832), (0, 1.40, .800), (0, 1.47, .765)], [.062, .050, .036, .020], ("#8a7358", bill), seg=8, flat=0.8)
    c.spike("jaw", [(0, 0.90, .800), (0, 1.02, .800), (0, 1.20, .797), (0, 1.36, .780)], [.050, .042, .026], ("#6e4336", bill), seg=7, flat=0.62)
    # Crest: three horn blades sweeping back from the skull, and a row down the neck
    c.spike("head", [(0, .93, .93), (0, .80, 1.04), (0, .62, 1.12), (0, .42, 1.15)], [.040, .036, .020], ("#6b4a3a", "#e08a3c"), seg=6, flat=1.7)
    for s in (-1, 1):
        c.spike("head", [(.05 * s, .88, .93), (.09 * s, .76, .99), (.11 * s, .62, 1.02)], [.024, .018], ("#6b4a3a", bill), seg=5)
    for y, z, h in ((.70, .93, .07), (.58, .89, .08), (.46, .85, .08), (.32, .93, .08), (.16, .92, .08), (.0, .88, .07), (-.16, .80, .06), (-.30, .77, .06)):
        c.spike("neck" if y > .42 else ("chest" if y > .08 else "body"), [(0, y + .03, z - .04), (0, y - .02, z + h * .4), (0, y - .10, z + h)], [.028, .018], (back, "#7a5c4c"), seg=5)
    # Rudder: a flat diamond at the end of the tail
    names = c.bone_names
    t3 = names.index("tail3")
    vv, ff, cc = [], [], []
    for z in (.012, -.012):
        for x, y in ((0, -1.55), (.24, -1.86), (.10, -2.02), (0, -2.28), (-.10, -2.02), (-.24, -1.86), (0, -1.90)):
            vv.append((x, y, .60 + (z if x == 0 and y == -1.90 else z * .3))); cc.append(srgb(skin if abs(x) < .2 else "#e08a3c"))
    for i in range(6):
        j = (i + 1) % 6
        ff += [[6, j, i], [13, 7 + i, 7 + j]]
    w = np.zeros((14, len(names))); w[:, t3] = 1
    c.parts.append((np.array(vv), ff, np.array(cc), w))

    legs = ("_b.L", "_b.R")

    def wings(up1, up2, up3, fold=0.0, sweep=0.0):
        """up: degrees above level for the three parts of the wing. fold 0..1: laid along the body. sweep: tips to the back."""
        d = {}
        for s, e in ((1, ".L"), (-1, ".R")):
            d["wing1" + e] = (0, s * (-sweep * .5 - 70 * fold), s * (-up1 + 34 * fold))
            d["wing2" + e] = (0, s * (-sweep * .3 + 148 * fold), s * -up2 * (1 - fold))
            d["wing3" + e] = (0, s * (-sweep * .6 - 164 * fold), s * -up3 * (1 - fold))
        return d

    def tail(t, amp=5, n=1, lift=0.0):
        return {"tail1": (-lift, amp * wave(t, n), 0), "tail2": (-lift, amp * 1.4 * wave(t, n, -.15), 0), "tail3": (-lift, amp * 1.8 * wave(t, n, -.3), 0)}
    tucked = {"thigh.L": (-70, 0, 0), "thigh.R": (-70, 0, 0), "shin_b.L": (-24, 0, 0), "shin_b.R": (-24, 0, 0)}
    sit = {"body": (34, 0, 0), "chest": (6, 0, 0)}
    feet = {"_b.L": (0.06, 0), "_b.R": (0.06, 0)}
    c.clip("soar", 4.0, lambda t: {"shift": (0, 0, .02 * wave(t)), "pose": {
        **wings(7 + 2.5 * wave(t), 3 + 3 * wave(t, 1, -.1), -4 + 5 * wave(t, 1, -.2)), "neck": (4, 7 * wave(t, 1, .2), 0), "head": (-10, 12 * wave(t, 1, .1), 0), **tail(t, 5), **tucked}})

    def flap(t):
        b = wave(t, 1, .25)          # 1 = wings up
        return {"shift": (0, 0, -.09 * b), "pose": {**wings(8 + 38 * b, 4 + 24 * wave(t, 1, .13), 2 + 30 * wave(t, 1, .02), 0.0, 10 * max(0, wave(t, 1, .0))),
                "body": (4 - 3 * b, 0, 0), "neck": (4 + 3 * b, 0, 0), "head": (-10, 0, 0), **tail(t, 2), "tail1": (6 * b, 0, 0), "tail2": (7 * wave(t, 1, .1), 0, 0), **tucked}}
    c.clip("run", 0.8, flap)
    c.clip("dive", 1.0, lambda t: {"pose": {**wings(14 + 2 * wave(t, 2), -8, -6 + 3 * wave(t, 3), .22, 42), "neck": (-6, 0, 0), "head": (2, 0, 0), **tail(t, 3), **tucked}})
    c.clip("idle", 3.6, lambda t: {"shift": (0, -.02, -.04 + .006 * wave(t, 2)), "feet": feet, "pose": {
        **sit, **wings(-4 + 2 * wave(t, 2), 0, 0, 1.0), "neck": (-4 + 3 * wave(t, 2), 20 * wave(t), 0), "head": (-34, 26 * wave(t, 1, -.07), 0), "tail1": (-26, 6 * wave(t), 0), "tail2": (-8, 8 * wave(t), 0), "tail3": (4, 10 * wave(t), 0)}})
    c.clip("rest", 5.0, lambda t: {"shift": (0, -.02, -.16 + .008 * wave(t)), "feet": {"_b.L": (.08, 0), "_b.R": (.08, 0)}, "pose": {
        "body": (14, 0, 0), **wings(-10, 0, 0, 1.0), "neck": (-22, 34, 0), "head": (-6, 62, 0), "tail1": (-6, 22, 0), "tail2": (0, 30, 0), "tail3": (0, 34, 0)}})
    # Shuffles along on its feet and the hooks of its folded wings
    c.clip("walk", 0.9, lambda t: {"shift": (.02 * wave(t), 0, -.06 + .02 * wave(t, 2)), "feet": gait(t, {"_b.L": 0.0, "_b.R": 0.5}, .26, .6, .08), "pose": {
        "body": (12, 5 * wave(t), 5 * wave(t)), **wings(-16 + 6 * wave(t, 1, .25), 0, 0, .92), "neck": (4 + 4 * wave(t, 2), -5 * wave(t), 0), "head": (-14, 0, 0), **tail(t, 8), "tail1": (-10, 8 * wave(t), 0)}})
    # Tears at something on the ground
    c.clip("graze", 1.7, lambda t: {"shift": (0, 0, -.12), "feet": feet, "pose": {
        "body": (-4, 0, 0), **wings(8 + 6 * wave(t, 2), 0, 0, .86), "neck": (-52 + 16 * max(0, wave(t, 2)), 10 * wave(t), 0), "head": (-16 + 12 * wave(t, 4), 0, 8 * wave(t, 4)), "jaw": (-10 - 9 * wave(t, 4), 0, 0), **tail(t, 10), "tail1": (8, 9 * wave(t), 0)}})
    # Screams with the wings thrown open
    c.clip("alert", 1.4, lambda t: {"shift": (0, 0, -.02), "feet": feet, "pose": {
        **sit, **wings(26 + 6 * wave(t, 2), 14, 6 + 5 * wave(t, 2), .22), "neck": (8 + 3 * wave(t, 2), 8 * wave(t), 0), "head": (-26, 0, 0), "jaw": (-24 - 7 * wave(t, 3), 0, 0), **tail(t, 10), "tail1": (-22, 6 * wave(t), 0)}})

    def snatch(t):
        k = math.sin(math.pi * t)
        return {"shift": (0, .05 * k, .04 * k), "pose": {**wings(8 + 34 * k, 6 + 14 * k, 8 * k, 0, 12 * k), "body": (22 * k, 0, 0), "neck": (-26 * k, 0, 0), "head": (-16 * k, 0, 0), "jaw": (-34 * k, 0, 0),
            "thigh.L": (-70 + 96 * k, 0, 0), "thigh.R": (-70 + 96 * k, 0, 0), "shin_b.L": (-24 + 30 * k, 0, 0), "shin_b.R": (-24 + 30 * k, 0, 0), **tail(t, 4)}}
    c.clip("attack", 0.6, snatch, loop=False)
    c.clip("hit", 0.35, lambda t: {"shift": (0, 0, -.05 * math.sin(math.pi * t)), "pose": {
        **wings(8 + 26 * math.sin(math.pi * t), 12 * math.sin(math.pi * t), 0), "body": (0, 0, 16 * math.sin(math.pi * t)), "neck": (12 * math.sin(math.pi * t), 18 * math.sin(math.pi * t), 0), "jaw": (-22 * math.sin(math.pi * t), 0, 0), **tucked}}, loop=False)

    def fall(t):
        r = ease(t, 0, .8)
        d = wings(8 - 14 * r, -6 * r, -8 * r, .12 * r, 14 * r)
        d["wing2.R"] = (0, -60 * r, 4 * r)
        return {"shift": (0, 0, -.44 * r), "pose": {**d, "body": (-3 * r, 8 * r, 10 * r), "neck": (-13 * r, 26 * r, 0), "head": (-4 * r, 30 * r, 20 * r), "jaw": (-14 * r, 0, 0), "tail1": (2 * r, 16 * r, 0), "tail2": (0, 22 * r, 0),
            "thigh.L": (-70, 0, 0), "thigh.R": (-60, 0, 0), "shin_b.L": (-24, 0, 0), "shin_b.R": (-34, 0, 0)}}
    c.clip("die", 0.9, fall, loop=False)

    def paint(nodes, links, col, at):
        col = noise_tone(nodes, links, col, at, 30.0, (1, 1, 1), 0.74, 1.26)
        return noise_tone(nodes, links, col, at, 5.0, (1, 1, 1), 0.84, 1.16)
    c.finish(os.path.join(OUT, "ashwing.glb"), 1024, paint, eyes_only)


def slagback():
    """Small scavenger of Ignis Prime: a scaled digger that rolls up into a ball of slag, and rolls away as one."""
    hide, scale, tip, snout, claw = "#80524a", "#2c272d", "#d0652a", "#a8705a", "#d8c096"
    bones = {
        "body": (None, (0, -0.16, 0.27), (0, 0.02, 0.29)),
        "chest": ("body", (0, 0.02, 0.29), (0, 0.22, 0.27)),
        "neck": ("chest", (0, 0.22, 0.27), (0, 0.33, 0.26)),
        "head": ("neck", (0, 0.33, 0.26), (0, 0.62, 0.20)),
        "tail1": ("body", (0, -0.18, 0.26), (0, -0.42, 0.20)),
        "tail2": ("tail1", (0, -0.42, 0.20), (0, -0.64, 0.14)),
        "tail3": ("tail2", (0, -0.64, 0.14), (0, -0.88, 0.10)),
        "ear.L": ("head", (0.055, 0.37, 0.31), (0.09, 0.34, 0.37)),
        "thigh.L": ("body", (0.10, -0.17, 0.23), (0.13, -0.09, 0.14)),
        "shin_b.L": ("thigh.L", (0.13, -0.09, 0.14), (0.13, -0.16, 0.025)),
        "arm.L": ("chest", (0.09, 0.17, 0.22), (0.12, 0.11, 0.13)),
        "shin_f.L": ("arm.L", (0.12, 0.11, 0.13), (0.12, 0.19, 0.025)),
    }
    shapes = [
        shape("body", (0, -0.18, 0.27), (0, 0.0, 0.29), 0.145, 0.150, hide),
        shape("body", (0, -0.16, 0.20), (0, 0.02, 0.20), 0.100, 0.100, snout),
        shape("chest", (0, 0.02, 0.29), (0, 0.20, 0.27), 0.150, 0.118, hide),
        shape("chest", (0, 0.04, 0.20), (0, 0.20, 0.20), 0.095, 0.080, snout),
        shape("neck", (0, 0.20, 0.27), (0, 0.34, 0.265), 0.105, 0.082, hide),
        shape("head", (0, 0.35, 0.265), (0, 0.43, 0.250), 0.080, 0.062, hide),
        shape("head", (0, 0.43, 0.243), (0, 0.64, 0.200), 0.048, 0.021, snout, k=0.03),
        shape("tail1", (0, -0.20, 0.26), (0, -0.42, 0.20), 0.120, 0.088, hide),
        shape("tail2", (0, -0.42, 0.20), (0, -0.64, 0.14), 0.086, 0.056, hide),
        shape("tail3", (0, -0.64, 0.14), (0, -0.86, 0.10), 0.054, 0.020, hide),
        shape("ear.L", (0.05, 0.37, 0.31), (0.085, 0.345, 0.365), 0.018, 0.026, snout, k=0.012),
        shape("thigh.L", (0.09, -0.17, 0.23), (0.13, -0.09, 0.15), 0.082, 0.050, hide),
        shape("shin_b.L", (0.13, -0.09, 0.14), (0.13, -0.15, 0.05), 0.043, 0.032, hide),
        shape("shin_b.L", (0.13, -0.16, 0.028), (0.135, -0.06, 0.024), 0.030, 0.026, snout, k=0.02),
        shape("arm.L", (0.08, 0.17, 0.225), (0.12, 0.11, 0.14), 0.066, 0.044, hide),
        shape("shin_f.L", (0.12, 0.11, 0.13), (0.12, 0.175, 0.05), 0.041, 0.036, hide),
        shape("shin_f.L", (0.12, 0.19, 0.030), (0.122, 0.23, 0.028), 0.034, 0.028, snout, k=0.02),
    ]
    c = Creature("Slagback", bones, shapes, 0.0115, 0.036, 1700)
    # Overlapping scales of slag in staggered rows, over the back from the forehead to the end of the tail
    trunk = [("head", .40, .262, .072), ("neck", .33, .27, .098), ("neck", .26, .275, .122), ("chest", .18, .285, .142), ("chest", .10, .29, .158), ("chest", .02, .295, .165), ("body", -.06, .29, .163), ("body", -.14, .28, .158),
             ("tail1", -.22, .265, .138), ("tail1", -.30, .245, .122), ("tail1", -.38, .222, .106), ("tail2", -.46, .20, .094), ("tail2", -.53, .175, .083), ("tail2", -.60, .155, .071), ("tail3", -.67, .138, .058), ("tail3", -.74, .124, .046), ("tail3", -.80, .114, .036)]
    for n, (b, y, z, r) in enumerate(trunk):
        count = 7 if r > .13 else (5 if r > .08 else 3)
        size = r * .60 if count == 7 else r * .72
        for j in range(count):
            a = math.radians((j - (count - 1) / 2 + (.25 if n % 2 else -.25)) * (30 if count == 7 else 40))
            if abs(a) > 1.95:
                continue
            nx, nz = math.sin(a), math.cos(a)
            root = Vector((nx * r * .86, y + size * .55, z + nz * r * .86))
            mid = Vector((nx * r * 1.07, y - size * .25, z + nz * r * 1.07))
            end = Vector((nx * r * 1.11, y - size * 1.30, z + nz * r * 1.11))
            side = Vector((nz, 0, -nx))
            v = [root - side * size * .30, root + side * size * .30, mid - side * size * .62, mid + Vector((nx, 0, nz)) * size * .16, mid + side * size * .62, end]
            k = len(c.parts)
            c.hard(b, [tuple(q) for q in v], [[0, 1, 3], [0, 3, 2], [1, 4, 3], [2, 3, 5], [3, 4, 5], [2, 5, 4], [0, 2, 4, 1]], np.array([srgb(scale), srgb(scale), srgb(scale), srgb("#453d45"), srgb(scale), srgb(tip)]))
            assert len(c.parts) == k + 1
    for s in (-1, 1):
        c.ball("head", (.052 * s, .435, .285), .0165, "#120a08")
        c.ball("head", (.060 * s, .443, .292), .005, "#fff6e0", seg=6)
        side = "L" if s > 0 else "R"
        for lg, x0, y0, ln, n in (("shin_b", .135, -.045, .035, 3), ("shin_f", .122, .235, .085, 3)):
            for j in range(n):
                dx = (j - 1) * .024
                k = len(c.parts)
                c.spike("%s.%s" % (lg, side), [((x0 + dx) * s, y0, .032), ((x0 + dx * 1.2) * s, y0 + ln * .6, .034), ((x0 + dx * 1.3) * s, y0 + ln, .006)], [.0125, .009], ("#6a543f", claw), seg=5)
                del c.parts[k + 1:]
    c.ball("head", (0, .663, .197), .017, "#2c1a18", seg=6)
    for s in (-1, 1):   # whiskers, thick enough to be seen
        for dz in (.006, -.008):
            c.spike("head", [(.018 * s, .625, .197 + dz), (.075 * s, .615, .20 + dz * 3), (.12 * s, .585, .20 + dz * 5)], [.0035, .0025], ("#40302a", "#40302a"), seg=3)
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}

    def tail(t, amp=9, n=1, lift=0):
        return {"tail1": (-lift, amp * wave(t, n), 0), "tail2": (-lift * .5, amp * 1.3 * wave(t, n, -.15), 0), "tail3": (lift, amp * 1.5 * wave(t, n, -.3), 0)}

    def ears(t, n=2):
        return {"ear.L": (12 * wave(t, n), 0, 0), "ear.R": (12 * wave(t, n, .35), 0, 0)}
    c.clip("idle", 2.6, lambda t: {"shift": (0, 0, .004 * wave(t, 3)), "feet": still, "pose": {
        "neck": (8 * wave(t), 16 * wave(t), 0), "head": (-4 + 6 * wave(t, 7), 12 * wave(t, 1, -.1), 0), **tail(t), **ears(t)}})
    c.clip("walk", 0.62, lambda t: {"shift": (.010 * wave(t), 0, .008 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .27, .77))), .21, .58, .045), "pose": {
        "body": (2 * wave(t, 2), 7 * wave(t), 5 * wave(t)), "chest": (0, -7 * wave(t), 0), "neck": (-7 + 3 * wave(t, 2), 0, 0), "head": (3 * wave(t, 2, .2), -6 * wave(t), 0), **tail(t, 11)}})
    # Rolled up: nose under the tail. The centre of the ball sits at BALL above the ground
    BALL = .235
    curl = {"chest": (-68, 0, 0), "neck": (-58, 0, 0), "head": (-62, 0, 0), "tail1": (74, 0, 0), "tail2": (62, 0, 0), "tail3": (56, 0, 0),
            "thigh.L": (52, 0, 0), "thigh.R": (52, 0, 0), "shin_b.L": (-88, 0, 0), "shin_b.R": (-88, 0, 0), "arm.L": (-22, 0, 0), "arm.R": (-22, 0, 0), "shin_f.L": (62, 0, 0), "shin_f.R": (62, 0, 0)}
    # the middle of the curled animal, seen from the root of the skeleton
    c0 = Vector((0, .05, -.075))

    def ball(turn, breath=0.0):
        r = Matrix.Rotation(math.radians(turn), 3, "X") @ c0
        return {"shift": (0, .16 - r.y - .02, BALL - .27 - r.z + breath), "pose": {**curl, "body": (turn, 0, 0)}}
    c.clip("curl", 3.0, lambda t: ball(4 * wave(t) - 6, .003 * wave(t, 2)))
    c.clip("run", 0.5, lambda t: ball(-360 * t if t < 1 else 0))
    # Nose down, digging with both hands
    c.clip("graze", 1.2, lambda t: {"shift": (0, 0, -.02), "feet": {"_b.L": (.02, 0), "_b.R": (-.02, 0), "_f.L": (.05 + .05 * wave(t, 4), .03 + .03 * wave(t, 4, .25)), "_f.R": (.05 - .05 * wave(t, 4), .03 - .03 * wave(t, 4, .25))}, "pose": {
        "body": (-5, 3 * wave(t, 4), 0), "chest": (-9, 0, 0), "neck": (-26, 8 * wave(t), 0), "head": (-14 + 5 * wave(t, 4), 0, 0), **tail(t, 8), **ears(t, 3)}})
    c.clip("rest", 4.0, lambda t: {"shift": (0, 0, -.10 + .005 * wave(t)), "feet": {"_b.L": (.06, 0), "_b.R": (.06, 0), "_f.L": (.07, 0), "_f.R": (.05, 0)}, "pose": {
        "neck": (-10, 30, 0), "head": (-3, 44, 0), "tail1": (2, -34, 0), "tail2": (4, -46, 0), "tail3": (4, -50, 0), **ears(t, 1)}})
    # Up on the hind legs and the tail, hands in front of the belly
    c.clip("alert", 2.0, lambda t: {"shift": (0, -.05, .020 + .003 * wave(t, 4)), "feet": {"_b.L": (.06, 0), "_b.R": (.06, 0), "_f.L": (.0, .29 + .01 * wave(t, 3)), "_f.R": (.0, .29 - .01 * wave(t, 3))}, "pose": {
        "body": (50, 0, 0), "chest": (12, 0, 0), "neck": (-26, 18 * wave(t), 0), "head": (-30 + 6 * wave(t, 8), 24 * wave(t, 1, -.06), 0), "tail1": (-26, 6 * wave(t), 0), "tail2": (-12, 8 * wave(t), 0), "tail3": (-8, 0, 0), **ears(t, 3)}})
    c.clip("attack", 0.45, lambda t: {"shift": (0, .10 * math.sin(math.pi * t), .02 * math.sin(math.pi * t)), "feet": still, "pose": {"neck": (12 * math.sin(math.pi * t), 0, 0), "head": (16 * math.sin(math.pi * t), 0, 10 * math.sin(math.pi * t))}}, loop=False)
    c.clip("hit", 0.3, lambda t: {"shift": (0, -.03 * math.sin(math.pi * t), .03 * math.sin(math.pi * t)), "feet": still, "pose": {"body": (10 * math.sin(math.pi * t), 0, 14 * math.sin(math.pi * t)), "neck": (-20 * math.sin(math.pi * t), 0, 0)}}, loop=False)

    def fall(t):
        r = ease(t, .05, .7)
        return {"shift": (.08 * r, 0, .05 * math.sin(math.pi * min(1, t * 1.6)) - .115 * r), "pose": {
            "body": (0, 0, 92 * r), "chest": (-14 * r, 0, 0), "neck": (-16 * r, 0, 0), "head": (-8 * r, 0, 0), "tail1": (16 * r, 0, 0), "tail2": (18 * r, 0, 0),
            "thigh.L": (-20 * r, 0, 0), "thigh.R": (-34 * r, 0, 0), "arm.L": (22 * r, 0, 0), "arm.R": (34 * r, 0, 0)}}
    c.clip("die", 0.9, fall, loop=False)

    def paint(nodes, links, col, at):
        col = noise_tone(nodes, links, col, at, 60.0, (1, 0.5, 1), 0.74, 1.26)
        return noise_tone(nodes, links, col, at, 9.0, (1, 1, 1), 0.84, 1.18)
    c.finish(os.path.join(OUT, "slagback.glb"), 512, paint)


def slag_heap():
    """Home of the Slagbacks: a little vent with glowing throat, scrap piled around it. One bone, no clips."""
    rock, dark, rust, steel, brass = "#4d4142", "#2b2526", "#8a4f30", "#77757a", "#c09a52"
    shapes = [shape("body", (0, 0, .05), (0, 0, .55), .50, .24, rock)]
    rng = np.random.default_rng(5)
    for i in range(9):
        a, r = i * .7 + rng.uniform(-.2, .2), rng.uniform(.45, .95)
        shapes.append(shape("body", (math.cos(a) * r, math.sin(a) * r, -.02), (math.cos(a) * r * .7, math.sin(a) * r * .7, .12), rng.uniform(.16, .28), .12, rock if i % 2 else dark))
    c = Creature("SlagHeap", {"body": (None, (0, 0, 0), (0, 0, .3))}, shapes, .035, .10, 700)
    c.ball("body", (0, 0, .735), .135, "#ffb02e", seg=9, scale=(1, 1, .5))
    for i in range(9):  # the rim around the throat
        a = i / 9 * 2 * math.pi
        x, y = math.cos(a), math.sin(a)
        c.spike("body", [(x * .23, y * .23, .55), (x * .19, y * .19, .74), (x * .15, y * .15, .80 + .05 * (i % 3))], [.10, .07], (dark, rock), seg=5)
    for i in range(16):  # plates and boxes, half buried
        a, r = i * 2.4 + rng.uniform(-.3, .3), rng.uniform(.55, 1.2)
        z = .30 * (1.25 - r) + .10
        size = (rng.uniform(.14, .42), rng.uniform(.12, .34), .03 if i % 3 else .16)
        c.block("body", (math.cos(a) * r, math.sin(a) * r, z), size, (rust, steel, dark, brass)[i % 4], (rng.uniform(-50, 50), rng.uniform(-40, 40), rng.uniform(0, 180)), .06)
    for i in range(7):  # pipes and struts
        a, r = i * .95 + .4, rng.uniform(.5, .95)
        p, d = Vector((math.cos(a) * r, math.sin(a) * r, .02)), Vector((math.cos(a + 1.2) * .3, math.sin(a + 1.2) * .3, rng.uniform(.25, .55)))
        w = rng.uniform(.025, .055)
        c.spike("body", [p, p + d * .55, p + d, p + d * 1.01], [w, w, w * .98], ((rust, steel, brass)[i % 3], (rust, steel, brass)[i % 3]), seg=7)
    for cx, cy, r0, tone in ((.72, -.45, .20, brass), (-.62, .62, .15, steel)):  # cog wheels leaning on the heap
        for i in range(12):
            a = i / 12 * 2 * math.pi
            c.block("body", (cx + math.cos(a) * r0, cy + .05 * math.sin(a), .20 + math.sin(a) * r0), (.115 * r0 / .2, .05, .07 * r0 / .2 if i % 2 else .12 * r0 / .2), tone, (0, 90 - math.degrees(a), 0))

    def paint(nodes, links, col, at):
        return noise_tone(nodes, links, noise_tone(nodes, links, col, at, 22.0, (1, 1, 1), .68, 1.3), at, 4.0, (1, 1, 1), .8, 1.2)
    c.finish(os.path.join(OUT, "slag_heap.glb"), 512, paint, eyes_only)


if __name__ == "__main__":
    for name in sys.argv[1:] or ["bantha", "scurrier", "massiff", "cindermaw", "lava_flea", "ashwing", "slagback", "slag_heap"]:
        globals()[name]()
