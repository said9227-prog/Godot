# Android build notes

The APK is built **only** by GitHub Actions — there is no need to install
Android Studio, the SDK or a JDK on your phone or laptop.

## What the pipeline does

1. Ubuntu runner, JDK 17 (Temurin) and the Android command-line SDK.
2. `platform-tools`, `build-tools;34.0.0`, `platforms;android-34`.
3. Downloads Godot **4.5.1** and the matching `export_templates.tpz`, installing
   them to `~/.local/share/godot/export_templates/4.5.1.stable`.
4. Imports the project headlessly and runs `tests/TestRunner.tscn`; a failing
   check fails the build (no checks are disabled or silenced).
5. Creates a debug keystore and points Godot's editor settings at it.
6. Exports `build/QANAS-PRO.apk` from `export_presets.cfg` and verifies that
   `AndroidManifest.xml` and `lib/arm64-v8a/libgodot_android.so` are inside.
7. Uploads the APK as the `QANAS-PRO-APK` artifact plus logs as
   `QANAS-PRO-build-logs`.

## Export preset summary

| Setting | Value |
|---|---|
| Package name | `com.qanaspro.sniper` |
| Version | `1.0.0` (code 1) |
| Architectures | `arm64-v8a` (PowerVR GE8320 devices are arm64) |
| Format | APK, gradle build disabled (prebuilt template) |
| Orientation | landscape (project setting) |
| Renderer | OpenGL ES 3.0 compatibility, ETC2/ASTC textures |
| Permissions | VIBRATE, WAKE_LOCK (no INTERNET, no storage) |

## Publishing to Google Play

Create your own release keystore, add it as repository secrets, and reference it
in `export_presets.cfg` (`keystore/release`, `keystore/release_user`,
`keystore/release_password`) before exporting an AAB (`gradle_build/export_format=1`).
Never commit keystores.
