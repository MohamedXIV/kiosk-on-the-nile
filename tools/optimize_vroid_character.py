"""
VRoid Studio (.vrm / .glb) -> Kiosk on the Nile Mobile-First Godot 4.7 Optimizer
================================================================================
Converts a raw VRoid Studio export into a crisp, mobile-first GL Compatibility .glb:
  - Strips glTF helper bone-shape meshes (e.g. Icosphere) and spring-bone colliders
  - Deletes occluded inner skin polygons covered by outer clothing via BVH raycast
  - Decimates with UV/SEAM/MATERIAL delimiting (zero atlas UV bleed or cloth poking)
  - Normalizes materials to matte Principled BSDF with Nearest texture interpolation
  - Remaps VRoid / Mixamo / VRM bones to exact Godot Humanoid bone names
  - Computes exact metric bounds from evaluated skinned vertices (soles at y = 0.000m)

Usage (from repo root):
  blender --background --python tools/optimize_vroid_character.py -- \
      path/to/raw_vroid.vrm assets/three_d/characters/player.glb \
      --target-tris 6500 --height 1.72
"""

import argparse
import os
import shutil
import sys
import tempfile

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# Map common VRoid / Mixamo / VRM 0.x & 1.0 bone names -> Godot Humanoid names
BONE_REMAP = {
    "J_Bip_C_Hips": "Hips", "hips": "Hips", "mixamorig:Hips": "Hips",
    "J_Bip_C_Spine": "Spine", "spine": "Spine", "mixamorig:Spine": "Spine",
    "J_Bip_C_Chest": "Chest", "chest": "Chest", "mixamorig:Spine1": "Chest",
    "J_Bip_C_UpperChest": "UpperChest", "upperChest": "UpperChest", "mixamorig:Spine2": "UpperChest",
    "J_Bip_C_Neck": "Neck", "neck": "Neck", "mixamorig:Neck": "Neck",
    "J_Bip_C_Head": "Head", "head": "Head", "mixamorig:Head": "Head",
    "J_Bip_L_Shoulder": "LeftShoulder", "leftShoulder": "LeftShoulder", "mixamorig:LeftShoulder": "LeftShoulder",
    "J_Bip_L_UpperArm": "LeftUpperArm", "leftUpperArm": "LeftUpperArm", "mixamorig:LeftArm": "LeftUpperArm",
    "J_Bip_L_LowerArm": "LeftLowerArm", "leftLowerArm": "LeftLowerArm", "mixamorig:LeftForeArm": "LeftLowerArm",
    "J_Bip_L_Hand": "LeftHand", "leftHand": "LeftHand", "mixamorig:LeftHand": "LeftHand",
    "J_Bip_R_Shoulder": "RightShoulder", "rightShoulder": "RightShoulder", "mixamorig:RightShoulder": "RightShoulder",
    "J_Bip_R_UpperArm": "RightUpperArm", "rightUpperArm": "RightUpperArm", "mixamorig:RightArm": "RightUpperArm",
    "J_Bip_R_LowerArm": "RightLowerArm", "rightLowerArm": "RightLowerArm", "mixamorig:RightForeArm": "RightLowerArm",
    "J_Bip_R_Hand": "RightHand", "rightHand": "RightHand", "mixamorig:RightHand": "RightHand",
    "J_Bip_L_UpperLeg": "LeftUpperLeg", "leftUpperLeg": "LeftUpperLeg", "mixamorig:LeftUpLeg": "LeftUpperLeg",
    "J_Bip_L_LowerLeg": "LeftLowerLeg", "leftLowerLeg": "LeftLowerLeg", "mixamorig:LeftLeg": "LeftLowerLeg",
    "J_Bip_L_Foot": "LeftFoot", "leftFoot": "LeftFoot", "mixamorig:LeftFoot": "LeftFoot",
    "J_Bip_L_ToeBase": "LeftToes", "leftToes": "LeftToes", "mixamorig:LeftToeBase": "LeftToes",
    "J_Bip_R_UpperLeg": "RightUpperLeg", "rightUpperLeg": "RightUpperLeg", "mixamorig:RightUpLeg": "RightUpperLeg",
    "J_Bip_R_LowerLeg": "RightLowerLeg", "rightLowerLeg": "RightLowerLeg", "mixamorig:RightLeg": "RightLowerLeg",
    "J_Bip_R_Foot": "RightFoot", "rightFoot": "RightFoot", "mixamorig:RightFoot": "RightFoot",
    "J_Bip_R_ToeBase": "RightToes", "rightToes": "RightToes", "mixamorig:RightToeBase": "RightToes",
}


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    p = argparse.ArgumentParser(description="Optimize VRoid VRM/GLB for Kiosk on the Nile")
    p.add_argument("input_path", help="Input .vrm or .glb path")
    p.add_argument("output_path", help="Output .glb path")
    p.add_argument("--target-tris", type=int, default=5000, help="Target total triangle budget (default: 5000)")
    p.add_argument("--height", type=float, default=1.72, help="Target metric character height in meters (default: 1.72)")
    p.add_argument("--keep-shapekeys", action="store_true", help="Keep facial blendshapes (default: strip for mobile)")
    return p.parse_args(argv)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_vrm_or_glb(path: str):
    ext = os.path.splitext(path)[1].lower()
    tmp_glb = None
    import_path = path
    if ext == ".vrm":
        fd, tmp_glb = tempfile.mkstemp(suffix=".glb")
        os.close(fd)
        shutil.copy2(path, tmp_glb)
        import_path = tmp_glb
    try:
        bpy.ops.import_scene.gltf(filepath=import_path)
    finally:
        if tmp_glb and os.path.exists(tmp_glb):
            os.remove(tmp_glb)


def get_armature():
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            return o
    return None


def cleanup_non_essential_objects(arm):
    # Remove glTF bone-shape helper meshes (e.g. Icosphere), unskinned material-less meshes,
    # and VRoid collider / secondary spring-bone empties.
    bone_shape_objs = set()
    if arm and arm.pose:
        for pb in arm.pose.bones:
            if pb.custom_shape:
                bone_shape_objs.add(pb.custom_shape)
                pb.custom_shape = None

    to_remove = []
    for o in list(bpy.data.objects):
        lname = o.name.lower()
        if o in bone_shape_objs:
            to_remove.append(o)
        elif o.type == "MESH" and (
            lname.startswith("icosphere")
            or lname.startswith("glTF_not_exported".lower())
            or (len(o.material_slots) == 0 and o.parent != arm)
        ):
            to_remove.append(o)
        elif o.type == "EMPTY" and ("collider" in lname or "secondary" in lname):
            to_remove.append(o)

    for o in to_remove:
        if o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)
    if to_remove:
        print(f"[VRoidOpt] Removed {len(to_remove)} helper/collider objects")


def get_character_meshes(arm):
    meshes = []
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        if len(o.data.vertices) == 0:
            continue
        if arm and o.parent != arm and not any(m.type == "ARMATURE" for m in o.modifiers):
            continue
        meshes.append(o)
    if not meshes:
        meshes = [o for o in bpy.data.objects if o.type == "MESH" and len(o.data.vertices) > 0]
    return meshes


def rename_humanoid_bones(arm):
    if not arm:
        return
    renamed = 0
    for bone in arm.data.bones:
        if bone.name in BONE_REMAP:
            bone.name = BONE_REMAP[bone.name]
            renamed += 1
    print(f"[VRoidOpt] Standardized {renamed} humanoid bones on armature '{arm.name}'")


def _is_cloth_material(mat_name: str) -> bool:
    u = mat_name.upper()
    return any(tok in u for tok in ("_CLOTH", "TOPS", "BOTTOMS", "ONEPIECE", "SHOE", "SOCK"))


def _is_skin_material(mat_name: str) -> bool:
    u = mat_name.upper()
    return "_SKIN" in u and "FACE" not in u


def remove_occluded_skin_under_cloth(meshes):
    """
    Delete occluded inner skin polygons covered by outer clothing layers via BVH raycast.
    Works both when cloth & skin are separate materials AND for double-layered regions
    inside a merged Body mesh (never touches Face or Hair meshes).
    """
    total_deleted = 0
    for obj in meshes:
        lname = obj.name.lower()
        if "face" in lname or "hair" in lname:
            continue

        mat_names = [s.material.name if s.material else "" for s in obj.material_slots]
        has_separate_cloth = any(_is_cloth_material(n) for n in mat_names) and any(_is_skin_material(n) for n in mat_names)

        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        bm.verts.ensure_lookup_table()
        bm.normal_update()

        if has_separate_cloth:
            # Build BVH exclusively from cloth polygons
            cloth_verts = [v.co.copy() for v in bm.verts]
            cloth_polys = [
                tuple(v.index for v in f.verts)
                for f in bm.faces
                if 0 <= f.material_index < len(mat_names) and _is_cloth_material(mat_names[f.material_index])
            ]
            if not cloth_polys:
                bm.free()
                continue
            bvh = BVHTree.FromPolygons(cloth_verts, cloth_polys)
            to_del = []
            near_verts = set()
            for f in bm.faces:
                if not (0 <= f.material_index < len(mat_names) and _is_skin_material(mat_names[f.material_index])):
                    continue
                center = f.calc_center_median()
                normal = f.normal
                if normal.length_squared < 1e-8:
                    continue
                # Check if an outward-facing cloth surface sits within 0.4mm..28mm along +normal
                hit_loc, hit_norm, _hit_idx, hit_dist = bvh.ray_cast(center + normal * 0.0004, normal, 0.028)
                if hit_loc is not None and hit_norm.dot(normal) > 0.05:
                    to_del.append(f)
                else:
                    # Gently tuck surviving skin verts very close to cloth boundary inward by 3mm
                    near_loc, near_norm, _ni, near_dist = bvh.find_nearest(center, 0.008)
                    if near_loc is not None and near_norm.dot(normal) > 0.2:
                        for v in f.verts:
                            near_verts.add(v)
            if to_del:
                bmesh.ops.delete(bm, geom=to_del, context="FACES")
                total_deleted += len(to_del)
            for v in near_verts:
                if v.is_valid:
                    v.co -= v.normal * 0.003
        else:
            # Single-atlas merged Body mesh: check self-occlusion where an outer same-facing layer
            # covers an inner polygon within 0.8mm..16mm along +normal (classic cloth-over-skin gap).
            bvh = BVHTree.FromBMesh(bm)
            to_del = []
            for f in bm.faces:
                center = f.calc_center_median()
                normal = f.normal
                if normal.length_squared < 1e-8:
                    continue
                hit_loc, hit_norm, hit_idx, hit_dist = bvh.ray_cast(center + normal * 0.0008, normal, 0.016)
                if hit_loc is not None and hit_idx != f.index and hit_norm.dot(normal) > 0.35:
                    # Confirm the covering polygon is not itself covered (i.e. it is outer cloth)
                    h2, _, _, _ = bvh.ray_cast(hit_loc + hit_norm * 0.001, hit_norm, 0.016)
                    if h2 is None:
                        to_del.append(f)
            if to_del:
                bmesh.ops.delete(bm, geom=to_del, context="FACES")
                total_deleted += len(to_del)

        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()

    if total_deleted > 0:
        print(f"[VRoidOpt] Deleted {total_deleted} occluded inner skin polygons under clothing")


def _count_tris(mesh_obj) -> int:
    return sum(max(1, len(p.vertices) - 2) for p in mesh_obj.data.polygons)


def strip_shapekeys_and_decimate(meshes, target_tris: int, keep_shapekeys: bool):
    total_tris = sum(_count_tris(m) for m in meshes)
    print(f"[VRoidOpt] Initial exact triangles across {len(meshes)} meshes: {total_tris}")
    ratio = min(1.0, max(0.08, float(target_tris) / max(1.0, float(total_tris))))

    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        if not keep_shapekeys and obj.data.shape_keys:
            obj.shape_key_clear()
        if ratio < 0.98:
            mod = obj.modifiers.new(name="MobileDecimate", type="DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio
            # CRITICAL: delimit by UV, SEAM & MATERIAL so VRoid atlas UVs never bleed across cloth/skin islands!
            mod.delimit = {"UV", "SEAM", "MATERIAL"}
            mod.use_collapse_triangulate = True
            # Move decimate BEFORE armature modifier so modifier_apply runs cleanly on rest pose
            arm_idx = next((i for i, m in enumerate(obj.modifiers) if m.type == "ARMATURE"), -1)
            if arm_idx >= 0:
                try:
                    bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
                except Exception:
                    pass
            try:
                bpy.ops.object.modifier_apply(modifier=mod.name)
            except Exception as exc:
                print(f"[VRoidOpt] Decimate warning on {obj.name}: {exc}")

    final_tris = sum(_count_tris(m) for m in meshes)
    print(f"[VRoidOpt] Post-decimate exact triangle count: {final_tris}")


def normalize_materials_for_psx_mobile(meshes):
    seen = set()
    for obj in meshes:
        for slot in obj.material_slots:
            mat = slot.material
            if not mat or mat.name in seen:
                continue
            seen.add(mat.name)
            if not mat.node_tree:
                continue
            bsdf = None
            for n in mat.node_tree.nodes:
                if n.type == "BSDF_PRINCIPLED":
                    bsdf = n
                    break
            if bsdf:
                if "Roughness" in bsdf.inputs:
                    bsdf.inputs["Roughness"].default_value = 0.92
                if "Specular IOR Level" in bsdf.inputs:
                    bsdf.inputs["Specular IOR Level"].default_value = 0.08
                elif "Specular" in bsdf.inputs:
                    bsdf.inputs["Specular"].default_value = 0.08
            for n in mat.node_tree.nodes:
                if n.type == "TEX_IMAGE":
                    n.interpolation = "Closest"
    print(f"[VRoidOpt] Normalized {len(seen)} materials for GL Compatibility PSX look")


def _measure_evaluated_z_bounds(meshes):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    min_z = 1e9
    max_z = -1e9
    for obj in meshes:
        eo = obj.evaluated_get(dg)
        me = eo.to_mesh()
        mw = eo.matrix_world
        for v in me.vertices:
            wz = (mw @ v.co).z
            if wz < min_z:
                min_z = wz
            if wz > max_z:
                max_z = wz
        eo.to_mesh_clear()
    return min_z, max_z


def normalize_metric_scale_and_origin(arm, meshes, target_height: float):
    min_z, max_z = _measure_evaluated_z_bounds(meshes)
    cur_h = max(0.01, max_z - min_z)
    scale_f = target_height / cur_h
    root_obj = arm if arm else (meshes[0] if meshes else None)
    if root_obj:
        root_obj.scale *= scale_f
        bpy.context.view_layer.update()
        post_min_z, _ = _measure_evaluated_z_bounds(meshes)
        root_obj.location.z -= post_min_z
        bpy.context.view_layer.update()
        v_min, v_max = _measure_evaluated_z_bounds(meshes)
        print(
            f"[VRoidOpt] Normalized height {cur_h:.3f}m -> {v_max - v_min:.3f}m "
            f"(scale={scale_f:.3f}, min_z={v_min:.4f}, max_z={v_max:.4f})"
        )


def export_glb(output_path: str):
    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_animations=False,
        export_yup=True,
    )
    print(f"[VRoidOpt] Exported mobile-optimized character GLB -> {output_path}")


def main():
    args = parse_args()
    if not os.path.exists(args.input_path):
        print(f"[VRoidOpt] ERROR: Input not found: {args.input_path}", file=sys.stderr)
        sys.exit(1)
    clear_scene()
    import_vrm_or_glb(args.input_path)
    arm = get_armature()
    cleanup_non_essential_objects(arm)
    meshes = get_character_meshes(arm)
    rename_humanoid_bones(arm)
    remove_occluded_skin_under_cloth(meshes)
    strip_shapekeys_and_decimate(meshes, args.target_tris, args.keep_shapekeys)
    normalize_materials_for_psx_mobile(meshes)
    normalize_metric_scale_and_origin(arm, meshes, args.height)
    export_glb(args.output_path)


if __name__ == "__main__":
    main()
