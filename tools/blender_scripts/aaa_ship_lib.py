"""
Star Wars: Wild Space — M6.2 AAA Blender 5.3 Shared Materials & Geometry Kit.
Loads our Sozai-blended 1K/2K PBR textures from assets/textures/ships/ and provides
beveled, UV-mapped, cavity-AO baked helper primitives for ships, cabins, cockpits,
capital ships, and speeders. NEVER calls read_factory_settings().
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TEX_SHIPS = os.path.join(PROJECT_ROOT, "assets", "textures", "ships")
TEX_KESS = os.path.join(PROJECT_ROOT, "assets", "textures", "kessara")
SOZAI_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\8ee55203-da51-4968-b965-55e71512d1a5\scratch\sozai"
REVIEW_DIR = r"C:\Users\Tom\.gemini\antigravity\brain\8ee55203-da51-4968-b965-55e71512d1a5\scratch\blender_renders"


def clear_scene():
    for col_name in ("objects", "collections", "meshes", "armatures", "materials", "actions", "lights", "cameras", "images"):
        col = getattr(bpy.data, col_name)
        for item in list(col):
            col.remove(item)


def make_pbr_mat(name, tex_key=None, tex_dir=TEX_SHIPS, tint=(1, 1, 1, 1), metallic=0.35, roughness=0.52,
                 emission=None, use_emission_map=False, em_strength=2.2, alpha=1.0, double_sided=False):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if alpha < 0.999 and "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = 'BLEND'

    if emission is not None and not use_emission_map and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Base Color"].default_value = tint
        bsdf.inputs["Emission Color"].default_value = emission[0]
        bsdf.inputs["Emission Strength"].default_value = emission[1]
        return mat

    if tex_dir and tex_key:
        alb_p = os.path.join(tex_dir, f"{tex_key}_albedo.png")
        nrm_p = os.path.join(tex_dir, f"{tex_key}_normal.png")
        orm_p = os.path.join(tex_dir, f"{tex_key}_orm.png")
        em_p  = os.path.join(tex_dir, f"{tex_key}_emission.png")

        if os.path.isfile(alb_p):
            ta = nt.nodes.new("ShaderNodeTexImage")
            ta.image = bpy.data.images.load(alb_p, check_existing=True)
            if tint[:3] != (1.0, 1.0, 1.0):
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = 'RGBA'
                mix.blend_type = 'MULTIPLY'
                mix.inputs["Factor"].default_value = 1.0
                mix.inputs[7].default_value = tint
                nt.links.new(ta.outputs["Color"], mix.inputs[6])
                nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
            else:
                nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = tint

        if os.path.isfile(nrm_p):
            tn = nt.nodes.new("ShaderNodeTexImage")
            img_n = bpy.data.images.load(nrm_p, check_existing=True)
            img_n.colorspace_settings.name = 'Non-Color'
            tn.image = img_n
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = 0.90
            nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

        if os.path.isfile(orm_p):
            to = nt.nodes.new("ShaderNodeTexImage")
            img_o = bpy.data.images.load(orm_p, check_existing=True)
            img_o.colorspace_settings.name = 'Non-Color'
            to.image = img_o
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(to.outputs["Color"], sep.inputs["Color"])
            nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
            if metallic > 0.05:
                nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

        if use_emission_map and os.path.isfile(em_p) and "Emission Color" in bsdf.inputs:
            te = nt.nodes.new("ShaderNodeTexImage")
            te.image = bpy.data.images.load(em_p, check_existing=True)
            nt.links.new(te.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = em_strength
    else:
        bsdf.inputs["Base Color"].default_value = tint
    return mat


def _rot_mat(rot_deg):
    m = Matrix.Identity(4)
    if rot_deg[0]: m = m @ Matrix.Rotation(math.radians(rot_deg[0]), 4, 'X')
    if rot_deg[1]: m = m @ Matrix.Rotation(math.radians(rot_deg[1]), 4, 'Y')
    if rot_deg[2]: m = m @ Matrix.Rotation(math.radians(rot_deg[2]), 4, 'Z')
    return m


def _merge_temp(bm, temp, mat_idx, m, smooth=False):
    bmesh.ops.transform(temp, matrix=m, verts=temp.verts)
    vm = {v: bm.verts.new(v.co) for v in temp.verts}
    for f in temp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        nf.material_index = mat_idx
        nf.smooth = smooth
    temp.free()


def add_box(bm, mat_idx, size, center=(0, 0, 0), rot_deg=(0, 0, 0), bevel=0.04, taper_x=1.0, taper_y=1.0, taper_z=1.0, segs=1, smooth=False):
    temp = bmesh.new()
    bmesh.ops.create_cube(temp, size=1.0)
    sx, sy, sz = size
    for v in temp.verts:
        zt = v.co.z + 0.5
        yt = v.co.y + 0.5
        v.co.x *= sx * (1.0 + (taper_x - 1.0) * zt) * (1.0 + (taper_z - 1.0) * yt)
        v.co.y *= sy * (1.0 + (taper_y - 1.0) * zt)
        v.co.z *= sz
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=segs, affect='EDGES', clamp_overlap=True)
    _merge_temp(bm, temp, mat_idx, Matrix.Translation(Vector(center)) @ _rot_mat(rot_deg), smooth=smooth)


def add_cyl(bm, mat_idx, r1, depth, center=(0, 0, 0), rot_deg=(0, 0, 0), segs=16, r2=None, smooth=True, cap=True):
    temp = bmesh.new()
    if r2 is None:
        r2 = r1
    bmesh.ops.create_cone(temp, cap_ends=cap, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    _merge_temp(bm, temp, mat_idx, Matrix.Translation(Vector(center)) @ _rot_mat(rot_deg), smooth=smooth)


def add_sphere(bm, mat_idx, radius, center=(0, 0, 0), scale=(1, 1, 1), segs=16, rings=10, smooth=True):
    temp = bmesh.new()
    bmesh.ops.create_uvsphere(temp, u_segments=segs, v_segments=rings, radius=radius)
    for v in temp.verts:
        v.co.x *= scale[0]; v.co.y *= scale[1]; v.co.z *= scale[2]
    _merge_temp(bm, temp, mat_idx, Matrix.Translation(Vector(center)), smooth=smooth)


def add_torus(bm, mat_idx, maj_r, min_r, center=(0, 0, 0), rot_deg=(0, 0, 0), maj_segs=20, min_segs=8, smooth=True):
    temp = bmesh.new()
    rings = []
    for i in range(maj_segs):
        a = math.tau * i / maj_segs
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for j in range(min_segs):
            b = math.tau * j / min_segs
            r = maj_r + math.cos(b) * min_r
            ring.append(temp.verts.new((ca * r, sa * r, math.sin(b) * min_r)))
        rings.append(ring)
    for i in range(maj_segs):
        i1 = (i + 1) % maj_segs
        for j in range(min_segs):
            j1 = (j + 1) % min_segs
            temp.faces.new((rings[i][j], rings[i1][j], rings[i1][j1], rings[i][j1]))
    _merge_temp(bm, temp, mat_idx, Matrix.Translation(Vector(center)) @ _rot_mat(rot_deg), smooth=smooth)


def add_wedge(bm, mat_idx, w_back, w_front, length, h_back, h_front, center=(0, 0, 0), rot_deg=(0, 0, 0), bevel=0.0):
    """Tapered Star Wars wedge prism facing +Y."""
    temp = bmesh.new()
    hy = length * 0.5
    v0 = temp.verts.new((-w_back * 0.5, -hy, -h_back * 0.5))
    v1 = temp.verts.new(( w_back * 0.5, -hy, -h_back * 0.5))
    v2 = temp.verts.new(( w_back * 0.5, -hy,  h_back * 0.5))
    v3 = temp.verts.new((-w_back * 0.5, -hy,  h_back * 0.5))
    v4 = temp.verts.new((-w_front * 0.5, hy, -h_front * 0.5))
    v5 = temp.verts.new(( w_front * 0.5, hy, -h_front * 0.5))
    v6 = temp.verts.new(( w_front * 0.5, hy,  h_front * 0.5))
    v7 = temp.verts.new((-w_front * 0.5, hy,  h_front * 0.5))
    temp.faces.new((v0, v3, v2, v1))
    temp.faces.new((v4, v5, v6, v7))
    temp.faces.new((v0, v1, v5, v4))
    temp.faces.new((v2, v3, v7, v6))
    temp.faces.new((v1, v2, v6, v5))
    temp.faces.new((v3, v0, v4, v7))
    bmesh.ops.recalc_face_normals(temp, faces=temp.faces)
    if bevel > 0.0:
        bmesh.ops.bevel(temp, geom=list(temp.edges), offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
    _merge_temp(bm, temp, mat_idx, Matrix.Translation(Vector(center)) @ _rot_mat(rot_deg), smooth=False)


def add_curved_arch_rib(bm, mat_idx, span_x, height_z, thick_y, thick_r, center_y, z_base=0.22, segs=12):
    """Beveled semicircular arched structural cabin rib (concept_02 signature!)."""
    rx = span_x * 0.5
    rz = height_z
    for i in range(segs):
        t0 = math.pi * (i / segs)
        t1 = math.pi * ((i + 1) / segs)
        tm = (t0 + t1) * 0.5
        cx = -math.cos(tm) * rx
        cz = z_base + math.sin(tm) * rz
        dx = (-math.cos(t1) + math.cos(t0)) * rx
        dz = (math.sin(t1) - math.sin(t0)) * rz
        seg_len = math.sqrt(dx * dx + dz * dz) * 1.12
        ang_y = -math.degrees(math.atan2(dz, dx))
        add_box(bm, mat_idx, (seg_len, thick_y, thick_r), (cx, center_y, cz), (0, ang_y, 0), bevel=0.025)


def finalize_mesh(name, bm, mats, uv_scale=0.28, parent=None, loc=(0, 0, 0), box_uv=True, ao_strength=0.32):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.verify()
    col_layer = bm.loops.layers.color.verify()
    bm.normal_update()
    if box_uv:
        for f in bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * uv_scale, co.y * uv_scale
                elif ax >= ay:
                    u, v = co.y * uv_scale, co.z * uv_scale
                else:
                    u, v = co.x * uv_scale, co.z * uv_scale
                loop[uv_layer].uv = (u, v)
                ao = max(0.45, min(1.0, (1.0 - ao_strength) + ao_strength * max(0.0, n.z * 0.5 + 0.5)))
                loop[col_layer] = (ao, ao, ao, 1.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    obj = bpy.data.objects.new(name, me)
    obj.location = loc
    bpy.context.scene.collection.objects.link(obj)
    if parent:
        obj.parent = parent
    return obj


def export_glb(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    try:
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            export_yup=True,
            export_apply=True,
            export_materials="EXPORT",
            export_texcoords=True,
            export_normals=True,
            export_attributes=True,
            export_image_format="WEBP",
            export_image_quality=88,
        )
    except TypeError:
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            export_yup=True,
            export_apply=True,
            export_materials="EXPORT",
            export_texcoords=True,
            export_normals=True,
            export_attributes=True,
            export_image_format="JPEG",
        )
    print("EXPORTED_AAA:", os.path.basename(path), os.path.getsize(path))


def render_preview(filename, cam_loc, target_loc, lens=32.0, world_bg=(0.03, 0.035, 0.055), key_energy=3.2, fill_energy=1.2, interior_lights=None):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.image_settings.file_format = "PNG"
    if not scene.world:
        scene.world = bpy.data.worlds.new("PrevWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (*world_bg, 1.0)
        bg.inputs["Strength"].default_value = 0.7

    added = []
    if interior_lights:
        for (loc, col, energy, rad) in interior_lights:
            ld = bpy.data.lights.new("IntLgt", type='POINT')
            ld.color = col
            ld.energy = energy
            ld.shadow_soft_size = rad
            lo = bpy.data.objects.new("IntLgt", ld)
            lo.location = loc
            bpy.context.collection.objects.link(lo)
            added.append(lo)
    else:
        bpy.ops.object.light_add(type="SUN", location=(20, -18, 25))
        k = bpy.context.active_object
        k.data.energy = key_energy
        k.data.color = (1.0, 0.88, 0.72)
        k.rotation_euler = (math.radians(52), 0, math.radians(-38))
        added.append(k)
        bpy.ops.object.light_add(type="SUN", location=(-20, 18, 12))
        f = bpy.context.active_object
        f.data.energy = fill_energy
        f.data.color = (0.48, 0.72, 1.0)
        f.rotation_euler = (math.radians(115), 0, math.radians(138))
        added.append(f)

    cd = bpy.data.cameras.new("PrevCam")
    cd.lens = lens
    cd.clip_end = 1000.0
    co = bpy.data.objects.new("PrevCam", cd)
    bpy.context.collection.objects.link(co)
    co.location = Vector(cam_loc)
    co.rotation_euler = (Vector(target_loc) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    scene.camera = co
    os.makedirs(REVIEW_DIR, exist_ok=True)
    out_p = os.path.join(REVIEW_DIR, filename)
    scene.render.filepath = out_p
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(co, do_unlink=True)
    for o in added:
        bpy.data.objects.remove(o, do_unlink=True)
    print("RENDERED_AAA:", out_p)
