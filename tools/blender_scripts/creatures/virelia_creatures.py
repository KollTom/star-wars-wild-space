"""Builds the animals of Virelia: python tools/blender_scripts/creatures/virelia_creatures.py [lanternhart|mistwing|hushcat|brookling ...]
Same bones, clips and rules as build_creatures.py. Extra clips: jump for the Lanternhart, soar and dive
for the Mistwing (its run is beating the wings), dive = creeping low and curl = lying in wait for the Hushcat, and for the Brookling soar = swimming,
dive = going under, curl = floating on its back.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from creature_lib import Creature, ease, gait, membrane, noise_tone, shape, srgb, wave  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/creatures")
LANTERN, CRYSTAL = "#ffc24a", "#38e8ff"  # painted in exactly these colours = shines by itself


def shining(warm, rgb, amount=1.0):
    """Glow of everything painted in LANTERN (warm) or CRYSTAL (cold), nothing else."""
    def glow(nodes, links, col, at, skin):
        sep = nodes.new("ShaderNodeSeparateColor"); links.new(col, sep.inputs[0])
        m = nodes.new("ShaderNodeMath"); m.operation = "SUBTRACT"
        links.new(sep.outputs[0 if warm else 2], m.inputs[0]); links.new(sep.outputs[2 if warm else 0], m.inputs[1])
        r = nodes.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value = .45; r.inputs["From Max"].default_value = .88; r.inputs["To Max"].default_value = amount
        links.new(m.outputs[0], r.inputs["Value"])
        mix = nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; links.new(r.outputs[0], mix.inputs["Factor"])
        mix.inputs["A"].default_value = (0, 0, 0, 1); mix.inputs["B"].default_value = (*rgb, 1)
        return mix.outputs["Result"]
    return glow


def once(c, bone, *args, **kw):
    """A spike on one side only (a bone ending in .L would be mirrored)."""
    k = len(c.parts)
    c.spike(bone, *args, **kw)
    del c.parts[k + 1:]


def spots(nodes, links, col, at, scale, size, low, high, tone):
    """Pale dapples between two heights."""
    vo = nodes.new("ShaderNodeTexVoronoi"); vo.inputs["Scale"].default_value = scale; links.new(at, vo.inputs["Vector"])
    dot = nodes.new("ShaderNodeMapRange"); dot.inputs["From Min"].default_value = size; dot.inputs["From Max"].default_value = size * .7
    links.new(vo.outputs["Distance"], dot.inputs["Value"])
    sep = nodes.new("ShaderNodeSeparateXYZ"); links.new(at, sep.inputs[0])
    a = nodes.new("ShaderNodeMapRange"); a.inputs["From Min"].default_value = low - .08; a.inputs["From Max"].default_value = low + .08; links.new(sep.outputs["Z"], a.inputs["Value"])
    b = nodes.new("ShaderNodeMapRange"); b.inputs["From Min"].default_value = high + .05; b.inputs["From Max"].default_value = high - .05; links.new(sep.outputs["Z"], b.inputs["Value"])
    m1 = nodes.new("ShaderNodeMath"); m1.operation = "MULTIPLY"; links.new(a.outputs[0], m1.inputs[0]); links.new(b.outputs[0], m1.inputs[1])
    m2 = nodes.new("ShaderNodeMath"); m2.operation = "MULTIPLY"; links.new(m1.outputs[0], m2.inputs[0]); links.new(dot.outputs[0], m2.inputs[1])
    m3 = nodes.new("ShaderNodeMath"); m3.operation = "MULTIPLY"; m3.inputs[1].default_value = .75; links.new(m2.outputs[0], m3.inputs[0])
    mix = nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; links.new(m3.outputs[0], mix.inputs["Factor"])
    links.new(col, mix.inputs["A"]); mix.inputs["B"].default_value = (*srgb(tone), 1)
    return mix.outputs["Result"]


def lanternhart():
    """Tall stag of the meadows. Moss grows on its back, glowing seed lanterns hang in its antlers."""
    coat, dark, belly, moss, mane = "#a17c4e", "#55402c", "#d8c294", "#5f7a36", "#7a6040"
    bones = {
        "body": (None, (0, -0.85, 1.50), (0, 0.10, 1.54)),
        "chest": ("body", (0, 0.10, 1.54), (0, 0.72, 1.60)),
        "neck": ("chest", (0, 0.72, 1.68), (0, 1.04, 2.10)),
        "neck2": ("neck", (0, 1.04, 2.10), (0, 1.24, 2.50)),
        "head": ("neck2", (0, 1.24, 2.50), (0, 1.86, 2.36)),
        "jaw": ("head", (0, 1.34, 2.40), (0, 1.80, 2.27)),
        "ear.L": ("head", (0.12, 1.22, 2.60), (0.40, 1.12, 2.68)),
        "tail1": ("body", (0, -1.20, 1.60), (0, -1.38, 1.34)),
        "thigh.L": ("body", (0.25, -0.88, 1.42), (0.28, -0.62, 0.92)),
        "shin_b.L": ("thigh.L", (0.28, -0.62, 0.92), (0.28, -0.90, 0.06)),
        "arm.L": ("chest", (0.22, 0.56, 1.38), (0.24, 0.48, 0.82)),
        "shin_f.L": ("arm.L", (0.24, 0.48, 0.82), (0.24, 0.55, 0.06)),
    }
    shapes = [
        shape("body", (0, -0.90, 1.52), (0, -0.05, 1.50), 0.37, 0.38, coat, sx=0.90),
        shape("body", (0, -0.62, 1.36), (0, 0.12, 1.28), 0.26, 0.33, belly, sx=0.92),
        shape("body", (0, -0.95, 1.74), (0, 0.05, 1.78), 0.19, 0.17, moss),
        shape("chest", (0, 0.0, 1.50), (0, 0.55, 1.54), 0.39, 0.39, coat, sx=0.90),
        shape("chest", (0, 0.10, 1.80), (0, 0.50, 1.90), 0.17, 0.20, moss),
        shape("chest", (0, 0.45, 1.28), (0, 0.78, 1.48), 0.26, 0.24, mane, sx=0.9),
        shape("neck", (0, 0.66, 1.66), (0, 1.02, 2.10), 0.285, 0.180, mane, sx=0.86),
        shape("neck2", (0, 1.02, 2.10), (0, 1.22, 2.50), 0.172, 0.135, coat, sx=0.9),
        shape("head", (0, 1.26, 2.53), (0, 1.42, 2.50), 0.158, 0.130, coat),
        shape("head", (0, 1.46, 2.46), (0, 1.78, 2.355), 0.098, 0.066, coat, k=0.06),
        shape("head", (0, 1.76, 2.375), (0, 1.865, 2.335), 0.064, 0.052, dark, k=0.03, sx=1.15),
        shape("head", (0.085, 1.37, 2.585), (0.095, 1.46, 2.555), 0.038, 0.028, coat, k=0.04),
        shape("head", (-0.085, 1.37, 2.585), (-0.095, 1.46, 2.555), 0.038, 0.028, coat, k=0.04),
        shape("jaw", (0, 1.38, 2.395), (0, 1.80, 2.285), 0.072, 0.038, belly, k=0.03, sx=1.05),
        shape("tail1", (0, -1.20, 1.60), (0, -1.36, 1.36), 0.085, 0.055, belly),
        shape("thigh.L", (0.20, -0.90, 1.46), (0.275, -0.63, 0.96), 0.300, 0.140, coat),
        shape("shin_b.L", (0.28, -0.62, 0.92), (0.28, -0.99, 0.56), 0.118, 0.066, coat),
        shape("shin_b.L", (0.28, -0.99, 0.56), (0.28, -0.90, 0.17), 0.058, 0.047, dark),
        shape("shin_b.L", (0.28, -0.90, 0.16), (0.28, -0.84, 0.10), 0.055, 0.058, dark, k=0.04),
        shape("arm.L", (0.18, 0.56, 1.44), (0.235, 0.48, 0.84), 0.215, 0.092, coat),
        shape("shin_f.L", (0.24, 0.48, 0.82), (0.24, 0.53, 0.18), 0.082, 0.048, dark),
        shape("shin_f.L", (0.24, 0.53, 0.16), (0.24, 0.59, 0.10), 0.055, 0.058, dark, k=0.04),
    ]
    c = Creature("Lanternhart", bones, shapes, 0.030, 0.10, 3600)
    # Fur: a deep collar, moss hanging from the back, a fringe along the belly and behind the legs, and a white tail
    c.locks(lambda v, n: (v[:, 1] > .42) & (v[:, 1] < 1.02) & (v[:, 2] > 1.20) & (v[:, 2] < 2.02) & (n[:, 2] < .75) & (abs(v[:, 0]) < .34), 120, .34, .12, 3, .06, (0, -.10, -1), .060)
    c.locks(lambda v, n: (v[:, 1] > .9) & (v[:, 1] < 1.25) & (v[:, 2] > 1.98) & (v[:, 2] < 2.46) & (n[:, 1] > -.2), 34, .22, .085, 4, .045, (0, -.1, -1), .06)
    c.locks(lambda v, n: (v[:, 1] > -1.1) & (v[:, 1] < .5) & (v[:, 2] > 1.68) & (abs(v[:, 0]) > .10), 74, .24, .13, 5, .045, (0, -.55, -.7), .075)
    c.locks(lambda v, n: (v[:, 1] > -.7) & (v[:, 1] < .5) & (v[:, 2] < 1.14) & (v[:, 2] > .9) & (abs(v[:, 0]) < .22), 26, .17, .10, 6, .03, (0, -.3, -1), .07)
    c.locks(lambda v, n: (v[:, 1] < -1.16) & (v[:, 2] < 1.66) & (v[:, 2] > 1.28), 22, .24, .09, 7, .05, (0, -.5, -1), .03)
    c.locks(lambda v, n: (v[:, 2] < .30) & (v[:, 2] > .13) & (n[:, 1] < .5), 52, .13, .055, 8, .03, (0, -.4, -1), .022)
    for s in (-1, 1):
        side = "L" if s > 0 else "R"
        # leaf-shaped ears, turned by a bone of their own
        ear = [(.115 * s, 1.215, 2.60), (.20 * s, 1.175, 2.655), (.30 * s, 1.135, 2.685), (.42 * s, 1.09, 2.675)]
        once(c, "ear." + side, ear, [.040, .078, .060], (coat, dark), seg=8, flat=.34)
        once(c, "ear." + side, [(p[0], p[1] + .022, p[2] - .004) for p in ear[:3]] + [(.37 * s, 1.125, 2.675)], [.024, .050, .034], ("#d9b596", "#c49a7c"), seg=7, flat=.30)
        c.ball("head", (.118 * s, 1.425, 2.535), .037, "#150d08", seg=10)
        c.ball("head", (.143 * s, 1.440, 2.548), .009, "#f5ead2", seg=6)
        c.ball("head", (.040 * s, 1.900, 2.352), .016, "#120b0b", seg=6)
        for lg, y0 in (("shin_b", -.845), ("shin_f", .59)):  # cloven hooves
            x0 = .28 if lg == "shin_b" else .24
            for dx in (-.034, .034):
                once(c, "%s.%s" % (lg, side), [((x0 + dx) * s, y0 - .045, .135), ((x0 + dx) * s, y0 - .005, .07), ((x0 + dx * 1.15) * s, y0 + .035, .012), ((x0 + dx * .9) * s, y0 + .085, .004)], [.040, .048, .046], ("#2e251f", "#57483a"), seg=7)
        # Antlers like a young tree: one long beam, tines that fork again, moss and lanterns on them
        bark, tip = "#5a4634", "#cbb58c"
        beam = [Vector(p) for p in ((.075, 1.28, 2.64), (.17, 1.16, 2.84), (.34, 1.04, 3.04), (.52, 1.02, 3.26), (.64, 1.10, 3.50), (.68, 1.24, 3.72), (.64, 1.40, 3.90))]
        fl = lambda p: (p[0] * s, p[1], p[2])
        c.spike("head", [fl(p) for p in beam], [.056, .050, .045, .038, .030, .020], (bark, tip), seg=7)
        c.ball("head", fl((.085, 1.275, 2.665)), .066, "#6e5840", seg=8, scale=(1, 1, .55))
        tines = [(1, (.16, 1.42, 2.98), (.13, 1.62, 3.16), .032), (2, (.30, 1.26, 3.22), (.30, 1.44, 3.42), .030), (3, (.72, .88, 3.34), (.90, .80, 3.50), .028),
                 (3, (.44, .84, 3.50), (.38, .76, 3.72), .024), (4, (.84, 1.16, 3.66), (1.00, 1.26, 3.82), .023), (5, (.54, 1.06, 3.88), (.46, 1.02, 4.04), .018)]
        ends = [beam[-1]]
        for i, a, b, r in tines:
            o, a, b = beam[i], Vector(a), Vector(b)
            c.spike("head", [fl(o), fl(o.lerp(a, .5) - Vector((0, 0, .02))), fl(a), fl(a.lerp(b, .55) + Vector((0, 0, .015))), fl(b)], [r, r * .9, r * .78, r * .5], (bark, tip), seg=6)
            fork = a + (b - a).cross(Vector((.3, .2, .5))) * .9 + Vector((0, 0, .09))
            c.spike("head", [fl(a), fl(a.lerp(fork, .5)), fl(fork)], [r * .62, r * .42], (bark, tip), seg=5)
            ends += [b]
            if r > .022:
                ends.append(a.lerp(fork, .96))
        for j, e in enumerate(ends):
            # a seed lantern on a short thread, with a leafy cap
            drop = .06 + .035 * (j * 7 % 4) / 3
            r = .036 + .012 * (j % 3)
            e = e - Vector((0, 0, .01))
            c.spike("head", [fl(e), fl(e - Vector((0, 0, drop))), fl(e - Vector((0, 0, drop + .01)))], [.005, .005], (moss, moss), seg=4)
            p = e - Vector((0, 0, drop + r * 1.25))
            c.ball("head", fl(p), r, LANTERN, seg=8, scale=(1, 1, 1.35))
            c.spike("head", [fl(p + Vector((0, 0, r * .75))), fl(p + Vector((0, 0, r * 1.15))), fl(p + Vector((0, 0, r * 1.7)))], [r * .98, r * .7], ("#4c5a34", moss), seg=6)
        for i in range(1, 6):  # moss hanging from the beam
            p = beam[i]
            for dx in (-.03, .03):
                c.spike("head", [fl(p + Vector((dx, 0, .005))), fl(p + Vector((dx * 1.4, .01, -.09))), fl(p + Vector((dx * .8, 0, -.20 - .03 * (i % 3))))], [.020, .014], (moss, "#7d8f52"), seg=4, flat=.5)
    # small plants on the back, where nobody sits
    for j, (x, y, z) in enumerate(((.10, -.98, 1.90), (-.13, -.86, 1.90), (.03, -1.08, 1.83), (-.08, .58, 2.05), (.12, .50, 2.03))):
        b = "chest" if y > 0 else "body"
        for k in range(5):
            a = k * 1.26 + j
            d = Vector((math.cos(a) * .07, math.sin(a) * .07, .10))
            p = Vector((x, y, z - .03))
            c.spike(b, [p, p + d * .6, p + d * Vector((1.7, 1.7, .9))], [.014, .018], ("#3e4f2a", "#8aa357"), seg=4, flat=.4)
        c.ball(b, (x, y, z + .08), .015, "#e9e2c8", seg=6)
    c.saddle(-0.26, 1.50, 0.05, "#3f5f52", 58)
    for x in (-1, 1):
        c.block("body", (.46 * x, -.72, 1.56), (.15, .32, .32), "#6b5036", (0, 5 * x, 0), .25)
        c.block("body", (.54 * x, -.72, 1.66), (.05, .34, .16), "#44321f", (0, 5 * x, 0), .1)
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}

    def ears(t, base=0, n=1, amp=10):
        flick = ease(t, .30, .34) - ease(t, .36, .42)
        return {"ear.L": (base * .5, base + amp * wave(t, n) - 26 * flick, 0), "ear.R": (base * .5, -base + amp * wave(t, n, .3) + 20 * (ease(t, .72, .76) - ease(t, .78, .84)), 0)}

    c.clip("idle", 4.6, lambda t: {"shift": (0, 0, .008 * wave(t, 2)), "feet": still, "pose": {
        "neck": (-2 + 1.5 * wave(t, 2), 10 * wave(t), 0), "neck2": (1.5 * wave(t, 2, .1), 12 * wave(t, 1, -.05), 0), "head": (-3 + 2 * wave(t, 2, .2), 10 * wave(t, 1, -.1), 3 * wave(t)), "jaw": (-2.5 - 2.5 * wave(t, 6), 0, 0), "tail1": (6 * wave(t, 3), 12 * wave(t, 3), 0), **ears(t)}})
    c.clip("walk", 1.25, lambda t: {"shift": (.016 * wave(t), 0, .016 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .25, .75))), .98, .62, .20), "pose": {
        "body": (.8 * wave(t, 2, .1), 2 * wave(t), 1.6 * wave(t)), "chest": (0, -2.5 * wave(t), 0), "neck": (-5 + 3 * wave(t, 2, .2), 0, 0), "neck2": (2 * wave(t, 2, .1), 0, 0), "head": (3 - 4 * wave(t, 2, .15), 0, 0), "tail1": (-6, 10 * wave(t), 0), **ears(t, 0, 1, 5)}})
    # Gallop: gathers and stretches, both front feet land close together
    c.clip("run", .58, lambda t: {"shift": (0, 0, .11 * wave(t, 1, .02)), "feet": gait(t, dict(zip(legs, (0, .09, .46, .57))), 1.95, .30, .46), "pose": {
        "body": (-7 * wave(t, 1, .0), 0, 0), "chest": (8 * wave(t, 1, .15), 0, 0), "neck": (-20 - 6 * wave(t, 1, .15), 0, 0), "neck2": (-6 - 3 * wave(t, 1, .1), 0, 0), "head": (18 + 6 * wave(t), 0, 0), "tail1": (-62 + 10 * wave(t), 0, 0), "ear.L": (0, -34, 0), "ear.R": (0, 34, 0)}})
    c.clip("graze", 3.4, lambda t: {"shift": (0, 0, -.10), "feet": {"_b.L": (0, 0), "_b.R": (.06, 0), "_f.L": (.22, 0), "_f.R": (-.16, 0)}, "pose": {
        "body": (-4, 0, 0), "chest": (-10, 0, 0), "neck": (-62 + 3 * wave(t, 2), 9 * wave(t), 0), "neck2": (-26 + 3 * wave(t, 2, .2), 6 * wave(t), 0), "head": (22 + 4 * wave(t, 4), 5 * wave(t, 2), 0), "jaw": (-6 - 6 * wave(t, 8), 0, 0), "tail1": (8 * wave(t, 4), 16 * wave(t, 4), 0), **ears(t, 0, 2)}})
    lying = {"_b.L": (1.24, .0), "_b.R": (1.20, .0), "_f.L": (-.38, .02), "_f.R": (.30, .0)}
    c.clip("rest", 5.4, lambda t: {"shift": (0, 0, -1.02 + .010 * wave(t)), "feet": lying, "pose": {
        "neck": (-10 + 1.5 * wave(t), 12 + 4 * wave(t), 0), "neck2": (-6, 10, 0), "head": (2 + 2 * wave(t, 1, .1), 10, 0), "jaw": (-2 - 2.5 * wave(t, 7), 0, 0), "tail1": (10, 6, 0), **ears(t)}})
    # Head up as high as it goes, one front foot lifted, ears forward
    c.clip("alert", 2.4, lambda t: {"shift": (0, -.02, .012 + .004 * wave(t, 4)), "feet": {**still, "_f.L": (.10, .16 + .14 * (ease(t, .55, .6) - ease(t, .62, .66)))}, "pose": {
        "chest": (3, 0, 0), "neck": (12, 3 * wave(t), 0), "neck2": (10, 5 * wave(t), 0), "head": (-16, 9 * wave(t, 1, .1), 0), "tail1": (-58, 5 * wave(t, 4), 0), "ear.L": (0, 24 + 5 * wave(t, 3), 0), "ear.R": (0, -24 + 5 * wave(t, 3, .4), 0)}})

    def gore(t):
        dip, up = ease(t, 0, .38) - ease(t, .42, .58), ease(t, .44, .62) - ease(t, .74, 1)
        return {"shift": (0, .30 * up - .16 * dip, -.12 * dip), "feet": {"_b.L": (0, 0), "_b.R": (0, 0), "_f.L": (.24 * up, .22 * up), "_f.R": (.10 * up, .10 * up)}, "pose": {
            "body": (-5 * dip + 6 * up, 0, 0), "chest": (-8 * dip + 4 * up, 0, 0), "neck": (-46 * dip - 8 * up, 0, 0), "neck2": (-26 * dip - 6 * up, 0, 0), "head": (-34 * dip - 6 * up, 0, 10 * up), "tail1": (-30, 0, 0), "ear.L": (0, -40, 0), "ear.R": (0, 40, 0)}}
    c.clip("attack", .95, gore, loop=False)

    def leap(t):
        """Rears, throws itself up with all legs drawn in, then reaches out for the ground. The game moves the body up."""
        crouch, air, reach = ease(t, 0, .10) - ease(t, .10, .22), ease(t, .12, .32) - ease(t, .66, .92), ease(t, .48, .80)
        return {"shift": (0, 0, -.24 * crouch), "feet": {
            "_b.L": (-.72 * air + .5 * reach * air, .42 * air), "_b.R": (-.60 * air + .5 * reach * air, .36 * air), "_f.L": (.16 * air + .46 * reach * air, .74 * air - .42 * reach * air), "_f.R": (.02 * air + .46 * reach * air, .66 * air - .36 * reach * air)}, "pose": {
            "body": (-6 * crouch + 17 * air - 26 * reach * air, 0, 0), "chest": (4 * air, 0, 0), "neck": (-4 * air, 0, 0), "neck2": (8 * air, 0, 0), "head": (-12 * air + 10 * reach * air, 0, 0), "tail1": (-66 * air, 0, 0), "ear.L": (0, -30 * air, 0), "ear.R": (0, 30 * air, 0)}}
    c.clip("jump", 1.1, leap, loop=False)
    c.clip("hit", .4, lambda t: {"shift": (0, -.08 * math.sin(math.pi * t), -.07 * math.sin(math.pi * t)), "feet": still, "pose": {
        "body": (0, 0, 5 * math.sin(math.pi * t)), "neck": (10 * math.sin(math.pi * t), 18 * math.sin(math.pi * t), 0), "head": (16 * math.sin(math.pi * t), 0, 0), "jaw": (-14 * math.sin(math.pi * t), 0, 0), "ear.L": (0, -40, 0), "ear.R": (0, 40, 0)}}, loop=False)

    def fall(t):
        k, r = ease(t, 0, .42), ease(t, .28, .8)
        return {"shift": (.34 * r, 0, -.62 * k - .52 * r), "pose": {
            "body": (0, 0, 80 * r), "neck": (-32 * k - 14 * r, 0, 0), "neck2": (-16 * k, 0, 0), "head": (-10 * k + 20 * r, 0, -22 * r), "jaw": (-9 * r, 0, 0), "tail1": (12 * r, 0, 0), "ear.L": (0, -30 * r, 0), "ear.R": (0, 24 * r, 0),
            "thigh.L": (38 * k, 0, 0), "thigh.R": (26 * k, 0, 0), "shin_b.L": (-62 * k, 0, 0), "shin_b.R": (-40 * k, 0, 0),
            "arm.L": (-30 * k, 0, 0), "arm.R": (-12 * k, 0, 0), "shin_f.L": (54 * k, 0, 0), "shin_f.R": (30 * k, 0, 0)}}
    c.clip("die", 1.6, fall, loop=False)

    def paint(nodes, links, col, at):
        col = spots(nodes, links, col, at, 7.0, .30, 1.45, 1.74, "#ead9b4")
        col = noise_tone(nodes, links, col, at, 9.0, (3.0, .7, 1.0), .74, 1.26)
        return noise_tone(nodes, links, col, at, 2.4, (1, 1, 1), .84, 1.18)
    c.finish(os.path.join(OUT, "lanternhart.glb"), 1024, paint, shining(True, (1.0, .62, .20)))


def mistwing():
    """Glider of the lagoon, flat and wide like a ray. Rows of lights on its wings answer the crystals."""
    top, deep, rim, pale, fin = "#46578c", "#2c3560", "#7f93c9", "#c8d6e6", "#9aaed8"
    bones = {
        "body": (None, (0, -.50, .30), (0, .06, .31)),
        "chest": ("body", (0, .06, .31), (0, .66, .31)),
        "horn.L": ("chest", (.17, .68, .30), (.24, 1.06, .22)),
        "tail1": ("body", (0, -.62, .30), (0, -1.15, .30)),
        "tail2": ("tail1", (0, -1.15, .30), (0, -1.75, .30)),
        "tail3": ("tail2", (0, -1.75, .30), (0, -2.45, .30)),
        "wing1.L": ("chest", (.22, .16, .31), (.92, .22, .31)),
        "wing2.L": ("wing1.L", (.92, .22, .31), (1.62, .02, .31)),
        "wing3.L": ("wing2.L", (1.62, .02, .31), (2.45, -.52, .31)),
    }
    shapes = [
        shape("body", (0, -.52, .30), (0, .04, .31), .13, .205, top, sx=1.55),
        shape("body", (0, -.48, .24), (0, .04, .235), .09, .145, pale, sx=1.7),
        shape("chest", (0, .04, .31), (0, .50, .315), .205, .170, top, sx=1.65),
        shape("chest", (0, .04, .235), (0, .50, .245), .145, .12, pale, sx=1.8),
        shape("chest", (0, -.05, .42), (0, .40, .43), .10, .08, deep, sx=1.2),
        shape("chest", (0, .58, .315), (0, .70, .315), .125, .085, top, k=.06, sx=2.3),
        shape("tail1", (0, -.62, .30), (0, -1.15, .30), .082, .046, top),
        shape("tail2", (0, -1.15, .30), (0, -1.75, .30), .043, .026, deep),
        shape("tail3", (0, -1.75, .30), (0, -2.42, .30), .025, .011, deep),
        shape("wing1.L", (.26, .42, .31), (.92, .31, .31), .110, .066, top),
        shape("wing2.L", (.92, .31, .31), (1.62, .01, .31), .060, .036, top),
        shape("wing3.L", (1.62, .01, .31), (2.38, -.50, .31), .034, .012, rim),
    ]
    c = Creature("Mistwing", bones, shapes, .019, .055, 2300)
    xs = (.12, .30, .52, .76, 1.00, 1.24, 1.48, 1.72, 1.96, 2.20, 2.48)

    def front(x):
        return .50 - .02 * x - .168 * x * x

    def rear(x):  # the back edge swings in a little, then meets the swept tip
        return min(-.74 + .17 * math.sin(math.pi * min(1, x / 2.5)) + .025 * math.cos(x * 15) * (1 - x / 2.5), front(x) - .012)

    def held(x):
        a, b, d = ease(x, .12, .42), ease(x, .74, 1.10), ease(x, 1.42, 1.82)
        return {"chest": 1 - a, "wing1.L": a * (1 - b), "wing2.L": b * (1 - d), "wing3.L": d}
    shade = ((top, pale), (top, pale), (deep, pale), (top, fin), (rim, fin), (fin, rim), (CRYSTAL, CRYSTAL))
    for i, p in enumerate(c.skin_v):  # the thick front edge bends exactly like the skin behind it
        if abs(p[0]) > .38:
            c.skin_w[i] = 0.0
            for b, k in held(abs(p[0])).items():
                c.skin_w[i, c.bone_names.index(b if p[0] > 0 else b.replace(".L", ".R"))] = k
    rows = []
    for i in range(7):
        q = (0, .16, .36, .58, .80, .955, 1.0)[i]
        row = []
        for x in xs:
            w = held(x)
            if x < .32 and q > .5:
                w["body"] = w.pop("chest") + .001; w["chest"] = 0.0
            thick = .05 * (1 - q) * (1 - x / 2.6)
            row.append(((x, front(x) + (rear(x) - front(x)) * q, .315 + thick * .4), w, shade[i] if x < 2.3 else (rim, fin)))
        rows.append(row)
    for s in (1, -1):
        side = "L" if s > 0 else "R"
        membrane(c, s, rows, .030, 0.0)
        # cartilage ribs that fan out from the shoulder, seen from above and below
        for x0, x1, b in ((.34, .44, "wing1"), (.50, .74, "wing1"), (.94, 1.10, "wing2"), (1.10, 1.44, "wing2"), (1.62, 1.80, "wing3"), (1.74, 2.10, "wing3")):
            y0, y1 = front(x0) - .10, rear(x1) + .05
            once(c, "%s.%s" % (b, side), [(x0 * s, y0, .335), ((x0 * .5 + x1 * .5) * s, (y0 + y1) / 2, .333), (x1 * s, y1, .322)], [.017, .012], (deep, rim), seg=5, flat=.8)
        # lights: a row along the front edge, a second one that curves over the wing, above and below
        for j in range(9):
            x = .34 + j * .225
            b = "wing1" if x < .92 else "wing2" if x < 1.62 else "wing3"
            r = .030 - .0019 * j
            for y, k in ((front(x) - .115 - .01 * j, 1.0), (front(x) + (rear(x) - front(x)) * .50, .72)):
                for z in (.350 - .006 * j if k == 1 else .333, .300 if k == 1 else .302):
                    n = len(c.parts)
                    c.ball("%s.%s" % (b, side), (x * s, y, z), r * k, CRYSTAL, seg=7, scale=(1, 1.5, .42))
                    del c.parts[n + 1:]
        # curled scoops beside the mouth
        once(c, "horn." + side, [(.19 * s, .62, .30), (.235 * s, .76, .295), (.260 * s, .89, .255), (.235 * s, .99, .190), (.175 * s, 1.03, .135)], [.080, .092, .084, .052], (top, fin), seg=9, flat=.26)
        c.ball("chest", (.262 * s, .610, .350), .034, "#0b0d18", seg=10)
        c.ball("chest", (.284 * s, .622, .366), .009, CRYSTAL, seg=6)
        for j in range(4):  # gills
            c.spike("chest", [(.13 * s, .42 - j * .085, .118), (.19 * s, .40 - j * .085, .116), (.245 * s, .42 - j * .085, .135)], [.008, .010], ("#5a6890", "#5a6890"), seg=4)
        # two soft ribbons beside the tail
        once(c, "tail1", [(.06 * s, -.60, .30), (.16 * s, -.88, .31), (.17 * s, -1.20, .30), (.13 * s, -1.42, .29)], [.026, .030, .018], (top, CRYSTAL), seg=5, flat=.25)
    for j, y in enumerate((.36, .20, .04, -.12, -.28, -.42)):
        c.ball("chest" if y > .03 else "body", (0, y, .525 - abs(y - .15) * .10 - (.05 if y < -.2 else 0)), .024 - .002 * j, CRYSTAL, seg=7, scale=(1, 1.7, .5))
    # leaf at the end of the tail
    names = c.bone_names
    vv, ff, cc = [], [], []
    for z in (.010, -.010):
        for x, y in ((0, -2.10), (.13, -2.34), (.09, -2.56), (0, -2.86), (-.09, -2.56), (-.13, -2.34), (0, -2.45)):
            vv.append((x, y, .30 + (z if x == 0 and y == -2.45 else z * .3))); cc.append(srgb(fin if y > -2.5 else CRYSTAL))
    for i in range(6):
        j = (i + 1) % 6
        ff += [[6, j, i], [13, 7 + i, 7 + j]]
    w = np.zeros((14, len(names))); w[:, names.index("tail3")] = 1
    c.parts.append((np.array(vv), ff, np.array(cc), w))

    def wings(u1, u2, u3, sweep=0.0, twist=0.0):
        d = {}
        for s, e in ((1, ".L"), (-1, ".R")):
            d["wing1" + e] = (twist, s * -sweep * .4, s * -u1)
            d["wing2" + e] = (twist * .6, s * -sweep * .5, s * -u2)
            d["wing3" + e] = (twist * .6, s * -sweep * .8, s * -u3)
        return d

    def tail(t, amp=6, n=1, lift=0.0):
        return {"tail1": (-lift + amp * .4 * wave(t, n, .1), amp * wave(t, n), 0), "tail2": (-lift + amp * .5 * wave(t, n, 0), amp * 1.5 * wave(t, n, -.15), 0), "tail3": (-lift + amp * .6 * wave(t, n, -.1), amp * 2 * wave(t, n, -.3), 0)}

    def horns(t, out=0.0, n=1):
        return {"horn.L": (4 * wave(t, n), -out + 5 * wave(t, n, .2), 0), "horn.R": (4 * wave(t, n, .1), out - 5 * wave(t, n, .3), 0)}
    c.clip("soar", 5.0, lambda t: {"shift": (0, 0, .03 * wave(t)), "pose": {**wings(5 + 4 * wave(t), 3 + 6 * wave(t, 1, -.1), 4 + 9 * wave(t, 1, -.2), 2, 1.5 * wave(t, 1, .1)), **tail(t, 7), **horns(t)}})

    def beat(t):  # slow, the wave runs out to the tips like under water
        b = wave(t, 1, .25)
        return {"shift": (0, 0, -.10 * b), "pose": {**wings(4 + 27 * b, 3 + 26 * wave(t, 1, .12), 2 + 34 * wave(t, 1, -.01), 4 * max(0, wave(t)), -5 * wave(t)), "body": (3 - 3 * b, 0, 0), **tail(t, 3), "tail1": (7 * b, 0, 0), "tail2": (8 * wave(t, 1, .1), 0, 0), "tail3": (9 * wave(t, 1, -.05), 0, 0), **horns(t)}}
    c.clip("run", 1.5, beat)
    c.clip("dive", 1.2, lambda t: {"pose": {**wings(-10 + 2 * wave(t, 2), -14, -12 + 3 * wave(t, 3), 34), **tail(t, 4), **horns(t, 10)}})
    # On a crystal: wings hang over the edges and breathe
    down = lambda t, a: wings(-9 + a * wave(t), -19 + a * wave(t, 1, -.1), -25 + a * 1.4 * wave(t, 1, -.2), 14)
    c.clip("idle", 4.4, lambda t: {"shift": (0, 0, -.10 + .008 * wave(t)), "pose": {**down(t, 4), "chest": (7 + 2 * wave(t), 0, 0), **tail(t, 8, 1, 2), **horns(t, 0, 2)}})
    c.clip("rest", 6.5, lambda t: {"shift": (0, 0, -.13 + .006 * wave(t)), "pose": {**down(t, 2), "chest": (-1, 0, 0), **tail(t, 3, 1, -2), **horns(t, -26)}})
    c.clip("walk", 1.3, lambda t: {"shift": (0, .05 * wave(t), -.08 + .02 * wave(t, 2)), "pose": {**wings(-6 + 13 * wave(t), -10 + 15 * wave(t, 1, -.15), -12 + 18 * wave(t, 1, -.3), 10), "chest": (6, 0, 0), **tail(t, 9), **horns(t)}})
    c.clip("graze", 2.4, lambda t: {"shift": (0, 0, -.10), "pose": {**down(t, 5), "chest": (-6 + 3 * wave(t, 2), 6 * wave(t), 0), **tail(t, 7), **horns(t, -18 - 10 * wave(t, 4), 4)}})
    # Sings: front up, scoops open, wings lifted
    c.clip("alert", 3.0, lambda t: {"shift": (0, 0, -.06), "pose": {**wings(12 + 4 * wave(t), 9 + 5 * wave(t, 1, -.1), 12 + 8 * wave(t, 1, -.2), 4), "chest": (19 + 3 * wave(t, 2), 4 * wave(t), 0), **tail(t, 10, 1, 7), **horns(t, 20, 2)}})
    c.clip("attack", .7, lambda t: {"shift": (0, .08 * math.sin(math.pi * t), 0), "pose": {**wings(8 - 34 * math.sin(math.pi * t), -22 * math.sin(math.pi * t), -20 * math.sin(math.pi * t), 8), "chest": (-12 * math.sin(math.pi * t), 0, 0), **tail(t, 5)}}, loop=False)
    c.clip("hit", .4, lambda t: {"shift": (0, 0, -.05 * math.sin(math.pi * t)), "pose": {**wings(24 * math.sin(math.pi * t), 20 * math.sin(math.pi * t), 16 * math.sin(math.pi * t)), "body": (0, 0, 17 * math.sin(math.pi * t)), **tail(t, 12)}}, loop=False)

    def fall(t):
        r = ease(t, 0, .85)
        d = wings(-6 * r, -5 * r, -7 * r, 16 * r)
        d["wing2.R"] = (0, 24 * r, -12 * r); d["wing3.R"] = (0, 40 * r, 10 * r)
        return {"shift": (0, 0, -.14 * r), "pose": {**d, "body": (-2 * r, 6 * r, 7 * r), "chest": (-3 * r, 8 * r, 0), "tail1": (0, 20 * r, 0), "tail2": (0, 28 * r, 0), "tail3": (0, 34 * r, 0), "horn.L": (0, 20 * r, 0), "horn.R": (0, 8 * r, 0)}}
    c.clip("die", 1.1, fall, loop=False)

    def paint(nodes, links, col, at):
        col = spots(nodes, links, col, at, 9.0, .22, .335, .62, "#93a6dc")
        col = noise_tone(nodes, links, col, at, 16.0, (1, 1, 1), .80, 1.20)
        return noise_tone(nodes, links, col, at, 3.0, (1, 1, 1), .80, 1.20)
    c.finish(os.path.join(OUT, "mistwing.glb"), 1024, paint, shining(False, (.12, .80, 1.0)))


def hushcat():
    """Stalker of the deep woods. Long, low and quiet, a coat like wet bark with mist drawn over it, and eyes that catch every light."""
    coat, dark, pale, leaf = "#47573f", "#20291f", "#93a584", "#7ba05a"
    bones = {
        "body": (None, (0, -.55, .74), (0, .02, .76)),
        "chest": ("body", (0, .02, .76), (0, .48, .76)),
        "neck": ("chest", (0, .48, .80), (0, .76, .94)),
        "head": ("neck", (0, .76, .94), (0, 1.14, .88)),
        "jaw": ("head", (0, .84, .855), (0, 1.10, .795)),
        "ear.L": ("head", (.085, .80, 1.05), (.15, .76, 1.22)),
        "tail1": ("body", (0, -.72, .78), (0, -1.06, .64)),
        "tail2": ("tail1", (0, -1.06, .64), (0, -1.42, .52)),
        "tail3": ("tail2", (0, -1.42, .52), (0, -1.84, .56)),
        "thigh.L": ("body", (.14, -.55, .70), (.17, -.38, .42)),
        "shin_b.L": ("thigh.L", (.17, -.38, .42), (.17, -.56, .05)),
        "arm.L": ("chest", (.15, .38, .66), (.17, .28, .38)),
        "shin_f.L": ("arm.L", (.17, .28, .38), (.17, .38, .05)),
    }
    shapes = [
        shape("body", (0, -.60, .74), (0, -.05, .74), .175, .185, coat, sx=.88),
        shape("body", (0, -.50, .84), (0, .02, .86), .095, .10, dark),
        shape("body", (0, -.35, .64), (0, .05, .60), .115, .145, pale, sx=.85),
        shape("chest", (0, -.02, .74), (0, .38, .75), .195, .210, coat, sx=.86),
        shape("chest", (0, .05, .88), (0, .42, .90), .105, .11, dark),
        shape("chest", (0, .30, .60), (0, .46, .66), .145, .13, pale, sx=.85),
        shape("neck", (0, .44, .80), (0, .76, .95), .165, .130, coat),
        shape("head", (0, .78, .965), (0, .90, .955), .132, .118, coat, sx=1.08),
        shape("head", (0, .92, .912), (0, 1.005, .893), .078, .062, pale, k=.05, sx=1.22),
        shape("head", (0, .90, .985), (0, 1.015, .935), .046, .034, dark, k=.04),
        shape("head", (.090, .82, .91), (.080, .90, .89), .066, .050, pale, k=.05),
        shape("head", (-.090, .82, .91), (-.080, .90, .89), .066, .050, pale, k=.05),
        shape("jaw", (0, .86, .845), (0, 1.00, .822), .060, .038, coat, k=.012, sx=1.25),
        shape("tail1", (0, -.70, .78), (0, -1.06, .64), .082, .062, coat),
        shape("tail2", (0, -1.06, .64), (0, -1.42, .52), .062, .066, coat),
        shape("tail3", (0, -1.42, .52), (0, -1.80, .56), .068, .074, dark),
        shape("thigh.L", (.115, -.55, .71), (.165, -.39, .43), .150, .078, coat),
        shape("shin_b.L", (.17, -.38, .42), (.17, -.60, .21), .068, .040, coat),
        shape("shin_b.L", (.17, -.60, .21), (.17, -.54, .06), .040, .046, dark),
        shape("shin_b.L", (.17, -.55, .05), (.17, -.46, .045), .052, .056, dark, k=.03),
        shape("arm.L", (.13, .38, .70), (.168, .28, .39), .128, .068, coat),
        shape("shin_f.L", (.17, .28, .38), (.17, .37, .10), .064, .046, dark),
        shape("shin_f.L", (.17, .37, .05), (.17, .46, .045), .054, .060, dark, k=.03),
    ]
    c = Creature("Hushcat", bones, shapes, .019, .055, 2900)
    c.locks(lambda v, n: (v[:, 1] > .34) & (v[:, 1] < .80) & (v[:, 2] > .62) & (n[:, 2] > -.6) & (v[:, 2] < 1.02), 96, .20, .060, 11, .045, (0, -.95, -.45), .035)
    c.locks(lambda v, n: (v[:, 1] < -1.10), 88, .17, .060, 12, .055, (0, -1.0, -.15), .035)
    c.locks(lambda v, n: (v[:, 1] > -.55) & (v[:, 1] < .36) & (v[:, 2] > .84) & (abs(v[:, 0]) < .12), 40, .14, .050, 13, .035, (0, -1.0, .15), .04)
    c.locks(lambda v, n: (v[:, 1] > -.4) & (v[:, 1] < .45) & (v[:, 2] < .55) & (abs(v[:, 0]) < .12), 26, .10, .05, 14, .02, (0, -.5, -1), .04)
    c.locks(lambda v, n: (v[:, 1] > .78) & (v[:, 1] < .90) & (abs(v[:, 0]) > .10) & (v[:, 2] < .97) & (v[:, 2] > .83), 18, .13, .045, 15, .03, (0, -.8, -.6), .03)
    # long leaf-shaped feathers that lie flat on the neck and stand up when it is angry
    for j, (y, z, ln) in enumerate(((.70, 1.06, .20), (.60, 1.03, .24), (.50, 1.00, .27), (.40, .99, .28), (.29, .97, .26), (.17, .95, .22), (.04, .93, .18))):
        for x in (-.055, 0, .055):
            b = "neck" if y > .46 else "chest"
            k = .8 if x else 1.0
            c.spike(b, [(x, y + .03, z - .05 - abs(x) * .5), (x * 1.5, y - ln * .30, z + .03), (x * 1.9, y - ln * .75 * k, z + .035), (x * 1.9, y - ln * 1.1 * k, z + .015)], [.014, .030, .020], (dark, leaf), seg=5, flat=.30)
    for s in (-1, 1):
        side = "L" if s > 0 else "R"
        once(c, "ear." + side, [(.090 * s, .815, 1.030), (.120 * s, .800, 1.085), (.150 * s, .785, 1.145), (.172 * s, .770, 1.21)], [.062, .066, .034], (coat, dark), seg=8, flat=.42)
        once(c, "ear." + side, [(.094 * s, .842, 1.040), (.122 * s, .828, 1.085), (.150 * s, .803, 1.145)], [.038, .042], ("#8d7c70", "#6b5f58"), seg=7, flat=.3)
        once(c, "ear." + side, [(.166 * s, .774, 1.185), (.178 * s, .762, 1.25), (.172 * s, .742, 1.31)], [.011, .009], (dark, leaf), seg=4)
        c.ball("head", (.088 * s, .965, .972), .029, CRYSTAL, seg=10)
        c.ball("head", (.101 * s, .983, .975), .015, "#070808", seg=8, scale=(.55, .6, 1.25))
        for j, dz in enumerate((.018, 0, -.018)):  # whiskers
            c.spike("head", [(.066 * s, 1.00, .880 + dz), (.16 * s, 1.01 - .01 * j, .885 + dz * 2.2), (.26 * s, .96 - .02 * j, .872 + dz * 3.4)], [.0045, .003], (pale, "#dfe8dc"), seg=4)
        c.spike("head", [(.036 * s, 1.040, .855), (.037 * s, 1.043, .825), (.036 * s, 1.034, .785)], [.011, .008], ("#e8e3d0", "#fbf7e6"), seg=5)
        c.spike("jaw", [(.028 * s, 1.022, .832), (.028 * s, 1.026, .868)], [.008], ("#e8e3d0", "#fbf7e6"), seg=5)
        for lg, x0, y0 in (("shin_b", .17, -.415), ("shin_f", .17, .505)):
            for dx in (-.036, -.012, .012, .036):
                k = len(c.parts)
                c.ball("%s.%s" % (lg, side), ((x0 + dx) * s, y0 - abs(dx) * .5, .034), .024, dark, seg=7, scale=(.8, 1.3, 1))
                del c.parts[k + 1:]
                once(c, "%s.%s" % (lg, side), [((x0 + dx) * s, y0 + .018 - abs(dx) * .5, .034), ((x0 + dx * 1.1) * s, y0 + .042 - abs(dx) * .5, .024), ((x0 + dx * 1.1) * s, y0 + .050 - abs(dx) * .5, .006)], [.008, .006], ("#7e8674", "#d8dccb"), seg=4)
    c.ball("head", (0, 1.072, .925), .022, "#3a2022", seg=8, scale=(1.25, .7, .75))
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}

    def tail(t, amp=9, n=1, lift=0.0, tip=0.0):
        return {"tail1": (-lift, amp * wave(t, n), 0), "tail2": (-lift * .4, amp * 1.5 * wave(t, n, -.15), 0), "tail3": (tip, amp * 2.2 * wave(t, n, -.3), 0)}

    def ears(t, back=0.0):
        return {"ear.L": (-34 * back, 20 * (1 - back) * (ease(t, .2, .24) - ease(t, .3, .36)), -30 * back), "ear.R": (-34 * back, -24 * (1 - back) * (ease(t, .62, .66) - ease(t, .7, .76)), 30 * back)}
    c.clip("idle", 4.0, lambda t: {"shift": (0, 0, .006 * wave(t, 2)), "feet": still, "pose": {"neck": (2 * wave(t, 2), 14 * wave(t), 0), "head": (-3 + 2 * wave(t, 2), 14 * wave(t, 1, -.08), 4 * wave(t)), **tail(t, 11, 1, 4, 14), **ears(t)}})
    # Cats walk with both legs of one side, shoulders rolling
    c.clip("walk", 1.05, lambda t: {"shift": (.010 * wave(t), 0, -.015 + .010 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .22, .72))), .66, .62, .10), "pose": {
        "body": (1.5 * wave(t, 2), 5 * wave(t), 2.5 * wave(t)), "chest": (-2 * wave(t, 2), -7 * wave(t), 3 * wave(t, 1, .2)), "neck": (-8 + 2 * wave(t, 2, .2), 1 * wave(t), 0), "head": (6, 0, 0), **tail(t, 8, 1, 2, 16), **ears(t)}})
    c.clip("run", .52, lambda t: {"shift": (0, 0, .07 * wave(t, 1, -.02)), "feet": gait(t, dict(zip(legs, (0, .08, .50, .60))), 1.55, .30, .24), "pose": {
        "body": (-14 * wave(t, 1, .02), 0, 0), "chest": (18 * wave(t, 1, .14), 0, 0), "neck": (-14 - 9 * wave(t, 1, .12), 0, 0), "head": (14 + 5 * wave(t), 0, 0), "jaw": (-4, 0, 0),
        "tail1": (-16 + 18 * wave(t), 0, 0), "tail2": (-4 + 16 * wave(t, 1, -.2), 0, 0), "tail3": (14 * wave(t, 1, -.35), 0, 0), **ears(t, .7)}})
    # Creeping: belly near the ground, shoulder blades up, head still and level, only the tip of the tail moves
    c.clip("dive", 1.15, lambda t: {"shift": (0, 0, -.25 + .006 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .25, .75))), .74, .66, .075), "pose": {
        "body": (3, 3 * wave(t), 3 * wave(t)), "chest": (-5, -5 * wave(t), 6 * wave(t, 1, .2)), "neck": (-13, 2 * wave(t), 0), "head": (13, 0, 0), "tail1": (16, 4 * wave(t), 0), "tail2": (4, 5 * wave(t, 1, -.2), 0), "tail3": (-4, 16 * wave(t, 2), 0), **ears(t, .25)}})
    # Flat on the ground with the legs under it, ready to jump: holds its breath while somebody looks
    c.clip("curl", 2.6, lambda t: {"shift": (0, -.03, -.30 + .003 * wave(t, 2)), "feet": {"_b.L": (.06, 0), "_b.R": (.10, 0), "_f.L": (.12, 0), "_f.R": (.04, 0)}, "pose": {
        "body": (2, 0, 0), "chest": (-3, 0, 0), "neck": (-15, 0, 0), "head": (14, 0, 0), "tail1": (15, 8, 0), "tail2": (4, 12, 0), "tail3": (-2, 14 + 18 * (ease(t, .5, .6) - ease(t, .66, .8)), 0), **ears(t, .35)}})
    c.clip("graze", 1.8, lambda t: {"shift": (0, 0, -.16), "feet": {**still, "_f.L": (.10, 0), "_f.R": (.03, 0)}, "pose": {
        "body": (-8, 0, 0), "chest": (-16, 0, 0), "neck": (-40 + 6 * wave(t, 2), 8 * wave(t), 0), "head": (-8 + 8 * wave(t, 2, .2), 16 * wave(t, 2), 8 * wave(t, 4)), "jaw": (-8 - 9 * wave(t, 4), 0, 0), **tail(t, 7, 1, 0, 8), **ears(t, .3)}})
    c.clip("rest", 5.2, lambda t: {"shift": (0, 0, -.50 + .009 * wave(t)), "feet": {"_b.L": (.52, 0), "_b.R": (.50, 0), "_f.L": (.38, .0), "_f.R": (.30, .0)}, "pose": {
        "chest": (4, 6, 0), "neck": (-13 + 1.5 * wave(t), 10 * wave(t), 0), "head": (4, 8 * wave(t, 1, .1), 0), "tail1": (6, 24, 0), "tail2": (-8, 30, 0), "tail3": (-4, 30 + 14 * wave(t, 2), 0), **ears(t)}})
    # Found out: freezes with one paw in the air, then hisses
    c.clip("alert", 2.2, lambda t: {"shift": (0, -.05, -.10 + .004 * wave(t, 6)), "feet": {**still, "_f.L": (.10, .11), "_f.R": (.05, 0)}, "pose": {
        "body": (-5, 0, 0), "chest": (-3, 0, 0), "neck": (-4, 3 * wave(t), 0), "head": (8 + 5 * ease(t, .4, .6), 0, 5 * wave(t)), "jaw": (-26 * (ease(t, .42, .52) - ease(t, .8, .95)), 0, 0), **tail(t, 6, 2, 18, -10), **ears(t, .55 + .4 * (ease(t, .4, .5) - ease(t, .8, .95)))}})

    def swipe(t):
        back, out = ease(t, 0, .32) - ease(t, .34, .46), ease(t, .34, .50) - ease(t, .70, 1)
        return {"shift": (0, -.10 * back + .24 * out, -.10 * back + .08 * out), "feet": {**still, "_f.L": (-.08 * back + .44 * out, .30 * back + .34 * out), "_f.R": (.20 * out, .10 * out)}, "pose": {
            "body": (12 * out - 4 * back, 0, 0), "chest": (4 * out, 10 * back - 12 * out, 0), "neck": (-8 * back + 4 * out, 0, 0), "head": (8 * back + 8 * out, 0, 10 * out), "jaw": (-32 * (ease(t, .15, .4) - ease(t, .6, .75)), 0, 0), **tail(t, 5, 1, 10), **ears(t, .9)}}
    c.clip("attack", .75, swipe, loop=False)

    def pounce(t):
        crouch, air, reach = ease(t, 0, .12) - ease(t, .12, .24), ease(t, .14, .30) - ease(t, .78, .98), ease(t, .40, .70)
        return {"shift": (0, 0, -.20 * crouch), "feet": {"_b.L": (-.50 * air + .5 * reach * air, .20 * air), "_b.R": (-.44 * air + .5 * reach * air, .16 * air), "_f.L": (.42 * air, .34 * air - .10 * reach * air), "_f.R": (.36 * air, .28 * air - .08 * reach * air)}, "pose": {
            "body": (-6 * crouch + 16 * air - 24 * reach * air, 0, 0), "chest": (6 * air, 0, 0), "neck": (-8 * air, 0, 0), "head": (4 * air + 12 * reach * air, 0, 0), "jaw": (-30 * reach * air, 0, 0), "tail1": (-20 * air, 0, 0), "tail2": (-14 * air, 0, 0), "tail3": (8 * air, 0, 0), **ears(t, .9 * air)}}
    c.clip("jump", .8, pounce, loop=False)
    c.clip("hit", .35, lambda t: {"shift": (0, -.08 * math.sin(math.pi * t), -.06 * math.sin(math.pi * t)), "feet": still, "pose": {
        "body": (0, 0, 10 * math.sin(math.pi * t)), "neck": (0, 24 * math.sin(math.pi * t), 0), "head": (12 * math.sin(math.pi * t), 0, 0), "jaw": (-28 * math.sin(math.pi * t), 0, 0), **ears(t, 1)}}, loop=False)

    def fall(t):
        r = ease(t, .1, .7)
        return {"shift": (.12 * r, 0, -.56 * r), "pose": {
            "body": (0, 0, 84 * r), "chest": (6 * r, 0, 0), "neck": (8 * r, 0, 0), "head": (-14 * r, 0, 0), "jaw": (-10 * r, 0, 0), "tail1": (0, 14 * r, 0), "tail2": (0, 20 * r, 0), "tail3": (0, 18 * r, 0),
            "thigh.L": (-22 * r, 0, 0), "thigh.R": (-6 * r, 0, 0), "shin_b.L": (30 * r, 0, 0), "arm.L": (26 * r, 0, 0), "arm.R": (8 * r, 0, 0), "shin_f.L": (-26 * r, 0, 0)}}
    c.clip("die", 1.1, fall, loop=False)

    def paint(nodes, links, col, at):
        # wisps of mist that hang over the flanks: stretched noise, cut into soft-edged patches
        mp = nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (.5, 1.5, .55); mp.inputs["Rotation"].default_value = (.5, 0, 0); links.new(at, mp.inputs[0])
        wv = nodes.new("ShaderNodeTexNoise"); wv.inputs["Scale"].default_value = 4.2; wv.inputs["Detail"].default_value = 2.5; wv.inputs["Distortion"].default_value = 1.1
        links.new(mp.outputs[0], wv.inputs["Vector"])
        band = nodes.new("ShaderNodeMapRange"); band.inputs["From Min"].default_value = .53; band.inputs["From Max"].default_value = .68; band.inputs["To Max"].default_value = .50
        links.new(wv.outputs[0], band.inputs["Value"])
        sep = nodes.new("ShaderNodeSeparateXYZ"); links.new(at, sep.inputs[0])
        body = nodes.new("ShaderNodeMapRange"); body.inputs["From Min"].default_value = .68; body.inputs["From Max"].default_value = .50; links.new(sep.outputs["Y"], body.inputs["Value"])
        m = nodes.new("ShaderNodeMath"); m.operation = "MULTIPLY"; links.new(band.outputs[0], m.inputs[0]); links.new(body.outputs[0], m.inputs[1])
        mix = nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; links.new(m.outputs[0], mix.inputs["Factor"]); links.new(col, mix.inputs["A"]); mix.inputs["B"].default_value = (*srgb("#a9b8ac"), 1)
        col = noise_tone(nodes, links, mix.outputs["Result"], at, 15.0, (2.4, .6, 1.2), .68, 1.3)
        return noise_tone(nodes, links, col, at, 4.0, (1, 1, 1), .84, 1.16)
    c.finish(os.path.join(OUT, "hushcat.glb"), 1024, paint, shining(False, (.45, 1.0, .62)))


def brookling():
    """Otter of the river and the lakes: round head, fin-shaped ears, webbed feet, freckles that glimmer under water."""
    fur, dark, pale, web = "#6f5a48", "#43372f", "#dcc8a2", "#5f8f8c"
    bones = {
        "body": (None, (0, -.28, .25), (0, .02, .28)),
        "chest": ("body", (0, .02, .28), (0, .28, .30)),
        "neck": ("chest", (0, .28, .31), (0, .42, .38)),
        "head": ("neck", (0, .42, .38), (0, .66, .38)),
        "jaw": ("head", (0, .47, .345), (0, .62, .325)),
        "ear.L": ("head", (.075, .46, .435), (.14, .42, .48)),
        "tail1": ("body", (0, -.36, .24), (0, -.56, .18)),
        "tail2": ("tail1", (0, -.56, .18), (0, -.76, .12)),
        "tail3": ("tail2", (0, -.76, .12), (0, -.98, .09)),
        "thigh.L": ("body", (.085, -.28, .21), (.115, -.20, .125)),
        "shin_b.L": ("thigh.L", (.115, -.20, .125), (.12, -.28, .025)),
        "arm.L": ("chest", (.085, .22, .23), (.11, .17, .125)),
        "shin_f.L": ("arm.L", (.11, .17, .125), (.11, .23, .025)),
    }
    shapes = [
        shape("body", (0, -.32, .25), (0, -.02, .27), .112, .118, fur),
        shape("body", (0, -.28, .20), (0, .0, .205), .085, .095, pale),
        shape("chest", (0, -.02, .275), (0, .24, .30), .116, .108, fur),
        shape("chest", (0, .0, .215), (0, .26, .24), .090, .085, pale),
        shape("neck", (0, .24, .31), (0, .42, .385), .100, .088, fur),
        shape("neck", (0, .28, .27), (0, .42, .345), .075, .062, pale),
        shape("head", (0, .44, .395), (0, .50, .395), .096, .088, fur, sx=1.10),
        shape("head", (0, .54, .370), (0, .595, .360), .050, .042, pale, k=.03, sx=1.45),
        shape("head", (0, .54, .405), (0, .60, .390), .026, .020, dark, k=.02),
        shape("jaw", (0, .48, .338), (0, .59, .332), .040, .026, pale, k=.015, sx=1.35),
        shape("tail1", (0, -.36, .24), (0, -.56, .18), .084, .058, fur),
        shape("tail2", (0, -.56, .18), (0, -.76, .12), .056, .040, fur, sx=1.2),
        shape("tail3", (0, -.76, .12), (0, -.96, .09), .038, .016, dark, sx=1.9),
        shape("thigh.L", (.075, -.28, .215), (.115, -.20, .13), .080, .046, fur),
        shape("shin_b.L", (.115, -.20, .125), (.12, -.27, .04), .040, .026, dark),
        shape("arm.L", (.07, .22, .24), (.11, .17, .13), .066, .038, fur),
        shape("shin_f.L", (.11, .17, .125), (.11, .225, .04), .034, .024, dark),
    ]
    c = Creature("Brookling", bones, shapes, .0115, .032, 2300)
    c.locks(lambda v, n: (v[:, 1] > -.5) & (v[:, 1] < .36) & (v[:, 2] > .24), 74, .085, .030, 21, .007, (0, -1, -.25), .022, .95)
    c.locks(lambda v, n: (v[:, 1] > .40) & (v[:, 1] < .52) & (abs(v[:, 0]) > .06) & (v[:, 2] < .40), 16, .06, .024, 22, .016, (0, -.9, -.4), .015)
    for s in (-1, 1):
        side = "L" if s > 0 else "R"
        # ears like little fins with three rays
        for a, ln in ((.30, .105), (.75, .115), (1.2, .085)):
            d = Vector((math.cos(a) * s * .75, -.42, math.sin(a)))
            p = Vector((.078 * s, .465, .435))
            once(c, "ear." + side, [p, p + d * ln * .5, p + d * ln], [.010, .021], (fur, web), seg=5, flat=.35)
        c.ball("head", (.070 * s, .532, .415), .019, "#0c0907", seg=10)
        c.ball("head", (.080 * s, .543, .424), .0055, "#f6f0e0", seg=6)
        for j, dz in enumerate((.010, 0, -.010)):
            c.spike("head", [(.045 * s, .600, .355 + dz), (.100 * s, .615 - .006 * j, .358 + dz * 2), (.150 * s, .595 - .012 * j, .345 + dz * 3.4)], [.0028, .002], (pale, "#fff6e0"), seg=4)
        for lg, x0, y0, n, r in (("shin_b", .12, -.262, 4, .085), ("shin_f", .11, .245, 4, .058)):
            tips = []
            for j in range(n):
                a = (j - (n - 1) / 2) * .34
                tips.append(Vector(((x0 + math.sin(a) * r) * s, y0 + math.cos(a) * r, .006)))
                once(c, "%s.%s" % (lg, side), [(x0 * s, y0 - .01, .030), ((x0 + math.sin(a) * r * .6) * s, y0 + math.cos(a) * r * .6, .020), tuple(tips[-1])], [.014, .011], (dark, "#2a221e"), seg=5)
            fan = [(x0 * s, y0, .016)] + [tuple(p * .88 + Vector((x0 * s, y0, .006)) * .12) for p in tips]  # skin between the toes
            k = len(c.parts)
            top = [[0, j, j + 1] for j in range(1, n)]
            c.hard("%s.%s" % (lg, side), fan + [(p[0], p[1], p[2] - .004) for p in fan], [q[::s] for q in top] + [[i + n + 1 for i in q[::-s]] for q in top], srgb(web))
            del c.parts[k + 1:]
        for j in range(8):  # freckles of light along the flank
            y = .26 - j * .078
            b = "chest" if y > .02 else "body" if y > -.36 else "tail1"
            want = np.array([.13 * s, y, .315 - .012 * abs(j - 2) - (.03 if y < -.25 else 0)])
            p = c.skin_v[np.argmin((((c.skin_v - want) * [.3, 1, 1]) ** 2).sum(1))]
            c.ball(b, p, .0095 - .0005 * j, CRYSTAL, seg=6, scale=(.8, 1.3, .8))
    c.ball("head", (0, .638, .378), .017, "#1a1212", seg=8, scale=(1.3, .7, .8))
    legs = ("_b.L", "_b.R", "_f.L", "_f.R")
    still = {lg: (0, 0) for lg in legs}

    def tail(t, amp=9, n=1, up=0.0):
        return {"tail1": (-up, amp * wave(t, n), 0), "tail2": (up * .5, amp * 1.3 * wave(t, n, -.15), 0), "tail3": (up * .5, amp * 1.6 * wave(t, n, -.3), 0)}

    def ears(t, fold=0.0):
        return {"ear.L": (0, 30 * fold + 12 * wave(t, 3) * (1 - fold), 24 * fold), "ear.R": (0, -30 * fold - 12 * wave(t, 3, .2) * (1 - fold), -24 * fold)}
    c.clip("idle", 3.0, lambda t: {"shift": (0, 0, .004 * wave(t, 3)), "feet": still, "pose": {"neck": (4 + 3 * wave(t, 3), 16 * wave(t), 0), "head": (-5 + 3 * wave(t, 6), 18 * wave(t, 1, -.1), 6 * wave(t, 2)), **tail(t, 10), **ears(t)}})
    c.clip("walk", .55, lambda t: {"shift": (.010 * wave(t), 0, .008 * wave(t, 2)), "feet": gait(t, dict(zip(legs, (0, .5, .25, .75))), .22, .6, .05), "pose": {
        "body": (3 * wave(t, 2), 9 * wave(t), 3 * wave(t)), "chest": (-3 * wave(t, 2), -12 * wave(t), 0), "neck": (-4, 3 * wave(t), 0), "head": (4, 2 * wave(t), 0), **tail(t, 16), **ears(t, .3)}})
    # Gallops like an inchworm: back up, back down
    c.clip("run", .42, lambda t: {"shift": (0, 0, .045 + .055 * wave(t, 1, -.02)), "feet": gait(t, dict(zip(legs, (0, .07, .48, .55))), .48, .34, .10), "pose": {
        "body": (-26 * wave(t, 1, .03), 0, 0), "chest": (32 * wave(t, 1, .12), 0, 0), "neck": (-4 - 14 * wave(t, 1, .1), 0, 0), "head": (6 + 8 * wave(t), 0, 0), "tail1": (-10 + 22 * wave(t), 0, 0), "tail2": (18 * wave(t, 1, -.2), 0, 0), "tail3": (18 * wave(t, 1, -.35), 0, 0), **ears(t, .8)}})
    # Nibbles at something between its front paws
    def eat(t):
        nod = wave(t, 4)
        return {"shift": (0, -.02, -.03), "feet": {**still, "_f.L": (.10, .11 + .012 * nod), "_f.R": (.10, .11 - .012 * nod)}, "pose": {"body": (24, 0, 0), "chest": (10, 0, 0), "neck": (-42 + 4 * nod, 0, 0), "head": (-30 + 5 * nod, 0, 8 * wave(t)), "jaw": (-9 - 9 * nod, 0, 0), "tail1": (-22, 8 * wave(t), 0), "tail2": (4, 12 * wave(t), 0), **ears(t, .2)}}
    c.clip("graze", 2.0, eat)
    c.clip("rest", 4.6, lambda t: {"shift": (0, 0, -.125 + .004 * wave(t)), "feet": {"_b.L": (-.10, 0), "_b.R": (-.08, 0), "_f.L": (.10, 0), "_f.R": (.12, 0)}, "pose": {
        "body": (0, 14, 0), "chest": (-4, 26, 0), "neck": (-18, 30, 0), "head": (-4, 30, 14), "tail1": (8, -24, 0), "tail2": (4, -36, 0), "tail3": (2, -40, 0), **ears(t, .5)}})
    # Stands up on its hind feet to have a look
    c.clip("alert", 2.6, lambda t: {"shift": (0, -.02, .05 + .004 * wave(t, 4)), "feet": {"_b.L": (.02, 0), "_b.R": (.02, 0), "_f.L": (-.20, .34), "_f.R": (-.20, .35)}, "pose": {
        "body": (66, 0, 0), "chest": (6, 4 * wave(t), 0), "neck": (-18, 14 * wave(t), 0), "head": (-50 + 3 * wave(t, 4), 22 * wave(t, 1, -.06), 0), "jaw": (-10 * max(0, wave(t, 4)), 0, 0), "tail1": (-58, 5 * wave(t), 0), "tail2": (-6, 8 * wave(t), 0), **ears(t)}})
    paddle = lambda t, a=1.0: {"thigh.L": (-58 + 28 * a * wave(t, 2), 0, 0), "thigh.R": (-58 - 28 * a * wave(t, 2), 0, 0), "shin_b.L": (-62 + 26 * a * wave(t, 2, .2), 0, 0), "shin_b.R": (-62 - 26 * a * wave(t, 2, .2), 0, 0),
        "arm.L": (-64 + 12 * a * wave(t, 2, .5), 0, 0), "arm.R": (-64 - 12 * a * wave(t, 2, .5), 0, 0), "shin_f.L": (-20, 0, 0), "shin_f.R": (-20, 0, 0)}
    c.clip("soar", 1.1, lambda t: {"shift": (0, 0, .008 * wave(t, 2)), "pose": {"body": (4 + 3 * wave(t, 1, .1), 7 * wave(t), 0), "chest": (4 - 3 * wave(t, 1, .1), -9 * wave(t), 0), "neck": (14, 4 * wave(t), 0), "head": (-16, 3 * wave(t), 0), "tail1": (10 + 5 * wave(t), 16 * wave(t), 0), "tail2": (4, 22 * wave(t, 1, -.16), 0), "tail3": (2, 26 * wave(t, 1, -.32), 0), **paddle(t), **ears(t, .6)}})
    # Goes under: the back comes up like a wheel, the tail follows last
    c.clip("dive", .9, lambda t: {"shift": (0, .18 * ease(t, .1, .8), .10 * math.sin(math.pi * min(1, t * 1.7)) - .40 * ease(t, .45, 1)), "pose": {
        "body": (-74 * ease(t, .12, .62), 0, 0), "chest": (-24 * (ease(t, 0, .25) - ease(t, .5, .9)), 0, 0), "neck": (-26 * (ease(t, 0, .2) - ease(t, .5, .9)), 0, 0), "head": (-10, 0, 0), "tail1": (36 * (ease(t, .2, .5) - ease(t, .7, 1)), 0, 0), "tail2": (22 * (ease(t, .3, .6) - ease(t, .8, 1)), 0, 0), **paddle(t, .6), **ears(t, 1)}}, loop=False)
    # On its back, paws on the belly, toes out of the water
    c.clip("curl", 3.6, lambda t: {"shift": (.01 * wave(t), 0, -.03 + .008 * wave(t, 2)), "pose": {"body": (4, 3 * wave(t), 180 + 6 * wave(t)), "chest": (-8, 0, 0), "neck": (-14 + 3 * wave(t, 2), 0, 0), "head": (-20, 9 * wave(t), 0), "jaw": (-5 - 5 * max(0, wave(t, 5)), 0, 0), "tail1": (-6, 8 * wave(t), 0), "tail2": (-4, 10 * wave(t, 1, -.2), 0),
        "thigh.L": (-34 + 8 * wave(t, 2), 0, 0), "thigh.R": (-34 - 8 * wave(t, 2), 0, 0), "shin_b.L": (-20, 0, 0), "shin_b.R": (-20, 0, 0), "arm.L": (28, 0, 0), "arm.R": (28, 0, 0), "shin_f.L": (54 + 14 * wave(t, 5), 0, 0), "shin_f.R": (54 - 14 * wave(t, 5), 0, 0), **ears(t, .3)}})
    c.clip("attack", .5, lambda t: {"shift": (0, .08 * math.sin(math.pi * t), .02 * math.sin(math.pi * t)), "feet": still, "pose": {"neck": (-16 * math.sin(math.pi * t), 0, 0), "head": (10 * math.sin(math.pi * t), 0, 12 * math.sin(math.pi * t)), "jaw": (-34 * math.sin(math.pi * t), 0, 0), **ears(t, 1)}}, loop=False)
    c.clip("hit", .3, lambda t: {"shift": (0, -.04 * math.sin(math.pi * t), .03 * math.sin(math.pi * t)), "feet": still, "pose": {"body": (0, 0, 14 * math.sin(math.pi * t)), "neck": (0, 24 * math.sin(math.pi * t), 0), "jaw": (-26 * math.sin(math.pi * t), 0, 0), **ears(t, 1)}}, loop=False)

    def fall(t):
        r = ease(t, .05, .7)
        return {"shift": (.05 * r, 0, -.13 * r), "pose": {"body": (0, 0, 96 * r), "chest": (-10 * r, 0, 0), "neck": (-8 * r, 0, 0), "head": (-10 * r, 0, 0), "jaw": (-10 * r, 0, 0), "tail1": (0, 16 * r, 0), "tail2": (0, 20 * r, 0), "thigh.L": (-20 * r, 0, 0), "arm.L": (24 * r, 0, 0), "shin_f.L": (-20 * r, 0, 0)}}
    c.clip("die", .8, fall, loop=False)

    def paint(nodes, links, col, at):
        col = noise_tone(nodes, links, col, at, 34.0, (2.4, .6, 1.2), .78, 1.22)
        return noise_tone(nodes, links, col, at, 7.0, (1, 1, 1), .84, 1.16)
    c.finish(os.path.join(OUT, "brookling.glb"), 1024, paint, shining(False, (.20, .85, .90), .8))


if __name__ == "__main__":
    for name in sys.argv[1:] or ["lanternhart", "mistwing", "hushcat", "brookling"]:
        globals()[name]()
