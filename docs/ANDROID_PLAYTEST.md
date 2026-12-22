# Native mobile playtest (#55)

Platform priority: native Android first, native desktop second, Web third. This is an unpublished pre-alpha test, not a Play Store release or a completed Android device qualification.

## Test controls

- In a physical location, use the left pad to move. A invokes the existing primary interaction; B invokes the secondary interaction (or held-food consumption); × leaves a supported conversation or stands up. The center prompt describes the actual nearby action. Existing panels have their own touch controls and close buttons. Controls keep their physical sides in both languages.
- The pad is hidden during blocking panels, build mode, market/travel, and transitions. Desktop controls remain keyboard/mouse by default. To run the source scene on desktop with the touch overlay, append `-- --touch-controls` to Godot's command line. `bash tools/check-mobile-ui.sh` exercises real Main with synthetic ScreenTouch and ScreenDrag on native desktop, not Android hardware.
- Application focus loss and pause reset motion; the shared simulation does not tick while paused. Returning to the app must not leave a finger held. No new autosave behavior: use the existing Save command before exiting. Device cutouts, system gestures, physical multi-touch, cooking gestures, background/restore and performance need on-device qualification.

## Debug APK pipeline

The **Android playtest APK** workflow installs the project's SHA256-pinned Godot 4.7.2 editor and prebuilt Android debug template, separately from Web. It uses the prebuilt template (not Gradle or a custom engine), JDK 17 and Android SDK platform-tools, platform 35 and build-tools 35.0.1. See [Godot 4.7 Android export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html). The APK is ARM64-only and landscape. Project texture imports include ETC2/ASTC as required by the Android exporter, while desktop S3TC/BPTC defaults and the Web preset remain unchanged. `com.nilekiosk.playtest` is a provisional test application ID, not a published package identity. The project VERSION remains authoritative. The workflow requires successful Godot export, signed/verified export completion markers, and independently checks signature, manifest, required raw content, compiled stories and absence of test fixtures. Specific observed editor-exit resource/RID diagnostics are classified only after completed export and kept in the raw log; runtime and all other export errors still fail. The launcher uses a provisional kiosk icon; it is not final store artwork. `BUILD-ANDROID.json` records source commit, toolchain, checksum and explicit unqualified-device status. No release tag, production signing key, Play Store upload or artifact-branch write is performed.

On a Linux development host with the SDK/JDK installed and JAVA_HOME / ANDROID_HOME set:

```sh
bash tools/setup.sh --android-only
bash tools/build-android-preview.sh
```

The `exports/android` directory contains the APK, checksum, signature/badging and manifest after successful export and verification. GitHub retains the same files as a development artifact. The local debug key lives only in `.cache/android-preview`, never in the source or downloadable artifact. CI keys are ephemeral; APKs signed by different keys may not upgrade in place. **Do not automatically uninstall a previous APK or clear data** to resolve a signature mismatch: that can erase its local save. Keep current saves until an explicit migration/backup and durable playtest signing policy are decided.

## Device acceptance (still open)

- Install verified artifact on an actual ARM64 Android device; record OS/GPU/device and render resolution. Confirm landscape and safe-area reachability of controls and menus in both languages.
- New game, walking, A/B/leave, shopping/placement, staged cooking touch and press alternatives, visitor service/retail, explicit Save, background/resume, force close and Continue. Confirm persisted wallet, receipts, stock and active cooking.
- Brief representative populated-scene timing with opt-in counters, device thermals and battery observations. Do not translate software-renderer FPS into a handset estimate.
- Compare native desktop only after mobile blockers, keep Web support and evidence without requiring additional browser-specific tuning for each native iteration.

The Amgad dialogue and learned notebook note describe the trip to the shop in both locales, with the Arabic Ink source and compiled story synchronized by the pinned compiler. Stable localization IDs and effect semantics are unchanged. Prior pre-alpha saves with an active old story graph are not guaranteed compatible; rejected saves are retained.
