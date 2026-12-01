"""3D asset pipeline: models every unit, enemy, boss, the town, the battlefield and the title scene
in Blender from primitives, then renders them as small pixel-crisp sprites (Freestyle outlines).

Run (headless):
  blender --background --factory-startup --python tools/render3d.py -- <project_dir> <what>
  what = all | chars | town | combat | title
Outputs go to assets/sprites3d/ and assets/sprites3d/meta.json (sprite sizes and feet offsets).
"""
import bpy
import json
import math
import os
import random
import sys

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ROOT = args[0] if args else os.getcwd()
WHAT = args[1] if len(args) > 1 else "all"
OUT = os.path.join(ROOT, "assets", "sprites3d")
os.makedirs(OUT, exist_ok=True)
META_PATH = os.path.join(OUT, "meta.json")
ONLY = []
META = json.load(open(META_PATH)) if os.path.exists(META_PATH) else {}

ELEMENT_COLORS = {"feu": "#d8402a", "vent": "#3a8ae0", "bois": "#3aa040"}
ELEMENT_GLOW = {"feu": "#ff7a30", "vent": "#7fd0ff", "bois": "#8aff6a"}


# ---------------------------------------------------------------------------------------------
# Scene helpers
# ---------------------------------------------------------------------------------------------
def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], 1.0)


MATS = {}


def mat(hexcol, emit=0.0, rough=0.85, key=None):
    key = key or "%s_%.2f" % (hexcol, emit)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(key)
    try:
        m.use_nodes = True
    except Exception:
        pass
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = lin(hexcol)
    bsdf.inputs["Roughness"].default_value = rough
    for name in ("Specular IOR Level", "Specular"):
        if name in bsdf.inputs:
            bsdf.inputs[name].default_value = 0.15
            break
    if emit > 0:
        bsdf.inputs["Emission Color"].default_value = lin(hexcol)
        bsdf.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = lin(hexcol)
    MATS[key] = m
    return m


def set_color(m, hexcol, emit=None):
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = lin(hexcol)
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = lin(hexcol)
        bsdf.inputs["Emission Strength"].default_value = emit


EXPORT = {"on": False}


def noise_mat(name, c1, c2, scale=3.0, rough=0.95):
    """Two-colour noise material for grass, dirt, stone."""
    if EXPORT["on"]:
        return mat(c1, rough=rough, key=name)
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = rough
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].color = lin(c1)
    ramp.color_ramp.elements[1].position = 0.52
    ramp.color_ramp.elements[1].color = lin(c2)
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[name] = m
    return m


def brick_mat(name, c1, c2, mortar, scale=4.0):
    if EXPORT["on"]:
        return mat(c1, key=name)
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.95
    br = nt.nodes.new("ShaderNodeTexBrick")
    br.inputs["Color1"].default_value = lin(c1)
    br.inputs["Color2"].default_value = lin(c2)
    br.inputs["Mortar"].default_value = lin(mortar)
    br.inputs["Scale"].default_value = scale
    br.inputs["Mortar Size"].default_value = 0.04
    coord = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(coord.outputs["Object"], br.inputs["Vector"])
    nt.links.new(br.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[name] = m
    return m


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    try:
        sc.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    sc.render.filter_size = 0.0
    try:
        sc.eevee.taa_render_samples = 1
    except Exception:
        pass
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("W")
    sc.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = lin("#8a90a8")
    bg.inputs["Strength"].default_value = 0.85
    return sc


def freestyle(sc, thickness=1.0, color=(0.05, 0.03, 0.06), crease=False):
    sc.render.use_freestyle = True
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = thickness
    vl = sc.view_layers[0]
    vl.use_freestyle = True
    fs = vl.freestyle_settings
    ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("L")
    ls.select_by_visibility = True
    ls.select_by_edge_types = True
    ls.select_silhouette = True
    ls.select_border = True
    ls.select_external_contour = True
    ls.select_crease = crease
    if ls.linestyle is None:
        ls.linestyle = bpy.data.linestyles.new("LS")
    ls.linestyle.color = color
    ls.linestyle.thickness = thickness


def sun(rx=0.9, ry=0.25, rz=-0.7, energy=3.2, angle=0.0):
    s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    bpy.context.scene.collection.objects.link(s)
    s.rotation_euler = (rx, ry, rz)
    s.data.energy = energy
    for attr, val in (("angle", angle), ("use_shadow_jitter", False), ("shadow_soft_size", 0.0)):
        try:
            setattr(s.data, attr, val)
        except Exception:
            pass
    return s


def camera(tilt_deg, ortho, target=(0, 0, 0), res=(40, 40), yaw_deg=0.0):
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = ortho
    cam.data.clip_end = 400
    t = math.radians(tilt_deg)
    yaw = math.radians(yaw_deg)
    dist = 60.0
    # Camera sits south of the target (looking north), tilted `tilt_deg` from vertical.
    d = (math.sin(yaw) * math.sin(t), -math.cos(yaw) * math.sin(t), math.cos(t))
    cam.location = (target[0] + d[0] * dist, target[1] + d[1] * dist, target[2] + d[2] * dist)
    cam.rotation_euler = (t, 0.0, yaw)
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    return cam


def link(obj, parent=None, collection=None):
    if parent is not None:
        obj.parent = parent
    return obj


def _finish(obj, m, parent, name):
    obj.name = name
    if m is not None:
        obj.data.materials.clear()
        obj.data.materials.append(m)
    if parent is not None:
        obj.parent = parent
    return obj


BEVEL = {"on": False}


def box(name, size, loc, m, parent=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0))
    o = bpy.context.active_object
    o.scale = size
    o.location = loc
    o.rotation_euler = rot
    if BEVEL["on"] and min(size) > 0.05:
        bv = o.modifiers.new("bevel", "BEVEL")
        bv.width = max(0.012, min(0.035, min(size) * 0.18))
        bv.segments = 2
        bv.limit_method = "NONE"
        try:
            bv.affect = "EDGES"
        except Exception:
            pass
    return _finish(o, m, parent, name)


def cyl(name, r, depth, loc, m, parent=None, rot=(0, 0, 0), verts=10):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=(0, 0, 0))
    o = bpy.context.active_object
    o.location = loc
    o.rotation_euler = rot
    return _finish(o, m, parent, name)


def cone(name, r1, depth, loc, m, parent=None, rot=(0, 0, 0), verts=10, r2=0.0):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=(0, 0, 0))
    o = bpy.context.active_object
    o.location = loc
    o.rotation_euler = rot
    return _finish(o, m, parent, name)


def ball(name, r, loc, m, parent=None, scale=(1, 1, 1), seg=10, rings=7):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=r, location=(0, 0, 0))
    o = bpy.context.active_object
    o.location = loc
    o.scale = scale
    return _finish(o, m, parent, name)


def rock(name, r, loc, m, parent=None, scale=(1, 1, 1), seed=0):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=(0, 0, 0))
    o = bpy.context.active_object
    rnd = random.Random(seed)
    for v in o.data.vertices:
        v.co *= rnd.uniform(0.75, 1.2)
    o.location = loc
    o.scale = scale
    return _finish(o, m, parent, name)


def pivot(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = loc
    if parent is not None:
        e.parent = parent
    return e


def prism_roof(name, w, d, h, loc, m, parent=None):
    """Gable roof: ridge along Y (gable faces the camera)."""
    mesh = bpy.data.meshes.new(name)
    hw, hd = w / 2.0, d / 2.0
    verts = [(-hw, -hd, 0), (hw, -hd, 0), (0, -hd, h), (-hw, hd, 0), (hw, hd, 0), (0, hd, h)]
    faces = [(0, 1, 2), (3, 5, 4), (0, 2, 5, 3), (1, 4, 5, 2), (0, 3, 4, 1)]
    mesh.from_pydata(verts, [], faces)
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    return _finish(o, m, parent, name)


def poly_plane(name, pts, z, m):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, y, z) for x, y in pts], [], [list(range(len(pts)))])
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    return _finish(o, m, None, name)


def export_glb(path):
    """Exports the whole scene (no camera, no lights) to a .glb; tolerant to exporter option renames."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    kw = dict(filepath=path, export_format="GLB", export_apply=True, export_yup=True, export_cameras=False,
              export_lights=False, export_animations=False, export_extras=False)
    for _ in range(10):
        try:
            bpy.ops.export_scene.gltf(**kw)
            return
        except TypeError as e:
            msg = str(e)
            bad = [k for k in list(kw) if k != "filepath" and k in msg]
            if not bad:
                raise
            for k in bad:
                kw.pop(k)


def clear_all():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    MATS.clear()


def structure_model(kind):
    """Defence structures; the material named 'tier' is recoloured per tier in Godot."""
    tier = bpy.data.materials.new("tier")
    try:
        tier.use_nodes = True
    except Exception:
        pass
    set_color(tier, "#b07a42")
    root = pivot("root", (0, 0, 0))
    dark = mat("#4a2c14")
    if kind == "barricade":
        box("beam", (1.3, 0.16, 0.14), (0, 0, 0.22), dark, root)
        box("beam2", (1.3, 0.16, 0.14), (0, 0, 0.52), dark, root)
        for i in range(5):
            x = -0.56 + i * 0.28
            cone("stake", 0.09, 0.95, (x, 0.02, 0.42), tier, root, rot=(math.radians(-14), 0, 0), verts=6)
            box("tie", (0.12, 0.2, 0.05), (x, 0, 0.37), mat("#c8b070"), root)
    elif kind == "tour":
        box("base", (0.9, 0.9, 1.1), (0, 0, 0.55), tier, root)
        for i in range(4):
            for j in (-1, 1):
                box("crenel", (0.22, 0.22, 0.22), ((i - 1.5) * 0.24, j * 0.36, 1.2), tier, root)
        box("slit", (0.08, 0.02, 0.3), (0, -0.46, 0.65), mat("#1a1020"), root)
        box("door", (0.3, 0.02, 0.4), (0, -0.46, 0.2), dark, root)
        box("ballista", (0.18, 0.6, 0.14), (0, -0.05, 1.32), dark, root)
        for x in (-1, 1):
            box("arm", (0.5, 0.06, 0.06), (x * 0.22, -0.28, 1.36), mat("#8a5a32"), root, rot=(0, 0, math.radians(15 * x)))
        box("bolt", (0.04, 0.7, 0.04), (0, -0.2, 1.42), mat("#d4dae0"), root)
    else:
        cyl("base", 0.38, 0.18, (0, 0, 0.09), tier, root, verts=8)
        cyl("pole", 0.06, 0.95, (0, 0, 0.6), dark, root, verts=6)
        ball("crystal", 0.2, (0, 0, 1.2), mat("#5cd69a", 2.5), root, scale=(0.8, 0.8, 1.4), seg=4, rings=3)
        for i in range(3):
            a = i / 3 * math.tau
            box("rune", (0.06, 0.06, 0.2), (math.cos(a) * 0.22, math.sin(a) * 0.22, 0.98), mat("#f0c040"), root)
    return root


def do_export_chars():
    out = os.path.join(ROOT, "assets", "models")
    BEVEL["on"] = True
    specs = []
    for name, spec in UNITS.items():
        specs.append((name, humanoid, spec, "humanoid"))
    for name, spec in ENEMIES.items():
        specs.append((name, humanoid, spec, "humanoid"))
    for name, spec in BOSSES.items():
        specs.append((name, humanoid, spec, "humanoid"))
    specs.append(("loup", wolf, {}, "wolf"))
    specs.append(("alpha_loup", wolf, {"scale": 1.7, "fur": "#4a4658", "fur2": "#2e2a3a"}, "wolf"))
    specs.append(("villager", humanoid, dict(skin=SKIN, shirt="#c8402e", hat="straw", weapon=None, scale=0.9,
                                             shirt_accent=True, hair="#6b3e1f"), "humanoid"))
    for name, spec in list(UNDEAD.items()) + list(UNDEAD_BOSSES.items()):
        specs.append((name, humanoid, spec, "humanoid"))
    if ONLY:
        specs = [x for x in specs if x[0] in ONLY]
    for name, fn, spec, kind in specs:
        clear_all()
        r = fn(spec)
        set_color(r.accent, "#c8c8c8")
        set_color(r.glow, "#ffffff", 3.0)
        pose(r, "idle" if kind == "humanoid" else "idle", 0, kind)
        export_glb(os.path.join(out, "chars", name + ".glb"))
        META.setdefault("models", {})[name] = {"kind": kind, "scale": spec.get("scale", 1.0)}
    BEVEL["on"] = False
    if ONLY:
        return
    for kind in ("barricade", "tour", "soin"):
        clear_all()
        structure_model(kind)
        export_glb(os.path.join(out, "structures", kind + ".glb"))


def do_undead():
    """Only the undead: sprites (icons) and the glb models used in battle."""
    sc = reset_scene()
    freestyle(sc, 1.0)
    for name, spec in UNDEAD.items():
        render_character(name, humanoid, spec, "humanoid", 54, 54 / 28.0, 0.62, [("walk", 4), (spec["attack"], 3)], -20, "enemies")
    for name, spec in UNDEAD_BOSSES.items():
        render_character(name, humanoid, spec, "humanoid", 88, 88 / 28.0, 1.0, [("walk", 4), ("atk", 3)], -20, "enemies")
    ONLY.extend(list(UNDEAD.keys()) + list(UNDEAD_BOSSES.keys()))
    EXPORT["on"] = True
    do_export_chars()
    EXPORT["on"] = False


def render(path):
    sc = bpy.context.scene
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------------------------
# Characters
# ---------------------------------------------------------------------------------------------
class Rig:
    def __init__(self):
        self.p = {}
        self.accent = None
        self.glow = None
        self.root = None


def humanoid(spec):
    """Chibi humanoid built from boxes. Faces -Y (the camera). Weapon arm on +X."""
    r = Rig()
    s = spec.get("scale", 1.0)
    w = spec.get("width", 1.0)
    skin = mat(spec["skin"])
    shirt = mat(spec.get("shirt", "#8a5a32"))
    pants = mat(spec.get("pants", "#5a3820"))
    boots = mat(spec.get("boots", "#3a2414"))
    acc_m = bpy.data.materials.new("accent")
    try:
        acc_m.use_nodes = True
    except Exception:
        pass
    r.accent = acc_m
    glow_m = bpy.data.materials.new("glow")
    try:
        glow_m.use_nodes = True
    except Exception:
        pass
    r.glow = glow_m
    dark = mat("#1a1020")
    root = pivot("root", (0, 0, 0))
    root.scale = (s, s, s)
    r.root = root
    hips = pivot("hips", (0, 0, 0.45), root)
    r.p["hips"] = hips
    for side, x in (("l", -0.12 * w), ("r", 0.12 * w)):
        leg = pivot("leg_" + side, (x, 0, 0), hips)
        box("thigh", (0.2 * w, 0.22, 0.42), (0, 0, -0.2), pants, leg)
        box("boot", (0.24 * w, 0.3, 0.14), (0, -0.04, -0.39), boots, leg)
        box("cuff", (0.25 * w, 0.31, 0.04), (0, -0.04, -0.31), mat("#2a2028"), leg)
        r.p["leg_" + side] = leg
    torso = pivot("torso", (0, 0, 0), hips)
    r.p["torso"] = torso
    tw = 0.44 * w
    body_m = acc_m if spec.get("shirt_accent") else shirt
    box("chest", (tw, 0.28, 0.5), (0, 0, 0.25), body_m, torso)
    if spec.get("skeleton"):
        # Ribs: dark gaps across the bony chest, plus a spine.
        gap = mat("#2a2028")
        for i in range(3):
            box("rib_gap", (tw * 0.8, 0.02, 0.035), (0, -0.145, 0.16 + i * 0.1), gap, torso)
        box("sternum", (0.05, 0.025, 0.32), (0, -0.15, 0.27), mat(spec["skin"]), torso)
    if spec.get("collar"):
        box("collar", (tw + 0.16, 0.06, 0.34), (0, 0.13, 0.62), acc_m, torso, rot=(math.radians(-14), 0, 0))
        for x in (-1, 1):
            box("collar_side", (0.06, 0.2, 0.3), (x * (tw / 2 + 0.06), 0.04, 0.6), acc_m, torso)
    if spec.get("belly"):
        ball("belly", 0.3 * w, (0, -0.06, 0.18), body_m, torso, scale=(1.0, 0.9, 0.85))
    if spec.get("tabard"):
        box("tabard", (tw * 0.6, 0.02, 0.46), (0, -0.15, 0.2), acc_m, torso)
        box("emblem", (0.08, 0.02, 0.08), (0, -0.165, 0.3), mat("#f0c040"), torso)
    if spec.get("belt", True):
        box("belt", (tw + 0.02, 0.3, 0.07), (0, 0, 0.04), mat(spec.get("belt_col", "#4a2c14")), torso)
        box("buckle", (0.08, 0.03, 0.07), (0, -0.155, 0.04), mat("#f0c040", rough=0.4), torso)
    if spec.get("quiver"):
        q = cyl("quiver", 0.08, 0.5, (0.12, 0.2, 0.3), mat("#7a4e26"), torso, rot=(math.radians(15), math.radians(-20), 0), verts=8)
        for i in range(3):
            box("fletch", (0.04, 0.02, 0.1), (0.1 + i * 0.03, 0.22, 0.6), mat("#f4f0e6"), torso)
    if spec.get("orbs"):
        for x in (-1, 1):
            ball("orbit", 0.09, (x * (tw / 2 + 0.3), -0.05, 0.75), r.glow if False else acc_m, torso, seg=8, rings=6)
    if spec.get("mantle"):
        box("mantle", (tw + 0.14, 0.34, 0.12), (0, 0.01, 0.46), acc_m, torso)
    if spec.get("cape"):
        box("cape", (tw * 1.05, 0.04, 0.78), (0, 0.17, 0.05), acc_m, torso, rot=(math.radians(6), 0, 0))
    if spec.get("robe"):
        cone("robe", 0.34 * w, 0.62, (0, 0, -0.08), acc_m, torso, verts=8, r2=0.2 * w)
    if spec.get("armor"):
        box("plate", (tw + 0.04, 0.3, 0.26), (0, -0.01, 0.36), mat(spec["armor"]), torso)
        box("rune", (tw * 0.7, 0.02, 0.025), (0, -0.165, 0.3), glow_m, torso)
        box("rune2", (0.03, 0.02, 0.16), (0, -0.165, 0.4), glow_m, torso)
        for x in (-1, 1):
            ball("pauldron", 0.16, (x * (tw / 2 + 0.05), 0, 0.5), mat(spec["armor"]), torso, scale=(1.1, 1.0, 0.8))
            box("pauldron_trim", (0.2, 0.2, 0.025), (x * (tw / 2 + 0.05), 0, 0.42), glow_m, torso)
    # Head.
    head = pivot("head", (0, 0, 0.5), torso)
    r.p["head"] = head
    hs = spec.get("head_size", 1.0) * 1.18
    if spec.get("round_head"):
        ball("head", 0.24 * hs, (0, 0, 0.2), skin, head, scale=(1.1, 1.0, 0.95))
        eye_y = -0.22 * hs
    else:
        box("head", (0.42 * hs, 0.38 * hs, 0.4 * hs), (0, 0, 0.2), skin, head)
        eye_y = -0.19 * hs
    eye_m = glow_m if spec.get("glow_eyes") else dark
    for x in (-0.09, 0.09):
        box("eye", (0.06, 0.02, 0.07), (x * hs, eye_y - 0.005, 0.22), eye_m, head)
        if not spec.get("glow_eyes"):
            box("eyeshine", (0.02, 0.01, 0.02), (x * hs + 0.015, eye_y - 0.017, 0.24), mat("#ffffff"), head)
    brow = mat(spec.get("hair", "#4a2c14"))
    if spec.get("hat") not in ("plume", "helmet", "horns"):
        for x in (-0.09, 0.09):
            box("brow", (0.09, 0.02, 0.025), (x * hs, eye_y - 0.008, 0.29), brow, head,
                rot=(0, math.radians(-12 if x < 0 else 12) * (-1 if spec.get("angry") else 1), 0))
        nose_m = mat(spec.get("nose", "#d8a078"))
        if spec.get("round_head"):
            cone("nose", 0.05, 0.14, (0, eye_y - 0.06, 0.15), skin, head, rot=(math.radians(-90), 0, 0), verts=6)
        else:
            box("nose", (0.06, 0.05, 0.07), (0, eye_y - 0.02, 0.15), nose_m, head)
        box("mouth", (0.12 if spec.get("grin") else 0.09, 0.02, 0.025), (0, eye_y - 0.006, 0.08),
            mat("#f4f0e6") if spec.get("grin") else mat("#7a2a2a"), head)
    if spec.get("hair"):
        hair = mat(spec["hair"])
        box("hairtop", (0.45, 0.4, 0.1), (0, 0.01, 0.41), hair, head)
        box("hairback", (0.45, 0.1, 0.34), (0, 0.17, 0.24), hair, head)
        box("fringe", (0.36, 0.05, 0.06), (0, eye_y + 0.02, 0.35), hair, head)
    if spec.get("ears"):
        for x in (-1, 1):
            cone("ear", 0.07, 0.3, (x * 0.27 * hs, 0, 0.24), skin, head, rot=(0, math.radians(90 * x), 0), verts=6)
    if spec.get("fangs"):
        for x in (-0.04, 0.04):
            cone("fang", 0.025, 0.07, (x, eye_y - 0.012, 0.055), mat("#f4f0e6"), head, rot=(math.radians(180), 0, 0), verts=4)
    if spec.get("skeleton"):
        box("jaw", (0.3 * hs, 0.06, 0.06), (0, eye_y + 0.01, 0.04), mat(spec["skin"]), head)
        for i in range(4):
            box("tooth", (0.03, 0.02, 0.04), ((i - 1.5) * 0.06, eye_y - 0.012, 0.08), mat("#f4f0e6"), head)
    if spec.get("tusks"):
        for x in (-0.07, 0.07):
            cone("tusk", 0.03, 0.1, (x, eye_y - 0.01, 0.07), mat("#f4f0e6"), head, verts=5)
    if spec.get("beard"):
        L = 0.42 if spec.get("beard_long") else 0.22
        box("beard", (0.34, 0.06, L), (0, eye_y - 0.02, 0.15 - L / 2), mat(spec.get("beard_col", "#f4f0e6")), head)
        box("moustache", (0.3, 0.04, 0.05), (0, eye_y - 0.04, 0.11), mat(spec.get("beard_col", "#f4f0e6")), head)
    hw = spec.get("hat")
    if hw == "straw":
        cyl("brim", 0.36, 0.04, (0, 0, 0.42), mat("#d8b878"), head, verts=12)
        cone("crown", 0.2, 0.18, (0, 0, 0.52), mat("#c8a060"), head, verts=10, r2=0.12)
    elif hw == "plume":
        box("helm", (0.46, 0.42, 0.44), (0, 0, 0.21), mat("#c8d0d8"), head)
        box("visor", (0.36, 0.02, 0.06), (0, -0.215, 0.22), dark, head)
        for i in range(3):
            box("plume", (0.07, 0.1, 0.1), (0, 0.04 * i - 0.04, 0.48 + 0.06 * i), acc_m, head)
    elif hw == "hood":
        box("hood", (0.48, 0.44, 0.46), (0, 0.05, 0.23), acc_m, head)
        cone("hoodtip", 0.12, 0.2, (0, 0.12, 0.5), acc_m, head, rot=(math.radians(-30), 0, 0), verts=6)
    elif hw == "wizard":
        cyl("brim", 0.38, 0.04, (0, 0, 0.41), acc_m, head, verts=12)
        cone("cone", 0.22, 0.55, (0, 0.02, 0.68), acc_m, head, rot=(math.radians(-12), 0, 0), verts=10)
        box("band", (0.42, 0.42, 0.05), (0, 0, 0.45), mat("#f0c040"), head)
    elif hw == "crown":
        cyl("crown", 0.2, 0.12, (0, 0, 0.44), mat("#f0c040", 0.15), head, verts=10)
        for i in range(5):
            a = i / 5.0 * math.tau
            cone("spike", 0.04, 0.12, (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.56), mat("#f0c040", 0.15), head, verts=4)
        box("gem", (0.06, 0.03, 0.06), (0, -0.2, 0.45), glow_m, head)
    elif hw == "horns":
        box("helm", (0.46, 0.42, 0.22), (0, 0, 0.36), mat("#6e7686"), head)
        for x in (-1, 1):
            cone("horn", 0.06, 0.34, (x * 0.3, 0, 0.5), mat("#f4f0e6"), head, rot=(0, math.radians(-50 * x), 0), verts=6)
    elif hw == "helmet":
        box("helm", (0.46, 0.42, 0.24), (0, 0, 0.35), mat("#6e7686"), head)
        box("nose", (0.05, 0.03, 0.14), (0, -0.22, 0.22), mat("#6e7686"), head)
    elif hw == "bandana":
        box("band", (0.44, 0.4, 0.1), (0, 0, 0.34), acc_m, head)
    elif hw == "feathers":
        for i, c in enumerate(["#e8802a", "#f0c040", "#e05050"]):
            box("feather", (0.05, 0.03, 0.26), ((i - 1) * 0.08, 0.05, 0.5), mat(c), head, rot=(0, math.radians((i - 1) * 20), 0))
        box("mask", (0.3, 0.03, 0.14), (0, eye_y - 0.02, 0.24), mat("#f4f0e6"), head)
    # Arms.
    for side, x in (("l", -(tw / 2 + 0.07)), ("r", tw / 2 + 0.07)):
        arm = pivot("arm_" + side, (x, 0, 0.46), torso)
        sleeve = acc_m if spec.get("sleeve_accent") else body_m
        box("arm", (0.16, 0.17, 0.36), (0, 0, -0.16), sleeve, arm)
        box("hand", (0.17, 0.17, 0.15), (0, 0, -0.38), mat(spec["gloves"]) if spec.get("gloves") else skin, arm)
        r.p["arm_" + side] = arm
    hand_r = pivot("hand_r", (0, 0, -0.38), r.p["arm_r"])
    hand_r.scale = (1.25, 1.25, 1.25)
    hand_l = pivot("hand_l", (0, 0, -0.38), r.p["arm_l"])
    weapon(spec.get("weapon"), hand_r, r, spec)
    off = spec.get("offhand")
    if off == "shield":
        box("shield", (0.32, 0.05, 0.4), (-0.04, -0.12, 0.05), mat("#3f5a9a"), hand_l)
        box("rim", (0.34, 0.04, 0.06), (-0.04, -0.13, 0.25), mat("#c8d0d8"), hand_l)
        box("boss", (0.1, 0.03, 0.1), (-0.04, -0.15, 0.05), acc_m, hand_l)
    elif off == "bigshield":
        box("shield", (0.5, 0.06, 0.72), (0.02, -0.16, 0.15), mat("#6e7686"), hand_l)
        box("emb", (0.2, 0.03, 0.2), (0.02, -0.2, 0.2), acc_m, hand_l)
    return r


def weapon(kind, hand, r, spec):
    wood = mat("#7a4e26")
    steel = mat("#d4dae0", rough=0.4)
    gold = mat("#f0c040", rough=0.5)
    if kind == "fork":
        cyl("shaft", 0.03, 1.0, (0, 0, 0.25), wood, hand, verts=6)
        for x in (-0.07, 0, 0.07):
            box("tine", (0.025, 0.025, 0.18), (x, 0, 0.82), steel, hand)
        box("bar", (0.18, 0.03, 0.03), (0, 0, 0.73), steel, hand)
    elif kind in ("sword", "greatsword"):
        L = 0.55 if kind == "sword" else 0.85
        box("blade", (0.07, 0.025, L), (0, 0, 0.1 + L / 2), steel, hand)
        box("guard", (0.22, 0.05, 0.05), (0, 0, 0.1), gold, hand)
        box("grip", (0.05, 0.05, 0.14), (0, 0, 0.0), wood, hand)
    elif kind == "dagger":
        box("blade", (0.05, 0.02, 0.26), (0, -0.02, 0.18), steel, hand)
        box("guard", (0.12, 0.04, 0.03), (0, -0.02, 0.05), wood, hand)
    elif kind == "bow":
        for i in range(7):
            a = (i - 3) / 3.0 * 1.05
            box("limb", (0.05, 0.06, 0.2), (0.05 + math.cos(a) * 0.16, -0.16, math.sin(a) * 0.5 + 0.05), mat("#8a5a32"), hand,
                rot=(0, -a, 0))
        box("grip", (0.07, 0.07, 0.12), (0.2, -0.16, 0.05), mat("#4a2c14"), hand)
        box("string", (0.012, 0.012, 1.0), (0.03, -0.16, 0.05), mat("#f4f0e6"), hand)
    elif kind in ("staff", "skullstaff"):
        cyl("staff", 0.035, 1.15, (0, 0, 0.3), wood, hand, verts=6)
        if kind == "staff":
            ball("orb", 0.13, (0, 0, 0.97), r.glow, hand, seg=10, rings=8)
            for i in range(3):
                a = i / 3 * math.tau
                box("prong", (0.03, 0.03, 0.16), (math.cos(a) * 0.1, math.sin(a) * 0.1, 0.88), mat("#f0c040"), hand)
        else:
            box("skull", (0.16, 0.14, 0.16), (0, 0, 0.95), mat("#f4f0e6"), hand)
            box("eyes", (0.1, 0.02, 0.03), (0, -0.075, 0.96), r.glow, hand)
    elif kind == "orbstaff":
        cyl("staff", 0.04, 1.3, (0, 0, 0.35), mat("#3a2a4a"), hand, verts=6)
        ball("orb", 0.18, (0, 0, 1.12), r.glow, hand, seg=12, rings=8)
        cyl("ring", 0.24, 0.03, (0, 0, 1.12), mat("#f0c040", rough=0.4), hand, rot=(math.radians(70), 0, 0), verts=16)
        for i in range(4):
            a = i / 4 * math.tau
            box("claw", (0.04, 0.04, 0.2), (math.cos(a) * 0.14, math.sin(a) * 0.14, 1.0), mat("#c8a040"), hand)
    elif kind == "axe":
        cyl("handle", 0.035, 0.9, (0, 0, 0.25), wood, hand, verts=6)
        box("head", (0.28, 0.05, 0.22), (0.12, 0, 0.62), steel, hand)
    elif kind == "bigaxe":
        cyl("handle", 0.045, 1.3, (0, 0, 0.35), wood, hand, verts=6)
        box("head", (0.46, 0.06, 0.36), (0.18, 0, 0.88), steel, hand)
    elif kind in ("club", "ironclub"):
        m = mat("#6e7686", rough=0.5) if kind == "ironclub" else mat("#8a5a32")
        cone("club", 0.16, 0.85, (0, 0, 0.4), m, hand, verts=8, r2=0.06)
        if kind == "ironclub":
            for i in range(4):
                a = i / 4 * math.tau
                cone("spike", 0.04, 0.12, (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.62), steel, hand,
                     rot=(math.sin(a) * 1.57, -math.cos(a) * 1.57, 0), verts=4)
    elif kind == "bomb":
        ball("bomb", 0.3, (-0.18, -0.28, 0.2), mat("#2a2a32", rough=0.3), hand, seg=12, rings=8)
        box("band", (0.62, 0.05, 0.06), (-0.18, -0.28, 0.2), mat("#8a5a32"), hand)
        box("fuse", (0.04, 0.04, 0.14), (-0.18, -0.28, 0.56), wood, hand)
        ball("spark", 0.08, (-0.18, -0.28, 0.66), mat("#ffd050", 4.0), hand)
    elif kind == "scepter":
        cyl("rod", 0.035, 0.8, (0, 0, 0.25), gold, hand, verts=6)
        ball("gem", 0.1, (0, 0, 0.7), r.glow, hand)


def wolf(spec):
    r = Rig()
    s = spec.get("scale", 1.0)
    fur = mat(spec.get("fur", "#8a8f99"))
    dark_fur = mat(spec.get("fur2", "#5a5f69"))
    acc_m = bpy.data.materials.new("accent")
    try:
        acc_m.use_nodes = True
    except Exception:
        pass
    glow_m = bpy.data.materials.new("glow")
    try:
        glow_m.use_nodes = True
    except Exception:
        pass
    r.accent, r.glow = acc_m, glow_m
    root = pivot("root", (0, 0, 0))
    root.scale = (s, s, s)
    r.root = root
    hips = pivot("hips", (0, 0, 0.42), root)
    r.p["hips"] = hips
    torso = pivot("torso", (0, 0, 0), hips)
    r.p["torso"] = torso
    box("body", (0.38, 0.78, 0.34), (0, 0.05, 0.05), fur, torso)
    box("mane", (0.42, 0.3, 0.4), (0, -0.25, 0.1), dark_fur, torso)
    box("collar", (0.44, 0.1, 0.12), (0, -0.38, 0.1), acc_m, torso)
    head = pivot("head", (0, -0.42, 0.15), torso)
    r.p["head"] = head
    box("head", (0.32, 0.3, 0.28), (0, -0.1, 0.06), fur, head)
    box("snout", (0.18, 0.2, 0.14), (0, -0.32, 0.0), mat("#c8c4bc"), head)
    box("nose", (0.08, 0.04, 0.05), (0, -0.43, 0.04), mat("#1a1020"), head)
    for x in (-0.08, 0.08):
        box("eye", (0.06, 0.02, 0.05), (x, -0.255, 0.11), glow_m, head)
        cone("ear", 0.07, 0.16, (x * 1.3, -0.04, 0.26), dark_fur, head, verts=4)
    tail = pivot("tail", (0, 0.44, 0.12), torso)
    r.p["tail"] = tail
    box("tail", (0.1, 0.4, 0.1), (0, 0.16, 0.1), dark_fur, tail, rot=(math.radians(35), 0, 0))
    for name, (x, y) in {"leg_fl": (-0.13, -0.25), "leg_fr": (0.13, -0.25), "leg_bl": (-0.13, 0.3), "leg_br": (0.13, 0.3)}.items():
        leg = pivot(name, (x, y, -0.08), hips)
        box("leg", (0.11, 0.12, 0.36), (0, 0, -0.17), fur, leg)
        box("paw", (0.12, 0.15, 0.06), (0, -0.02, -0.33), dark_fur, leg)
        r.p[name] = leg
    return r


def pose(r, anim, f, kind):
    """Sets limb rotations for an animation frame. anim: idle / walk / atk."""
    P = r.p
    for k, o in P.items():
        o.rotation_euler = (0, 0, 0)
    P["hips"].location.z = 0.45 if kind == "humanoid" else 0.42
    if kind == "wolf":
        if anim == "walk":
            a = math.sin(f / 4.0 * math.tau) * 0.6
            P["leg_fl"].rotation_euler.x = a
            P["leg_br"].rotation_euler.x = a
            P["leg_fr"].rotation_euler.x = -a
            P["leg_bl"].rotation_euler.x = -a
            P["hips"].location.z = 0.42 + abs(math.cos(f / 4.0 * math.tau)) * 0.04
            P["tail"].rotation_euler.x = a * 0.4
        elif anim == "atk":
            P["head"].rotation_euler.x = [-0.3, 0.5][f]
            P["torso"].rotation_euler.x = [0.1, -0.2][f]
            P["leg_fl"].rotation_euler.x = [0.3, -0.5][f]
            P["leg_fr"].rotation_euler.x = [0.3, -0.5][f]
        else:
            P["hips"].location.z = 0.42 - 0.02 * f
        return
    if anim == "idle":
        P["hips"].location.z = 0.45 - 0.025 * f
        P["arm_l"].rotation_euler.x = -0.08 * f
        P["arm_r"].rotation_euler.x = 0.08 * f
        P["head"].rotation_euler.x = 0.05 * f
    elif anim == "walk":
        a = math.sin(f / 4.0 * math.tau) * 0.55
        P["leg_l"].rotation_euler.x = a
        P["leg_r"].rotation_euler.x = -a
        P["arm_l"].rotation_euler.x = -a * 0.8
        P["arm_r"].rotation_euler.x = a * 0.5
        P["hips"].location.z = 0.45 + abs(math.cos(f / 4.0 * math.tau)) * 0.04
        P["torso"].rotation_euler.y = a * 0.08
    elif anim == "atk":
        # 0 wind-up, 1 strike, 2 follow-through
        P["arm_r"].rotation_euler.x = [2.4, -1.1, -0.5][f]
        P["torso"].rotation_euler.x = [0.12, -0.22, -0.1][f]
        P["torso"].rotation_euler.z = [0.25, -0.2, -0.1][f]
        P["arm_l"].rotation_euler.x = [-0.3, 0.4, 0.2][f]
        P["leg_l"].rotation_euler.x = [0.0, -0.35, -0.2][f]
        P["leg_r"].rotation_euler.x = [0.0, 0.25, 0.1][f]
    elif anim == "shoot":
        # bows and staffs: raise both arms forward, then release
        P["arm_r"].rotation_euler.x = [-1.4, -1.5, -0.9][f]
        P["arm_l"].rotation_euler.x = [-1.4, -1.2, -0.6][f]
        P["torso"].rotation_euler.x = [0.05, -0.1, 0.0][f]


SKIN = "#f2c79a"
GOB = "#7ac24a"
ORC = "#5a8a3a"
OGRE = "#c89a70"

UNITS = {
    "paysan": dict(skin=SKIN, shirt="#6e5236", pants="#3e2c1e", hat="straw", weapon="fork", sleeve_accent=False,
                   tabard=True, attack="atk", hair="#8a5a2a", grin=True),
    "chevalier": dict(skin=SKIN, shirt="#3a3e48", pants="#2a2e36", boots="#1e2026", hat="plume", weapon="sword",
                      offhand="shield", tabard=True, armor="#5e6674", attack="atk", gloves="#5c626e"),
    "archer": dict(skin=SKIN, shirt="#3e3424", pants="#2a2218", hat="hood", weapon="bow", shirt_accent=True,
                   attack="shoot", quiver=True, gloves="#6b4a2a", hair="#c89040"),
    "mage": dict(skin=SKIN, shirt="#2e1a50", pants="#1a1028", hat="wizard", weapon="staff", robe=True,
                 sleeve_accent=True, beard=True, attack="shoot", hair="#d8d0c8"),
    "heros": dict(skin=SKIN, shirt="#3a2e20", pants="#2a2018", boots="#1e1610", hat="crown", weapon="greatsword",
                  cape=True, armor="#b08a3a", attack="atk", scale=1.08, hair="#e8c060", gloves="#7a5a20", mantle=True),
    "sorcier": dict(skin="#e8c0a0", shirt="#2a2440", pants="#1a1428", boots="#1a1020", hat="wizard", weapon="orbstaff",
                    robe=True, cape=True, sleeve_accent=True, beard=True, beard_long=True, beard_col="#c8c8d0",
                    attack="shoot", orbs=True, mantle=True, scale=1.06, hair="#c8c8d0"),
}
ENEMIES = {
    "gobelin": dict(skin="#5e9a3a", shirt="#3a2a1c", pants="#4a3420", round_head=True, ears=True, weapon="dagger",
                    tabard=True, scale=0.82, attack="atk", glow_eyes=True, grin=True, angry=True),
    "orc": dict(skin="#4a6a30", shirt="#3a1a18", pants="#2a1e14", tusks=True, weapon="axe", armor="#3e4450",
                tabard=True, scale=1.12, width=1.15, attack="atk", glow_eyes=True, hat="bandana", angry=True,
                nose="#4a7a2a", gloves="#3a2a1a"),
    "ogre": dict(skin="#8a7060", shirt="#3e3024", pants="#4a3820", belly=True, width=1.35, weapon="club", scale=1.4,
                 attack="atk", glow_eyes=True, belt_col="#3a2414", tabard=True),
    "chaman": dict(skin=GOB, shirt="#4a2a80", round_head=True, ears=True, weapon="skullstaff", robe=True,
                   hat="feathers", scale=0.85, attack="shoot", glow_eyes=True),
    "bombardier": dict(skin=GOB, shirt="#6b4a2a", round_head=True, ears=True, weapon="bomb", scale=0.82,
                       attack="atk", glow_eyes=True, tabard=True),
    "archer_gob": dict(skin=GOB, shirt="#4a3a24", round_head=True, ears=True, weapon="bow", hat="hood",
                       scale=0.82, attack="shoot", glow_eyes=True),
    "bouclier": dict(skin="#4a6a30", shirt="#3a1a18", tusks=True, weapon="axe", offhand="bigshield", armor="#3e4450",
                     scale=1.1, width=1.1, attack="atk", glow_eyes=True, hat="helmet"),
}
UNDEAD = {
    "squelette": dict(skin="#e6dfcc", shirt="#e6dfcc", pants="#4a4048", boots="#3a3038", skeleton=True, weapon="sword",
                      glow_eyes=True, scale=0.95, attack="atk", belt_col="#5a4a3a", angry=True, nose="#c8c0a8"),
    "squelette_bouclier": dict(skin="#e6dfcc", shirt="#e6dfcc", pants="#4a4048", boots="#3a3038", skeleton=True,
                               weapon="sword", offhand="shield", hat="helmet", glow_eyes=True, scale=1.0, attack="atk",
                               belt_col="#5a4a3a"),
    "vampire": dict(skin="#e0d4dc", shirt="#2a1020", pants="#1a1018", boots="#120a10", cape=True, collar=True, fangs=True,
                    glow_eyes=True, hair="#1a1418", weapon="dagger", scale=1.05, attack="atk", angry=True, gloves="#2a1020",
                    nose="#d0b8c4"),
    "necromancien": dict(skin="#a8b098", shirt="#1e1a24", pants="#16121a", robe=True, hat="hood", weapon="skullstaff",
                         glow_eyes=True, sleeve_accent=True, attack="shoot", scale=1.0, angry=True, nose="#98a088"),
}
UNDEAD_BOSSES = {
    "liche": dict(skin="#e6dfcc", shirt="#2a2040", pants="#1a1428", skeleton=True, robe=True, cape=True, hat="crown",
                  weapon="orbstaff", glow_eyes=True, scale=1.6, attack="atk", mantle=True, nose="#c8c0a8"),
}
BOSSES = {
    "roi_gobelin": dict(skin=GOB, shirt="#c8402e", round_head=True, ears=True, weapon="scepter", hat="crown",
                        cape=True, scale=1.45, attack="atk", glow_eyes=True, belly=True, head_size=1.1),
    "chef_orc": dict(skin="#3e5a28", shirt="#2a1a18", tusks=True, weapon="bigaxe", hat="horns", armor="#2e3440",
                     cape=True, scale=1.55, width=1.2, attack="atk", glow_eyes=True),
    "titan": dict(skin="#7a6a5e", shirt="#2e3440", belly=True, width=1.4, weapon="ironclub", hat="helmet",
                  armor="#3e4450", scale=1.85, attack="atk", glow_eyes=True, tabard=True),
}


def clear_objects():
    for o in list(bpy.data.objects):
        if o.type != "CAMERA" and o.type != "LIGHT":
            bpy.data.objects.remove(o, do_unlink=True)


def render_character(name, rig_fn, spec, kind, size, ortho, target_z, anims, yaw, folder):
    sc = bpy.context.scene
    BEVEL["on"] = True
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    MATS.clear()
    sun(0.85, 0.2, -0.55, 4.6)
    sc.render.film_transparent = True
    camera(62, ortho, (0, 0, target_z), (size, size))
    r = rig_fn(spec)
    r.root.rotation_euler.z = math.radians(yaw)
    # Feet offset in sprite pixels below the image centre (for placement in Godot).
    ppu = size / ortho
    feet_px = target_z * math.sin(math.radians(62)) * ppu
    META.setdefault("chars", {})[name] = {"size": size, "feet": round(feet_px, 1), "anims": {a: n for a, n in anims}}
    for el, col in ELEMENT_COLORS.items():
        set_color(r.accent, col)
        set_color(r.glow, ELEMENT_GLOW[el], 3.0)
        for anim, n in anims:
            for f in range(n):
                pose(r, anim, f, kind)
                render(os.path.join(OUT, folder, "%s_%s_%s%d.png" % (name, el, anim, f)))


def do_chars():
    sc = reset_scene()
    freestyle(sc, 1.0)
    for name, spec in UNITS.items():
        atk = spec["attack"]
        render_character(name, humanoid, spec, "humanoid", 54, 54 / 28.0, 0.62, [("idle", 2), (atk, 3)], 18, "units")
    for name, spec in ENEMIES.items():
        size = 68 if name == "ogre" else 54
        ortho = size / 28.0
        tz = 0.85 if name == "ogre" else 0.62
        render_character(name, humanoid, spec, "humanoid", size, ortho, tz, [("walk", 4), (spec["attack"], 3)], -20, "enemies")
    render_character("loup", wolf, {}, "wolf", 54, 54 / 28.0, 0.5, [("walk", 4), ("atk", 2)], -35, "enemies")
    render_character("alpha_loup", wolf, {"scale": 1.7, "fur": "#4a4658", "fur2": "#2e2a3a"}, "wolf", 88, 88 / 28.0, 0.85,
                     [("walk", 4), ("atk", 2)], -35, "enemies")
    for name, spec in BOSSES.items():
        size = 104 if name == "titan" else 88
        ortho = size / 28.0
        tz = 1.25 if name == "titan" else 1.0
        render_character(name, humanoid, spec, "humanoid", size, ortho, tz, [("walk", 4), ("atk", 3)], -20, "enemies")
    # Villagers for the town (single element look, 4 shirts).
    for i, shirt in enumerate(["#c8402e", "#3f6ac8", "#4f9a3a", "#8a5a32"]):
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        MATS.clear()
        sun(0.85, 0.2, -0.55, 3.4)
        camera(45, 1.4, (0, 0, 0.55), (28, 28))
        r = humanoid(dict(skin=SKIN, shirt=shirt, hat=["straw", None, "bandana", None][i], weapon=None, scale=0.9))
        set_color(r.accent, shirt)
        set_color(r.glow, "#1a1020")
        r.root.rotation_euler.z = math.radians(90)
        for f in range(4):
            pose(r, "walk", f, "humanoid")
            render(os.path.join(OUT, "town", "villager_%d_%d.png" % (i, f)))
    META["villager"] = {"size": 28, "feet": round(0.55 * math.sin(math.radians(45)) * 20, 1)}


# ---------------------------------------------------------------------------------------------
# Environment pieces
# ---------------------------------------------------------------------------------------------
def tree(x, y, s=1.0, kind="round", parent=None):
    objs = []
    trunk = cyl("trunk", 0.12 * s, 0.7 * s, (x, y, 0.35 * s), mat("#5a3820"), parent, verts=6)
    objs.append(trunk)
    if kind == "pine":
        for i in range(3):
            objs.append(cone("pine", (0.75 - i * 0.18) * s, 0.8 * s, (x, y, (0.75 + i * 0.45) * s), mat(["#2e6e3c", "#3f8a4a", "#4c9a50"][i]), parent, verts=8))
    else:
        objs.append(ball("crown", 0.6 * s, (x, y, 1.05 * s), mat("#4c9a3c"), parent, scale=(1, 1, 0.9), seg=8, rings=6))
        objs.append(ball("crown2", 0.4 * s, (x - 0.25 * s, y - 0.2 * s, 1.35 * s), mat("#6cb850"), parent, seg=8, rings=6))
    return objs


def house(x, y, w=2.0, d=1.8, h=1.3, roof="#b84a36", stone=False, parent=None):
    objs = []
    wall = brick_mat("stonewall", "#b8b0a2", "#a8a092", "#6e6a64", 6.0) if stone else mat("#e6d8b8")
    objs.append(box("walls", (w, d, h), (x, y, h / 2), wall, parent))
    if not stone:
        beam = mat("#5a3820")
        for bx in (-w / 2, w / 2):
            objs.append(box("beam", (0.08, 0.08, h), (x + bx, y - d / 2 - 0.01, h / 2), beam, parent))
        objs.append(box("beam", (w, 0.08, 0.08), (x, y - d / 2 - 0.01, h * 0.55), beam, parent))
        objs.append(box("beam", (w, 0.08, 0.08), (x, y - d / 2 - 0.01, h), beam, parent))
    objs.append(prism_roof("roof", w + 0.3, d + 0.3, h * 0.75, (x, y, h), mat(roof), parent))
    objs.append(box("door", (0.38, 0.04, 0.62), (x, y - d / 2 - 0.02, 0.31), mat("#4a2c14"), parent))
    for wx in (-w * 0.3, w * 0.3):
        objs.append(box("win", (0.28, 0.04, 0.26), (x + wx, y - d / 2 - 0.02, h * 0.62), mat("#f4d070", 1.2), parent))
    objs.append(box("chimney", (0.25, 0.25, 0.7), (x + w * 0.28, y + d * 0.15, h + 0.5), mat("#8e8a84"), parent))
    return objs


def tower(x, y, r=1.0, h=2.6, roof="#4a5a8a", parent=None):
    objs = []
    stone = brick_mat("towerstone", "#7e7872", "#706a64", "#45403c", 3.0)
    objs.append(cyl("tower", r, h, (x, y, h / 2), stone, parent, verts=14))
    for i in range(10):
        a = i / 10 * math.tau
        objs.append(box("merlon", (0.25, 0.25, 0.3), (x + math.cos(a) * r * 0.92, y + math.sin(a) * r * 0.92, h + 0.15), stone, parent,
                        rot=(0, 0, a)))
    if roof:
        objs.append(cone("roof", r * 1.15, r * 1.6, (x, y, h + r * 0.8), mat(roof), parent, verts=14))
    objs.append(box("slit", (0.08, 0.04, 0.35), (x, y - r - 0.01, h * 0.6), mat("#1a1020"), parent))
    return objs


def wall_segment(x0, x1, y, h=1.6, t=0.8, parent=None, crenels=True):
    objs = []
    stone = brick_mat("wallstone", "#7a7570", "#6e6a64", "#45403c", 3.0)
    L = abs(x1 - x0)
    objs.append(box("wall", (L, t, h), ((x0 + x1) / 2, y, h / 2), stone, parent))
    if crenels:
        n = int(L / 0.7)
        for i in range(n):
            cx = min(x0, x1) + (i + 0.5) * L / n
            if i % 2 == 0:
                objs.append(box("crenel", (L / n * 0.9, t, 0.32), (cx, y, h + 0.16), stone, parent))
    return objs


def wall_segment_y(x, y0, y1, h=1.6, t=0.8, parent=None):
    objs = []
    stone = brick_mat("wallstone", "#a8a296", "#9a9488", "#5e5a52", 3.0)
    L = abs(y1 - y0)
    objs.append(box("wall", (t, L, h), (x, (y0 + y1) / 2, h / 2), stone, parent))
    n = int(L / 0.7)
    for i in range(n):
        if i % 2 == 0:
            cy = min(y0, y1) + (i + 0.5) * L / n
            objs.append(box("crenel", (t, L / n * 0.9, 0.32), (x, cy, h + 0.16), stone, parent))
    return objs


def ground(size_x, size_y, c1="#62a048", c2="#72b056"):
    return box("ground", (size_x, size_y, 0.1), (0, 0, -0.05), noise_mat("grass", c1, c2, 1.4))


def road(pts, m, z=0.012):
    return poly_plane("road", pts, z, m)


def tag(objs, key, groups):
    groups.setdefault(key, []).extend(objs if isinstance(objs, list) else [objs])


# ---------------------------------------------------------------------------------------------
# Town (render 640x286, ortho 32, tilt 45)
# ---------------------------------------------------------------------------------------------
def do_town():
    sc = reset_scene()
    freestyle(sc, 1.0)
    sun(0.8, 0.25, -0.6, 3.3)
    camera(45, 32.0, (0, 1.6, 0), (640, 286))
    g = {}
    ground(60, 40)
    dirt = noise_mat("cobble", "#b8a888", "#a8987a", 6.0)
    # Streets: gate -> plaza -> hotel, main street east-west, lanes to the forge and the mine.
    road([(-1.0, -9.0), (1.0, -9.0), (1.0, 4.0), (-1.0, 4.0)], dirt)
    road([(-12.0, 1.8), (12.5, 1.8), (12.5, 3.0), (-12.0, 3.0)], dirt)
    road([(-3.2, -3.4), (3.2, -3.4), (3.2, 0.2), (-3.2, 0.2)], dirt)
    road([(-9.0, -2.6), (-1.0, -2.6), (-1.0, -1.6), (-9.0, -1.6)], dirt)
    road([(-11.5, 3.0), (-10.5, 3.0), (-10.5, 4.6), (-11.5, 4.6)], dirt)
    # River on the east side, passing under the rampart.
    road([(12.8, 10.0), (14.2, 10.0), (14.2, -10.0), (12.8, -10.0)], mat("#3a7ac0", 0.15, rough=0.2), z=0.02)
    # Plaza: well and market stalls.
    well = [cyl("well", 0.55, 0.5, (0, -1.6, 0.25), brick_mat("wellstone", "#a8a296", "#8e887c", "#5e5a52", 5.0), verts=12),
            cyl("water", 0.42, 0.52, (0, -1.6, 0.26), mat("#2a4a7a"), verts=12),
            box("post", (0.08, 0.08, 0.9), (-0.45, -1.6, 0.7), mat("#5a3820")),
            box("post", (0.08, 0.08, 0.9), (0.45, -1.6, 0.7), mat("#5a3820")),
            prism_roof("wroof", 1.2, 0.8, 0.35, (0, -1.6, 1.15), mat("#8a3a2a"))]
    for sx, col in ((-2.4, "#c8402e"), (2.4, "#3f6ac8")):
        box("stall", (1.2, 0.7, 0.5), (sx, -1.0, 0.25), mat("#8a5a32"))
        box("awning", (1.4, 0.9, 0.06), (sx, -1.1, 1.05), mat(col), rot=(math.radians(-15), 0, 0))
        for i, c in enumerate(["#e05050", "#f0c040", "#6ad04a"]):
            ball("goods", 0.1, (sx - 0.35 + i * 0.35, -1.2, 0.56), mat(c), seg=6, rings=4)
        for px in (-0.6, 0.6):
            box("pole", (0.06, 0.06, 1.0), (sx + px, -1.45, 0.5), mat("#5a3820"))
    # Houses (background, not clickable).
    for (x, y, w, roof, stone) in [(-5.2, 6.4, 2.2, "#a8583a", False), (5.4, 6.6, 2.4, "#4a5a8a", False),
                                   (-4.6, 0.0, 2.0, "#7a4a8a", True), (4.6, -0.2, 2.2, "#5a7a3a", False),
                                   (-4.8, -5.4, 2.2, "#b84a36", False), (4.8, -5.4, 2.0, "#8a3a3a", True),
                                   (8.6, -1.4, 2.2, "#a8583a", False), (9.0, -5.6, 2.0, "#4a5a8a", False),
                                   (-13.0, -5.6, 1.8, "#5a7a3a", False), (-13.2, 0.4, 1.8, "#b84a36", True),
                                   (11.0, 6.6, 1.6, "#7a4a8a", False)]:
        house(x, y, w, 1.6, 1.2, roof, stone)
    for (x, y, s) in [(-2.8, 6.0, 0.9), (2.9, 5.8, 0.8), (-7.0, -0.2, 0.8), (7.0, 0.6, 0.9), (-2.6, -6.8, 0.7),
                      (2.6, -6.8, 0.7), (11.2, -3.2, 0.9), (-14.0, 3.5, 0.8), (7.2, 4.6, 0.7)]:
        tree(x, y, s)
    for i in range(14):
        rnd = random.Random(i)
        ball("bush", 0.25, (rnd.uniform(-13, 12), rnd.uniform(-7.5, 8), 0.15), mat("#4c9a3c"), scale=(1.3, 1, 0.8), seg=6, rings=4)
    # Ramparts all around; the gate sits in the south wall.
    wall_segment(-15.5, -2.4, -8.6)
    wall_segment(2.4, 15.5, -8.6)
    wall_segment(-15.5, 15.5, 9.6)
    wall_segment_y(-15.2, -8.6, 9.6)
    wall_segment_y(15.2, -8.6, 9.6)
    for (x, y) in [(-15.2, -8.6), (15.2, -8.6), (-15.2, 9.6), (15.2, 9.6), (-8.0, -8.6), (8.0, -8.6)]:
        tower(x, y, 0.9, 2.4, "#4a5a8a" if abs(x) > 10 else "#8a3a3a")
    # --- Clickable buildings -------------------------------------------------------------------
    # MINE: rocky hill in the north-west corner with a timbered entrance and an ore cart.
    rk = noise_mat("rock", "#8e8478", "#7a7064", 2.5)
    mine = [rock("hill", 2.6, (-11.0, 7.0, 0.3), rk, scale=(1.4, 0.9, 0.7), seed=3),
            rock("hill2", 1.8, (-13.4, 7.8, 0.2), rk, scale=(1.1, 0.9, 0.8), seed=5),
            rock("hill3", 1.5, (-8.4, 7.6, 0.2), rk, scale=(1.0, 0.9, 0.8), seed=8)]
    wood = mat("#7a4e26")
    mine += [box("tunnel", (1.6, 0.6, 1.5), (-11.0, 4.7, 0.75), mat("#1a1214")),
             box("post", (0.2, 0.2, 1.8), (-11.95, 4.4, 0.9), wood), box("post", (0.2, 0.2, 1.8), (-10.05, 4.4, 0.9), wood),
             box("lintel", (2.3, 0.25, 0.25), (-11.0, 4.4, 1.85), wood),
             box("rail", (0.08, 1.8, 0.05), (-11.4, 3.6, 0.03), mat("#5a5a60")),
             box("rail", (0.08, 1.8, 0.05), (-10.6, 3.6, 0.03), mat("#5a5a60")),
             box("cart", (0.9, 0.7, 0.45), (-9.4, 3.8, 0.4), mat("#6e6a64")),
             ball("ore", 0.15, (-9.6, 3.8, 0.7), mat("#7fe0f0", 0.6), seg=6, rings=4),
             ball("ore", 0.15, (-9.2, 3.7, 0.7), mat("#9a968e"), seg=6, rings=4),
             box("lantern", (0.14, 0.14, 0.2), (-12.2, 4.3, 1.5), mat("#f4d070", 3.0))]
    for x in (-9.75, -9.05):
        mine.append(cyl("wheel", 0.15, 0.08, (x, 3.45, 0.15), mat("#2a2a2a"), rot=(0, math.radians(90), 0), verts=8))
    tag(mine, "mine", g)
    # HOTEL DE VILLE: big timbered hall with a clock tower, banners and steps.
    hall = [box("base", (5.0, 3.0, 1.5), (0, 6.2, 0.75), brick_mat("hallstone", "#b8b0a2", "#aaa294", "#6e6a64", 5.0)),
            box("upper", (5.4, 3.3, 1.3), (0, 6.2, 2.15), mat("#e6d8b8")),
            prism_roof("roof", 5.9, 3.8, 1.6, (0, 6.2, 2.8), mat("#b84a36"))]
    for bx in (-2.7, -1.35, 0, 1.35, 2.7):
        hall.append(box("beam", (0.1, 0.1, 1.3), (bx, 4.53, 2.15), mat("#5a3820")))
        hall.append(box("win", (0.4, 0.04, 0.4), (bx + 0.67 if bx < 2.7 else -9, 4.52, 2.2), mat("#f4d070", 1.2)))
    hall += [box("door", (1.0, 0.06, 1.1), (0, 4.68, 0.55), mat("#4a2c14")),
             box("steps", (1.6, 0.5, 0.2), (0, 4.4, 0.1), mat("#a8a296")),
             box("tower", (1.3, 1.3, 2.4), (0, 6.2, 4.2), mat("#e6d8b8")),
             cone("spire", 1.05, 1.8, (0, 6.2, 6.3), mat("#c05a40"), verts=4, rot=(0, 0, math.radians(45))),
             cyl("clock", 0.4, 0.06, (0, 5.53, 4.6), mat("#f4ecd8"), rot=(math.radians(90), 0, 0), verts=12),
             box("hand", (0.05, 0.02, 0.3), (0, 5.49, 4.7), mat("#1a1020")),
             box("pole", (0.05, 0.05, 1.0), (0, 6.2, 7.6), mat("#3a2414")),
             box("flag", (0.6, 0.03, 0.35), (0.32, 6.2, 7.9), mat("#f0c040"))]
    for bx in (-1.2, 1.2):
        hall.append(box("banner", (0.4, 0.04, 0.9), (bx, 4.66, 0.95), mat("#c8402e")))
    tag(hall, "hotel", g)
    # SCIERIE: wooden mill on the river with a water wheel and a log pile.
    planks = noise_mat("planks", "#a8763e", "#946634", 8.0)
    mill = [box("mill", (3.6, 2.6, 1.8), (10.0, 6.4, 0.9), planks),
            prism_roof("roof", 4.0, 3.0, 1.3, (10.0, 6.4, 1.8), mat("#7c5a34")),
            box("door", (1.2, 0.05, 1.2), (9.6, 5.08, 0.6), mat("#2e2014")),
            cyl("blade", 0.45, 0.04, (9.6, 5.05, 0.65), mat("#b8c0c8", rough=0.3), rot=(math.radians(90), 0, 0), verts=16),
            box("win", (0.4, 0.04, 0.4), (11.1, 5.08, 1.2), mat("#f4d070", 1.2))]
    mill.append(cyl("wheel", 1.15, 0.25, (12.15, 6.0, 1.15), wood, rot=(0, math.radians(90), 0), verts=14))
    for i in range(6):
        a = i / 6 * math.pi
        mill.append(box("spoke", (0.3, 0.1, 2.2), (12.3, 6.0, 1.15), mat("#9a6a3a"), rot=(a, 0, 0)))
    for i, (lx, ly, lz) in enumerate([(8.0, 4.8, 0.2), (8.45, 4.8, 0.2), (8.22, 4.8, 0.55)]):
        mill.append(cyl("log", 0.2, 1.4, (lx, ly, lz), mat("#8a5a32"), rot=(math.radians(90), 0, 0), verts=8))
    tag(mill, "scierie", g)
    # FORGE: stone smithy with a chimney, glowing furnace, anvil and awning.
    fstone = brick_mat("forgestone", "#9a9288", "#8a8278", "#5a544e", 5.0)
    forge = [box("forge", (3.4, 2.4, 1.6), (-9.0, -3.8, 0.8), fstone),
             prism_roof("roof", 3.8, 2.8, 1.1, (-9.0, -3.8, 1.6), mat("#4e4e60")),
             box("chimney", (0.6, 0.6, 2.4), (-8.0, -3.4, 2.0), fstone),
             box("furnace", (1.0, 0.06, 0.9), (-9.7, -5.03, 0.45), mat("#ff7a20", 3.5)),
             box("door", (0.6, 0.05, 1.0), (-8.4, -5.03, 0.5), mat("#4a2c14")),
             box("awning", (1.6, 1.0, 0.06), (-6.8, -4.6, 1.1), mat("#8a3a2a"), rot=(math.radians(-18), 0, 0)),
             box("anvil", (0.5, 0.25, 0.2), (-6.8, -4.8, 0.45), mat("#3a3a42", rough=0.4)),
             box("anvilbase", (0.25, 0.2, 0.35), (-6.8, -4.8, 0.17), mat("#3a3a42")),
             box("barrel", (0.4, 0.4, 0.55), (-10.9, -5.0, 0.27), mat("#7a4e26"))]
    tag(forge, "forge", g)
    # PORTE: gatehouse in the south rampart.
    gate = tower(-2.0, -8.6, 1.25, 3.0, "#3e4a74") + tower(2.0, -8.6, 1.25, 3.0, "#3e4a74")
    gate += [box("gatewall", (2.8, 1.0, 2.2), (0, -8.6, 1.1), brick_mat("wallstone", "#a8a296", "#9a9488", "#5e5a52", 3.0)),
             box("arch", (1.5, 1.1, 1.6), (0, -8.6, 0.8), mat("#1a1214")),
             box("portcullis", (1.5, 0.05, 1.6), (0, -9.17, 0.8), mat("#4a4a50", rough=0.4)),
             box("banner", (0.45, 0.05, 1.0), (-1.0, -9.15, 1.7), mat("#c8402e")),
             box("banner", (0.45, 0.05, 1.0), (1.0, -9.15, 1.7), mat("#c8402e"))]
    for i in range(4):
        gate.append(box("crenel", (0.3, 1.0, 0.3), (-1.05 + i * 0.7, -8.6, 2.35), mat("#a8a296")))
    tag(gate, "porte", g)

    if EXPORT["on"]:
        for key, objs in g.items():
            e = pivot("B_" + key, (0, 0, 0))
            for o in objs:
                if o.parent is None:
                    mw = o.matrix_world.copy()
                    o.parent = e
                    o.matrix_world = mw
        export_glb(os.path.join(ROOT, "assets", "models", "town.glb"))
        META["town3d"] = {
            "paths": [[[-11.5, 2.4], [12.0, 2.4]],
                      [[0, -8.0], [0, -3.0], [-1.15, -2.4], [-1.15, -0.5], [0, 0.3], [0, 3.6], [0, 0.3], [-1.15, -0.5], [-1.15, -2.4], [0, -3.0]],
                      [[-3.7, -3.2], [3.7, -3.2], [3.7, 0.35], [-3.7, 0.35]], [[-8.6, -2.3], [-1.3, -2.3]],
                      [[12.0, 2.4], [-11.5, 2.4]]],
            "smoke": [-8.0, -3.4, 3.3], "camera": {"tilt": 45, "ortho": 32.0, "target": [0, 1.6, 0]}}
        return
    sc.render.film_transparent = False
    render(os.path.join(OUT, "bg", "town.png"))
    # Each building alone (others held out) at the same framing: hover highlight + click mask.
    sc.render.film_transparent = True
    allobjs = [o for o in bpy.data.objects if o.type == "MESH"]
    for key, objs in g.items():
        keep = set(o.name for o in objs)
        for o in allobjs:
            o.is_holdout = o.name not in keep
        render(os.path.join(OUT, "town", key + ".png"))
    for o in allobjs:
        o.is_holdout = False
    # Screen-space data for Godot (full resolution = render x2).
    def to_screen(x, y, z=0.0):
        c45 = math.cos(math.radians(45))
        return [round(640 + x * 40, 1), round(286 - ((y - 1.6) * c45 + z * c45) * 40, 1)]
    META["town"] = {
        "paths": [[to_screen(-11.5, 2.4), to_screen(12.0, 2.4)],
                  [to_screen(0, -8.0), to_screen(0, 3.6)],
                  [to_screen(-3.0, -3.0), to_screen(3.0, -3.0), to_screen(3.0, -0.1), to_screen(-3.0, -0.1)],
                  [to_screen(-8.6, -2.1), to_screen(-1.2, -2.1)],
                  [to_screen(12.0, 2.4), to_screen(-11.5, 2.4)]],
        "smoke": to_screen(-8.0, -3.4, 3.3),
    }


# ---------------------------------------------------------------------------------------------
# Battlefield (render 640x328, ortho 32, tilt 40). Must match combat_screen.gd's grid:
# wall front at screen y 248, walkway rows 12..204, field rows 252..444, gate x 600..680.
# ---------------------------------------------------------------------------------------------
def do_combat():
    sc = reset_scene()
    freestyle(sc, 1.0)
    sun(0.75, 0.3, -0.55, 3.4)
    camera(40, 32.0, (0, 0, 0), (640, 328))
    ground(70, 50, "#5e9c46", "#6aa84f")
    dirt = noise_mat("dirt", "#c8a878", "#b49464", 4.0)
    road([(-1.6, 2.7), (1.6, 2.7), (2.6, 0.0), (3.0, -4.0), (4.6, -12.0), (-4.6, -12.0), (-3.0, -4.0), (-2.6, 0.0)], dirt)
    # Rampart: walkway top at z=1.63 from y=2.61 to 9.4, front face toward the camera.
    H = 1.63
    stone = brick_mat("cwall", "#6e6a66", "#625e5a", "#3e3a38", 2.2)
    box("rampart", (17.6, 6.9, H), (0, 6.05, H / 2), stone)
    box("walkway", (17.4, 6.7, 0.04), (0, 6.05, H + 0.02), noise_mat("slabs", "#b8b1a4", "#a8a194", 3.0))
    for i in range(18):
        box("slabline", (0.03, 6.7, 0.01), (-8.5 + i, 6.05, H + 0.045), mat("#948d80"))
    for i in range(12):
        x = -8.4 + i * 1.5
        if abs(x) > 1.4:
            box("merlon", (0.6, 0.35, 0.35), (x, 2.75, H + 0.17), stone)
    box("parapet", (17.6, 0.3, 0.45), (0, 9.3, H + 0.22), stone)
    for (x, y) in [(-6.5, 8.2), (-5.6, 8.4), (6.2, 8.0), (5.4, 4.0), (-6.8, 4.4), (7.2, 6.0)]:
        cyl("barrel", 0.32, 0.6, (x, y, H + 0.3), mat("#7a4e26"), verts=10)
        cyl("hoop", 0.34, 0.06, (x, y, H + 0.45), mat("#4a4a52"), verts=10)
    for (x, y) in [(-4.2, 7.0), (4.4, 7.4), (-7.4, 6.4)]:
        box("crate", (0.6, 0.6, 0.5), (x, y, H + 0.25), mat("#9a6a3a"))
    for x in (-8.0, -4.0, 4.0, 8.0):
        box("pole", (0.08, 0.08, 1.6), (x, 9.3, H + 1.2), mat("#3a2414"))
        box("flag", (0.7, 0.04, 0.45), (x + 0.38, 9.3, H + 1.8), mat("#c8402e"))
    for x in (-3.6, 3.6):
        box("rack", (1.2, 0.2, 0.08), (x, 8.9, H + 0.6), mat("#5a3820"))
        for i in range(3):
            box("spear", (0.04, 0.04, 1.0), (x - 0.4 + i * 0.4, 8.85, H + 0.5), mat("#c8d0d8"))
    # Gate.
    box("gate", (2.0, 0.1, 1.4), (0, 2.58, 0.7), mat("#6e4c28"))
    for z in (0.35, 1.05):
        box("band", (2.0, 0.12, 0.1), (0, 2.57, z), mat("#4a4a52", rough=0.4))
    box("arch", (2.4, 0.08, 0.25), (0, 2.56, 1.5), stone)
    # Towers at both ends.
    for x in (-9.6, 9.6):
        tower(x, 5.2, 1.5, 3.0, "#4a5a8a")
    # Braziers and banners on the wall face.
    for x in (-6.0, -3.2, 3.2, 6.0):
        box("bracket", (0.12, 0.2, 0.12), (x, 2.5, 1.2), mat("#3a3a42"))
        ball("fire", 0.13, (x, 2.45, 1.38), mat("#ff8a30", 4.0), seg=6, rings=4)
    for x in (-4.6, 4.6):
        box("banner", (0.7, 0.05, 1.1), (x, 2.55, 0.85), mat("#c8402e"))
        box("emblem", (0.25, 0.03, 0.25), (x, 2.52, 0.95), mat("#f0c040"))
    # Forest, rocks, bushes, fences, a broken cart.
    rnd = random.Random(4)
    for i in range(70):
        x = rnd.choice([rnd.uniform(-17, -6.2), rnd.uniform(6.2, 17)])
        y = rnd.uniform(-13, 2.2)
        if abs(x) < 4.5 + max(0, -y) * 0.15:
            continue
        tree(x, y, rnd.uniform(0.9, 1.5), "pine")
    for i in range(16):
        x = rnd.choice([rnd.uniform(-6.5, -3.4), rnd.uniform(3.4, 6.5)])
        rock("rock", rnd.uniform(0.15, 0.35), (x, rnd.uniform(-11, 1.5), 0.05), noise_mat("rock", "#8e8478", "#7a7064", 2.5),
             scale=(1.3, 1, 0.7), seed=i)
    for i in range(20):
        x = rnd.choice([rnd.uniform(-6, -3), rnd.uniform(3, 6)])
        ball("bush", 0.22, (x, rnd.uniform(-11, 2), 0.12), mat("#4c9a3c"), scale=(1.3, 1, 0.8), seg=6, rings=4)
    for side in (-1, 1):
        for i in range(5):
            y = -1.0 - i * 1.6
            x = side * (3.0 + (-y) * 0.12)
            box("fencepost", (0.1, 0.1, 0.55), (x, y, 0.27), mat("#7a4e26"))
            if i < 4:
                box("fencerail", (0.06, 1.6, 0.07), (x + side * 0.1, y - 0.8, 0.4), mat("#8a5a32"))
    box("cart", (1.0, 0.7, 0.4), (-5.2, -7.5, 0.4), mat("#7a4e26"), rot=(0, 0.25, 0.4))
    cyl("cartwheel", 0.3, 0.08, (-4.7, -7.7, 0.25), mat("#5a3820"), rot=(0, 1.4, 0.4), verts=10)
    if EXPORT["on"]:
        export_glb(os.path.join(ROOT, "assets", "models", "combat.glb"))
        return
    sc.render.film_transparent = False
    render(os.path.join(OUT, "bg", "combat.png"))


def do_title():
    sc = reset_scene()
    freestyle(sc, 1.0)
    sun(1.25, 0.1, -0.35, 2.6)
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = lin("#f0a070")
    bg.inputs["Strength"].default_value = 0.8
    cam = camera(80, 40.0, (0, 10, 7), (640, 360))
    ground(120, 120, "#3e6a3a", "#4a7a40")
    # Mountains and a sunset sky backdrop.
    if not EXPORT["on"]:
        box("sky", (300, 1, 30), (0, 78, 6), mat("#f8b880", 1.0))
        box("sky2", (300, 1, 12), (0, 78, 25), mat("#e8906a", 1.0))
        box("sky3", (300, 1, 60), (0, 78, 60), mat("#6a5a98", 1.0))
    for i, (x, h, c) in enumerate([(-30, 7, "#8a7aa8"), (-12, 9, "#7a6a9a"), (8, 8, "#8a7aa8"), (26, 6, "#7a6a9a"),
                                   (-42, 6, "#9a8ab4"), (42, 7, "#9a8ab4")]):
        cone("mount", 11, h, (x, 66, h / 2 - 1.5), mat(c), verts=7)
    if not EXPORT["on"]:
        ball("sunball", 3.0, (18, 74, 5), mat("#fff0b0", 3.0), seg=12, rings=8)
    # Castle on a hill.
    rock("hill", 9.0, (0, 14, -5.5), noise_mat("hillgrass", "#3e6a3a", "#4a7a40", 1.5), scale=(2.0, 1.2, 0.8), seed=2)
    cx, cy, cz = 0, 14, 1.0
    keep_mat = brick_mat("keep", "#8a8698", "#7e7a8c", "#4a4656", 2.5)
    box("keep", (5, 4, 6), (cx, cy + 1.5, cz + 3), keep_mat)
    cone("keeproof", 3.6, 3.0, (cx, cy + 1.5, cz + 7.5), mat("#8a3a3a"), verts=4, rot=(0, 0, math.radians(45)))
    for x in (-7, 7):
        cyl("tw", 1.6, 7, (cx + x, cy, cz + 3.5), keep_mat, verts=14)
        cone("twroof", 1.9, 3.2, (cx + x, cy, cz + 8.6), mat("#8a3a3a"), verts=14)
        for z in (2.5, 4.5):
            box("light", (0.35, 0.05, 0.5), (cx + x, cy - 1.62, cz + z), mat("#f4d070", 3.0))
    box("curtain", (12, 1.2, 3.6), (cx, cy - 0.6, cz + 1.8), keep_mat)
    for i in range(9):
        box("cren", (0.7, 1.2, 0.5), (cx - 5.6 + i * 1.4, cy - 0.6, cz + 3.85), keep_mat)
    box("door", (2.0, 0.1, 2.4), (cx, cy - 1.25, cz + 1.2), mat("#1a1214"))
    for z in (3.0, 4.5):
        box("win", (0.5, 0.05, 0.8), (cx - 1.3, cy - 0.55, cz + z + 1.5), mat("#f4d070", 3.0))
        box("win", (0.5, 0.05, 0.8), (cx + 1.3, cy - 0.55, cz + z + 1.5), mat("#f4d070", 3.0))
    box("pole", (0.1, 0.1, 2.5), (cx, cy + 1.5, cz + 10), mat("#3a2414"))
    box("flag", (1.6, 0.05, 0.9), (cx + 0.85, cy + 1.5, cz + 10.8), mat("#c8402e"))
    rnd = random.Random(9)
    for i in range(40):
        x = rnd.choice([rnd.uniform(-30, -9), rnd.uniform(9, 30)])
        tree(x, rnd.uniform(-6, 20), rnd.uniform(1.4, 2.4), "pine")
    if EXPORT["on"]:
        export_glb(os.path.join(ROOT, "assets", "models", "title.glb"))
        return
    sc.render.film_transparent = False
    render(os.path.join(OUT, "bg", "title.png"))


if __name__ == "__main__":
    for folder in ("units", "enemies", "town", "bg"):
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    if WHAT == "test":
        sc = reset_scene()
        freestyle(sc, 1.0)
        render_character("chevalier", humanoid, UNITS["chevalier"], "humanoid", 44, 44 / 24.0, 0.62, [("idle", 1), ("atk", 3)], 18, "units")
        render_character("orc", humanoid, ENEMIES["orc"], "humanoid", 44, 44 / 24.0, 0.62, [("walk", 2)], -20, "enemies")
        render_character("loup", wolf, {}, "wolf", 44, 44 / 24.0, 0.5, [("walk", 1)], -35, "enemies")
    if WHAT == "structures":
        EXPORT["on"] = True
        for kind in ("barricade", "tour", "soin"):
            clear_all()
            structure_model(kind)
            print("objects", kind, len(bpy.data.objects))
            export_glb(os.path.join(ROOT, "assets", "models", "structures", kind + ".glb"))
            print("exported", kind, os.path.exists(os.path.join(ROOT, "assets", "models", "structures", kind + ".glb")))
    if WHAT == "undead":
        do_undead()
    if WHAT == "export":
        EXPORT["on"] = True
        do_export_chars()
        do_town()
        do_combat()
        do_title()
        EXPORT["on"] = False
    if WHAT in ("all", "chars"):
        do_chars()
    if WHAT in ("all", "town"):
        do_town()
    if WHAT in ("all", "combat"):
        do_combat()
    if WHAT in ("all", "title"):
        do_title()
    json.dump(META, open(META_PATH, "w"), indent=1)
    print("RENDER3D DONE", WHAT)
