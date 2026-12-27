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
from collections import deque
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


def _get_protected_vgroup_indices(obj):
    protected_tokens = (
        "head", "neck", "hair", "j_sec_", "face", "eye",
        "lefthand", "righthand", "hand", "thumb", "index", "middle", "ring", "little",
        "leftfoot", "rightfoot", "lefttoes", "righttoes", "foot", "toe",
    )
    idxs = set()
    for vg in obj.vertex_groups:
        ln = vg.name.lower()
        if any(tok in ln for tok in protected_tokens):
            idxs.add(vg.index)
    return idxs


def _find_head_cutoff_z(arm, meshes) -> float:
    if arm and arm.data and arm.data.bones:
        for name in ("Head", "J_Bip_C_Head", "head", "Neck", "J_Bip_C_Neck", "neck"):
            b = arm.data.bones.get(name)
            if b:
                return (arm.matrix_world @ b.head_local).z - 0.02
    min_z, max_z = _measure_evaluated_z_bounds(meshes)
    return min_z + (max_z - min_z) * 0.80


def _compute_face_islands(bm):
    """Assign each face a connected-component island ID via shared edges."""
    island_id = {}
    cur_id = 0
    for f in bm.faces:
        if f.index in island_id:
            continue
        q = deque([f])
        island_id[f.index] = cur_id
        while q:
            cf = q.popleft()
            for e in cf.edges:
                for nf in e.link_faces:
                    if nf.index not in island_id:
                        island_id[nf.index] = cur_id
                        q.append(nf)
        cur_id += 1
    return island_id


def _raycast_outer_different_island(bvh, island_id, src_idx: int, origin: Vector, normal: Vector, max_dist: float):
    """
    March an outward ray from a face along +normal, stepping past self-island hits
    and inner-lining backfaces (hit_norm.dot(normal) <= 0.12), to detect any same-facing
    outer shell from a DIFFERENT connected island covering this face.
    """
    src_island = island_id.get(src_idx, -1)
    cur_orig = origin + normal * 0.0002
    rem = max_dist
    for _ in range(8):
        if rem <= 0.0004:
            return None
        hit_loc, hit_norm, hit_idx, hit_dist = bvh.ray_cast(cur_orig, normal, rem)
        if hit_loc is None:
            return None
        if hit_idx != src_idx and island_id.get(hit_idx, -1) != src_island and hit_norm.dot(normal) > 0.12:
            return (hit_loc, hit_norm, hit_idx, (hit_loc - origin).length)
        step = max(hit_dist, 0.0004) + 0.0004
        cur_orig = cur_orig + normal * step
        rem -= step
    return None


def remove_occluded_inner_layers(arm, meshes):
    """
    Delete occluded inner layers (skin under cloth AND inner cloth like jeans waistbands
    under outer T-shirts/jackets/dresses) via connected-island outward BVH raycasting,
    and gently tuck the surviving boundary seam inward so animation never causes poking.
    Never touches Face, Hair, Head/Neck, Hands/Fingers, or Feet/Shoes.
    """
    head_cutoff_z = _find_head_cutoff_z(arm, meshes)
    total_deleted = 0
    total_tucked = 0

    for obj in meshes:
        lname = obj.name.lower()
        if "face" in lname or "hair" in lname:
            continue

        protected_vgs = _get_protected_vgroup_indices(obj)
        mat_names = [s.material.name if s.material else "" for s in obj.material_slots]
        mw = obj.matrix_world

        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.faces.ensure_lookup_table()
        bm.verts.ensure_lookup_table()
        bm.normal_update()

        deform_layer = bm.verts.layers.deform.active
        island_id = _compute_face_islands(bm)
        bvh = BVHTree.FromBMesh(bm)

        # Determine which vertices are protected (head/hair/hands/feet)
        protected_verts = set()
        for v in bm.verts:
            if (mw @ v.co).z >= head_cutoff_z:
                protected_verts.add(v.index)
                continue
            if deform_layer is not None and protected_vgs:
                dvert = v[deform_layer]
                if dvert:
                    dom_vg = max(dvert.items(), key=lambda kv: kv[1])[0]
                    if dom_vg in protected_vgs:
                        protected_verts.add(v.index)

        to_del = []
        for f in bm.faces:
            # Never touch hair materials or protected head/hand/foot regions
            if 0 <= f.material_index < len(mat_names):
                mn_up = mat_names[f.material_index].upper()
                if "_HAIR" in mn_up or "_EYE" in mn_up or "_FACE" in mn_up or "SHOE" in mn_up:
                    continue
            if any(v.index in protected_verts for v in f.verts):
                continue
            center = f.calc_center_median()
            normal = f.normal
            if normal.length_squared < 1e-8:
                continue
            hit = _raycast_outer_different_island(bvh, island_id, f.index, center, normal, 0.060)
            if hit is not None:
                to_del.append(f)

        seam_verts = set()
        for f in to_del:
            for v in f.verts:
                seam_verts.add(v)

        if to_del:
            bmesh.ops.delete(bm, geom=to_del, context="FACES")
            total_deleted += len(to_del)

        # Tuck surviving seam vertices right at the hem/cuff exit inward by 5mm,
        # and their immediate 1-ring neighbors (if still close under an outer shell) by 2.5mm.
        bm.normal_update()
        tucked_primary = set()
        for v in seam_verts:
            if v.is_valid and v.normal.length_squared > 1e-8:
                v.co -= v.normal * 0.005
                tucked_primary.add(v)
                total_tucked += 1

        secondary_verts = set()
        for v in tucked_primary:
            for e in v.link_edges:
                ov = e.other_vert(v)
                if ov.is_valid and ov not in tucked_primary:
                    secondary_verts.add(ov)
        for v in secondary_verts:
            if v.is_valid and v.normal.length_squared > 1e-8:
                v.co -= v.normal * 0.0025
                total_tucked += 1

        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()

    if total_deleted > 0 or total_tucked > 0:
        print(
            f"[VRoidOpt] Deleted {total_deleted} occluded inner-layer polygons "
            f"(skin + inner cloth) and tucked {total_tucked} hem/cuff seam vertices"
        )


def _count_tris(mesh_obj) -> int:
    return sum(max(1, len(p.vertices) - 2) for p in mesh_obj.data.polygons)


def strip_shapekeys_and_decimate(meshes, target_tris: int, keep_shapekeys: bool):
    total_tris = sum(_count_tris(m) for m in meshes)
    print(f"[VRoidOpt] Initial exact triangles across {len(meshes)} meshes: {total_tris}")
    base_ratio = min(1.0, max(0.08, float(target_tris) / max(1.0, float(total_tris))))

    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        if not keep_shapekeys and obj.data.shape_keys:
            obj.shape_key_clear()
        lname = obj.name.lower()
        mesh_tris = _count_tris(obj)
        # Protect delicate hair ribbons and facial geometry from aggressive collapse decimation
        ratio = base_ratio
        if "hair" in lname:
            ratio = max(base_ratio, 0.38)
            if mesh_tris > 0 and mesh_tris * ratio < 1800:
                ratio = min(1.0, 1800.0 / float(mesh_tris))
        elif "face" in lname:
            ratio = max(base_ratio, 0.35)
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
    """
    Replace VRoid KHR_materials_unlit (EMISSION/LIGHT_PATH) shader graphs with clean,
    properly lit matte Principled BSDF materials (Nearest filtering, zero emission)
    so Godot imports real lit PBR materials that respond to sun/moon, shadows & GI.
    """
    seen = set()
    for obj in meshes:
        for slot in obj.material_slots:
            mat = slot.material
            if not mat or mat.name in seen:
                continue
            seen.add(mat.name)
            mat.use_nodes = True
            nt = mat.node_tree
            if not nt:
                continue

            # Extract existing albedo texture and alpha linkage before rebuilding graph
            albedo_img = None
            had_alpha_link = False
            for n in nt.nodes:
                if n.type == "TEX_IMAGE" and n.image is not None:
                    if albedo_img is None:
                        albedo_img = n.image
                    if "Alpha" in n.outputs and len(n.outputs["Alpha"].links) > 0:
                        had_alpha_link = True

            # Preserve alpha cutout/blend method for eyelashes, hair tips, and eye highlights
            m_upper = mat.name.upper()
            use_alpha = had_alpha_link and (
                "_FACE" in m_upper
                or "_EYE" in m_upper
                or "_HAIR" in m_upper
                or "BROW" in m_upper
                or "LASH" in m_upper
                or getattr(mat, "blend_method", "OPAQUE") in ("BLEND", "CLIP", "HASHED")
            )

            nt.nodes.clear()
            out_node = nt.nodes.new(type="ShaderNodeOutputMaterial")
            out_node.location = (320, 0)

            bsdf = nt.nodes.new(type="ShaderNodeBsdfPrincipled")
            bsdf.location = (0, 0)
            if "Roughness" in bsdf.inputs:
                bsdf.inputs["Roughness"].default_value = 0.92
            if "Metallic" in bsdf.inputs:
                bsdf.inputs["Metallic"].default_value = 0.0
            if "Specular IOR Level" in bsdf.inputs:
                bsdf.inputs["Specular IOR Level"].default_value = 0.08
            elif "Specular" in bsdf.inputs:
                bsdf.inputs["Specular"].default_value = 0.08
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = 0.0

            if albedo_img is not None:
                tex = nt.nodes.new(type="ShaderNodeTexImage")
                tex.location = (-340, 0)
                tex.image = albedo_img
                tex.interpolation = "Closest"
                nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
                if use_alpha and "Alpha" in bsdf.inputs:
                    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])

            nt.links.new(bsdf.outputs["BSDF"], out_node.inputs["Surface"])

            if not use_alpha:
                if hasattr(mat, "blend_method"):
                    try:
                        mat.blend_method = "OPAQUE"
                    except Exception:
                        pass
            else:
                if hasattr(mat, "alpha_threshold"):
                    mat.alpha_threshold = 0.5

    print(f"[VRoidOpt] Converted {len(seen)} materials to lit matte Principled BSDF (Closest filter)")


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

        # Bake scale & location cleanly into Armature + Meshes so Skeleton3D has unit (1,1,1) scale
        # (prevents double-scaled skinned AABBs and Mixamo Hips track scale distortion in Godot!)
        bpy.ops.object.select_all(action="DESELECT")
        if arm:
            arm.select_set(True)
            bpy.context.view_layer.objects.active = arm
        for m in meshes:
            m.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=True)
        bpy.context.view_layer.update()

        v_min, v_max = _measure_evaluated_z_bounds(meshes)
        print(
            f"[VRoidOpt] Normalized height {cur_h:.3f}m -> {v_max - v_min:.3f}m "
            f"(baked scale={scale_f:.3f}, min_z={v_min:.4f}, max_z={v_max:.4f})"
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
    remove_occluded_inner_layers(arm, meshes)
    strip_shapekeys_and_decimate(meshes, args.target_tris, args.keep_shapekeys)
    normalize_materials_for_psx_mobile(meshes)
    normalize_metric_scale_and_origin(arm, meshes, args.height)
    export_glb(args.output_path)


if __name__ == "__main__":
    main()
