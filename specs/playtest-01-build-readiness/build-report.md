# PLAYTEST-01 Build Report — Owner Alpha Build Readiness

**Date:** 2026-12-16
**Milestone:** `PLAYTEST-01`
**Source Branch:** `feat/alpha-05-contract-lifecycle`
**Published Commit:** `c2d067e499dbfb57264c7ac9cdd1a1618dcfcf23` (tree `4142ceab6ce048b8d8e201ea406e2c8a51a1e922`)
**Final Validated Executable + Test Commit:** `903bf3b20bf7e5efea5f5e12c5d78016ac485c7e` (tree `15de679b41526790bc1fb4a775fc83b2beb732c9`)
**Career Schema:** `v35` (`GmCareer.currentSchemaVersion == 35`)
**Development Policy:** `Version 1, Candidate 3`
**Toolchain:** Flutter `3.44.2` / Dart `3.12.2` / Visual Studio Community 2022 (`17.14.37314.3`, Windows 10 SDK `10.0.26100.0`) / Android SDK `36.0.0` / Java `21.0.6+8-LTS-188`

---

## 1. Verification Status Distinction

- **Build Verified:** Windows x64 release portable ZIP and Android release APK both compiled cleanly from committed source `c2d067e499dbfb57264c7ac9cdd1a1618dcfcf23`.
- **Runtime Verified (Partial — Windows Startup + AOT Core):** Extracted `basketball_manager.exe` launched to a responsive Win32 window without crash; AOT-compiled core (`dart compile exe`) verified career generation, save/load, 1-round, and 5-round execution. Interactive Win32 GUI click-through was **not** automated to protect existing owner saves in `C:\Users\Pia Romualdo\Documents\`.
- **Device Verified (Android):** **PENDING** (`adb devices` returned zero attached physical devices or running emulators).
- **Owner Gameplay:** **PENDING** (awaiting owner playtest on Windows desktop and Android device).

---

## 2. Deliverable Artifacts (Outside Git Tree)

### Windows Desktop Portable Build
- **Artifact Path:** `E:\ballgorithm-releases\Ballgorithm-Alpha05-Windows-x64.zip`
- **File Size:** `13,919,291` bytes (~13.27 MB)
- **SHA-256:** `3B5A9B66D11201681A2F99D4CDDE91ED46D1BEBB507DE44F1363C29F752E9262`
- **Build Command:** `flutter build windows --release --no-pub` (`172.0s`)
- **Architecture:** `windows-x64`
- **Included Files:** `basketball_manager.exe` (91,136 B), `flutter_windows.dll` (21,284,352 B), `dartjni.dll` (59,904 B), `data/app.so` (9,716,624 B), `data/icudtl.dat` (862,304 B), `data/flutter_assets/`
- **Smoke Test:** Extracted ZIP to `$env:TEMP\ballgorithm_playtest_smoke`, launched `basketball_manager.exe` -> `HasExited: False`, `WindowReadyMs: 1380`, `MainWindowTitle: basketball_manager`, `Responding: True`, `WorkingSet64: 107,069,440` B, `PeakWorkingSet64: 107,163,648` B; closed cleanly.

### Android Mobile Owner-Test APK
- **Artifact Path:** `E:\ballgorithm-releases\Ballgorithm-Alpha05-Android.apk`
- **File Size:** `61,830,256` bytes (~59.0 MB)
- **SHA-256:** `98F4CEF7FFFEAC2926ED58D9CCAEB48D09F16CABFCF65F3AB2CBA0FC1CF336FD`
- **Build Command:** `flutter build apk --release --no-pub` (`164.7s`, after removing stale gitignored `IntegrationTestPlugin` registration from `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java`)
- **Application ID:** `com.example.basketball_manager`
- **Display Label:** `Basketball Manager`
- **Version:** `0.1.0` (`versionCode: 1`)
- **SDKs:** `minSdkVersion: 24`, `targetSdkVersion: 36`, `compileSdkVersion: 36`
- **Supported ABIs:** `arm64-v8a`, `armeabi-v7a`, `x86_64`
- **Signing:** Debug-key signed (`CN=Android Debug, O=Android, C=US`, SHA-256 `aec29bcd6d61a05970c92a468eec6b4635f4bfc5ac45a04ea857d3bdbd60157a`) per `android/app/build.gradle.kts` (`signingConfigs.getByName("debug")`). **Not production-signed.**
- **Device Verification:** Pending (`adb devices` empty).

---

## 3. Release-Mode Performance Baseline

**Host Context:** `Intel(R) Core(TM) i7-2600 CPU @ 3.40GHz` (4 cores / 8 logical processors), `16,655,036 KB` RAM, `Microsoft Windows 11 Pro 10.0.26100`.

| Operation | Measurement | Notes |
|---|---|---|
| Windows GUI cold startup (`basketball_manager.exe`) | `1,380 ms` | Visible responsive Win32 window; `107.16 MB` peak working set |
| AOT core new career generation (`seed: 20261028`) | `19 ms` | `dart compile exe` AOT binary |
| AOT core career save (`455,904` bytes) | `29 ms` | `GmCareerCodec.encode` + flushed file write in temp dir |
| AOT core career load | `85 ms` | File read + `GmCareerCodec.decode` |
| AOT core 1 regular-season round (15 games) | `838 ms` | `RegularSeasonRoundService.simulateNextRound` |
| AOT core 5-round batch (75 games) | `4,398 ms` | ~`880 ms`/round; `68.78 MB` AOT core peak RSS |

*Note: Windows desktop results do not establish Android mobile performance.*

---

## 4. Save Locations & Compatibility

- **Windows Save Directory:** `[Environment]::GetFolderPath('MyDocuments')` (`%USERPROFILE%\Documents\`), primary active file `ballgorithm_gm_career.json` (+ `.bak`, `.tmp`, `ballgorithm_gm_career_archive_cid_<hash>_y<year>.json`, `ballgorithm_gm_career_replaced_cid_<hash>.json`). Existing owner saves detected in `C:\Users\Pia Romualdo\Documents\` (`ballgorithm_gm_career.json` and `ballgorithm_gm_career_archive_y1.json`) were left untouched.
- **Android Save Directory:** App-private internal files directory (`/data/data/com.example.basketball_manager/app_flutter/ballgorithm_gm_career.json`).
- **Schema Migration & Upgrades:** Existing supported `< v35` saves migrate automatically to `v35` on load. On Android, an existing `com.example.basketball_manager` installation can be upgraded in-place **only** if it was signed with the same Android Debug keystore; otherwise Android requires uninstalling first (which deletes internal save data).
