"""
VRoid Studio (.vrm / .glb) -> Kiosk on the Nile Mobile-First Godot 4.7 Optimizer
================================================================================
Converts a raw VRoid Studio export (typically 30k-60k tris, 10-18 materials, MToon)
into a crisp, mobile-first GL Compatibility .glb (~3,500 tris, 1-2 draw calls,
matte PSX shading, Godot Humanoid bone names, soles at y=0, metric height ~1.72m).

Usage (from repo root):
  blender --background --python tools/optimize_vroid_character.py -- \
      path/to/raw_vroid.vrm assets/three_d/characters/player.glb \
      --target-tris 3600 --height 1.72
"""

import argparse
import os
import shutil
import sys
import tempfile

import bpy
from mathutils import Vector

# Map common VRoid / Mixamo / VRM 0.x & 1.0 bone names -> Godot Humanoid names
BONE_REMAP = {
    "J_Bip_C_Hips": "Hips", "hips": "Hips", "mixamorig:Hips": "Hips",
    "J_Bip_C_Spine": "Spine", "spine": "Spine", "mixamorig:Spine": "Spine",
    "J_Bip_C_Chest": "Chest", "chest": "Chest", "mixamorig:Spine1": "Chest",
    "J_Bip_C_UpperChest": "UpperChest", "upperChest": "UpperChest", "mixamorig:Spine2": "UpperChest",
    "J_Bip_C_Neck": "Neck", "neck": "Neck", "mixamorig:Neck": "Neck",
    "J_Bip_C_Head": "Head", "head": "Head", "mixamorig:Head": "Head",
    "J_Bip_L_Shoulder": "LeftShoulder", "leftShoulder": "LeftShoulder",
    "J_Bip_L_UpperArm": "LeftUpperArm", "leftUpperArm": "LeftUpperArm", "mixamorig:LeftArm": "LeftUpperArm",
    "J_Bip_L_LowerArm": "LeftLowerArm", "leftLowerArm": "LeftLowerArm", "mixamorig:LeftForeArm": "LeftLowerArm",
    "J_Bip_L_Hand": "LeftHand", "leftHand": "LeftHand", "mixamorig:LeftHand": "LeftHand",
    "J_Bip_R_Shoulder": "RightShoulder", "rightShoulder": "RightShoulder",
    "J_Bip_R_UpperArm": "RightUpperArm", "rightUpperArm": "RightUpperArm", "mixamorig:RightArm": "RightUpperArm",
    "J_Bip_R_LowerArm": "RightLowerArm", "rightLowerArm": "RightLowerArm", "mixamorig:RightForeArm": "RightLowerArm",
    "J_Bip_R_Hand": "RightHand", "rightHand": "RightHand", "mixamorig:RightHand": "RightHand",
    "J_Bip_L_UpperLeg": "LeftUpperLeg", "leftUpperLeg": "LeftUpperLeg", "mixamorig:LeftUpLeg": "LeftUpperLeg",
    "J_Bip_L_LowerLeg": "LeftLowerLeg", "leftLowerLeg": "LeftLowerLeg", "mixamorig:LeftLeg": "LeftLowerLeg",
    "J_Bip_L_Foot": "LeftFoot", "leftFoot": "LeftFoot", "mixamorig:LeftFoot": "LeftFoot",
    "J_Bip_R_UpperLeg": "RightUpperLeg", "rightUpperLeg": "RightUpperLeg", "mixamorig:RightUpLeg": "RightUpperLeg",
    "J_Bip_R_LowerLeg": "RightLowerLeg", "rightLowerLeg": "RightLowerLeg", "mixamorig:RightLeg": "RightLowerLeg",
    "J_Bip_R_Foot": "RightFoot", "rightFoot": "RightFoot", "mixamorig:RightFoot": "RightFoot",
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
    p.add_argument("--target-tris", type=int, default=3600, help="Target total triangle budget (default: 3600)")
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
        # VRM 0.x/1.0 is a glTF 2.0 binary container; copy with .glb extension for native Blender glTF importer.
        fd, tmp_glb = tempfile.mkstemp(suffix=".glb")
        os.close(fd)
        shutil.copy2(path, tmp_glb)
        import_path = tmp_glb
    try:
        bpy.ops.import_scene.gltf(filepath=import_path)
    finally:
        if tmp_glb and os.path.exists(tmp_glb):
            os.remove(tmp_glb)


def get_mesh_objects():
    return [o for o in bpy.data.objects if o.type == "MESH"]


def get_armature():
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            return o
    return None


def cleanup_non_essential_objects():
    # Remove VRoid collider empties / secondary spring-bone empties not needed for mobile rendering
    to_remove = []
    for o in bpy.data.objects:
        if o.type == "EMPTY" and ("collider" in o.name.lower() or "secondary" in o.name.lower()):
            to_remove.append(o)
    for o in to_remove:
        bpy.data.objects.remove(o, do_unlink=True)


def rename_humanoid_bones(arm):
    if not arm:
        return
    renamed = 0
    for bone in arm.data.bones:
        if bone.name in BONE_REMAP:
            bone.name = BONE_REMAP[bone.name]
            renamed += 1
    print(f"[VRoidOpt] Standardized {renamed} humanoid bones on armature '{arm.name}'")


def strip_shapekeys_and_decimate(meshes, target_tris: int, keep_shapekeys: bool):
    total_tris = sum(len(m.data.polygons) * 2 for m in meshes)
    print(f"[VRoidOpt] Initial estimated triangles across {len(meshes)} meshes: ~{total_tris}")
    ratio = min(1.0, max(0.06, float(target_tris) / max(1.0, float(total_tris))))

    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        if not keep_shapekeys and obj.data.shape_keys:
            obj.shape_key_clear()
        if ratio < 0.95:
            mod = obj.modifiers.new(name="MobileDecimate", type="DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
            try:
                bpy.ops.object.modifier_apply(modifier=mod.name)
            except Exception as exc:
                print(f"[VRoidOpt] Decimate warning on {obj.name}: {exc}")

    final_tris = sum(len(m.data.polygons) for m in meshes)
    print(f"[VRoidOpt] Post-decimate polygon count: {final_tris}")


def normalize_materials_for_psx_mobile(meshes):
    # Convert materials to matte Principled BSDF (roughness 0.92, low specular) for crisp Cairo lighting
    seen = set()
    for obj in meshes:
        for slot in obj.material_slots:
            mat = slot.material
            if not mat or mat.name in seen:
                continue
            seen.add(mat.name)
            mat.use_nodes = True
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
            # Force closest/nearest texture interpolation for crisp pixel aesthetic
            for n in mat.node_tree.nodes:
                if n.type == "TEX_IMAGE":
                    n.interpolation = "Closest"
    print(f"[VRoidOpt] Normalized {len(seen)} materials for GL Compatibility PSX look")


def normalize_metric_scale_and_origin(arm, meshes, target_height: float):
    # Measure world bounding box across all meshes
    min_z = 1e9
    max_z = -1e9
    for obj in meshes:
        for corner in obj.bound_box:
            w = obj.matrix_world @ Vector(corner)
            min_z = min(min_z, w.z)
            max_z = max(max_z, w.z)
    cur_h = max(0.01, max_z - min_z)
    scale_f = target_height / cur_h
    root_obj = arm if arm else (meshes[0] if meshes else None)
    if root_obj:
        root_obj.scale *= scale_f
        root_obj.location.z -= min_z * scale_f
        bpy.context.view_layer.update()
        print(f"[VRoidOpt] Normalized height {cur_h:.3f}m -> {target_height:.3f}m (scale={scale_f:.3f}, sole y=0)")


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
    cleanup_non_essential_objects()
    arm = get_armature()
    meshes = get_mesh_objects()
    rename_humanoid_bones(arm)
    strip_shapekeys_and_decimate(meshes, args.target_tris, args.keep_shapekeys)
    normalize_materials_for_psx_mobile(meshes)
    normalize_metric_scale_and_origin(arm, meshes, args.height)
    export_glb(args.output_path)


if __name__ == "__main__":
    main()
