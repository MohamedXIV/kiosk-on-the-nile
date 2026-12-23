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


    def bevel_box_z0(self, cx, cy, z_bottom, sx, sy, sz, color_name, bevel=0.02, segments=1, rot_euler=(0.0, 0.0, 0.0)):
        before_f = set(self.bm.faces)
        before_e = set(self.bm.edges)
        mat_rot = Matrix.Identity(4)
        if any(rot_euler):
            mat_rot = (
                Matrix.Rotation(rot_euler[2], 4, "Z")
                @ Matrix.Rotation(rot_euler[1], 4, "Y")
                @ Matrix.Rotation(rot_euler[0], 4, "X")
            )
        scale = Matrix.Diagonal((sx, sy, sz, 1.0))
        xform = Matrix.Translation(Vector((cx, cy, z_bottom + sz * 0.5))) @ mat_rot @ scale
        bmesh.ops.create_cube(self.bm, size=1.0, matrix=xform)
        new_edges = [e for e in self.bm.edges if e not in before_e]
        max_b = min(sx, sy, sz) * 0.35
        bmesh.ops.bevel(
            self.bm,
            geom=new_edges,
            offset=min(bevel, max_b),
            segments=segments,
            affect="EDGES",
            clamp_overlap=True,
        )
        new_faces = [f for f in self.bm.faces if f not in before_f]
        self._paint(new_faces, color_name)

    def tube_path(self, points, radii, segs, color_name, cap=True):
        before_f = set(self.bm.faces)
        rings = []
        n = len(points)
        for i, pt in enumerate(points):
            p_vec = Vector(pt)
            if i == 0:
                tangent = (Vector(points[1]) - p_vec).normalized()
            elif i == n - 1:
                tangent = (p_vec - Vector(points[i - 1])).normalized()
            else:
                tangent = (Vector(points[i + 1]) - Vector(points[i - 1])).normalized()
            if tangent.length < 1e-5:
                tangent = Vector((0, 0, 1))
            up = Vector((0, 0, 1)) if abs(tangent.z) < 0.92 else Vector((1, 0, 0))
            side = tangent.cross(up).normalized()
            binorm = side.cross(tangent).normalized()
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            ring = []
            for s in range(segs):
                ang = (2.0 * math.pi * s) / segs
                vpos = p_vec + (side * math.cos(ang) + binorm * math.sin(ang)) * r
                ring.append(self.bm.verts.new(vpos))
            rings.append(ring)
        for i in range(n - 1):
            r0, r1 = rings[i], rings[i + 1]
            for s in range(segs):
                sn = (s + 1) % segs
                self.bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
        if cap:
            self.bm.faces.new(list(reversed(rings[0])))
            self.bm.faces.new(rings[-1])
        new_faces = [f for f in self.bm.faces if f not in before_f]
        self._paint(new_faces, color_name)

    def loft_hull(self, sections, color_name):
        """Loft a double-ended wooden boat hull from [(x, half_w, z_keel, z_gunwale), ...]."""
        before_f = set(self.bm.faces)
        rings = []
        for x, hw, zk, zg in sections:
            zm = zk + (zg - zk) * 0.42
            hw_mid = hw * 0.84
            # 6-point cross section: keel -> starboard bilge -> starboard gunwale -> port gunwale -> port bilge
            pts = [
                (x, 0.0, zk),
                (x, -hw_mid, zm),
                (x, -hw, zg),
                (x, hw, zg),
                (x, hw_mid, zm),
            ]
            rings.append([self.bm.verts.new(p) for p in pts])
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            m = len(r0)
            for s in range(m):
                sn = (s + 1) % m
                self.bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
        # Cap ends
        self.bm.faces.new(list(reversed(rings[0])))
        self.bm.faces.new(rings[-1])
        new_faces = [f for f in self.bm.faces if f not in before_f]
        self._paint(new_faces, color_name)

    def curved_sail(self, p_fore, p_aft, p_peak, belly, color_name, steps=5):
        """Create a smooth billowing triangular lateen sail with slight thickness."""
        before_f = set(self.bm.faces)
        pf, pa, pk = Vector(p_fore), Vector(p_aft), Vector(p_peak)
        normal = (pa - pf).cross(pk - pf).normalized()
        grid_f = []
        grid_b = []
        thick = 0.035
        for i in range(steps + 1):
            v = i / steps
            row_f = []
            row_b = []
            cols = steps - i
            for j in range(cols + 1):
                u = (j / cols) * (1.0 - v) if cols > 0 else 0.0
                w = 1.0 - u - v
                base = pf * w + pa * u + pk * v
                # Smooth wind belly peaking in the middle of the sail
                bulge = math.sin(v * math.pi) * math.sin((j / cols) * math.pi) * belly if cols > 0 else 0.0
                pos = base + normal * bulge
                row_f.append(self.bm.verts.new(pos + normal * (thick * 0.5)))
                row_b.append(self.bm.verts.new(pos - normal * (thick * 0.5)))
            grid_f.append(row_f)
            grid_b.append(row_b)
        for i in range(steps):
            rf0, rf1 = grid_f[i], grid_f[i + 1]
            rb0, rb1 = grid_b[i], grid_b[i + 1]
            c1 = len(rf1) - 1
            for j in range(c1):
                self.bm.faces.new((rf0[j], rf0[j + 1], rf1[j + 1], rf1[j]))
                self.bm.faces.new((rb0[j], rb1[j], rb1[j + 1], rb0[j + 1]))
            # Trailing triangle on each row
            self.bm.faces.new((rf0[c1], rf0[c1 + 1], rf1[c1]))
            self.bm.faces.new((rb0[c1], rb1[c1], rb0[c1 + 1]))
        new_faces = [f for f in self.bm.faces if f not in before_f]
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
    """1.00 x 0.75 x 0.96 m crafted Egyptian kiosk prep counter with beveled bullnose top, paneled doors & brass rail."""
    b = MeshBuilder("KioskCounter")
    w, d, h = 0.98, 0.73, 0.96
    # Recessed dark timber toe-kick plinth + brass kick trim
    b.bevel_box_z0(0.0, 0.0, 0.0, w - 0.08, d - 0.10, 0.095, "wood_dark", bevel=0.010)
    b.bevel_box_z0(0.0, 0.0, 0.095, w - 0.02, d - 0.04, h - 0.175, "wood_warm", bevel=0.014)
    # Recessed decorative wainscoting stiles, rails & brass pulls on front & back faces
    for sy_sign in (-1.0, 1.0):
        y_face = sy_sign * ((d - 0.04) * 0.5 + 0.009)
        for sx in (-w * 0.42, 0.0, w * 0.42):
            b.bevel_box_z0(sx, y_face, 0.13, 0.058, 0.024, h - 0.25, "wood_dark", bevel=0.006)
        b.bevel_box_z0(0.0, y_face, 0.12, w - 0.04, 0.024, 0.058, "wood_dark", bevel=0.006)
        b.bevel_box_z0(0.0, y_face, h - 0.15, w - 0.04, 0.024, 0.058, "wood_dark", bevel=0.006)
        # Curved brass cabinet handles on each panel
        for hx in (-0.20, 0.20):
            b.tube_path(
                [(hx, y_face, 0.56), (hx, y_face + sy_sign * 0.028, 0.58), (hx, y_face + sy_sign * 0.028, 0.68), (hx, y_face, 0.70)],
                0.009, 5, "brass",
            )
    # Overhanging chamfered/bullnose wooden butcher-block countertop + dark molding lip
    b.bevel_box_z0(0.0, 0.0, h - 0.088, 0.99, 0.74, 0.022, "wood_dark", bevel=0.006)
    b.bevel_box_z0(0.0, 0.0, h - 0.068, 1.01, 0.76, 0.058, "wood_top", bevel=0.016)
    return b.finish(col)


def build_fridge(col):
    """0.75 x 0.75 x 1.75 m crafted Egyptian beverage cooler with beveled body, curved chrome handle & shouldered bottles."""
    b = MeshBuilder("KioskFridge")
    w, d, h = 0.74, 0.74, 1.75
    # Rubber leveling feet
    for sx in (-0.30, 0.30):
        for sy in (-0.30, 0.30):
            b.cyl_z0(sx, sy, 0.0, 0.042, 0.036, 0.045, 7, "iron_dark")
    # Rounded/beveled cream enamel cooler cabinet
    b.bevel_box_z0(0.0, 0.02, 0.045, w, d - 0.04, h - 0.045, "enamel_cream", bevel=0.028)
    # Lower compressor vent bay with angled louver slats
    b.bevel_box_z0(0.0, -d * 0.5 + 0.01, 0.065, w - 0.08, 0.032, 0.24, "iron_dark", bevel=0.008)
    for gz in (0.105, 0.160, 0.215):
        b.bevel_box_z0(0.0, -d * 0.5 - 0.006, gz, w - 0.12, 0.016, 0.020, "enamel_trim", bevel=0.004)
    # Curved glowing top signage canopy (classic red Egyptian soda cooler header)
    b.bevel_box_z0(0.0, -d * 0.5 + 0.012, h - 0.265, w - 0.03, 0.062, 0.215, "fridge_header", bevel=0.018)
    b.bevel_box_z0(0.0, -d * 0.5 - 0.020, h - 0.195, w - 0.14, 0.014, 0.065, "sign_bg", bevel=0.004)
    # Recessed illuminated display bay + beveled aluminum door frame
    bay_z0, bay_h = 0.34, 1.10
    b.box_z0(0.0, -d * 0.5 + 0.05, bay_z0, w - 0.12, 0.12, bay_h, "fridge_interior")
    b.bevel_box_z0(-w * 0.5 + 0.035, -d * 0.5, bay_z0, 0.055, 0.052, bay_h, "enamel_trim", bevel=0.008)
    b.bevel_box_z0(w * 0.5 - 0.035, -d * 0.5, bay_z0, 0.055, 0.052, bay_h, "enamel_trim", bevel=0.008)
    b.bevel_box_z0(0.0, -d * 0.5, bay_z0, w - 0.02, 0.052, 0.048, "enamel_trim", bevel=0.008)
    b.bevel_box_z0(0.0, -d * 0.5, bay_z0 + bay_h - 0.048, w - 0.02, 0.052, 0.048, "enamel_trim", bevel=0.008)
    # Curved tubular chrome door handle
    hx = -w * 0.5 + 0.058
    hy = -d * 0.5 - 0.012
    b.tube_path(
        [(hx, hy, 0.72), (hx, hy - 0.042, 0.76), (hx, hy - 0.048, 0.94), (hx, hy - 0.042, 1.12), (hx, hy, 1.16)],
        0.013, 6, "chrome",
    )
    # Shelves with shouldered glass soda bottles (body + tapered shoulder + neck + cap)
    shelf_zs = [0.42, 0.72, 1.02]
    row_colors = [
        ["bottle_red", "bottle_red", "bottle_amber", "bottle_amber"],
        ["bottle_green", "bottle_green", "bottle_blue", "bottle_blue"],
        ["bottle_amber", "bottle_red", "bottle_green", "bottle_blue"],
    ]
    for sz, colors in zip(shelf_zs, row_colors):
        b.bevel_box_z0(0.0, -d * 0.5 + 0.04, sz, w - 0.14, 0.10, 0.018, "chrome", bevel=0.004)
        for idx, col_name in enumerate(colors):
            bx = -0.20 + idx * 0.133
            by = -d * 0.5 + 0.025
            b.cyl_z0(bx, by, sz + 0.018, 0.036, 0.037, 0.135, 7, col_name)
            b.cyl_z0(bx, by, sz + 0.153, 0.037, 0.016, 0.042, 7, col_name)
            b.cyl_z0(bx, by, sz + 0.195, 0.016, 0.014, 0.038, 7, col_name)
            b.cyl_z0(bx, by, sz + 0.233, 0.016, 0.016, 0.012, 6, "chrome")
    return b.finish(col)


def build_tea_station(col):
    """Crafted Egyptian kiosk tea station: beveled burner, sculpted copper barrad teapot with S-spout & curved handle, flared glasses."""
    b = MeshBuilder("TeaStation")
    # Beveled stainless steel serving tray with raised rim
    b.bevel_box_z0(0.0, 0.0, 0.0, 0.49, 0.41, 0.022, "steel_brushed", bevel=0.006)
    # Single-burner dark cast-iron stove with rounded edges & brass control knob
    b.bevel_box_z0(-0.10, 0.0, 0.022, 0.24, 0.24, 0.072, "iron_dark", bevel=0.010)
    b.cyl_z0(-0.10, 0.0, 0.094, 0.086, 0.078, 0.024, 10, "brass")
    # Curved cast-iron pot support arms
    for ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        ca, sa = math.cos(ang), math.sin(ang)
        b.tube_path([(-0.10 + ca * 0.05, sa * 0.05, 0.108), (-0.10 + ca * 0.11, sa * 0.11, 0.112), (-0.10 + ca * 0.115, sa * 0.115, 0.092)], 0.009, 5, "iron_dark")
    b.cylinder((-0.10, -0.132, 0.056), 0.018, 0.015, 0.026, 8, "brass", (math.pi * 0.5, 0.0, 0.0))
    # Sculpted Egyptian copper barrad teapot (bulged belly, shoulder, domed lid, finial)
    b.cyl_z0(-0.10, 0.0, 0.116, 0.072, 0.092, 0.068, 10, "copper_pot")
    b.cyl_z0(-0.10, 0.0, 0.184, 0.092, 0.062, 0.066, 10, "copper_pot")
    b.cyl_z0(-0.10, 0.0, 0.250, 0.062, 0.024, 0.032, 10, "brass")
    b.cyl_z0(-0.10, 0.0, 0.282, 0.015, 0.018, 0.024, 8, "wood_dark")
    # Graceful S-curved pouring spout + arched ergonomic handle
    b.tube_path(
        [(-0.025, 0.0, 0.155), (0.018, 0.0, 0.175), (0.042, 0.0, 0.235), (0.058, 0.0, 0.268)],
        [0.019, 0.015, 0.012, 0.009], 6, "copper_pot",
    )
    b.tube_path(
        [(-0.175, 0.0, 0.238), (-0.228, 0.0, 0.228), (-0.236, 0.0, 0.180), (-0.215, 0.0, 0.145), (-0.175, 0.0, 0.142)],
        0.011, 6, "iron_dark",
    )
    # Tea & sugar canisters with flanged brass/chrome lids
    b.cyl_z0(0.14, 0.10, 0.022, 0.048, 0.048, 0.128, 10, "kiosk_teal")
    b.cyl_z0(0.14, 0.10, 0.150, 0.052, 0.048, 0.020, 10, "brass")
    b.cyl_z0(0.14, 0.10, 0.170, 0.014, 0.014, 0.014, 6, "brass")
    b.cyl_z0(0.14, -0.02, 0.022, 0.044, 0.044, 0.108, 10, "bottle_red")
    b.cyl_z0(0.14, -0.02, 0.130, 0.047, 0.044, 0.018, 10, "chrome")
    # 3 classic Egyptian flared istikanah tea glasses
    for cx, cy in ((0.06, -0.12), (0.14, -0.13), (0.20, -0.09)):
        b.cyl_z0(cx, cy, 0.022, 0.022, 0.025, 0.045, 8, "glass_cup")
        b.cyl_z0(cx, cy, 0.067, 0.025, 0.030, 0.042, 8, "glass_cup")
    return b.finish(col)


def build_kebda_grill(col):
    """Crafted Alexandrian kebda flat-top griddle (saj) with beveled steel chassis, splashguard, brass knobs & spice bottles."""
    b = MeshBuilder("KebdaGrill")
    # Beveled stainless steel chassis + rubber feet
    for sx in (-0.23, 0.23):
        for sy in (-0.17, 0.17):
            b.cyl_z0(sx, sy, 0.0, 0.022, 0.020, 0.018, 6, "iron_dark")
    b.bevel_box_z0(0.0, 0.0, 0.016, 0.56, 0.44, 0.10, "steel_brushed", bevel=0.014)
    # Recessed dark control panel + 3 sculpted brass gas dials
    b.bevel_box_z0(0.0, -0.222, 0.032, 0.50, 0.024, 0.064, "iron_dark", bevel=0.006)
    for kx in (-0.14, 0.0, 0.14):
        b.cylinder((kx, -0.242, 0.064), 0.020, 0.016, 0.026, 8, "brass", (math.pi * 0.5, 0.0, 0.0))
    # Heavy beveled cast-iron saj flat-top griddle + tapered side/back splashguards
    b.bevel_box_z0(0.0, 0.0, 0.116, 0.54, 0.42, 0.032, "griddle_iron", bevel=0.007)
    b.bevel_box_z0(0.0, 0.195, 0.146, 0.54, 0.028, 0.092, "griddle_iron", bevel=0.006)
    b.bevel_box_z0(-0.256, 0.01, 0.146, 0.028, 0.38, 0.070, "griddle_iron", bevel=0.006)
    b.bevel_box_z0(0.256, 0.01, 0.146, 0.028, 0.38, 0.070, "griddle_iron", bevel=0.006)
    # Curved chrome utensil towel/tongs rail along the front edge
    b.tube_path([(-0.22, -0.22, 0.105), (-0.22, -0.26, 0.105), (0.22, -0.26, 0.105), (0.22, -0.22, 0.105)], 0.008, 5, "chrome")
    # Angled steel spatula with turned wooden handle resting on the saj
    b.box_z0(0.06, -0.04, 0.148, 0.068, 0.11, 0.010, "chrome", (0.0, 0.0, 0.42))
    b.tube_path([(0.035, -0.09, 0.155), (0.005, -0.155, 0.172), (-0.015, -0.205, 0.182)], [0.008, 0.012, 0.014], 6, "wood_dark")
    # Tapered cumin/chili spice bottles with caps
    b.cyl_z0(0.20, 0.12, 0.148, 0.028, 0.026, 0.075, 8, "bottle_amber")
    b.cyl_z0(0.20, 0.12, 0.223, 0.026, 0.013, 0.028, 8, "bottle_amber")
    b.cyl_z0(0.20, 0.12, 0.251, 0.015, 0.015, 0.012, 6, "brass")
    b.cyl_z0(0.12, 0.13, 0.148, 0.026, 0.026, 0.068, 8, "bottle_red")
    b.cyl_z0(0.12, 0.13, 0.216, 0.020, 0.020, 0.016, 8, "chrome")
    return b.finish(col)


def build_cafe_table(col):
    """0.80 x 0.80 x 0.74 m crafted Egyptian corniche ahwa table with tapered splayed legs & beveled top."""
    b = MeshBuilder("CafeTable")
    w, d, h = 0.80, 0.80, 0.74
    # Tapered slightly splayed iron legs with rubber feet
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.tube_path(
                [(sx * 0.34, sy * 0.34, 0.0), (sx * 0.30, sy * 0.30, h - 0.06)],
                [0.018, 0.024], 6, "iron_dark",
            )
            b.cyl_z0(sx * 0.34, sy * 0.34, 0.0, 0.024, 0.020, 0.03, 6, "wood_dark")
    # Apron rails + curved lower cross-stretchers + center ring
    b.bevel_box_z0(0.0, -0.30, h - 0.11, 0.60, 0.030, 0.055, "iron_dark", bevel=0.005)
    b.bevel_box_z0(0.0, 0.30, h - 0.11, 0.60, 0.030, 0.055, "iron_dark", bevel=0.005)
    b.bevel_box_z0(-0.30, 0.0, h - 0.11, 0.030, 0.60, 0.055, "iron_dark", bevel=0.005)
    b.bevel_box_z0(0.30, 0.0, h - 0.11, 0.030, 0.60, 0.055, "iron_dark", bevel=0.005)
    b.tube_path([(-0.32, 0.0, 0.22), (0.0, 0.0, 0.25), (0.32, 0.0, 0.22)], 0.014, 5, "iron_dark")
    b.tube_path([(0.0, -0.32, 0.22), (0.0, 0.0, 0.25), (0.0, 0.32, 0.22)], 0.014, 5, "iron_dark")
    # Beveled painted teal rim + smooth warm wooden tabletop inlay
    b.bevel_box_z0(0.0, 0.0, h - 0.055, w, d, 0.044, "kiosk_teal", bevel=0.014)
    b.bevel_box_z0(0.0, 0.0, h - 0.016, w - 0.06, d - 0.06, 0.018, "wood_top", bevel=0.006)
    return b.finish(col)


def build_cafe_stool(col):
    """0.45 x 0.45 x 0.48 m crafted Egyptian wooden ahwa stool (kursi ahwa) with turned legs & woven seat."""
    b = MeshBuilder("CafeStool")
    w, h = 0.44, 0.48
    # Slightly splayed turned wooden legs
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.tube_path(
                [(sx * 0.195, sy * 0.195, 0.0), (sx * 0.17, sy * 0.17, h - 0.04)],
                [0.019, 0.025], 6, "wood_dark",
            )
    # Rounded stretcher rungs
    for rz, rspan in ((0.14, 0.185), (h - 0.09, 0.172)):
        b.tube_path([(-rspan, -rspan, rz), (rspan, -rspan, rz)], 0.015, 5, "wood_warm")
        b.tube_path([(-rspan, rspan, rz), (rspan, rspan, rz)], 0.015, 5, "wood_warm")
        b.tube_path([(-rspan, -rspan, rz), (-rspan, rspan, rz)], 0.015, 5, "wood_warm")
        b.tube_path([(rspan, -rspan, rz), (rspan, rspan, rz)], 0.015, 5, "wood_warm")
    # Beveled seat frame + plump woven palm-fiber cushion
    b.bevel_box_z0(0.0, 0.0, h - 0.052, w, w, 0.044, "wood_warm", bevel=0.012)
    b.bevel_box_z0(0.0, 0.0, h - 0.016, w - 0.08, w - 0.08, 0.026, "woven_seat", bevel=0.010)
    return b.finish(col)


def build_corniche_lamp(col):
    """3.6 m crafted Cairo corniche cast-iron street lamp post with curved scroll bracket & hexagonal lantern."""
    b = MeshBuilder("CornicheLamp")
    # Stepped limestone plinth & fluted cast-iron base
    b.cyl_z0(0.0, 0.0, 0.0, 0.23, 0.20, 0.16, 8, "lamp_stone")
    b.cyl_z0(0.0, 0.0, 0.16, 0.19, 0.15, 0.18, 8, "lamp_stone")
    b.cyl_z0(0.0, 0.0, 0.34, 0.145, 0.095, 0.42, 8, "lamp_iron")
    b.cyl_z0(0.0, 0.0, 0.74, 0.115, 0.085, 0.08, 8, "lamp_iron")
    # Tapered cast-iron column with decorative mid-collar & capital
    b.cyl_z0(0.0, 0.0, 0.82, 0.072, 0.046, 2.38, 8, "lamp_iron")
    b.cyl_z0(0.0, 0.0, 1.95, 0.072, 0.072, 0.06, 8, "brass")
    b.cyl_z0(0.0, 0.0, 3.16, 0.088, 0.068, 0.09, 8, "lamp_iron")
    # Graceful curved gooseneck arm + decorative iron scroll brace
    b.tube_path(
        [(0.0, 0.0, 3.22), (0.0, -0.10, 3.44), (0.0, -0.26, 3.56), (0.0, -0.40, 3.54), (0.0, -0.42, 3.46)],
        [0.034, 0.028, 0.025, 0.023, 0.022], 6, "lamp_iron",
    )
    b.tube_path(
        [(0.0, -0.05, 2.94), (0.0, -0.16, 3.12), (0.0, -0.24, 3.36), (0.0, -0.30, 3.48)],
        0.014, 5, "lamp_iron",
    )
    # Hanging hexagonal Cairo lantern with brass finial
    b.cyl_z0(0.0, -0.42, 3.16, 0.095, 0.145, 0.26, 6, "lamp_glass")
    b.cyl_z0(0.0, -0.42, 3.12, 0.085, 0.105, 0.04, 6, "lamp_iron")
    b.cyl_z0(0.0, -0.42, 3.42, 0.185, 0.035, 0.11, 6, "lamp_iron")
    b.cyl_z0(0.0, -0.42, 3.53, 0.024, 0.008, 0.07, 6, "brass")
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
    """Crafted Cairo Corniche Ficus tree with beveled sandstone planter, curved trunk/branches, and layered canopy."""
    b = MeshBuilder("CornicheFicusTree")
    # Molded beveled sandstone planter curb + corner pilasters + recessed soil
    b.bevel_box_z0(0.0, 0.0, 0.0, 1.18, 1.18, 0.23, "lamp_stone", bevel=0.022)
    b.bevel_box_z0(0.0, 0.0, 0.22, 1.26, 1.26, 0.055, "kiosk_cream", bevel=0.014)
    b.box_z0(0.0, 0.0, 0.24, 0.96, 0.96, 0.045, "soil_dark")
    # Curved organic main trunk + 3 branching limbs via tube_path
    b.tube_path([(0.0, 0.0, 0.24), (0.03, -0.02, 0.78), (-0.02, 0.02, 1.38), (0.04, 0.0, 1.95)], [0.16, 0.13, 0.11, 0.08], 7, "bark_trunk")
    b.tube_path([(-0.02, 0.02, 1.35), (-0.28, 0.14, 1.85), (-0.52, 0.24, 2.28)], [0.095, 0.07, 0.045], 6, "bark_trunk")
    b.tube_path([(0.02, -0.01, 1.42), (0.30, -0.14, 1.92), (0.52, -0.22, 2.34)], [0.09, 0.068, 0.045], 6, "bark_trunk")
    b.tube_path([(0.01, 0.02, 1.65), (0.06, 0.28, 2.25), (0.10, 0.42, 2.68)], [0.075, 0.055, 0.035], 6, "bark_trunk")
    # Sculpted multi-tiered low-poly foliage canopy
    b.ico(0.0, 0.0, 2.52, 0.88, 1, "foliage_dark", scale=(1.18, 1.12, 0.78))
    b.ico(-0.56, 0.28, 2.40, 0.64, 1, "foliage_mid", scale=(1.08, 0.96, 0.82))
    b.ico(0.58, -0.22, 2.46, 0.66, 1, "foliage_mid", scale=(1.04, 1.06, 0.80))
    b.ico(-0.24, -0.44, 2.58, 0.56, 1, "foliage_mid", scale=(1.02, 0.98, 0.78))
    b.ico(0.10, 0.48, 2.86, 0.60, 1, "foliage_light", scale=(1.10, 0.96, 0.74))
    b.ico(-0.22, -0.28, 2.98, 0.56, 1, "foliage_light", scale=(1.02, 1.00, 0.72))
    b.ico(0.16, 0.04, 3.24, 0.50, 1, "foliage_light", scale=(1.06, 1.02, 0.68))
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
    """Crafted Cairo Corniche bench with curved cast-iron S-scroll frames and contoured beveled slats."""
    b = MeshBuilder("CornicheBench")
    for sx in (-0.64, 0.64):
        # Curved front-to-back cast-iron leg & armrest scroll
        b.tube_path(
            [(sx, -0.22, 0.0), (sx, -0.20, 0.42), (sx, -0.18, 0.62), (sx, 0.04, 0.64), (sx, 0.22, 0.58)],
            [0.030, 0.026, 0.024, 0.024, 0.026], 6, "iron_dark"
        )
        # Rear curved leg continuing into angled backrest support
        b.tube_path(
            [(sx, 0.22, 0.0), (sx, 0.20, 0.42), (sx, 0.25, 0.64), (sx, 0.30, 0.84)],
            [0.030, 0.026, 0.026, 0.024], 6, "iron_dark"
        )
        # Under-seat arch brace
        b.tube_path([(sx, -0.20, 0.36), (sx, 0.0, 0.42), (sx, 0.20, 0.38)], 0.020, 5, "iron_dark")
    # 4 contoured beveled wooden seat slats
    seat_profile = [(-0.18, 0.435, 0.08), (-0.06, 0.43, 0.02), (0.06, 0.435, -0.04), (0.17, 0.45, -0.10)]
    for sy, sz, tilt in seat_profile:
        b.bevel_box_z0(0.0, sy, sz, 1.56, 0.095, 0.036, "wood_warm", bevel=0.008, rot_euler=(tilt, 0.0, 0.0))
    # 3 beveled angled backrest slats
    for sy, sz in ((0.24, 0.58), (0.265, 0.70), (0.29, 0.81)):
        b.bevel_box_z0(0.0, sy, sz, 1.56, 0.038, 0.092, "wood_warm", bevel=0.008, rot_euler=(-0.22, 0.0, 0.0))
    # Center iron spine bar
    b.tube_path([(0.0, -0.18, 0.41), (0.0, 0.18, 0.42), (0.0, 0.28, 0.80)], 0.018, 5, "iron_dark")
    return b.finish(col)

# ---------------------------------------------------------------------------
# Export Pipeline
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    SHARED_MATS.clear()



def build_rooftop_bed(col):
    """Crafted cozy wooden bed with beveled posts, slatted headboard, plump pillow, and draped blanket."""
    b = MeshBuilder("RooftopBed")
    # Turned wooden corner posts with brass finials
    for sx in (-0.96, 0.96):
        for sy in (-0.56, 0.56):
            h = 0.86 if sx < 0 else 0.56
            b.bevel_box_z0(sx, sy, 0.0, 0.085, 0.085, h, "wood_dark", bevel=0.014)
            b.cyl_z0(sx, sy, h, 0.048, 0.025, 0.05, 8, "brass")
    # Beveled side rails & slatted headboard/footboard
    b.bevel_box_z0(0.0, 0.0, 0.18, 1.98, 1.18, 0.13, "wood_warm", bevel=0.015)
    b.bevel_box_z0(-0.96, 0.0, 0.74, 0.06, 1.14, 0.09, "wood_dark", bevel=0.012)
    b.bevel_box_z0(-0.96, 0.0, 0.44, 0.05, 1.12, 0.06, "wood_warm", bevel=0.010)
    for py in (-0.36, -0.12, 0.12, 0.36):
        b.bevel_box_z0(-0.96, py, 0.46, 0.04, 0.06, 0.30, "wood_warm", bevel=0.008)
    b.bevel_box_z0(0.96, 0.0, 0.44, 0.05, 1.12, 0.08, "wood_dark", bevel=0.012)
    # Soft beveled mattress + tucked crimson blanket + plump rounded pillow
    b.bevel_box_z0(0.0, 0.0, 0.30, 1.88, 1.12, 0.19, "bed_mattress", bevel=0.045, segments=2)
    b.bevel_box_z0(0.32, 0.0, 0.44, 1.22, 1.18, 0.09, "bed_blanket", bevel=0.032, segments=2)
    b.bevel_box_z0(-0.24, 0.0, 0.47, 0.18, 1.16, 0.075, "bed_mattress", bevel=0.025, segments=1)
    b.bevel_box_z0(-0.66, 0.0, 0.48, 0.38, 0.76, 0.14, "pillow_white", bevel=0.052, segments=2, rot_euler=(0.0, 0.10, 0.0))
    return b.finish(col)

def build_rooftop_desk(col):
    """Crafted wooden study desk with beveled top, drawers, stacked books, tea cup, and curved brass lamp."""
    b = MeshBuilder("RooftopDesk")
    for sx in (-0.54, 0.54):
        for sy in (-0.30, 0.30):
            b.cyl_z0(sx, sy, 0.0, 0.026, 0.036, 0.70, 6, "wood_dark")
    b.bevel_box_z0(0.0, 0.0, 0.69, 1.22, 0.72, 0.055, "wood_top", bevel=0.014)
    b.bevel_box_z0(0.36, 0.0, 0.35, 0.34, 0.58, 0.34, "wood_warm", bevel=0.012)
    b.bevel_box_z0(0.36, -0.295, 0.56, 0.11, 0.025, 0.025, "brass", bevel=0.005)
    b.bevel_box_z0(0.36, -0.295, 0.42, 0.11, 0.025, 0.025, "brass", bevel=0.005)
    # Open notebook + stacked books + glass tea cup
    b.bevel_box_z0(-0.10, -0.06, 0.745, 0.32, 0.24, 0.025, "pillow_white", bevel=0.006)
    b.bevel_box_z0(0.38, 0.16, 0.745, 0.22, 0.16, 0.035, "kiosk_teal", bevel=0.006, rot_euler=(0.0, 0.0, 0.15))
    b.bevel_box_z0(0.37, 0.16, 0.78, 0.19, 0.14, 0.030, "bed_blanket", bevel=0.006, rot_euler=(0.0, 0.0, -0.10))
    b.cyl_z0(0.24, -0.14, 0.745, 0.036, 0.044, 0.095, 8, "glass_cup")
    # Curved brass gooseneck desk lamp with warm shade
    b.cyl_z0(-0.42, 0.18, 0.745, 0.075, 0.055, 0.032, 8, "brass")
    b.tube_path([(-0.42, 0.18, 0.77), (-0.44, 0.20, 0.96), (-0.36, 0.14, 1.08), (-0.32, 0.10, 1.03)], 0.015, 6, "brass")
    b.cylinder((-0.30, 0.08, 0.98), 0.095, 0.045, 0.11, 8, "lamp_glass", rot_euler=(0.35, 0.25, 0.0))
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
    """Sculpted Egyptian Nile Felucca with lofted wooden hull, lateen yard, billowing sail, and lantern."""
    b = MeshBuilder("NileFelucca")
    # True double-ended curved wooden hull (bow at +X, stern at -X)
    sections = [
        (-1.45, 0.08, 0.28, 0.56),
        (-1.05, 0.34, 0.06, 0.48),
        (-0.35, 0.52, 0.00, 0.44),
        ( 0.45, 0.48, 0.02, 0.46),
        ( 1.15, 0.28, 0.12, 0.54),
        ( 1.58, 0.06, 0.36, 0.68),
    ]
    b.loft_hull(sections, "wood_warm")
    # Dark keel & curved gunwale rails along both sides
    for side in (-1.0, 1.0):
        rail_pts = [(x, side * hw * 1.02, zg + 0.02) for x, hw, _zk, zg in sections]
        b.tube_path(rail_pts, 0.035, 6, "wood_dark")
    # Wooden deck benches & stern rudder tiller
    for bx, bw in ((-0.72, 0.72), (0.05, 0.94), (0.72, 0.72)):
        b.bevel_box_z0(bx, 0.0, 0.38, 0.24, bw, 0.055, "wood_top", bevel=0.012)
    b.tube_path([(-1.42, 0.0, 0.22), (-1.42, 0.0, 0.62), (-1.05, 0.0, 0.64)], [0.03, 0.03, 0.022], 6, "wood_dark")
    # Mast + long angled lateen spar (yard)
    b.tube_path([(0.12, 0.0, 0.36), (0.08, 0.0, 2.15)], [0.048, 0.030], 7, "wood_dark")
    b.tube_path([(1.15, 0.05, 0.88), (0.08, 0.05, 1.98), (-0.98, 0.05, 3.12)], [0.028, 0.034, 0.020], 6, "wood_dark")
    # Smooth billowing triangular lateen sail!
    b.curved_sail((1.08, 0.06, 0.90), (-0.88, 0.06, 0.76), (-0.94, 0.06, 3.06), belly=0.26, color_name="pillow_white", steps=5)
    # Warm glowing brass bow lantern hanging from stempost
    b.tube_path([(1.54, 0.0, 0.66), (1.64, 0.0, 0.78), (1.64, 0.0, 0.68)], 0.016, 5, "iron_dark")
    b.cyl_z0(1.64, 0.0, 0.52, 0.055, 0.065, 0.14, 7, "lamp_glass")
    b.cyl_z0(1.64, 0.0, 0.66, 0.075, 0.02, 0.05, 7, "brass")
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
