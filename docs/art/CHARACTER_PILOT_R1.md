# Character pilot R1 (#75)

2026-12-06. Experimental first step after the native 3D foundation. This is not final character art, a replacement for the production scene, or acceptance of #75. Source is original procedural Godot geometry authored for this project; no generated concept images, imported model, external texture, or third-party character assets. The editable source is GDScript, not a Blender file or authored animation library.

## Contract and initial implementation

- Metric origin at the sole plane; +Y up, +Z forward, facing derived from authoritative ActorPose. Profile A is approximately 1.74 m tall (head height ~0.26 m, 6.7 heads); profile B applies independent width/height/depth scaling (height ~1.65 m) and distinct clothing/hair/skin palettes. They are test appearances, not established named characters or final male/female basemeshes.
- HumanPilotMesh builds a single indexed ArrayMesh with vertex colors, normals, four bone slots per vertex, normalized weights and blended elbows/knees/torso. 1500 vertices, 3072 triangles per body. HumanPilotRig builds a 16-bone Skeleton3D and real Skin with rest-space binds. Individual geometric parts and palette parameters are editable in source. Hair and clothing are procedural geometry/color components, not independently interchangeable production skinned assets yet.
- Named procedural samples idle/walk/sit/drink; in-place rotations and a simple walk sole-height correction. BoneAttachment3D on hand_r carries a temporary cup. No AnimationPlayer library, authored clips, foot IK, hand-mouth IK, transitions, true gait distance matching, facial expressions or production clothing deformation yet. Drink gesture is a prototype, not evidence of correct mouth contact. No root motion moves the gameplay actor.
- follow() reads existing ActorMotor3D pose and an actual seat slot (anchor/height); rotates and offsets only visual child. Gameplay keeps its approach point and reservation; visible seated body uses the seat anchor. Pose and save data are unchanged. Pilot never chooses or reserves a seat. Holding flag remains a visual test input, not yet bound to authoritative held-item identity. Do not attach two renderers to the same actor at cutover.

## Tests and captures

Local Godot 4.7.2, GL Compatibility llvmpipe (software), Xvfb, existing R2 scene and source in the working copy, not a clean full-head regression. Five relevant foundation files checked by exact blob hash against fd1e66f. Test runner `bash tools/run-tests.sh human_pilot_rig`: 2 cases / 24 assertions / zero failures. Covers rest scale, bind counts, mesh weight normalization/blending, animation samples, cup attachment, slot anchor offsets, facing and unchanged authoritative motor pose.

Commands (use an explicit writable absolute output directory):

```sh
xvfb-run -a bash tools/godot.sh --audio-driver Dummy --path . --resolution 640x360 --script res://tests/qualification/human_pilot_capture.gd -- --out=/tmp/nile-rig-640
xvfb-run -a bash tools/godot.sh --audio-driver Dummy --path . --resolution 480x270 --script res://tests/qualification/human_pilot_capture.gd -- --out=/tmp/nile-rig-480
xvfb-run -a bash tools/godot.sh --audio-driver Dummy --path . --resolution 1280x720 --script res://tests/qualification/human_pilot_kiosk.gd -- --out=/tmp/nile-rig-kiosk
```

Both study resolutions returned `HUMAN_PILOT_CAPTURE_PASS bones=16 vertices=1500 triangles=3072`. Close study uses orthographic size 3.6; game-scale study size 10; fixed dimetric yaw/elevation from GroundSpace3D, real sun and shadow, no image generation. Kiosk probe uses actual candidate and actors, hides placeholder actor geometry, attaches two pilots, advances existing motion and seating with seeded visitor claim and paused clock. The visitor walks, arrives and sits; occupied chair storage is rejected. `HUMAN_PILOT_KIOSK_PASS viewport=(640, 315) visitor=(4.645343, -0.188506) clip=sit`. Native 1280x720 screenshot; world viewport is 640x315, not 640x360. Captures are day-only. No new performance/device qualification or full regression claimed.

## Next R2

Owner visual feedback first. Refine silhouette and joints, less exaggerated gait, hand/cup placement, more distinctive hair and clothing pieces; add independently exchangeable meshes/skins or a DCC-ready asset pipeline with real animation clips and a second distinct body variant. Add transitions, authoritative held-item attachments, sit/stand/turn/cancel and drink validation. Test both game resolutions, daylight/dusk/night, populated frame comparison against #69 probe; no final asset production before owner visual acceptance. Keep 2D default and save schema intact; #75 remains open.
