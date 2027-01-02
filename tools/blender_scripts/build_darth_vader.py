"""
Star Wars: Wild Space - Darth Vader boss (Obsidian Sanctum mission). Own body on the hero rig, so he shares every saber clip.
Run:  blender --background --python tools/blender_scripts/build_darth_vader.py -- [--preview DIR]
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Quaternion

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_hero_exile_v2 as hero
ahl = hero.ahl

OUT = os.path.join(HERE, "..", "..", "assets", "models", "characters", "darth_vader.glb")
SUIT, ARMOR, GLOSS, LEATHER, CAPE, GREY, RED, BLUE, LENS = range(9)


def build_mesh(arm):
    m = ahl.make_pbr_mat
    ch = ahl.TEX_CHAR
    mats = [
        m("VaderSuit", ch, None, (0.022, 0.022, 0.028, 1), 0.60),
        m("VaderArmor", ch, "raider_armor", (0.12, 0.12, 0.14, 1), 0.30, 0.55),
        m("VaderGloss", ch, None, (0.012, 0.012, 0.016, 1), 0.16, 0.35),
        m("VaderLeather", ch, None, (0.014, 0.014, 0.018, 1), 0.40),
        m("VaderCape", ch, None, (0.012, 0.012, 0.016, 1), 0.88),
        m("VaderGrey", ch, None, (0.30, 0.31, 0.34, 1), 0.36, 0.75),
        m("VaderRed", ch, None, (1.0, 0.08, 0.05, 1), 0.2, 0.0, ((1.0, 0.08, 0.05, 1), 3.0)),
        m("VaderBlue", ch, None, (0.2, 0.6, 1.0, 1), 0.2, 0.0, ((0.2, 0.6, 1.0, 1), 2.4)),
        m("VaderLens", ch, None, (0.10, 0.012, 0.010, 1), 0.06, 0.2),
    ]
    bm, vw = bmesh.new(), []
    box, tube = ahl.add_weighted_box, ahl.add_lofted_tube
    C, H = {"Chest": 1.0}, {"Head": 1.0}

    tube(bm, [
        {"pos": (0, 0.000, 0.87), "rx": 0.160, "ry": 0.118, "mat": SUIT, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 0.97), "rx": 0.180, "ry": 0.134, "mat": SUIT, "w": {"Hips": 1.0}},
        {"pos": (0, 0.002, 1.08), "rx": 0.172, "ry": 0.130, "mat": SUIT, "w": {"Hips": 0.6, "Spine": 0.4}},
        {"pos": (0, 0.006, 1.22), "rx": 0.196, "ry": 0.142, "mat": SUIT, "w": {"Spine": 0.5, "Chest": 0.5}},
        {"pos": (0, 0.010, 1.36), "rx": 0.232, "ry": 0.154, "mat": SUIT, "w": C},
        {"pos": (0, 0.006, 1.45), "rx": 0.232, "ry": 0.138, "mat": ARMOR, "w": C},
        {"pos": (0, 0.002, 1.52), "rx": 0.110, "ry": 0.100, "mat": ARMOR, "w": {"Chest": 0.7, "Neck": 0.3}},
    ], vw, segs=24)
    # Belt with system boxes, chest control box, breastplate
    tube(bm, [
        {"pos": (0, 0.002, 1.00), "rx": 0.190, "ry": 0.144, "mat": LEATHER, "w": {"Hips": 0.85, "Spine": 0.15}},
        {"pos": (0, 0.002, 1.07), "rx": 0.186, "ry": 0.142, "mat": LEATHER, "w": {"Hips": 0.7, "Spine": 0.3}},
    ], vw, segs=24)
    box(bm, GREY, (0.090, 0.030, 0.062), (0, 0.150, 1.035), (0, 0, 0), 0.006, 1.0, False, {"Hips": 0.8, "Spine": 0.2}, vw)
    for sx in (-1, 1):
        box(bm, GLOSS, (0.080, 0.050, 0.080), (sx * 0.112, 0.128, 1.035), (0, 0, sx * -30), 0.008, 1.0, False, {"Hips": 0.85, "Spine": 0.15}, vw)
        box(bm, RED if sx > 0 else BLUE, (0.030, 0.012, 0.010), (sx * 0.124, 0.154, 1.050), (0, 0, sx * -30), 0.0, 1.0, False, {"Hips": 0.85, "Spine": 0.15}, vw)
        box(bm, ARMOR, (0.165, 0.040, 0.150), (sx * 0.088, 0.138, 1.405), (-10, sx * -8, sx * -14), 0.012, 0.95, True, C, vw)
    box(bm, GLOSS, (0.190, 0.056, 0.120), (0, 0.166, 1.275), (0, 0, 0), 0.008, 1.0, False, {"Chest": 0.8, "Spine": 0.2}, vw)
    for i, (x, z, mat) in enumerate(((-0.062, 1.305, RED), (-0.020, 1.305, GREY), (0.022, 1.305, BLUE), (0.062, 1.305, GREY),
                                     (-0.062, 1.255, GREY), (-0.020, 1.255, RED), (0.022, 1.255, GREY), (0.062, 1.255, RED))):
        box(bm, mat, (0.026, 0.014, 0.018 + 0.010 * (i % 2)), (x, 0.196, z), (0, 0, 0), 0.0, 1.0, False, {"Chest": 0.8, "Spine": 0.2}, vw)
    # Quilted suit seams
    for i in range(7):
        x = -0.15 + i * 0.05
        box(bm, LEATHER, (0.008, 0.012, 0.16), (x, 0.134 - abs(x) * 0.28, 1.16), (4, 0, 0), 0.0, 1.0, False, {"Spine": 0.7, "Hips": 0.3}, vw)

    for side, sg in (("R", 1.0), ("L", -1.0)):
        u, f, h, sh = f"UpperArm.{side}", f"Forearm.{side}", f"Hand.{side}", f"Shoulder.{side}"
        tube(bm, [
            {"pos": (sg * 0.155, 0, 1.430), "rx": 0.084, "ry": 0.088, "mat": SUIT, "w": {"Chest": 0.45, sh: 0.55}},
            {"pos": (sg * 0.230, 0, 1.430), "rx": 0.080, "ry": 0.080, "mat": SUIT, "w": {sh: 0.3, u: 0.7}},
            {"pos": (sg * 0.330, 0, 1.408), "rx": 0.070, "ry": 0.068, "mat": SUIT, "w": {u: 1.0}},
            {"pos": (sg * 0.470, 0, 1.380), "rx": 0.058, "ry": 0.058, "mat": SUIT, "w": {u: 0.5, f: 0.5}},
            {"pos": (sg * 0.520, 0, 1.372), "rx": 0.070, "ry": 0.070, "mat": LEATHER, "w": {u: 0.1, f: 0.9}},
            {"pos": (sg * 0.650, 0, 1.350), "rx": 0.056, "ry": 0.055, "mat": LEATHER, "w": {f: 1.0}},
            {"pos": (sg * 0.720, 0, 1.340), "rx": 0.044, "ry": 0.043, "mat": LEATHER, "w": {f: 0.5, h: 0.5}},
        ], vw, segs=16)
        ahl.add_sculpted_hand(bm, vw, LEATHER, h, (sg * 0.745, 0.0, 1.335), sg)
        # Layered shoulder bells
        box(bm, ARMOR, (0.175, 0.215, 0.070), (sg * 0.205, 0.0, 1.500), (0, sg * 16, 0), 0.026, 0.72, True, {sh: 0.5, "Chest": 0.5}, vw)
        box(bm, ARMOR, (0.130, 0.190, 0.090), (sg * 0.285, 0.0, 1.455), (0, sg * 34, 0), 0.026, 0.80, True, {u: 0.7, sh: 0.3}, vw)

        t, s, ft = f"Thigh.{side}", f"Shin.{side}", f"Foot.{side}"
        x = sg * 0.112
        tube(bm, [
            {"pos": (x * 0.92, 0.000, 0.96), "rx": 0.102, "ry": 0.106, "mat": SUIT, "w": {"Hips": 0.55, t: 0.45}},
            {"pos": (x, 0.004, 0.80), "rx": 0.096, "ry": 0.102, "mat": SUIT, "w": {t: 1.0}},
            {"pos": (x, 0.010, 0.55), "rx": 0.078, "ry": 0.084, "mat": SUIT, "w": {t: 0.75, s: 0.25}},
            {"pos": (x, 0.006, 0.44), "rx": 0.084, "ry": 0.090, "mat": GLOSS, "w": {t: 0.12, s: 0.88}},
            {"pos": (x, -0.008, 0.28), "rx": 0.072, "ry": 0.078, "mat": GLOSS, "w": {s: 1.0}},
            {"pos": (x, -0.010, 0.095), "rx": 0.060, "ry": 0.064, "mat": GLOSS, "w": {s: 0.78, ft: 0.22}},
        ], vw, segs=16)
        box(bm, ARMOR, (0.080, 0.024, 0.260), (x, 0.074, 0.30), (3, 0, 0), 0.010, 1.15, True, {s: 1.0}, vw)
        ahl.add_sculpted_boot_foot_aaa(bm, vw, GLOSS, LEATHER, x, ft, s)

    # Cape: closed shell behind the body; the front half is folded flat against the back
    def drape(fold):
        def fn(ang, rx, ry):
            ca, sa = math.cos(ang), math.sin(ang)
            wave = 1.0 + fold * math.sin(ang * 9.0)
            return ca * rx, (sa * ry * wave if sa < 0 else -sa * ry * 0.35)
        return fn
    leg = {"Hips": 0.7, "Thigh.L": 0.15, "Thigh.R": 0.15}
    tube(bm, [
        {"pos": (0, -0.060, 1.535), "rx": 0.170, "ry": 0.070, "mat": CAPE, "w": C, "shape": drape(0.0)},
        {"pos": (0, -0.075, 1.470), "rx": 0.300, "ry": 0.110, "mat": CAPE, "w": C, "shape": drape(0.02)},
        {"pos": (0, -0.110, 1.250), "rx": 0.320, "ry": 0.130, "mat": CAPE, "w": {"Chest": 0.6, "Spine": 0.4}, "shape": drape(0.06)},
        {"pos": (0, -0.130, 0.950), "rx": 0.340, "ry": 0.170, "mat": CAPE, "w": {"Hips": 0.8, "Spine": 0.2}, "shape": drape(0.10)},
        {"pos": (0, -0.150, 0.500), "rx": 0.380, "ry": 0.220, "mat": CAPE, "w": leg, "shape": drape(0.13)},
        {"pos": (0, -0.170, 0.070), "rx": 0.420, "ry": 0.270, "mat": CAPE, "w": leg, "shape": drape(0.15)},
    ], vw, segs=48)
    for sx in (-1, 1):  # split skirt panels
        box(bm, CAPE, (0.150, 0.022, 0.62), (sx * 0.110, 0.128, 0.70), (-5, 0, sx * -10), 0.006, 0.80, True, {"Hips": 0.6, f"Thigh.{'R' if sx > 0 else 'L'}": 0.4}, vw)
    for x in (-0.05, 0.0, 0.05):  # cape chain
        box(bm, GREY, (0.036, 0.012, 0.012), (x, 0.128 - abs(x) * 0.2, 1.490), (0, 0, x * -300), 0.003, 1.0, False, C, vw)

    # Helmet: dome plus flared neck guard that stays open in front of the mask
    def flare(ang, rx, ry):
        sa = math.sin(ang)
        k = 1.0 - 0.42 * max(0.0, sa) ** 0.8
        return math.cos(ang) * rx * (1.0 if sa < 0.35 else 0.96), sa * ry * k
    tube(bm, [
        {"pos": (0, -0.020, 1.505), "rx": 0.190, "ry": 0.190, "mat": GLOSS, "w": H, "shape": flare},
        {"pos": (0, -0.012, 1.560), "rx": 0.168, "ry": 0.170, "mat": GLOSS, "w": H, "shape": flare},
        {"pos": (0, -0.002, 1.640), "rx": 0.146, "ry": 0.156, "mat": GLOSS, "w": H, "shape": flare},
        {"pos": (0, 0.004, 1.715), "rx": 0.139, "ry": 0.160, "mat": GLOSS, "w": H},
        {"pos": (0, 0.002, 1.780), "rx": 0.126, "ry": 0.146, "mat": GLOSS, "w": H},
        {"pos": (0, -0.004, 1.835), "rx": 0.092, "ry": 0.108, "mat": GLOSS, "w": H},
        {"pos": (0, -0.008, 1.862), "rx": 0.040, "ry": 0.050, "mat": GLOSS, "w": H},
    ], vw, segs=32)
    tube(bm, [  # face mask volume
        {"pos": (0, 0.050, 1.500), "rx": 0.060, "ry": 0.070, "mat": GLOSS, "w": H},
        {"pos": (0, 0.052, 1.560), "rx": 0.092, "ry": 0.098, "mat": GLOSS, "w": H},
        {"pos": (0, 0.050, 1.640), "rx": 0.104, "ry": 0.108, "mat": GLOSS, "w": H},
        {"pos": (0, 0.040, 1.720), "rx": 0.100, "ry": 0.110, "mat": GLOSS, "w": H},
    ], vw, segs=20)
    box(bm, GLOSS, (0.026, 0.020, 0.150), (0, 0.166, 1.775), (-22, 0, 0), 0.003, 0.7, True, H, vw)  # dome ridge
    for sx in (-1, 1):
        box(bm, GLOSS, (0.100, 0.040, 0.022), (sx * 0.050, 0.156, 1.712), (8, sx * 16, sx * -20), 0.004, 1.0, True, H, vw)  # brow
        box(bm, LENS, (0.062, 0.026, 0.044), (sx * 0.044, 0.150, 1.672), (0, sx * 12, sx * -20), 0.004, 0.9, False, H, vw)
        box(bm, ARMOR, (0.052, 0.030, 0.064), (sx * 0.064, 0.140, 1.612), (-8, sx * 24, sx * -26), 0.004, 1.1, True, H, vw)  # cheek
        box(bm, GREY, (0.016, 0.040, 0.016), (sx * 0.058, 0.142, 1.545), (0, 0, sx * -18), 0.004, 1.0, False, H, vw)  # tusk
        box(bm, GLOSS, (0.014, 0.018, 0.092), (sx * 0.030, 0.166, 1.575), (6, sx * -30, 0), 0.003, 1.0, False, H, vw)  # mouth triangle
    box(bm, GLOSS, (0.034, 0.030, 0.050), (0, 0.166, 1.640), (-14, 0, 0), 0.003, 0.6, True, H, vw)  # nose
    box(bm, GLOSS, (0.110, 0.018, 0.014), (0, 0.158, 1.535), (0, 0, 0), 0.003, 1.0, False, H, vw)
    for i, w in enumerate((0.072, 0.052, 0.032)):  # mouth grille
        box(bm, GREY, (w, 0.012, 0.007), (0, 0.160, 1.550 + i * 0.018), (0, 0, 0), 0.0, 1.0, False, H, vw)
    return ahl.finalize_mesh_with_smooth_weights("DarthVaderMesh", bm, mats, vw, arm, uv_scale=1.4)


def rest(arm):
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion((1, 0, 0, 0))
        pb.location = Vector((0, 0, 0))
    bpy.context.view_layer.update()


def main():
    ahl.clear_scene()
    bpy.context.scene.render.fps = 30
    arm = hero.build_armature()
    mesh = build_mesh(arm)
    hero.build_all_animations(arm)
    ahl.verify_rig_sanity(arm, [("idle_unarmed", 0, True), ("saber_idle_hold", 0, True), ("run_unarmed", 6, False)], label="DarthVader")
    if "--preview" in sys.argv:
        ahl.RENDER_DIR = sys.argv[sys.argv.index("--preview") + 1]
        for tr in arm.animation_data.nla_tracks:
            tr.mute = True
        arm.animation_data.action = bpy.data.actions["saber_idle_hold"]
        bpy.context.scene.frame_set(0)
        bpy.context.view_layer.update()
        ahl.render_studio_preview("vader_front.png", (0.9, 2.7, 1.35), (0, 0, 1.0), lens=44.0)
        ahl.render_studio_preview("vader_back.png", (-1.6, -2.4, 1.3), (0, 0, 1.0), lens=44.0)
        ahl.render_studio_preview("vader_head.png", (0.25, 1.1, 1.72), (0, 0.05, 1.62), lens=55.0)
        for tr in arm.animation_data.nla_tracks:
            tr.mute = False
    rest(arm)
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    ahl.export_glb_webp(OUT, anims=True)
    print("VADER_OK")


main()
