# 3D multi-visitor passage qualification (#74)

Added tests/test_kiosk_3d_passages.gd, discovered by the existing native test runner. Uses the actual R2 candidate GameSession, CharacterBody3D motors, existing KioskNavigation, NpcAvoidanceWorld and PassageCoordinator, without changes to their behavior or the production scene.

Two deterministic intent fixtures use two real visitors plus the externally controlled player, with the simulation clock paused to isolate motion:
- Idle visitor yields near the eastern end of the rear kiosk passage and returns to its original goal after the moving visitor passes. Require at least one coordinated retreat.
- Two visitors travel in opposing directions behind the compact kiosk; either normal RVO or coordinated retreat is acceptable if both arrive.

Both scenarios require arrival within 0.12 m, unmodified domain destinations throughout, stationary player unchanged, matching authoritative ActorPose references, three registered avoidance agents, no remaining active passage pair, and bounded per-step displacement (speed / 60 plus 0.002 m tolerance). Maximum 900 physics steps. Initial positions and goals are staged; arrivals are not. No claim of universal deadlock freedom or guaranteed minimum physical separation, and the test does not establish arbitrary crowd capacity, autonomous multi-visitor scheduling, mobile performance or graphical/modal UI parity.

Local pinned Godot 4.7.2, two repeated headless runs: 2 cases / 29 assertions / zero failures each. Relevant 14 existing source/content blob hashes matched remote c72ee63. First run idle/opposing took 190/408 steps, with 1/1 acquisitions and 1/3 candidate searches; repeat 192/215 steps, 1/0 acquisitions and 1/0 searches. Observed minimum NPC center separation 0.454–0.465 m (approximate RVO, not a hard guarantee). Max per-step displacement approximately 0.043334 m, matching 2.6 m/s at 60 Hz. No strict engine diagnostic errors in the test output. Latest full CI required after commit. No gameplay changes or new save fields.

Run: bash tools/run-tests.sh kiosk_3d_passages

Previous exact-head c72ee63 CI native 47677783562 (synthetic merge e2023cd into 8a5841e): 196 cases / 5763 assertions / zero failures, graphical 3D and existing bilingual retail/referral/mobile smoke passed; Android 47677783705 success. Web 47677783569 in progress at verification. #73/#74/#69 remain open. Remaining: real modal UI and in-scene save/load, protected/no-refuge multi-actor scenarios as needed, comparable graphical run and final qualification.
