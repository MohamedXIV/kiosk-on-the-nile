"""Procedural Blender 5.2.x asset builder for Kiosk on the Nile (Issue #76).

Generates an editable master .blend file, a tiny 8x8 sRGB palette atlas PNG,
and exports mobile-friendly metric .glb assets for Godot 4.7.2 (GL Compatibility
renderer, 1 unit = 1 meter, Y-up glTF).

Optimization strategy:
  - Uses a tiny 8x8 palette texture atlas (embedded in GLB, nearest-filtered UV
    texel centers) with 1-2 shared PBR materials per asset so every GLB renders
    in 1-2 draw calls on mobile GL Compatibility with guaranteed color fidelity
    across Blender, Godot Desktop, Android GLES3, and WebGL.

Coordinate convention:
  - Blender +X -> Godot +X (along corniche, left to right)
  - Blender +Z -> Godot +Y (vertical height; base rests at Z=0)
  - Blender -Y -> Godot +Z (front / street-facing toward gameplay camera)

Run:
  blender --background --python assets/three_d/source/build_kiosk_assets.py
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
EXPORT_DIR = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "kiosk"))
BLEND_OUT = os.path.join(SCRIPT_DIR, "kiosk_environment_assets.blend")
PALETTE_PNG = os.path.join(SCRIPT_DIR, "kiosk_palette.png")

ATLAS_DIM = 8

# ---------------------------------------------------------------------------
# Color palette (early-2000s Cairo warm muted palette, low-res readable)
# tuple: (hex_srgb, is_emissive)
# ---------------------------------------------------------------------------
PALETTE_LIST = [
    ("wood_warm",       "#8b6240", False),
    ("wood_dark",       "#523722", False),
    ("wood_top",        "#b38e64", False),
    ("woven_seat",      "#ba9765", False),
    ("kiosk_teal",      "#2c635f", False),
    ("kiosk_teal_dark", "#1f4745", False),
    ("kiosk_cream",     "#cfc2a6", False),
    ("awning_ochre",    "#c4883b", False),
    ("awning_stripe",   "#2f6360", False),
    ("roof_metal",      "#3b6662", False),
    ("roof_ridge",      "#294a48", False),
    ("enamel_cream",    "#d8d1c0", False),
    ("enamel_trim",     "#8f9690", False),
    ("fridge_interior", "#1f3038", False),
    ("fridge_header",   "#bd4f36", True),
    ("chrome",          "#b8bec0", False),
    ("iron_dark",       "#262e31", False),
    ("griddle_iron",    "#222528", False),
    ("steel_brushed",   "#8a9194", False),
    ("brass",           "#b88a3e", False),
    ("copper_pot",      "#b97240", False),
    ("glass_cup",       "#9ebdb9", False),
    ("bottle_red",      "#a63c34", False),
    ("bottle_green",    "#397a49", False),
    ("bottle_amber",    "#bd7f2b", False),
    ("bottle_blue",     "#396e94", False),
    ("lamp_iron",       "#243537", False),
    ("lamp_stone",      "#8f846f", False),
    ("lamp_glass",      "#f5d284", True),
    ("sign_bg",         "#ded2b6", False),
    ("sign_accent",     "#a84832", False),
    ("foliage_dark",    "#294933", False),
    ("foliage_mid",     "#3b6542", False),
    ("foliage_light",   "#548050", False),
    ("bark_trunk",      "#5a4534", False),
    ("soil_dark",       "#3c3128", False),
    ("crate_red",       "#a63a2e", False),
    ("bed_mattress",    "#d6ccb8", False),
    ("bed_blanket",     "#8c4338", False),
    ("pillow_white",    "#ebe4d8", False),
    ("tank_blue",       "#366c91", False),
    ("terracotta",      "#a85c3b", False),
]

PALETTE_INDEX = {name: idx for idx, (name, _, _) in enumerate(PALETTE_LIST)}
PALETTE_META = {name: (hex_col, emissive) for name, hex_col, emissive in PALETTE_LIST}

SHARED_MATS = {}
ATLAS_IMAGE = None


def hex_to_srgb_rgba(hex_str):
    h = hex_str.lstrip("#")
    return (
        int(h[0:2], 16) / 255.0,
        int(h[2:4], 16) / 255.0,
        int(h[4:6], 16) / 255.0,
        1.0,
    )


def build_palette_atlas():
    """Create and save an 8x8 sRGB palette PNG and load it into Blender."""
    global ATLAS_IMAGE
    img = bpy.data.images.new("KioskPaletteAtlas", width=ATLAS_DIM, height=ATLAS_DIM, alpha=True)
    img.colorspace_settings.name = "sRGB"
    pixels = [0.5, 0.5, 0.5, 1.0] * (ATLAS_DIM * ATLAS_DIM)
    for idx, (_name, hex_col, _emissive) in enumerate(PALETTE_LIST):
        r, g, b, a = hex_to_srgb_rgba(hex_col)
        x = idx % ATLAS_DIM
        y = idx // ATLAS_DIM
        offset = (y * ATLAS_DIM + x) * 4
        pixels[offset:offset + 4] = [r, g, b, a]
    img.pixels.foreach_set(pixels)
    img.filepath_raw = PALETTE_PNG
    img.file_format = "PNG"
    img.save()
    img.pack()
    ATLAS_IMAGE = img
    return img


def uv_for_color(color_name):
    idx = PALETTE_INDEX[color_name]
    x = idx % ATLAS_DIM
    y = idx // ATLAS_DIM
    return ((x + 0.5) / ATLAS_DIM, (y + 0.5) / ATLAS_DIM)


def get_shared_material(emissive=False):
    key = "emissive" if emissive else "matte"
    if key in SHARED_MATS:
        return SHARED_MATS[key]
    mat = bpy.data.materials.new(name="M_KioskWarmGlow" if emissive else "M_KioskMatte")
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = ATLAS_IMAGE
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.45 if emissive else 0.84
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.22
    if emissive:
        if "Emission Color" in bsdf.inputs:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 0.35
    SHARED_MATS[key] = mat
    return mat


# ---------------------------------------------------------------------------
# Single-draw-call BMesh builder with palette-atlas UVs
# ---------------------------------------------------------------------------
class MeshBuilder:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv_layer = self.bm.loops.layers.uv.new("UVMap")
        self.mat_slots = {}
        self.materials = []

    def _slot(self, emissive):
        if emissive not in self.mat_slots:
            self.mat_slots[emissive] = len(self.materials)
            self.materials.append(get_shared_material(emissive))
        return self.mat_slots[emissive]

    def _paint(self, faces, color_name):
        _hex_col, emissive = PALETTE_META[color_name]
        uv = uv_for_color(color_name)
        slot = self._slot(emissive)
        for f in faces:
            f.material_index = slot
            for loop in f.loops:
                loop[self.uv_layer].uv = uv

    def box(self, center, size, color_name, rot_euler=(0.0, 0.0, 0.0)):
        mat_rot = Matrix.Identity(4)
        if any(rot_euler):
            mat_rot = (
                Matrix.Rotation(rot_euler[2], 4, "Z")
                @ Matrix.Rotation(rot_euler[1], 4, "Y")
                @ Matrix.Rotation(rot_euler[0], 4, "X")
            )
        scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
        xform = Matrix.Translation(Vector(center)) @ mat_rot @ scale
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=xform)
        verts = set(res["verts"])
        faces = [f for f in self.bm.faces if all(v in verts for v in f.verts)]
        self._paint(faces, color_name)

    def box_z0(self, cx, cy, z_bottom, sx, sy, sz, color_name, rot_euler=(0.0, 0.0, 0.0)):
        self.box((cx, cy, z_bottom + sz * 0.5), (sx, sy, sz), color_name, rot_euler)

    def cylinder(self, center, radius_bottom, radius_top, height, segments, color_name, rot_euler=(0.0, 0.0, 0.0)):
        mat_rot = Matrix.Identity(4)
        if any(rot_euler):
            mat_rot = (
                Matrix.Rotation(rot_euler[2], 4, "Z")
                @ Matrix.Rotation(rot_euler[1], 4, "Y")
                @ Matrix.Rotation(rot_euler[0], 4, "X")
            )
        xform = Matrix.Translation(Vector(center)) @ mat_rot
        res = bmesh.ops.create_cone(
            self.bm,
            cap_ends=True,
            cap_tris=False,
            segments=segments,
            radius1=radius_bottom,
            radius2=radius_top,
            depth=height,
            matrix=xform,
        )
        verts = set(res["verts"])
        faces = [f for f in self.bm.faces if all(v in verts for v in f.verts)]
        self._paint(faces, color_name)

    def cyl_z0(self, cx, cy, z_bottom, r_bot, r_top, h, segments, color_name):
        self.cylinder((cx, cy, z_bottom + h * 0.5), r_bot, r_top, h, segments, color_name)

    def ico(self, x, y, z, radius, subdivisions, color_name, scale=(1.0, 1.0, 1.0)):
        before = set(self.bm.faces)
        ret = bmesh.ops.create_icosphere(self.bm, subdivisions=subdivisions, radius=radius)
        mat = Matrix.Translation((x, y, z)) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
        bmesh.ops.transform(self.bm, matrix=mat, verts=ret["verts"])
        new_faces = [f for f in self.bm.faces if f not in before]
        self._paint(new_faces, color_name)

    def finish(self, collection):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for mat in self.materials:
            mesh.materials.append(mat)
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        return obj


# ---------------------------------------------------------------------------
# Asset Builders (exact metric dimensions matching compact_runtime_layout.gd)
# ---------------------------------------------------------------------------
def build_counter(col):
    """1.00 x 0.75 x 0.96 m Egyptian kiosk service/prep counter."""
    b = MeshBuilder("KioskCounter")
    w, d, h = 0.98, 0.73, 0.96
    b.box_z0(0.0, 0.0, 0.0, w - 0.06, d - 0.08, 0.09, "wood_dark")
    b.box_z0(0.0, 0.0, 0.09, w - 0.02, d - 0.04, h - 0.16, "wood_warm")
    for sy_sign in (-1.0, 1.0):
        y_face = sy_sign * ((d - 0.04) * 0.5 + 0.008)
        for sx in (-w * 0.42, 0.0, w * 0.42):
            b.box_z0(sx, y_face, 0.13, 0.06, 0.022, h - 0.24, "wood_dark")
        b.box_z0(0.0, y_face, 0.12, w - 0.04, 0.022, 0.06, "wood_dark")
        b.box_z0(0.0, y_face, h - 0.14, w - 0.04, 0.022, 0.06, "wood_dark")
    b.box_z0(0.0, 0.0, h - 0.07, 1.00, 0.75, 0.055, "wood_top")
    b.box_z0(0.0, 0.0, h - 0.085, 0.99, 0.74, 0.018, "wood_dark")
    return b.finish(col)


def build_fridge(col):
    """0.75 x 0.75 x 1.75 m Egyptian kiosk glass-front beverage refrigerator."""
    b = MeshBuilder("KioskFridge")
    w, d, h = 0.74, 0.74, 1.75
    for sx in (-0.30, 0.30):
        for sy in (-0.30, 0.30):
            b.box_z0(sx, sy, 0.0, 0.08, 0.08, 0.04, "iron_dark")
    b.box_z0(0.0, 0.02, 0.04, w, d - 0.04, h - 0.04, "enamel_cream")
    b.box_z0(0.0, -d * 0.5 + 0.01, 0.06, w - 0.08, 0.03, 0.24, "iron_dark")
    for gz in (0.10, 0.16, 0.22):
        b.box_z0(0.0, -d * 0.5 - 0.005, gz, w - 0.12, 0.015, 0.022, "enamel_trim")
    b.box_z0(0.0, -d * 0.5 + 0.015, h - 0.26, w - 0.04, 0.05, 0.21, "fridge_header")
    b.box_z0(0.0, -d * 0.5 - 0.012, h - 0.19, w - 0.14, 0.012, 0.06, "sign_bg")
    bay_z0, bay_h = 0.34, 1.10
    b.box_z0(0.0, -d * 0.5 + 0.05, bay_z0, w - 0.12, 0.12, bay_h, "fridge_interior")
    b.box_z0(-w * 0.5 + 0.035, -d * 0.5, bay_z0, 0.055, 0.05, bay_h, "enamel_trim")
    b.box_z0(w * 0.5 - 0.035, -d * 0.5, bay_z0, 0.055, 0.05, bay_h, "enamel_trim")
    b.box_z0(0.0, -d * 0.5, bay_z0, w - 0.02, 0.05, 0.045, "enamel_trim")
    b.box_z0(0.0, -d * 0.5, bay_z0 + bay_h - 0.045, w - 0.02, 0.05, 0.045, "enamel_trim")
    b.box_z0(-w * 0.5 + 0.055, -d * 0.5 - 0.038, 0.74, 0.026, 0.024, 0.42, "chrome")
    for hz in (0.76, 1.12):
        b.box_z0(-w * 0.5 + 0.055, -d * 0.5 - 0.02, hz, 0.026, 0.03, 0.026, "chrome")
    shelf_zs = [0.42, 0.72, 1.02]
    row_colors = [
        ["bottle_red", "bottle_red", "bottle_amber", "bottle_amber"],
        ["bottle_green", "bottle_green", "bottle_blue", "bottle_blue"],
        ["bottle_amber", "bottle_red", "bottle_green", "bottle_blue"],
    ]
    for sz, colors in zip(shelf_zs, row_colors):
        b.box_z0(0.0, -d * 0.5 + 0.04, sz, w - 0.14, 0.10, 0.02, "chrome")
        for idx, col_name in enumerate(colors):
            bx = -0.20 + idx * 0.133
            b.cylinder((bx, -d * 0.5 + 0.025, sz + 0.105), 0.038, 0.036, 0.17, 6, col_name)
            b.cylinder((bx, -d * 0.5 + 0.025, sz + 0.21), 0.022, 0.016, 0.05, 6, col_name)
    return b.finish(col)


def build_tea_station(col):
    """Egyptian kiosk tea station: single gas burner, classic barrad teapot, glass cups & tins."""
    b = MeshBuilder("TeaStation")
    b.box_z0(0.0, 0.0, 0.0, 0.48, 0.40, 0.02, "steel_brushed")
    b.box_z0(-0.10, 0.0, 0.02, 0.24, 0.24, 0.07, "iron_dark")
    b.cylinder((-0.10, 0.0, 0.105), 0.085, 0.085, 0.025, 8, "brass")
    b.box_z0(-0.10, 0.0, 0.095, 0.21, 0.02, 0.02, "iron_dark")
    b.box_z0(-0.10, 0.0, 0.095, 0.02, 0.21, 0.02, "iron_dark")
    b.cylinder((-0.10, -0.135, 0.055), 0.018, 0.018, 0.025, 6, "brass", (math.pi * 0.5, 0.0, 0.0))
    b.cylinder((-0.10, 0.0, 0.185), 0.085, 0.068, 0.13, 10, "copper_pot")
    b.cylinder((-0.10, 0.0, 0.265), 0.062, 0.032, 0.032, 10, "brass")
    b.cylinder((-0.10, 0.0, 0.292), 0.016, 0.016, 0.025, 8, "wood_dark")
    b.cylinder((-0.01, -0.02, 0.21), 0.018, 0.011, 0.11, 6, "copper_pot", (0.0, 0.78, 0.0))
    b.box_z0(-0.205, 0.0, 0.15, 0.022, 0.024, 0.10, "iron_dark")
    b.box_z0(-0.185, 0.0, 0.23, 0.05, 0.022, 0.02, "iron_dark")
    b.box_z0(-0.185, 0.0, 0.15, 0.05, 0.022, 0.02, "iron_dark")
    b.cylinder((0.14, 0.10, 0.085), 0.048, 0.048, 0.13, 8, "kiosk_teal")
    b.cylinder((0.14, 0.10, 0.158), 0.050, 0.050, 0.018, 8, "brass")
    b.cylinder((0.14, -0.02, 0.075), 0.044, 0.044, 0.11, 8, "bottle_red")
    b.cylinder((0.14, -0.02, 0.138), 0.046, 0.046, 0.016, 8, "chrome")
    for cx, cy in ((0.06, -0.12), (0.14, -0.13), (0.20, -0.09)):
        b.cylinder((cx, cy, 0.065), 0.024, 0.028, 0.085, 8, "glass_cup")
    return b.finish(col)


def build_kebda_grill(col):
    """Alexandrian kebda flat-top griddle (saj), burner box, spatula & spice jars."""
    b = MeshBuilder("KebdaGrill")
    b.box_z0(0.0, 0.0, 0.0, 0.56, 0.44, 0.11, "steel_brushed")
    b.box_z0(0.0, -0.225, 0.025, 0.52, 0.02, 0.065, "iron_dark")
    for kx in (-0.14, 0.0, 0.14):
        b.cylinder((kx, -0.242, 0.055), 0.018, 0.018, 0.024, 6, "brass", (math.pi * 0.5, 0.0, 0.0))
    b.box_z0(0.0, 0.0, 0.11, 0.54, 0.42, 0.032, "griddle_iron")
    b.box_z0(0.0, 0.195, 0.14, 0.54, 0.03, 0.085, "griddle_iron")
    b.box_z0(-0.255, 0.01, 0.14, 0.03, 0.38, 0.065, "griddle_iron")
    b.box_z0(0.255, 0.01, 0.14, 0.03, 0.38, 0.065, "griddle_iron")
    b.box_z0(0.06, -0.04, 0.144, 0.065, 0.11, 0.012, "chrome", (0.0, 0.0, 0.42))
    b.box_z0(0.01, -0.13, 0.150, 0.022, 0.12, 0.020, "wood_dark", (0.0, 0.0, 0.42))
    b.cylinder((0.20, 0.12, 0.19), 0.028, 0.022, 0.10, 6, "bottle_amber")
    b.cylinder((0.12, 0.13, 0.18), 0.026, 0.026, 0.08, 6, "bottle_red")
    return b.finish(col)


def build_cafe_table(col):
    """0.80 x 0.80 x 0.74 m classic Egyptian corniche ahwa table."""
    b = MeshBuilder("CafeTable")
    w, d, h = 0.80, 0.80, 0.74
    for sx in (-0.31, 0.31):
        for sy in (-0.31, 0.31):
            b.box_z0(sx, sy, 0.0, 0.042, 0.042, h - 0.05, "iron_dark")
    b.box_z0(0.0, -0.31, h - 0.11, 0.62, 0.032, 0.06, "iron_dark")
    b.box_z0(0.0, 0.31, h - 0.11, 0.62, 0.032, 0.06, "iron_dark")
    b.box_z0(-0.31, 0.0, h - 0.11, 0.032, 0.62, 0.06, "iron_dark")
    b.box_z0(0.31, 0.0, h - 0.11, 0.032, 0.62, 0.06, "iron_dark")
    b.box_z0(0.0, 0.0, 0.22, 0.62, 0.026, 0.026, "iron_dark")
    b.box_z0(0.0, 0.0, 0.22, 0.026, 0.62, 0.026, "iron_dark")
    b.box_z0(0.0, 0.0, h - 0.05, w, d, 0.042, "kiosk_teal")
    b.box_z0(0.0, 0.0, h - 0.015, w - 0.06, d - 0.06, 0.018, "wood_top")
    return b.finish(col)


def build_cafe_stool(col):
    """0.45 x 0.45 x 0.48 m classic Egyptian wooden ahwa stool (kursi ahwa)."""
    b = MeshBuilder("CafeStool")
    w, h = 0.44, 0.48
    for sx in (-0.175, 0.175):
        for sy in (-0.175, 0.175):
            b.box_z0(sx, sy, 0.0, 0.046, 0.046, h - 0.03, "wood_dark")
    for rz in (0.14, h - 0.09):
        b.box_z0(0.0, -0.175, rz, 0.34, 0.032, 0.04, "wood_warm")
        b.box_z0(0.0, 0.175, rz, 0.34, 0.032, 0.04, "wood_warm")
        b.box_z0(-0.175, 0.0, rz, 0.032, 0.34, 0.04, "wood_warm")
        b.box_z0(0.175, 0.0, rz, 0.032, 0.34, 0.04, "wood_warm")
    b.box_z0(0.0, 0.0, h - 0.05, w, w, 0.045, "wood_warm")
    b.box_z0(0.0, 0.0, h - 0.015, w - 0.09, w - 0.09, 0.022, "woven_seat")
    return b.finish(col)


def build_corniche_lamp(col):
    """3.6 m classic Cairo corniche cast-iron street lamp post."""
    b = MeshBuilder("CornicheLamp")
    b.cylinder((0.0, 0.0, 0.16), 0.21, 0.18, 0.32, 8, "lamp_stone")
    b.cylinder((0.0, 0.0, 0.50), 0.14, 0.10, 0.38, 8, "lamp_iron")
    b.cylinder((0.0, 0.0, 1.95), 0.072, 0.048, 2.55, 8, "lamp_iron")
    b.cylinder((0.0, 0.0, 0.72), 0.11, 0.11, 0.06, 8, "lamp_iron")
    b.cylinder((0.0, 0.0, 3.18), 0.085, 0.085, 0.07, 8, "lamp_iron")
    b.box_z0(0.0, -0.22, 3.22, 0.055, 0.44, 0.055, "lamp_iron")
    b.box_z0(0.0, -0.14, 3.06, 0.035, 0.26, 0.035, "lamp_iron", (0.72, 0.0, 0.0))
    b.cylinder((0.0, -0.40, 3.40), 0.11, 0.15, 0.28, 6, "lamp_glass")
    b.cylinder((0.0, -0.40, 3.58), 0.19, 0.03, 0.12, 6, "lamp_iron")
    b.cylinder((0.0, -0.40, 3.66), 0.025, 0.01, 0.07, 6, "brass")
    return b.finish(col)


def build_kiosk_door(col):
    """1.00 m wide x 2.12 m tall Egyptian kiosk wooden/metal louvered door."""
    b = MeshBuilder("KioskDoor")
    thickness = 0.075
    width = 0.96
    height = 2.12
    cy = -width * 0.5
    b.box_z0(0.0, -0.055, 0.02, thickness, 0.11, height - 0.04, "kiosk_teal")
    b.box_z0(0.0, -width + 0.055, 0.02, thickness, 0.11, height - 0.04, "kiosk_teal")
    b.box_z0(0.0, cy, 0.02, thickness, width, 0.14, "kiosk_teal")
    b.box_z0(0.0, cy, 0.92, thickness, width, 0.12, "kiosk_teal")
    b.box_z0(0.0, cy, height - 0.14, thickness, width, 0.14, "kiosk_teal")
    b.box_z0(0.0, cy, 0.16, thickness * 0.55, width - 0.20, 0.76, "kiosk_teal_dark")
    for i in range(6):
        lz = 1.09 + i * 0.14
        b.box_z0(0.0, cy, lz, thickness * 0.75, width - 0.22, 0.075, "wood_warm", (0.0, 0.22, 0.0))
    for hx in (-0.055, 0.055):
        b.box_z0(hx, -width + 0.12, 0.96, 0.032, 0.11, 0.026, "brass")
    return b.finish(col)


def build_kiosk_roof_shell(col):
    """5.0 x 3.0 m kiosk cutaway exterior upper shell, corrugated roof, awning & sign."""
    b = MeshBuilder("KioskRoofShell")
    eave_z = 2.50

    for px in (-2.44, 2.44):
        b.box_z0(px, -1.44, 0.85, 0.18, 0.18, eave_z - 0.85, "wood_dark")
    b.box_z0(0.0, -1.46, 2.02, 5.04, 0.16, 0.50, "kiosk_teal")
    b.box_z0(0.0, -1.55, 2.00, 5.12, 0.04, 0.08, "wood_dark")

    b.box_z0(2.44, 0.0, 0.72, 0.16, 3.00, eave_z - 0.72, "kiosk_teal")
    b.box_z0(2.51, 0.0, 1.50, 0.04, 2.76, 0.88, "kiosk_cream")
    b.box_z0(2.53, -0.10, 1.15, 0.06, 1.24, 0.96, "wood_dark")
    b.box_z0(2.55, -0.10, 1.22, 0.04, 1.10, 0.82, "wood_warm")

    b.box_z0(0.0, 0.0, eave_z, 5.36, 3.36, 0.12, "wood_dark")
    num_ribs = 18
    rib_span = 5.28
    rib_step = rib_span / num_ribs
    for i in range(num_ribs):
        rx = -rib_span * 0.5 + (i + 0.5) * rib_step
        col_name = "roof_metal" if i % 2 == 0 else "roof_ridge"
        b.box_z0(rx, 0.0, eave_z + 0.11, rib_step * 0.88, 3.42, 0.065 if i % 2 == 0 else 0.045, col_name)
    b.box_z0(0.0, -1.72, eave_z + 0.06, 5.42, 0.06, 0.11, "wood_dark")

    num_stripes = 12
    awning_w = 4.32
    stripe_w = awning_w / num_stripes
    for i in range(num_stripes):
        sx = -awning_w * 0.5 + (i + 0.5) * stripe_w
        col_name = "awning_ochre" if i % 2 == 0 else "awning_stripe"
        b.box((sx, -1.94, 2.02), (stripe_w * 0.99, 0.92, 0.045), col_name, (0.34, 0.0, 0.0))
        b.box_z0(sx, -2.37, 1.72, stripe_w * 0.99, 0.04, 0.16, col_name)
    for rx in (-2.12, 2.12):
        b.box((rx, -1.92, 1.82), (0.032, 0.90, 0.032), "iron_dark", (-0.28, 0.0, 0.0))

    b.box_z0(0.0, -1.62, 2.58, 3.30, 0.10, 0.46, "wood_dark")
    b.box_z0(0.0, -1.67, 2.63, 3.12, 0.04, 0.36, "sign_bg")
    b.box_z0(0.0, -1.695, 2.79, 2.50, 0.02, 0.08, "kiosk_teal")
    b.box_z0(0.0, -1.695, 2.68, 1.60, 0.02, 0.045, "sign_accent")

    return b.finish(col)


def build_kiosk_back_details(col):
    """Interior back-wall shelf with snack/tea jars & biscuit tins (zero floor footprint)."""
    b = MeshBuilder("KioskBackDetails")
    for sz in (1.42, 1.88):
        b.box_z0(0.0, -0.12, sz, 2.20, 0.24, 0.045, "wood_warm")
        for bx in (-0.95, 0.0, 0.95):
            b.box_z0(bx, -0.10, sz - 0.12, 0.045, 0.20, 0.12, "wood_dark")
    jar_specs = [
        (-0.88, 0.055, 0.16, "bottle_red"),
        (-0.70, 0.050, 0.14, "bottle_amber"),
        (-0.52, 0.055, 0.17, "kiosk_teal"),
        (-0.28, 0.060, 0.15, "sign_bg"),
        (0.24, 0.052, 0.16, "bottle_green"),
        (0.44, 0.048, 0.14, "bottle_blue"),
        (0.66, 0.055, 0.15, "bottle_amber"),
        (0.86, 0.050, 0.16, "bottle_red"),
    ]
    for jx, rad, jh, col_name in jar_specs:
        b.cylinder((jx, -0.12, 1.465 + jh * 0.5), rad, rad * 0.92, jh, 7, col_name)
        b.cylinder((jx, -0.12, 1.465 + jh + 0.012), rad * 0.85, rad * 0.85, 0.022, 7, "brass")
    for bx, bw, bh, col_name in (
        (-0.78, 0.22, 0.22, "awning_ochre"),
        (-0.48, 0.20, 0.18, "bottle_red"),
        (-0.18, 0.24, 0.20, "kiosk_teal"),
        (0.22, 0.22, 0.19, "sign_bg"),
        (0.56, 0.26, 0.21, "awning_ochre"),
        (0.86, 0.18, 0.17, "bottle_green"),
    ):
        b.box_z0(bx, -0.12, 1.925, bw, 0.16, bh, col_name)
    return b.finish(col)


def build_corniche_ficus_tree(col):
    """Classic Cairo Corniche Ficus tree in a warm sandstone street planter (~340 tris)."""
    b = MeshBuilder("CornicheFicusTree")
    # Low sandstone planter curb + dark soil bed
    b.box_z0(0.0, 0.0, 0.0, 1.18, 1.18, 0.22, "lamp_stone")
    b.box_z0(0.0, 0.0, 0.22, 1.24, 1.24, 0.05, "kiosk_cream")
    b.box_z0(0.0, 0.0, 0.24, 0.96, 0.96, 0.045, "soil_dark")
    # Slightly gnarled trunk + two subtle upper limbs
    b.cyl_z0(0.0, 0.0, 0.24, 0.16, 0.12, 1.25, 7, "bark_trunk")
    b.cyl_z0(-0.08, 0.04, 1.38, 0.11, 0.08, 0.72, 6, "bark_trunk")
    b.cyl_z0(0.11, -0.05, 1.42, 0.10, 0.07, 0.65, 6, "bark_trunk")
    # Sculpted low-poly clustered foliage canopy (clean Noio/PSX silhouette)
    b.ico(0.0, 0.0, 2.55, 0.92, 1, "foliage_dark", scale=(1.15, 1.10, 0.82))
    b.ico(-0.55, 0.28, 2.42, 0.66, 1, "foliage_mid", scale=(1.05, 0.98, 0.85))
    b.ico(0.58, -0.22, 2.48, 0.68, 1, "foliage_mid", scale=(1.02, 1.05, 0.82))
    b.ico(0.08, 0.48, 2.86, 0.62, 1, "foliage_light", scale=(1.08, 0.96, 0.78))
    b.ico(-0.22, -0.36, 2.95, 0.58, 1, "foliage_light", scale=(1.00, 1.00, 0.76))
    b.ico(0.12, 0.05, 3.22, 0.52, 1, "foliage_light", scale=(1.06, 1.02, 0.72))
    return b.finish(col)


def build_corniche_trash_bin(col):
    """Early-2000s Cairo teal metal corniche bin on a slim iron post."""
    b = MeshBuilder("CornicheTrashBin")
    b.cyl_z0(0.0, 0.0, 0.0, 0.14, 0.12, 0.10, 8, "lamp_stone")
    b.cyl_z0(0.0, 0.0, 0.10, 0.032, 0.032, 0.92, 6, "iron_dark")
    # Cylindrical teal bin body + dark inner rim + side brackets
    b.cyl_z0(0.0, -0.18, 0.28, 0.18, 0.20, 0.52, 10, "kiosk_teal")
    b.cyl_z0(0.0, -0.18, 0.78, 0.21, 0.21, 0.04, 10, "kiosk_teal_dark")
    b.cyl_z0(0.0, -0.18, 0.80, 0.16, 0.16, 0.03, 8, "iron_dark")
    b.box_z0(0.0, -0.09, 0.42, 0.05, 0.14, 0.04, "iron_dark")
    b.box_z0(0.0, -0.09, 0.70, 0.05, 0.14, 0.04, "iron_dark")
    # Small rain hood on top of post
    b.cyl_z0(0.0, -0.18, 0.98, 0.22, 0.14, 0.06, 8, "kiosk_teal_dark")
    return b.finish(col)


def build_soda_crate(col):
    """Classic Egyptian plastic beverage crate with glass soda bottles."""
    b = MeshBuilder("SodaCrate")
    # Outer crate walls + base + corner posts
    b.box_z0(0.0, 0.0, 0.0, 0.42, 0.34, 0.04, "crate_red")
    for sy in (-0.155, 0.155):
        b.box_z0(0.0, sy, 0.04, 0.42, 0.03, 0.24, "crate_red")
    for sx in (-0.195, 0.195):
        b.box_z0(sx, 0.0, 0.04, 0.03, 0.31, 0.24, "crate_red")
    # Inner dark divider grid
    b.box_z0(0.0, 0.0, 0.04, 0.36, 0.02, 0.16, "wood_dark")
    for bx in (-0.06, 0.06):
        b.box_z0(bx, 0.0, 0.04, 0.02, 0.28, 0.16, "wood_dark")
    # 6 glass soda bottles peeking above the crate rim
    colors = ["bottle_green", "bottle_amber", "bottle_green", "bottle_red", "bottle_green", "bottle_amber"]
    idx = 0
    for bx in (-0.12, 0.0, 0.12):
        for by in (-0.075, 0.075):
            col_name = colors[idx % len(colors)]
            b.cyl_z0(bx, by, 0.05, 0.034, 0.032, 0.22, 6, col_name)
            b.cyl_z0(bx, by, 0.27, 0.028, 0.015, 0.07, 6, col_name)
            b.cyl_z0(bx, by, 0.34, 0.016, 0.016, 0.015, 6, "chrome")
            idx += 1
    return b.finish(col)


def build_corniche_bench(col):
    """Classic Cairo Corniche cast-iron and warm wood-slat bench."""
    b = MeshBuilder("CornicheBench")
    # Two cast-iron side legs + armrests
    for sx in (-0.64, 0.64):
        b.box_z0(sx, -0.22, 0.0, 0.06, 0.06, 0.44, "iron_dark")
        b.box_z0(sx, 0.22, 0.0, 0.06, 0.06, 0.80, "iron_dark")
        b.box_z0(sx, 0.0, 0.40, 0.05, 0.48, 0.05, "iron_dark")
        b.box_z0(sx, -0.02, 0.60, 0.05, 0.44, 0.045, "iron_dark")
        b.box_z0(sx, -0.22, 0.44, 0.05, 0.05, 0.18, "iron_dark")
    # 3 wooden seat slats
    for sy in (-0.16, 0.0, 0.16):
        b.box_z0(0.0, sy, 0.44, 1.54, 0.12, 0.04, "wood_warm")
    # 2 wooden backrest slats
    for sz in (0.58, 0.74):
        b.box_z0(0.0, 0.21, sz, 1.54, 0.045, 0.11, "wood_warm")
    # Center support iron strap
    b.box_z0(0.0, 0.0, 0.39, 0.04, 0.44, 0.04, "iron_dark")
    return b.finish(col)


# ---------------------------------------------------------------------------
# Export Pipeline
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    SHARED_MATS.clear()



def build_rooftop_bed(col):
    """Cozy wooden bed with headboard, cream mattress, white pillow, and folded blanket (2.05 x 1.25 m)."""
    b = MeshBuilder("RooftopBed")
    for sx in (-0.95, 0.95):
        for sy in (-0.56, 0.56):
            b.box_z0(sx, sy, 0.0, 0.08, 0.08, 0.34, "wood_dark")
    b.box_z0(0.0, 0.0, 0.17, 2.02, 1.22, 0.14, "wood_warm")
    b.box_z0(-0.98, 0.0, 0.0, 0.09, 1.24, 0.82, "wood_dark")
    b.box_z0(0.98, 0.0, 0.0, 0.08, 1.24, 0.52, "wood_dark")
    b.box_z0(0.0, 0.0, 0.31, 1.88, 1.14, 0.18, "bed_mattress")
    b.box_z0(0.34, 0.0, 0.47, 1.18, 1.18, 0.06, "bed_blanket")
    b.box_z0(-0.68, 0.0, 0.48, 0.38, 0.72, 0.12, "pillow_white")
    return b.finish(col)


def build_rooftop_desk(col):
    """Wooden study desk with drawer, notebook, mug, and small warm lamp (1.20 x 0.70 x 0.74 m)."""
    b = MeshBuilder("RooftopDesk")
    for sx in (-0.54, 0.54):
        for sy in (-0.30, 0.30):
            b.box_z0(sx, sy, 0.0, 0.06, 0.06, 0.70, "wood_dark")
    b.box_z0(0.0, 0.0, 0.70, 1.20, 0.70, 0.05, "wood_top")
    b.box_z0(0.36, 0.0, 0.36, 0.34, 0.58, 0.32, "wood_warm")
    b.box_z0(0.36, -0.30, 0.56, 0.10, 0.03, 0.03, "brass")
    b.box_z0(0.36, -0.30, 0.42, 0.10, 0.03, 0.03, "brass")
    b.box_z0(-0.12, -0.05, 0.75, 0.32, 0.24, 0.025, "pillow_white")
    b.cyl_z0(0.28, -0.14, 0.75, 0.045, 0.045, 0.09, 8, "glass_cup")
    b.cyl_z0(-0.42, 0.18, 0.75, 0.07, 0.06, 0.03, 8, "brass")
    b.cyl_z0(-0.42, 0.18, 0.78, 0.018, 0.018, 0.24, 6, "brass")
    b.cyl_z0(-0.42, 0.18, 1.00, 0.10, 0.06, 0.13, 8, "lamp_glass")
    return b.finish(col)


def build_rooftop_fan(col):
    """Classic Egyptian standing pedestal fan (height ~1.15 m)."""
    b = MeshBuilder("RooftopFan")
    b.cyl_z0(0.0, 0.0, 0.0, 0.20, 0.18, 0.05, 10, "enamel_trim")
    b.cyl_z0(0.0, 0.0, 0.05, 0.024, 0.022, 0.86, 8, "chrome")
    b.box_z0(0.0, 0.04, 0.88, 0.12, 0.18, 0.12, "kiosk_teal")
    b.box_z0(0.0, -0.06, 0.76, 0.38, 0.06, 0.38, "chrome")
    b.box_z0(0.0, -0.08, 0.90, 0.10, 0.06, 0.10, "kiosk_teal_dark")
    return b.finish(col)


def build_home_chair(col):
    """Cozy wooden Egyptian home chair with slatted backrest (0.45 x 0.45 x 0.86 m)."""
    b = MeshBuilder("HomeChair")
    for sx in (-0.18, 0.18):
        for sy in (-0.18, 0.18):
            h = 0.86 if sy > 0 else 0.45
            b.box_z0(sx, sy, 0.0, 0.045, 0.045, h, "wood_dark")
    b.box_z0(0.0, 0.0, 0.43, 0.42, 0.42, 0.045, "woven_seat")
    b.box_z0(0.0, 0.18, 0.76, 0.40, 0.035, 0.08, "wood_warm")
    b.box_z0(0.0, 0.18, 0.62, 0.40, 0.035, 0.06, "wood_warm")
    return b.finish(col)


def build_rooftop_water_tank(col):
    """Iconic Cairo blue rooftop water tank on iron stand (1.1 x 1.1 x 1.85 m)."""
    b = MeshBuilder("RooftopWaterTank")
    for sx in (-0.42, 0.42):
        for sy in (-0.42, 0.42):
            b.box_z0(sx, sy, 0.0, 0.06, 0.06, 0.65, "iron_dark")
    b.box_z0(0.0, 0.0, 0.62, 0.92, 0.92, 0.06, "iron_dark")
    b.cyl_z0(0.0, 0.0, 0.68, 0.48, 0.48, 1.12, 12, "tank_blue")
    b.cyl_z0(0.0, 0.0, 0.98, 0.50, 0.50, 0.07, 12, "bottle_blue")
    b.cyl_z0(0.0, 0.0, 1.40, 0.50, 0.50, 0.07, 12, "bottle_blue")
    b.cyl_z0(0.0, 0.0, 1.80, 0.18, 0.16, 0.08, 8, "iron_dark")
    return b.finish(col)


def build_rooftop_plant_pot(col):
    """Terracotta clay pot with lush green rooftop mint/bougainvillea bush."""
    b = MeshBuilder("RooftopPlantPot")
    b.cyl_z0(0.0, 0.0, 0.0, 0.17, 0.21, 0.34, 10, "terracotta")
    b.cyl_z0(0.0, 0.0, 0.30, 0.22, 0.23, 0.06, 10, "terracotta")
    b.cyl_z0(0.0, 0.0, 0.35, 0.18, 0.18, 0.03, 10, "soil_dark")
    b.ico(0.0, 0.0, 0.56, 0.21, 1, "foliage_mid")
    b.ico(0.10, -0.06, 0.64, 0.15, 1, "foliage_light")
    b.ico(-0.09, 0.07, 0.52, 0.14, 1, "foliage_dark")
    return b.finish(col)


def build_nile_felucca(col):
    """Iconic Egyptian Nile Felucca wooden sailboat with tall triangular lateen sail."""
    b = MeshBuilder("NileFelucca")
    # Tapered wooden hull (keel + bow/stern)
    b.box_z0(0.0, 0.0, 0.0, 2.2, 0.72, 0.28, "wood_dark")
    b.box_z0(0.0, 0.0, 0.24, 2.5, 0.78, 0.14, "wood_warm")
    b.box_z0(1.25, 0.0, 0.28, 0.52, 0.42, 0.18, "wood_warm")
    b.box_z0(-1.22, 0.0, 0.26, 0.46, 0.46, 0.16, "wood_warm")
    # Deck benches
    for bx in (-0.55, 0.15, 0.75):
        b.box_z0(bx, 0.0, 0.34, 0.24, 0.68, 0.05, "wood_top")
    # Mast + angled lateen yard
    b.cyl_z0(0.15, 0.0, 0.36, 0.045, 0.032, 2.15, 6, "wood_dark")
    # Sculpted stepped triangular lateen sail (clean low-poly silhouette)
    b.box_z0(0.05, 0.03, 0.78, 1.85, 0.05, 0.48, "pillow_white")
    b.box_z0(-0.10, 0.03, 1.24, 1.45, 0.05, 0.46, "pillow_white")
    b.box_z0(-0.24, 0.03, 1.68, 1.05, 0.05, 0.44, "pillow_white")
    b.box_z0(-0.36, 0.03, 2.10, 0.62, 0.05, 0.42, "pillow_white")
    b.box_z0(-0.46, 0.03, 2.48, 0.28, 0.05, 0.34, "pillow_white")
    # Subtle warm bow lantern for night sailing
    b.cyl_z0(1.38, 0.0, 0.48, 0.06, 0.05, 0.14, 6, "lamp_glass")
    return b.finish(col)

def export_glb(obj, filename):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    out_path = os.path.join(EXPORT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_animations=False,
        export_lights=False,
        export_cameras=False,
    )
    tri_count = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"EXPORTED {filename:24s} | tris={tri_count:4d} | mats={len(obj.data.materials)} | {size_kb:5.1f} KB")


def main():
    os.makedirs(EXPORT_DIR, exist_ok=True)
    clear_scene()
    build_palette_atlas()
    root_col = bpy.context.scene.collection

    builders = [
        ("counter.glb", build_counter),
        ("fridge.glb", build_fridge),
        ("tea_station.glb", build_tea_station),
        ("kebda_grill.glb", build_kebda_grill),
        ("cafe_table.glb", build_cafe_table),
        ("cafe_stool.glb", build_cafe_stool),
        ("corniche_lamp.glb", build_corniche_lamp),
        ("kiosk_door.glb", build_kiosk_door),
        ("kiosk_roof_shell.glb", build_kiosk_roof_shell),
        ("kiosk_back_details.glb", build_kiosk_back_details),
        ("corniche_ficus_tree.glb", build_corniche_ficus_tree),
        ("corniche_trash_bin.glb", build_corniche_trash_bin),
        ("soda_crate.glb", build_soda_crate),
        ("corniche_bench.glb", build_corniche_bench),
        ("rooftop_bed.glb", build_rooftop_bed),
        ("rooftop_desk.glb", build_rooftop_desk),
        ("rooftop_fan.glb", build_rooftop_fan),
        ("home_chair.glb", build_home_chair),
        ("rooftop_water_tank.glb", build_rooftop_water_tank),
        ("rooftop_plant_pot.glb", build_rooftop_plant_pot),
        ("nile_felucca.glb", build_nile_felucca),
    ]

    objects = []
    for glb_name, fn in builders:
        col = bpy.data.collections.new(glb_name.replace(".glb", ""))
        root_col.children.link(col)
        obj = fn(col)
        export_glb(obj, glb_name)
        objects.append((glb_name, obj))

    spacing = 2.5
    for idx, (glb_name, obj) in enumerate(objects):
        if glb_name != "kiosk_roof_shell.glb":
            obj.location = (idx * spacing, 0.0, 0.0)
        else:
            obj.location = (0.0, 5.0, 0.0)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"SAVED MASTER BLEND: {BLEND_OUT} ({os.path.getsize(BLEND_OUT) / 1024.0:.1f} KB)")


if __name__ == "__main__":
    main()
