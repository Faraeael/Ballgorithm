# Ballgorithm Alpha-05 Owner Installation Guide

## 1. Windows Desktop (Portable Build)

1. Locate `E:\ballgorithm-releases\Ballgorithm-Alpha05-Windows-x64.zip` (`13,919,291` bytes, SHA-256 `3B5A9B66D11201681A2F99D4CDDE91ED46D1BEBB507DE44F1363C29F752E9262`).
2. Extract the **entire** ZIP archive to a folder on your PC (do **not** run `basketball_manager.exe` from inside the ZIP preview; `flutter_windows.dll`, `dartjni.dll`, and `data/` must sit beside the `.exe`).
3. Double-click `basketball_manager.exe` to launch.
4. **Preserving Existing Windows Saves:**
   - Windows saves are stored in `%USERPROFILE%\Documents\` (`ballgorithm_gm_career.json` and archive/backup files).
   - Existing `ballgorithm_gm_career.json` and `ballgorithm_gm_career_archive_y1.json` in `C:\Users\Pia Romualdo\Documents\` will be loaded and migrated automatically to `v35`.
   - **Recommended before starting a brand-new career:** back up your `Documents\ballgorithm_gm_career*` files to a separate folder if you want to keep an extra copy (replacing an active career also retains an automatic `ballgorithm_gm_career_replaced_cid_*.json` backup).

---

## 2. Android Mobile (Owner-Test APK)

1. Copy `E:\ballgorithm-releases\Ballgorithm-Alpha05-Android.apk` (`61,830,256` bytes, SHA-256 `98F4CEF7FFFEAC2926ED58D9CCAEB48D09F16CABFCF65F3AB2CBA0FC1CF336FD`) to your Android device (requires Android 7.0 / API 24 or higher; supports `arm64-v8a`, `armeabi-v7a`, `x86_64`).
2. Tap the APK in your device's Files app.
3. If prompted, enable **Install unknown apps** for your file manager / browser.
4. Because this build is debug-signed (`CN=Android Debug`), Google Play Protect may prompt for confirmation to install an unverified/debug app; choose **Install anyway**.
5. **Upgrade & Data Note:**
   - Package ID is `com.example.basketball_manager` (`0.1.0+1`).
   - Save files live inside the app's private storage (`/data/data/com.example.basketball_manager/app_flutter/`).
   - In-place upgrade works if any prior install used the same debug signing key; if signature mismatch occurs, uninstalling the old app will clear its internal save files.
