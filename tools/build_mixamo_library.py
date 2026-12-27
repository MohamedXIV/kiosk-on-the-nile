"""
Mixamo FBX -> Kiosk on the Nile Shared Godot Humanoid Animation Library
=======================================================================
Retargets local Mixamo .fbx locomotion & social animations directly into
our VRoid/Godot Humanoid rest frame (zero bone twist, in-place root motion,
exact measured reference walk speed for 1:1 velocity sync / zero foot sliding).

Outputs:
  - assets/three_d/animations/humanoid_mixamo.glb
  - assets/three_d/animations/clip_metrics.json

Usage (from repo root):
  blender --background --python tools/build_mixamo_library.py -- \
      --src-dir "F:/_WIP/mygal-better/tools/cycles_pipeline/assets/animations" \
      --ref-glb "assets/three_d/characters/player.glb" \
      --out-glb "assets/three_d/animations/humanoid_mixamo.glb" \
      --out-metrics "assets/three_d/animations/clip_metrics.json"
"""

import argparse
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

MIXAMO_TO_HUMANOID = {
    "mixamorig:Hips": "Hips",
    "mixamorig:Spine": "Spine",
    "mixamorig:Spine1": "Chest",
    "mixamorig:Spine2": "UpperChest",
    "mixamorig:Neck": "Neck",
    "mixamorig:Head": "Head",
    "mixamorig:LeftShoulder": "LeftShoulder",
    "mixamorig:LeftArm": "LeftUpperArm",
    "mixamorig:LeftForeArm": "LeftLowerArm",
    "mixamorig:LeftHand": "LeftHand",
    "mixamorig:RightShoulder": "RightShoulder",
    "mixamorig:RightArm": "RightUpperArm",
    "mixamorig:RightForeArm": "RightLowerArm",
    "mixamorig:RightHand": "RightHand",
    "mixamorig:LeftUpLeg": "LeftUpperLeg",
    "mixamorig:LeftLeg": "LeftLowerLeg",
    "mixamorig:LeftFoot": "LeftFoot",
    "mixamorig:LeftToeBase": "LeftToes",
    "mixamorig:RightUpLeg": "RightUpperLeg",
    "mixamorig:RightLeg": "RightLowerLeg",
    "mixamorig:RightFoot": "RightFoot",
    "mixamorig:RightToeBase": "RightToes",
}

HUMANOID_ORDER = [
    "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
    "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
    "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes",
]

CLIP_MANIFEST = [
    {"name": "idle_male",     "rel": "male/idle.fbx",              "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "idle_female",   "rel": "female/idle.fbx",            "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "walk_male",     "rel": "male/walking.fbx",           "loop": True, "strip_xy": True, "is_walk": True},
    {"name": "walk_female",   "rel": "female/walking.fbx",         "loop": True, "strip_xy": True, "is_walk": True},
    {"name": "walk_stylish",  "rel": "Catwalk Walk Forward.fbx",   "loop": True, "strip_xy": True, "is_walk": True},
    {"name": "jog_male",      "rel": "Male Jog Forward.fbx",       "loop": True, "strip_xy": True, "is_walk": True},
    {"name": "jog_female",    "rel": "Female Jogging.fbx",         "loop": True, "strip_xy": True, "is_walk": True},
    {"name": "sit_idle",      "rel": "Sitting Idle.fbx",           "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "sit_alt",       "rel": "Sitting.fbx",                "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "sit_casual",    "rel": "Sitting (1).fbx",            "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "sit_talk",      "rel": "Sitting Talking.fbx",        "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "sit_talk_alt",  "rel": "Sitting Talking (1).fbx",    "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "talk",          "rel": "Talking.fbx",                "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "talk_alt",      "rel": "Talking (1).fbx",            "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "talk_b",        "rel": "Talking (2).fbx",            "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "phone",         "rel": "Talking On Phone.fbx",       "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "texting",       "rel": "Texting.fbx",                "loop": True, "strip_xy": True, "is_walk": False},
    {"name": "sleep",         "rel": "Laying Sleeping.fbx",        "loop": True, "strip_xy": True, "is_walk": False},
]


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--src-dir", required=True)
    p.add_argument("--ref-glb", required=True)
    p.add_argument("--out-glb", required=True)
    p.add_argument("--out-metrics", required=True)
    return p.parse_args(argv)


def bone_world_rot(arm, bone_name: str, use_rest: bool) -> Matrix:
    if use_rest:
        b = arm.data.bones[bone_name]
        m = arm.matrix_world @ b.matrix_local
    else:
        pb = arm.pose.bones[bone_name]
        m = arm.matrix_world @ pb.matrix
    return m.to_3x3().normalized()


def retarget_clip(tgt_arm, tgt_rest_rot, tgt_hips_rest_z: float, fbx_path: str, clip_spec: dict):
    before_objs = set(bpy.data.objects)
    before_acts = set(bpy.data.actions)

    bpy.ops.import_scene.fbx(filepath=fbx_path)
    new_objs = [o for o in bpy.data.objects if o not in before_objs]
    src_arm = next((o for o in new_objs if o.type == "ARMATURE"), None)
    if src_arm is None or not src_arm.animation_data or not src_arm.animation_data.action:
        print(f"[MixamoLib] WARNING: No animated armature in {fbx_path}")
        for o in new_objs:
            bpy.data.objects.remove(o, do_unlink=True)
        return None, {}

    src_act = src_arm.animation_data.action
    f_start = int(round(src_act.frame_range[0]))
    f_end = int(round(src_act.frame_range[1]))
    fps = float(bpy.context.scene.render.fps)
    # Trim very long ambient clips cleanly to <= 150 frames (5s) to keep mobile GLB lean
    max_frames = 150
    if f_end - f_start > max_frames:
        f_end = f_start + max_frames

    # Build source bone lookup (supporting mixamorig: and mixamorig1: prefixes)
    src_map = {}
    for b in src_arm.data.bones:
        bname = b.name
        if bname in MIXAMO_TO_HUMANOID:
            src_map[MIXAMO_TO_HUMANOID[bname]] = bname
        else:
            # Handle Mixamo numbered prefixes like mixamorig1:Hips
            if ":" in bname:
                suffix = "mixamorig:" + bname.split(":", 1)[1]
                if suffix in MIXAMO_TO_HUMANOID:
                    src_map[MIXAMO_TO_HUMANOID[suffix]] = bname

    bpy.context.view_layer.update()
    src_rest_rot = {}
    for hname, sname in src_map.items():
        src_rest_rot[hname] = bone_world_rot(src_arm, sname, use_rest=True)

    # Measure Mixamo Hips rest Z and root-motion travel
    src_hips_name = src_map.get("Hips")
    src_hips_rest_z = (src_arm.matrix_world @ src_arm.data.bones[src_hips_name].head_local).z if src_hips_name else 1.0
    src_hips_rest_z = max(0.2, src_hips_rest_z)

    bpy.context.scene.frame_set(f_start)
    bpy.context.view_layer.update()
    p_start = (src_arm.matrix_world @ src_arm.pose.bones[src_hips_name].head) if src_hips_name else Vector()
    bpy.context.scene.frame_set(f_end)
    bpy.context.view_layer.update()
    p_end = (src_arm.matrix_world @ src_arm.pose.bones[src_hips_name].head) if src_hips_name else Vector()
    dist_xy = math.hypot(p_end.x - p_start.x, p_end.y - p_start.y)
    duration = max(0.033, float(f_end - f_start) / fps)
    ref_speed = dist_xy / duration

    # Create fresh target action
    act_name = clip_spec["name"]
    tgt_act = bpy.data.actions.new(name=act_name)
    if not tgt_arm.animation_data:
        tgt_arm.animation_data_create()
    tgt_arm.animation_data.action = tgt_act

    # Ensure quaternion mode on all target pose bones
    for pb in tgt_arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_quaternion = Matrix.Identity(3).to_quaternion()

    # Sample every 2nd frame for long non-walk clips, every frame for walk/idle (< 90 frames)
    step = 1 if (f_end - f_start) <= 75 or clip_spec["is_walk"] else 2
    frames = list(range(f_start, f_end + 1, step))
    if frames[-1] != f_end:
        frames.append(f_end)

    hips_scale = tgt_hips_rest_z / src_hips_rest_z
    tgt_world_inv = tgt_arm.matrix_world.inverted()

    for f in frames:
        bpy.context.scene.frame_set(f)
        bpy.context.view_layer.update()
        out_frame = f - f_start + 1

        # Compute world-space desired bone rotations from Mixamo deltas
        world_pose_tgt = {}
        for hname in HUMANOID_ORDER:
            if hname not in src_map or hname not in tgt_arm.pose.bones:
                continue
            sname = src_map[hname]
            r_pose_src = bone_world_rot(src_arm, sname, use_rest=False)
            d_world = r_pose_src @ src_rest_rot[hname].transposed()
            world_pose_tgt[hname] = d_world @ tgt_rest_rot[hname]

        # Apply hierarchically from root to leaves
        for hname in HUMANOID_ORDER:
            if hname not in world_pose_tgt:
                continue
            pb = tgt_arm.pose.bones[hname]
            b = tgt_arm.data.bones[hname]
            # Convert target world rotation into armature local matrix, then pose basis
            desired_arm_rot = tgt_arm.matrix_world.to_3x3().inverted() @ world_pose_tgt[hname]
            if pb.parent:
                # Find parent's actual posed armature rotation
                parent_arm_rot = (tgt_arm.matrix_world.to_3x3().inverted() @ world_pose_tgt[pb.parent.name]) if pb.parent.name in world_pose_tgt else pb.parent.matrix.to_3x3().normalized()
                rest_rel = pb.parent.bone.matrix_local.to_3x3().transposed() @ b.matrix_local.to_3x3()
                local_basis = rest_rel.transposed() @ (parent_arm_rot.transposed() @ desired_arm_rot)
            else:
                local_basis = b.matrix_local.to_3x3().transposed() @ desired_arm_rot
            pb.rotation_quaternion = local_basis.to_quaternion().normalized()
            pb.keyframe_insert(data_path="rotation_quaternion", frame=out_frame)

            if hname == "Hips" and src_hips_name:
                src_p = src_arm.matrix_world @ src_arm.pose.bones[src_hips_name].head
                dz = (src_p.z - src_hips_rest_z) * hips_scale
                # Keep walk clips cleanly in-place horizontally (preserving authentic vertical bob & full Hips rotation)
                world_delta = Vector((0.0, 0.0, dz))
                arm_delta = tgt_world_inv.to_3x3() @ world_delta
                bone_delta = b.matrix_local.to_3x3().transposed() @ arm_delta
                pb.location = bone_delta
                pb.keyframe_insert(data_path="location", frame=out_frame)

    # Stash action into NLA track so glTF exports all clips cleanly
    track = tgt_arm.animation_data.nla_tracks.new()
    track.name = act_name
    strip = track.strips.new(act_name, 1, tgt_act)
    strip.name = act_name
    tgt_arm.animation_data.action = None

    # Clean up imported source objects & actions
    for o in new_objs:
        if o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        if a not in before_acts and a != tgt_act and a.users == 0:
            bpy.data.actions.remove(a)

    meta = {
        "duration": round(duration, 4),
        "frames": len(frames),
        "loop": bool(clip_spec["loop"]),
        "ref_speed_mps": round(ref_speed, 4) if clip_spec["is_walk"] else 0.0,
    }
    print(f"[MixamoLib] Retargeted '{act_name}': {len(frames)} keys, {duration:.2f}s, ref_speed={meta['ref_speed_mps']:.3f} m/s")
    return tgt_act, meta


def main():
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=args.ref_glb)

    tgt_arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if tgt_arm is None:
        print("[MixamoLib] ERROR: No armature in ref GLB", file=sys.stderr)
        sys.exit(1)

    # Strip meshes/helpers from reference skeleton so animation library GLB stays tiny (~300KB)
    for o in list(bpy.data.objects):
        if o != tgt_arm:
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.context.view_layer.update()
    tgt_rest_rot = {b.name: bone_world_rot(tgt_arm, b.name, use_rest=True) for b in tgt_arm.data.bones}
    tgt_hips_rest_z = (tgt_arm.matrix_world @ tgt_arm.data.bones["Hips"].head_local).z if "Hips" in tgt_arm.data.bones else 0.95
    print(f"[MixamoLib] Reference skeleton Hips rest Z = {tgt_hips_rest_z:.3f}m, bones={len(tgt_rest_rot)}")

    metrics = {"clips": {}}
    for spec in CLIP_MANIFEST:
        fbx_path = os.path.join(args.src_dir, spec["rel"])
        if not os.path.exists(fbx_path):
            print(f"[MixamoLib] Skipping missing clip: {fbx_path}")
            continue
        _act, meta = retarget_clip(tgt_arm, tgt_rest_rot, tgt_hips_rest_z, fbx_path, spec)
        if meta:
            metrics["clips"][spec["name"]] = meta

    os.makedirs(os.path.dirname(os.path.abspath(args.out_glb)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=args.out_glb,
        export_format="GLB",
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips_merged_animation_name="",
        export_yup=True,
        export_skins=False,
        export_materials="NONE",
    )
    os.makedirs(os.path.dirname(os.path.abspath(args.out_metrics)), exist_ok=True)
    with open(args.out_metrics, "w", encoding="utf-8") as f:
        json.dump(metrics, f, indent=2)
    print(f"[MixamoLib] Exported shared library -> {args.out_glb} ({len(metrics['clips'])} clips)")


if __name__ == "__main__":
    main()
