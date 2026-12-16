# PLAYTEST-01 Known Limitations

1. **Android Debug Signing & Provisional Application ID:**
   - `Ballgorithm-Alpha05-Android.apk` uses `applicationId = "com.example.basketball_manager"` (`version: 0.1.0+1`) and Android debug signing (`signingConfigs.getByName("debug")` in `android/app/build.gradle.kts`). Not suitable for public store distribution.
2. **Default Template Branding/Icons:**
   - Windows `Runner.rc` (`ProductName: basketball_manager`, `CompanyName: com.example`) and Android `AndroidManifest.xml` (`android:label="Basketball Manager"`, default `@mipmap/ic_launcher`) still use template metadata/icons.
3. **Android Device Runtime Unverified:**
   - `adb devices` reported zero connected devices/emulators; Android installation, touch layout, and mobile performance/memory/battery remain unmeasured until owner device testing.
4. **Windows Interactive GUI Click-Through Not Automated:**
   - `basketball_manager.exe` passed cold-start launch and responsive window verification (`1,380 ms`), and core gameplay operations were measured via an AOT-compiled `simulation_core` binary (`dart compile exe`), leaving interactive Windows GUI click-through to owner playtesting (avoiding overwriting existing `Documents\ballgorithm_gm_career.json`).
5. **Gameplay & Feature Scope Boundaries:**
   - Unfinished batch simulation continuation state is in-memory only (not persisted across app restart).
   - Coaching/facility/morale development modifiers and multi-year revenue forecasting remain absent.
   - `Android` release build required clearing the stale gitignored `IntegrationTestPlugin` entry from `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java` when building offline with `--no-pub` (no tracked source files were modified).
6. **Excluded Windows Generated Noise:**
   - `windows/flutter/generated_plugin_registrant.cc`, `windows/flutter/generated_plugin_registrant.h`, and `windows/flutter/generated_plugins.cmake` have environment LF/CRLF line-ending noise and remain excluded from Git commits.
