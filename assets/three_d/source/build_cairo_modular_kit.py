"""Blender 5.2.x Modular Cairo Rooftop & Building Kit Builder for Kiosk on the Nile.

Generates an editable master .blend file and exports reusable, grid-snapped
metric .glb assets for Godot 4.7.2 (GL Compatibility, 1 unit = 1m, Y-up glTF).

Art direction (Owner-specified):
  - Aged white Egyptian baladi floor tiles (baladi_tile_white.png)
  - Beautified warm Cairo lime plaster interior & exterior (ZERO exposed red brick)
  - Heritage green louvered wooden shish windows & balcony doors (cairo_shish_wood.png)
  - Reusable modular architecture + cozy Egyptian props (kanaba, classic bed, buckets)

Coordinate convention:
  - Blender +X -> Godot +X
  - Blender +Z -> Godot +Y (vertical height; base rests at Z=0)
  - Blender -Y -> Godot +Z (front / interior / camera-facing)

Run:
  blender --background --python assets/three_d/source/build_cairo_modular_kit.py
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "textures"))
EXPORT_DIR = os.path.normpath(os.path.join(SCRIPT_DIR, "..", "modular"))
BLEND_OUT = os.path.join(SCRIPT_DIR, "cairo_modular_kit.blend")
PALETTE_PNG = os.path.join(SCRIPT_DIR, "cairo_modular_palette.png")

ATLAS_DIM = 8

# Warm early-2000s Cairo modular palette (props, wood, iron, brass, fabrics, buckets)
PALETTE_LIST = [
    ("wood_walnut",      "#563822"),
    ("wood_warm",        "#7d5434"),
    ("wood_light",       "#a67c52"),
    ("shish_green",      "#2e5d54"),
    ("shish_dark",       "#1f433c"),
    ("shish_hi",         "#3f756a"),
    ("plaster_cream",    "#e2d8c5"),
    ("plaster_trim",     "#ebe3d4"),
    ("plaster_ext",      "#cbb696"),
    ("limestone_sill",   "#d6cab4"),
    ("baladi_baseboard", "#cfc8b9"),
    ("iron_cream",       "#ddd5c4"),
    ("iron_dark",        "#2a3338"),
    ("brass_knob",       "#c4963e"),
    ("kanaba_crimson",   "#8e362c"),
    ("kanaba_ochre",     "#c48a3e"),
    ("kanaba_pattern",   "#6b251e"),
    ("mattress_ivory",   "#e4ddd0"),
    ("pillow_white",     "#f2ede3"),
    ("blanket_terra",    "#9c4a35"),
    ("blanket_stripe",   "#d19d56"),
    ("galv_metal",       "#9ea6ab"),
    ("galv_rim",         "#bcc3c7"),
    ("galv_dark",        "#6c747a"),
    ("bucket_teal",      "#2e7d8c"),
    ("bucket_teal_hi",   "#4598a8"),
    ("bucket_handle",    "#d8d4c8"),
    ("glass_pane",       "#364c54"),
]
PALETTE_INDEX = {name: i for i, (name, _) in enumerate(PALETTE_LIST)}


def hex_to_srgb_rgba(hex_str):
    h = hex_str.lstrip("#")
    return (
        int(h[0:2], 16) / 255.0,
        int(h[2:4], 16) / 255.0,
        int(h[4:6], 16) / 255.0,
        1.0,
    )


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def build_palette_image():
    img = bpy.data.images.new("CairoModularPalette", width=ATLAS_DIM, height=ATLAS_DIM, alpha=True)
    img.colorspace_settings.name = "sRGB"
    pixels = [0.5, 0.5, 0.5, 1.0] * (ATLAS_DIM * ATLAS_DIM)
    for idx, (_, hx) in enumerate(PALETTE_LIST):
        r, g, b, a = hex_to_srgb_rgba(hx)
        x = idx % ATLAS_DIM
        y = idx // ATLAS_DIM
        off = (y * ATLAS_DIM + x) * 4
        pixels[off:off + 4] = [r, g, b, a]
    img.pixels.foreach_set(pixels)
    img.filepath_raw = PALETTE_PNG
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def make_textured_material(name, img_path, roughness=0.90, metallic=0.0, image_obj=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic

    tex = nt.nodes.new("ShaderNodeTexImage")
    if image_obj is not None:
        tex.image = image_obj
    else:
        img = bpy.data.images.load(img_path, check_existing=True)
        img.pack()
        tex.image = img
    tex.interpolation = "Closest"

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def init_materials():
    pal_img = build_palette_image()
    return {
        "palette": make_textured_material("Mat_CairoPalette", None, roughness=0.88, metallic=0.0, image_obj=pal_img),
        "metal": make_textured_material("Mat_CairoMetal", None, roughness=0.42, metallic=0.55, image_obj=pal_img),
        "baladi": make_textured_material("Mat_BaladiTileWhite", os.path.join(TEX_DIR, "baladi_tile_white.png"), roughness=0.82),
        "plaster_int": make_textured_material("Mat_CairoPlasterInt", os.path.join(TEX_DIR, "cairo_plaster_interior.png"), roughness=0.94),
        "plaster_ext": make_textured_material("Mat_CairoPlasterExt", os.path.join(TEX_DIR, "cairo_plaster_exterior.png"), roughness=0.95),
        "shish": make_textured_material("Mat_CairoShishWood", os.path.join(TEX_DIR, "cairo_shish_wood.png"), roughness=0.86),
        "shish_tintable": make_textured_material("Mat_CairoShishTintable", os.path.join(TEX_DIR, "cairo_shish_wood.png"), roughness=0.86),
    }


def palette_uv(color_name):
    idx = PALETTE_INDEX[color_name]
    x = idx % ATLAS_DIM
    y = idx // ATLAS_DIM
    # Blender image.pixels is bottom-up, while glTF/Godot UV v=0 is top-down
    return ((x + 0.5) / ATLAS_DIM, (y + 0.5) / ATLAS_DIM)


def create_mesh_object(name, bm, mat_list, collection):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in mat_list:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj


def add_palette_box(bm, uv_layer, center, size, color_name, mat_idx=0, rot_euler=(0.0, 0.0, 0.0), bevel_amt=0.0):
    mat_rot = Matrix.Identity(4)
    if any(abs(a) > 1e-6 for a in rot_euler):
        mat_rot = (
            Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
    scale_m = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    trans_m = Matrix.Translation(center)
    xform = trans_m @ mat_rot @ scale_m

    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
    verts = ret["verts"]
    vset = set(verts)
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]

    if bevel_amt > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel_amt, segments=1, affect="EDGES", clamp_overlap=True)
        faces = [f for f in (set(faces) | set(bev.get("faces", []))) if f.is_valid]

    u, v = palette_uv(color_name)
    for f in faces:
        f.material_index = mat_idx
        for loop in f.loops:
            loop[uv_layer].uv = (u, v)


def add_textured_box(bm, uv_layer, center, size, mat_idx, tile_meters=8.0, rot_euler=(0.0, 0.0, 0.0)):
    """Adds a box with world-scale box-projected UVs (16 px/m when tile_meters=8.0 on 64x64)."""
    mat_rot = Matrix.Identity(4)
    if any(abs(a) > 1e-6 for a in rot_euler):
        mat_rot = (
            Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
    scale_m = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    trans_m = Matrix.Translation(center)
    xform = trans_m @ mat_rot @ scale_m

    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
    vset = set(ret["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x / tile_meters, co.y / tile_meters
            elif ay >= ax:
                u, v = co.x / tile_meters, co.z / tile_meters
            else:
                u, v = co.y / tile_meters, co.z / tile_meters
            loop[uv_layer].uv = (u, v)


def add_palette_cylinder(bm, uv_layer, center, r1, r2, depth, segments, color_name, mat_idx=0, rot_euler=(0.0, 0.0, 0.0), cap_ends=True):
    mat_rot = Matrix.Identity(4)
    if any(abs(a) > 1e-6 for a in rot_euler):
        mat_rot = (
            Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
    xform = Matrix.Translation(center) @ mat_rot
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
        matrix=xform,
    )
    vset = set(ret["verts"])
    u, v = palette_uv(color_name)
    for f in bm.faces:
        if all(vt in vset for vt in f.verts):
            f.material_index = mat_idx
            for loop in f.loops:
                loop[uv_layer].uv = (u, v)


def add_palette_uv_sphere(bm, uv_layer, center, radius, color_name, mat_idx=0, scale=(1.0, 1.0, 1.0)):
    xform = Matrix.Translation(center) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    ret = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=radius, matrix=xform)
    vset = set(ret["verts"])
    u, v = palette_uv(color_name)
    for f in bm.faces:
        if all(vt in vset for vt in f.verts):
            f.material_index = mat_idx
            for loop in f.loops:
                loop[uv_layer].uv = (u, v)


def make_collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def export_collection_glb(col, filename):
    os.makedirs(EXPORT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in col.objects:
        obj.select_set(True)
    out_path = os.path.join(EXPORT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"GLB_EXPORTED {filename} ({os.path.getsize(out_path)} bytes)")


# ===========================================================================
# 1. MODULAR FLOOR TILE: Aged White Baladi Floor Tile (1.0 x 1.0 m)
# ===========================================================================
def build_mod_floor_baladi(mats):
    col = make_collection("mod_floor_baladi")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    add_textured_box(bm, uv, (0.0, 0.0, 0.02), (1.0, 1.0, 0.04), mat_idx=0, tile_meters=8.0)
    create_mesh_object("mod_floor_baladi", bm, [mats["baladi"]], col)
    export_collection_glb(col, "mod_floor_baladi.glb")


# ===========================================================================
# 2. MODULAR SOLID PLASTERED WALL (1.0 m wide x 2.6 m tall x 0.18 m thick)
#    Interior warm cream plaster + baladi baseboard + exterior Cairo plaster
# ===========================================================================
def build_mod_wall_plaster(mats):
    col = make_collection("mod_wall_plaster")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # mat indices: 0=plaster_int, 1=plaster_ext, 2=palette
    # Interior half (faces -Y -> Godot +Z)
    add_textured_box(bm, uv, (0.0, -0.045, 1.30), (1.0, 0.09, 2.60), mat_idx=0, tile_meters=8.0)
    # Exterior half (faces +Y -> Godot -Z)
    add_textured_box(bm, uv, (0.0, 0.045, 1.30), (1.0, 0.09, 2.60), mat_idx=1, tile_meters=8.0)
    # Interior baladi ceramic baseboard (وزرة)
    add_palette_box(bm, uv, (0.0, -0.098, 0.075), (1.0, 0.018, 0.15), "baladi_baseboard", mat_idx=2)
    # Clean interior plaster ceiling trim
    add_palette_box(bm, uv, (0.0, -0.10, 2.54), (1.0, 0.024, 0.09), "plaster_trim", mat_idx=2)
    # Exterior subtle architectural cornice trim
    add_palette_box(bm, uv, (0.0, 0.102, 2.52), (1.0, 0.032, 0.12), "limestone_sill", mat_idx=2)
    create_mesh_object("mod_wall_plaster", bm, [mats["plaster_int"], mats["plaster_ext"], mats["palette"]], col)
    export_collection_glb(col, "mod_wall_plaster.glb")


# ===========================================================================
# 3. MODULAR SHISH WINDOW WALL (1.5 m wide x 2.6 m tall x 0.18 m thick)
#    Real recessed window opening, limestone sill, carved wooden frame,
#    and two 3D louvered green shish shutter leaves swung outward.
# ===========================================================================
def add_shish_shutter_leaf(bm, uv, hinge_pos, leaf_w, leaf_h, thick, open_angle_rad, side, shish_mat_idx, pal_mat_idx):
    """Builds a real 3D framed shutter leaf with angled louvered wooden slats."""
    # Local coordinates: x from 0 to side*leaf_w, z from -leaf_h/2 to +leaf_h/2
    rot = Matrix.Rotation(open_angle_rad, 4, "Z")
    base_m = Matrix.Translation(hinge_pos) @ rot

    def local_box(lx, ly, lz, sx, sy, sz, color_name, mat_idx, tile_m=None):
        p = base_m @ Vector((lx, ly, lz))
        if tile_m is not None:
            add_textured_box(bm, uv, p, (sx, sy, sz), mat_idx=mat_idx, tile_meters=tile_m, rot_euler=(0.0, 0.0, open_angle_rad))
        else:
            add_palette_box(bm, uv, p, (sx, sy, sz), color_name, mat_idx=mat_idx, rot_euler=(0.0, 0.0, open_angle_rad))

    mid_x = side * leaf_w * 0.5
    stile_w = 0.055
    rail_h = 0.065
    # Left & right vertical stiles
    local_box(side * (stile_w * 0.5), 0.0, 0.0, stile_w, thick, leaf_h, "shish_dark", pal_mat_idx)
    local_box(side * (leaf_w - stile_w * 0.5), 0.0, 0.0, stile_w, thick, leaf_h, "shish_dark", pal_mat_idx)
    # Top, middle, and bottom horizontal rails
    local_box(mid_x, 0.0, leaf_h * 0.5 - rail_h * 0.5, leaf_w, thick, rail_h, "shish_dark", pal_mat_idx)
    local_box(mid_x, 0.0, 0.0, leaf_w, thick, rail_h * 0.85, "shish_dark", pal_mat_idx)
    local_box(mid_x, 0.0, -leaf_h * 0.5 + rail_h * 0.5, leaf_w, thick, rail_h, "shish_dark", pal_mat_idx)
    # Louvered shish inner panels (textured with cairo_shish_wood.png)
    inner_w = max(0.08, leaf_w - stile_w * 2.0 + 0.01)
    panel_h = (leaf_h - rail_h * 3.0) * 0.5
    local_box(mid_x, 0.0, leaf_h * 0.25, inner_w, thick * 0.65, panel_h, None, shish_mat_idx, tile_m=1.2)
    local_box(mid_x, 0.0, -leaf_h * 0.25, inner_w, thick * 0.65, panel_h, None, shish_mat_idx, tile_m=1.2)
    # Crisp 3D protruding horizontal louver ribs for strong silhouette & shadow readability
    for half_z in [-leaf_h * 0.25, leaf_h * 0.25]:
        for s_i in range(-2, 3):
            sz_pos = half_z + s_i * (panel_h * 0.18)
            local_box(mid_x, -thick * 0.25, sz_pos, inner_w * 0.94, thick * 0.55, 0.018, "shish_hi", pal_mat_idx)


def build_mod_wall_window_shish(mats):
    col = make_collection("mod_wall_window_shish")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # mat indices: 0=plaster_int, 1=plaster_ext, 2=shish, 3=palette

    total_w = 1.50
    h = 2.60
    win_w = 1.14
    wy0, wy1 = 0.90, 2.12
    side_w = (total_w - win_w) * 0.5  # 0.18m piers each side

    def plaster_block(cx, cz, sx, sz):
        add_textured_box(bm, uv, (cx, -0.045, cz), (sx, 0.09, sz), mat_idx=0, tile_meters=8.0)
        add_textured_box(bm, uv, (cx, 0.045, cz), (sx, 0.09, sz), mat_idx=1, tile_meters=8.0)

    # Left & right wall piers + below sill + above lintel
    plaster_block(-(win_w * 0.5 + side_w * 0.5), h * 0.5, side_w, h)
    plaster_block((win_w * 0.5 + side_w * 0.5), h * 0.5, side_w, h)
    plaster_block(0.0, wy0 * 0.5, win_w, wy0)
    plaster_block(0.0, wy1 + (h - wy1) * 0.5, win_w, h - wy1)

    # Interior baladi baseboard + ceiling trim + exterior cornice
    add_palette_box(bm, uv, (0.0, -0.098, 0.075), (total_w, 0.018, 0.15), "baladi_baseboard", mat_idx=3)
    add_palette_box(bm, uv, (0.0, -0.10, 2.54), (total_w, 0.024, 0.09), "plaster_trim", mat_idx=3)
    add_palette_box(bm, uv, (0.0, 0.102, 2.52), (total_w, 0.032, 0.12), "limestone_sill", mat_idx=3)

    win_h = wy1 - wy0
    win_mid_z = (wy0 + wy1) * 0.5

    # Protruding sculpted limestone sill (عتبة شباك) & clean lintel molding
    add_palette_box(bm, uv, (0.0, 0.0, wy0 + 0.025), (win_w + 0.22, 0.30, 0.07), "limestone_sill", mat_idx=3, bevel_amt=0.01)
    add_palette_box(bm, uv, (0.0, -0.098, wy1 + 0.045), (win_w + 0.22, 0.045, 0.07), "plaster_trim", mat_idx=3, bevel_amt=0.008)

    # Deep recessed Egyptian painted heritage-green outer casing + warm walnut inner architrave (حلق شباك)
    add_palette_box(bm, uv, (0.0, 0.0, wy1 - 0.032), (win_w + 0.06, 0.22, 0.068), "shish_dark", mat_idx=3)
    add_palette_box(bm, uv, (-win_w * 0.5 + 0.032, 0.0, win_mid_z), (0.068, 0.22, win_h), "shish_dark", mat_idx=3)
    add_palette_box(bm, uv, (win_w * 0.5 - 0.032, 0.0, win_mid_z), (0.068, 0.22, win_h), "shish_dark", mat_idx=3)
    # Interior decorative wooden surround trim framing the opening cleanly
    add_palette_box(bm, uv, (-win_w * 0.5 - 0.015, -0.098, win_mid_z), (0.055, 0.028, win_h + 0.06), "wood_walnut", mat_idx=3)
    add_palette_box(bm, uv, (win_w * 0.5 + 0.015, -0.098, win_mid_z), (0.055, 0.028, win_h + 0.06), "wood_walnut", mat_idx=3)
    add_palette_box(bm, uv, (0.0, -0.098, wy1 + 0.015), (win_w + 0.14, 0.028, 0.055), "wood_walnut", mat_idx=3)

    # Upper fixed decorative transom bar (شراعة علوية)
    transom_z = wy1 - 0.26
    add_palette_box(bm, uv, (0.0, -0.01, transom_z), (win_w - 0.08, 0.12, 0.048), "shish_dark", mat_idx=3)
    # Small louvered transom grilles above the main shutters
    add_textured_box(bm, uv, (0.0, 0.01, (transom_z + wy1 - 0.04) * 0.5), (win_w - 0.12, 0.038, 0.18), mat_idx=2, tile_meters=1.1)

    # Two authentic 3D louvered green shish shutter leaves hinged on the EXTERIOR side (+Y -> Godot -Z)
    # Swung OUTWARD (~126 deg) so the tight interior room stays 100% clear while shutters frame the exterior!
    shutter_h = (transom_z - wy0) - 0.08
    shutter_mid_z = (wy0 + 0.04 + transom_z - 0.03) * 0.5
    leaf_w = (win_w - 0.14) * 0.48
    add_shish_shutter_leaf(
        bm, uv,
        Vector((-win_w * 0.5 + 0.055, 0.082, shutter_mid_z)),
        leaf_w, shutter_h, 0.042, math.radians(126.0), 1.0, 2, 3
    )
    add_shish_shutter_leaf(
        bm, uv,
        Vector((win_w * 0.5 - 0.055, 0.082, shutter_mid_z)),
        leaf_w, shutter_h, 0.042, math.radians(-126.0), -1.0, 2, 3
    )

    # Subtle brass window hook/latch on exterior sill
    add_palette_box(bm, uv, (-win_w * 0.5 - 0.04, 0.12, wy0 + 0.06), (0.022, 0.024, 0.04), "brass_knob", mat_idx=3)

    create_mesh_object("mod_wall_window_shish", bm, [mats["plaster_int"], mats["plaster_ext"], mats["shish"], mats["palette"]], col)
    export_collection_glb(col, "mod_wall_window_shish.glb")


# ===========================================================================
# 4. MODULAR PLASTERED PARAPET WALL (2.0 m wide x 0.95 m tall x 0.24 m thick)
# ===========================================================================
def build_mod_parapet_plaster(mats):
    col = make_collection("mod_parapet_plaster")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # 0=plaster_ext, 1=palette
    add_textured_box(bm, uv, (0.0, 0.0, 0.44), (2.0, 0.22, 0.88), mat_idx=0, tile_meters=8.0)
    # Recessed decorative plaster panel reveal on inner face
    add_palette_box(bm, uv, (0.0, -0.114, 0.46), (1.72, 0.016, 0.54), "plaster_cream", mat_idx=1)
    # Stepped limestone coping cap on top (طربوش سور)
    add_palette_box(bm, uv, (0.0, 0.0, 0.915), (2.02, 0.29, 0.075), "limestone_sill", mat_idx=1, bevel_amt=0.01)
    # Subtle end pilaster cap
    add_palette_box(bm, uv, (-0.96, 0.0, 0.48), (0.10, 0.26, 0.96), "plaster_trim", mat_idx=1)
    create_mesh_object("mod_parapet_plaster", bm, [mats["plaster_ext"], mats["palette"]], col)
    export_collection_glb(col, "mod_parapet_plaster.glb")


# ===========================================================================
# 5. MODULAR CAIRO APARTMENT BALCONY WITH SHISH DOORS (for 4-story facade)
# ===========================================================================
def build_mod_balcony_cairo(mats):
    col = make_collection("mod_balcony_cairo")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # 0=plaster_ext, 1=shish, 2=palette
    # Balcony concrete slab protruding forward (-Y -> Godot +Z)
    add_palette_box(bm, uv, (0.0, -0.36, 0.08), (2.05, 0.74, 0.16), "limestone_sill", mat_idx=2, bevel_amt=0.012)
    # Decorative architectural corbels underneath slab
    for cx in [-0.72, 0.0, 0.72]:
        add_palette_box(bm, uv, (cx, -0.26, -0.07), (0.14, 0.48, 0.16), "plaster_trim", mat_idx=2, bevel_amt=0.01)

    # Low plastered curb + classic dark wrought-iron Cairo railing
    add_palette_box(bm, uv, (0.0, -0.68, 0.24), (2.02, 0.09, 0.18), "plaster_trim", mat_idx=2)
    # Top handrail (front + 2 sides)
    add_palette_box(bm, uv, (0.0, -0.69, 0.96), (2.04, 0.055, 0.045), "iron_dark", mat_idx=2)
    add_palette_box(bm, uv, (-0.99, -0.35, 0.96), (0.055, 0.72, 0.045), "iron_dark", mat_idx=2)
    add_palette_box(bm, uv, (0.99, -0.35, 0.96), (0.055, 0.72, 0.045), "iron_dark", mat_idx=2)
    # Bottom rail
    add_palette_box(bm, uv, (0.0, -0.69, 0.37), (2.00, 0.035, 0.03), "iron_dark", mat_idx=2)
    # Vertical iron pickets (front)
    for i in range(-6, 7):
        add_palette_box(bm, uv, (i * 0.155, -0.69, 0.66), (0.022, 0.022, 0.60), "iron_dark", mat_idx=2)
    # Side pickets
    for sx in [-0.99, 0.99]:
        for j in range(1, 5):
            add_palette_box(bm, uv, (sx, -j * 0.16, 0.66), (0.022, 0.022, 0.60), "iron_dark", mat_idx=2)

    # Recessed tall double green shish French doors against facade (y=0.0)
    add_palette_box(bm, uv, (0.0, -0.02, 1.15), (1.36, 0.10, 2.02), "wood_walnut", mat_idx=2)
    add_textured_box(bm, uv, (-0.31, -0.05, 1.15), (0.56, 0.05, 1.88), mat_idx=1, tile_meters=1.4)
    add_textured_box(bm, uv, (0.31, -0.05, 1.15), (0.56, 0.05, 1.88), mat_idx=1, tile_meters=1.4)
    # Center wooden door stile & lintel cornice
    add_palette_box(bm, uv, (0.0, -0.06, 1.15), (0.06, 0.07, 1.92), "shish_dark", mat_idx=2)
    add_palette_box(bm, uv, (0.0, -0.06, 2.22), (1.56, 0.18, 0.11), "limestone_sill", mat_idx=2, bevel_amt=0.01)

    create_mesh_object("mod_balcony_cairo", bm, [mats["plaster_ext"], mats["shish"], mats["palette"]], col)
    export_collection_glb(col, "mod_balcony_cairo.glb")


# ===========================================================================
# 6. PROP: EGYPTIAN KANABA (كنبة بلدي / صالون مصري دافئ) 1.55 x 0.74 x 0.86 m
# ===========================================================================
def build_prop_kanaba(mats):
    col = make_collection("prop_kanaba")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Four turned dark-walnut legs
    for lx in [-0.70, 0.70]:
        for ly in [-0.29, 0.29]:
            add_palette_cylinder(bm, uv, (lx, ly, 0.12), 0.032, 0.042, 0.24, 8, "wood_walnut")

    # Carved wooden base apron & lower rails
    add_palette_box(bm, uv, (0.0, 0.0, 0.26), (1.48, 0.66, 0.10), "wood_walnut", bevel_amt=0.012)
    add_palette_box(bm, uv, (0.0, -0.325, 0.26), (1.36, 0.025, 0.05), "wood_warm")

    # Sculpted wooden side armrests with vertical spindles
    for side in [-1.0, 1.0]:
        ax = side * 0.72
        # Front & back upright posts
        add_palette_box(bm, uv, (ax, -0.29, 0.44), (0.065, 0.065, 0.40), "wood_walnut", bevel_amt=0.008)
        add_palette_box(bm, uv, (ax, 0.29, 0.56), (0.065, 0.065, 0.64), "wood_walnut", bevel_amt=0.008)
        # Wide rounded wooden armrest cap
        add_palette_box(bm, uv, (ax, -0.02, 0.63), (0.095, 0.66, 0.055), "wood_warm", bevel_amt=0.014)
        # Side wooden spindles
        for sy in [-0.15, 0.0, 0.15]:
            add_palette_cylinder(bm, uv, (ax, sy, 0.45), 0.015, 0.015, 0.34, 6, "wood_light")

    # Backrest wooden frame & sculpted crest rail
    add_palette_box(bm, uv, (0.0, 0.30, 0.60), (1.46, 0.055, 0.54), "wood_walnut", bevel_amt=0.01)
    add_palette_box(bm, uv, (0.0, 0.30, 0.87), (1.50, 0.075, 0.07), "wood_warm", bevel_amt=0.016)
    add_palette_box(bm, uv, (0.0, 0.30, 0.91), (0.72, 0.072, 0.05), "wood_warm", bevel_amt=0.014)

    # Plush 2-segment crimson woven seat cushions
    for sx in [-0.34, 0.34]:
        add_palette_box(bm, uv, (sx, -0.02, 0.39), (0.66, 0.60, 0.15), "kanaba_crimson", bevel_amt=0.032)
        # Warm ochre decorative seat trim band
        add_palette_box(bm, uv, (sx, -0.30, 0.39), (0.60, 0.03, 0.04), "kanaba_ochre", bevel_amt=0.006)

    # Cozy backrest cushions (slightly reclined)
    for sx in [-0.34, 0.34]:
        add_palette_box(bm, uv, (sx, 0.20, 0.64), (0.64, 0.15, 0.36), "kanaba_crimson", rot_euler=(math.radians(-10.0), 0.0, 0.0), bevel_amt=0.032)
        add_palette_box(bm, uv, (sx, 0.13, 0.64), (0.36, 0.04, 0.18), "kanaba_pattern", rot_euler=(math.radians(-10.0), 0.0, 0.0), bevel_amt=0.008)

    # Two classic cylindrical Egyptian side bolster cushions (مخدات أسطوانية)
    for side in [-1.0, 1.0]:
        add_palette_cylinder(
            bm, uv, (side * 0.57, 0.02, 0.52), 0.09, 0.09, 0.44, 10, "kanaba_ochre",
            rot_euler=(math.radians(90.0), 0.0, 0.0)
        )

    create_mesh_object("prop_kanaba", bm, [mats["palette"]], col)
    export_collection_glb(col, "prop_kanaba.glb")


# ===========================================================================
# 7. PROP: CLASSIC EGYPTIAN BED (سرير مصري كلاسيكي) 1.30 x 2.00 x 1.08 m
# ===========================================================================
def build_prop_bed_cairo(mats):
    col = make_collection("prop_bed_cairo")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # 0=palette, 1=metal

    # 4 Vintage painted cream wrought-iron corner posts + brass knobs
    for px in [-0.61, 0.61]:
        # Headboard posts (+Y = 0.96, taller)
        add_palette_cylinder(bm, uv, (px, 0.96, 0.52), 0.026, 0.026, 1.04, 8, "iron_cream", mat_idx=0)
        add_palette_uv_sphere(bm, uv, (px, 0.96, 1.06), 0.044, "brass_knob", mat_idx=1)
        # Footboard posts (-Y = -0.96, shorter)
        add_palette_cylinder(bm, uv, (px, -0.96, 0.38), 0.026, 0.026, 0.76, 8, "iron_cream", mat_idx=0)
        add_palette_uv_sphere(bm, uv, (px, -0.96, 0.78), 0.040, "brass_knob", mat_idx=1)

    # Headboard rails & vertical iron bars
    add_palette_box(bm, uv, (0.0, 0.96, 0.96), (1.22, 0.036, 0.036), "iron_cream", mat_idx=0, bevel_amt=0.008)
    add_palette_box(bm, uv, (0.0, 0.96, 0.58), (1.22, 0.032, 0.032), "iron_cream", mat_idx=0)
    for bx in [-0.42, -0.21, 0.0, 0.21, 0.42]:
        add_palette_cylinder(bm, uv, (bx, 0.96, 0.77), 0.013, 0.013, 0.38, 6, "iron_cream", mat_idx=0)
    # Brass decorative medallion in headboard center
    add_palette_uv_sphere(bm, uv, (0.0, 0.96, 0.78), 0.055, "brass_knob", mat_idx=1, scale=(1.0, 0.45, 1.0))

    # Footboard rails & vertical bars
    add_palette_box(bm, uv, (0.0, -0.96, 0.70), (1.22, 0.034, 0.034), "iron_cream", mat_idx=0, bevel_amt=0.008)
    add_palette_box(bm, uv, (0.0, -0.96, 0.42), (1.22, 0.030, 0.030), "iron_cream", mat_idx=0)
    for bx in [-0.42, -0.21, 0.0, 0.21, 0.42]:
        add_palette_cylinder(bm, uv, (bx, -0.96, 0.56), 0.012, 0.012, 0.28, 6, "iron_cream", mat_idx=0)

    # Warm wooden side bed-frame rails
    add_palette_box(bm, uv, (0.0, 0.0, 0.30), (1.24, 1.92, 0.12), "wood_warm", mat_idx=0, bevel_amt=0.01)

    # Plump ivory mattress
    add_palette_box(bm, uv, (0.0, 0.0, 0.45), (1.18, 1.84, 0.20), "mattress_ivory", mat_idx=0, bevel_amt=0.038)

    # Soft white sleeping pillow (slightly tilted against headboard)
    add_palette_box(bm, uv, (0.0, 0.68, 0.61), (0.76, 0.36, 0.14), "pillow_white", mat_idx=0, rot_euler=(math.radians(16.0), 0.0, 0.0), bevel_amt=0.045)

    # Folded cozy Egyptian terracotta blanket draped over the lower half
    add_palette_box(bm, uv, (0.0, -0.36, 0.56), (1.22, 1.12, 0.065), "blanket_terra", mat_idx=0, bevel_amt=0.02)
    # Blanket overhang folds on left & right sides
    add_palette_box(bm, uv, (-0.60, -0.36, 0.44), (0.045, 1.10, 0.24), "blanket_terra", mat_idx=0, bevel_amt=0.014)
    add_palette_box(bm, uv, (0.60, -0.36, 0.44), (0.045, 1.10, 0.24), "blanket_terra", mat_idx=0, bevel_amt=0.014)
    # Woven ochre stripe across the blanket
    add_palette_box(bm, uv, (0.0, -0.18, 0.596), (1.20, 0.14, 0.016), "blanket_stripe", mat_idx=0)

    create_mesh_object("prop_bed_cairo", bm, [mats["palette"], mats["metal"]], col)
    export_collection_glb(col, "prop_bed_cairo.glb")


# ===========================================================================
# 8. PROP: GALVANIZED METAL BUCKET (جردل صاج مجلفن) 0.30m dia x 0.32m tall
# ===========================================================================
def build_prop_bucket_galvanized(mats):
    col = make_collection("prop_bucket_galvanized")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # 0=metal, 1=palette
    # Main tapered galvanized body
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.155), 0.115, 0.152, 0.31, 12, "galv_metal", mat_idx=0)
    # Subtle recessed dark interior top
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.305), 0.136, 0.138, 0.018, 12, "galv_dark", mat_idx=0)
    # Rolled top rim & two stiffening ribs
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.308), 0.157, 0.158, 0.022, 12, "galv_rim", mat_idx=0)
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.21), 0.143, 0.145, 0.016, 12, "galv_rim", mat_idx=0)
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.10), 0.130, 0.132, 0.016, 12, "galv_rim", mat_idx=0)
    # Side ears + arched wire handle resting slightly tilted
    for sx in [-0.158, 0.158]:
        add_palette_box(bm, uv, (sx, 0.0, 0.29), (0.022, 0.036, 0.042), "galv_dark", mat_idx=0)
    # Segmented curved bail handle resting to one side
    segs = 8
    r_h = 0.162
    tilt = math.radians(38.0)
    for i in range(segs):
        a0 = math.pi * (i / segs)
        a1 = math.pi * ((i + 1) / segs)
        am = (a0 + a1) * 0.5
        p_local = Vector((math.cos(am) * r_h, math.sin(am) * r_h * math.sin(tilt), 0.295 + math.sin(am) * r_h * math.cos(tilt)))
        seg_len = r_h * (math.pi / segs) * 1.08
        add_palette_box(bm, uv, p_local, (seg_len, 0.012, 0.012), "galv_dark", mat_idx=0, rot_euler=(tilt, -(am - math.pi * 0.5), 0.0))

    create_mesh_object("prop_bucket_galvanized", bm, [mats["metal"], mats["palette"]], col)
    export_collection_glb(col, "prop_bucket_galvanized.glb")


# ===========================================================================
# 9. PROP: VINTAGE EGYPTIAN PLASTIC BUCKET (جردل بلاستيك مصري)
# ===========================================================================
def build_prop_bucket_plastic(mats):
    col = make_collection("prop_bucket_plastic")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # Main tapered turquoise plastic bucket body
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.145), 0.112, 0.148, 0.29, 12, "bucket_teal")
    # Inner dark recess
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.286), 0.132, 0.134, 0.016, 12, "shish_dark")
    # Molded thick upper lip
    add_palette_cylinder(bm, uv, (0.0, 0.0, 0.285), 0.154, 0.156, 0.028, 12, "bucket_teal_hi")
    # Cream plastic handle folded neatly along the front rim
    segs = 8
    r_h = 0.160
    tilt = math.radians(62.0)
    for i in range(segs):
        a0 = math.pi * (i / segs)
        a1 = math.pi * ((i + 1) / segs)
        am = (a0 + a1) * 0.5
        p_local = Vector((math.cos(am) * r_h, -math.sin(am) * r_h * math.sin(tilt), 0.275 + math.sin(am) * r_h * math.cos(tilt)))
        seg_len = r_h * (math.pi / segs) * 1.08
        add_palette_box(bm, uv, p_local, (seg_len, 0.014, 0.014), "bucket_handle", rot_euler=(-tilt, -(am - math.pi * 0.5), 0.0))

    create_mesh_object("prop_bucket_plastic", bm, [mats["palette"]], col)
    export_collection_glb(col, "prop_bucket_plastic.glb")



# ===========================================================================
# 10. MODULAR FACADE SHISH WINDOW (for neighboring Cairo buildings & apartments)
#     Replaces primitive flat boxes with real 3D limestone sill, casing, and
#     louvered shish shutters (1.20m wide x 1.48m tall).
# ===========================================================================
def build_mod_facade_window_shish(mats):
    col = make_collection("mod_facade_window_shish")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # 0=palette (neutral white/tintable via MultiMesh or base), 1=palette (frame/sill)
    w, h = 1.16, 1.44
    # Protruding limestone sill & top cornice header (centered at Z=0, facing -Y -> Godot +Z)
    add_palette_box(bm, uv, (0.0, -0.06, -h * 0.5 - 0.03), (w + 0.22, 0.20, 0.075), "limestone_sill", mat_idx=1, bevel_amt=0.008)
    add_palette_box(bm, uv, (0.0, -0.04, h * 0.5 + 0.035), (w + 0.20, 0.14, 0.075), "plaster_trim", mat_idx=1, bevel_amt=0.008)
    # Recessed dark wooden frame surround
    add_palette_box(bm, uv, (0.0, -0.02, h * 0.5 - 0.03), (w + 0.04, 0.10, 0.06), "wood_walnut", mat_idx=1)
    add_palette_box(bm, uv, (0.0, -0.02, -h * 0.5 + 0.03), (w + 0.04, 0.10, 0.06), "wood_walnut", mat_idx=1)
    add_palette_box(bm, uv, (-w * 0.5 + 0.03, -0.02, 0.0), (0.06, 0.10, h), "wood_walnut", mat_idx=1)
    add_palette_box(bm, uv, (w * 0.5 - 0.03, -0.02, 0.0), (0.06, 0.10, h), "wood_walnut", mat_idx=1)
    # Recessed dark interior glass backing
    add_palette_box(bm, uv, (0.0, 0.01, 0.0), (w - 0.10, 0.04, h - 0.10), "glass_pane", mat_idx=1)
    # Two sculpted 3D louvered shish shutter leaves (white-base mat_idx=0 so MultiMesh colors tint them!)
    # Use pillow_white on mat_idx=0 so vertex/instance color multiplication gives crisp varied shutter hues!
    for side in [-1.0, 1.0]:
        lx = side * (w * 0.24)
        lw = w * 0.44
        lh = h - 0.12
        # Shutter leaf perimeter + louvered slats
        add_palette_box(bm, uv, (lx, -0.055, 0.0), (lw, 0.038, lh), "pillow_white", mat_idx=0)
        # 6 crisp 3D horizontal louver ribs per leaf
        for s_i in range(-3, 4):
            add_palette_box(bm, uv, (lx, -0.078, s_i * 0.17), (lw - 0.08, 0.020, 0.055), "mattress_ivory", mat_idx=0)
    # Center vertical meeting stile
    add_palette_box(bm, uv, (0.0, -0.072, 0.0), (0.045, 0.045, h - 0.10), "iron_cream", mat_idx=0)

    create_mesh_object("mod_facade_window_shish", bm, [mats["palette"], mats["palette"]], col)
    export_collection_glb(col, "mod_facade_window_shish.glb")


# ===========================================================================
# 11. MODULAR REAL CAIRO WOODEN ROOM DOOR (1.0m wide x 2.18m tall)
#     Hinged cleanly at X=0 (door spans X=0..1.0) so it opens & closes for real!
# ===========================================================================
def build_mod_door_cairo(mats):
    col = make_collection("mod_door_cairo")
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    # 0=palette, 1=metal
    dw, dh = 1.00, 2.18
    cx = dw * 0.5
    # Main solid warm-walnut wooden door slab
    add_palette_box(bm, uv, (cx, 0.0, dh * 0.5), (dw, 0.06, dh), "wood_warm", mat_idx=0, bevel_amt=0.006)
    # 4 classic Egyptian recessed/framed raised wooden door panels (both sides)
    for py_s in [-0.028, 0.028]:
        # Upper pair of panels
        add_palette_box(bm, uv, (cx - 0.22, py_s, 1.56), (0.34, 0.018, 0.68), "wood_light", mat_idx=0, bevel_amt=0.006)
        add_palette_box(bm, uv, (cx + 0.22, py_s, 1.56), (0.34, 0.018, 0.68), "wood_light", mat_idx=0, bevel_amt=0.006)
        # Lower pair of panels
        add_palette_box(bm, uv, (cx - 0.22, py_s, 0.58), (0.34, 0.018, 0.62), "wood_light", mat_idx=0, bevel_amt=0.006)
        add_palette_box(bm, uv, (cx + 0.22, py_s, 0.58), (0.34, 0.018, 0.62), "wood_light", mat_idx=0, bevel_amt=0.006)
    # Brass doorknob & backplate on both faces (near latch edge x = 0.86)
    for py_s in [-0.048, 0.048]:
        add_palette_box(bm, uv, (0.86, py_s * 0.72, 1.02), (0.045, 0.014, 0.14), "brass_knob", mat_idx=1)
        add_palette_uv_sphere(bm, uv, (0.86, py_s * 1.35, 1.02), 0.032, "brass_knob", mat_idx=1)
    # Dark iron strap hinges on hinge edge (x = 0.03)
    for hz in [0.42, 1.76]:
        add_palette_box(bm, uv, (0.04, 0.0, hz), (0.07, 0.068, 0.06), "iron_dark", mat_idx=1)

    create_mesh_object("mod_door_cairo", bm, [mats["palette"], mats["metal"]], col)
    export_collection_glb(col, "mod_door_cairo.glb")


def main():
    reset_scene()
    mats = init_materials()

    build_mod_floor_baladi(mats)
    build_mod_wall_plaster(mats)
    build_mod_wall_window_shish(mats)
    build_mod_parapet_plaster(mats)
    build_mod_balcony_cairo(mats)
    build_prop_kanaba(mats)
    build_prop_bed_cairo(mats)
    build_prop_bucket_galvanized(mats)
    build_prop_bucket_plastic(mats)
    build_mod_facade_window_shish(mats)
    build_mod_door_cairo(mats)

    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    print(f"BLEND_SAVED {BLEND_OUT}")


if __name__ == "__main__":
    main()
