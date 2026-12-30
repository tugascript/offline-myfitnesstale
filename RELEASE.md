# Release Runbook (`0.1.0+1`)

- **Bundle / Application ID:** `com.kiwiscript.myfitnesstale`
- **Display Name:** `My Fitness Tale`

## 1. Pre-Release Automated Checks

GitHub Actions (`.github/workflows/ci.yml`) runs these checks on every push/PR to `master`:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze
flutter test
git diff --check
flutter build apk --debug
```

To regenerate launcher icons and light/dark splash assets from `assets/icons/icon_light.svg` and `icon_dark.svg`:

```sh
./tool/generate_brand_assets.sh
```

## 2. Android Release Signing & Google Drive OAuth

1. Generate a production upload keystore (store securely outside git):
   ```sh
   keytool -genkey -v -keystore ~/myfitnesstale-release.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias myfitnesstale
   ```
2. Copy `android/key.properties.example` to `android/key.properties` (gitignored) and fill in the real paths/passwords — **or** export `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` in CI.
   - Release builds **fail closed** if signing credentials are missing. Pass `-PallowDebugReleaseSigning=true` only for local non-store testing.
3. In Google Cloud Console:
   - Register Android OAuth client for `com.kiwiscript.myfitnesstale` with the **release** (and Play App Signing) SHA-1 fingerprint.
   - Enable the Google Drive API (`drive.appdata` / `drive.file` scopes).
4. Verify R8 minification & resource shrinking locally before signing:
   ```sh
   flutter build apk --release -PallowDebugReleaseSigning=true
   ```
   Confirm notifications, YouTube exercise video playback, encrypted backups, and Google Drive sign-in still work on the R8-minified build.
5. Build the release App Bundle:
   ```sh
   flutter build appbundle --release
   ```

## 3. iOS Signing, iCloud & Background Tasks

1. Open `ios/Runner.xcworkspace` in Xcode.
2. Under **Signing & Capabilities**:
   - Select your Apple Developer **Team ID**.
   - Confirm Bundle Identifier is `com.kiwiscript.myfitnesstale` (and `RunnerTests` is `com.kiwiscript.myfitnesstale.RunnerTests`).
   - Confirm **iCloud** capability is enabled with container `iCloud.com.kiwiscript.myfitnesstale` (`CloudDocuments`).
   - Confirm **Background Modes → Background processing** is enabled (`com.kiwiscript.myfitnesstale.scheduled_backup`).
3. Verify `ios/Runner/Info.plist` UTType identifiers:
   - `com.kiwiscript.myfitnesstale.emftbackup`
   - `com.kiwiscript.myfitnesstale.umftbackup`
4. Verify the Privacy Manifest (`ios/Runner/PrivacyInfo.xcprivacy`):
   ```sh
   plutil -lint ios/Runner/PrivacyInfo.xcprivacy
   ```
   In Xcode, confirm `PrivacyInfo.xcprivacy` appears under **Runner → Build Phases → Copy Bundle Resources**.
5. **Apple Export Compliance:** `ITSAppUsesNonExemptEncryption` is intentionally omitted from `ios/Runner/Info.plist`. When uploading to App Store Connect / TestFlight, complete the export-compliance questionnaire accurately for standard HTTPS plus `sodium` XChaCha20-Poly1305 encrypted backups (noting publicly available GPLv3 open-source crypto under EAR § 742.15(b) and checking French encryption import/distribution rules if distributing in France).
6. Verify no alpha channel on App Store icon:
   ```sh
   sips -g hasAlpha ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png
   # must output: hasAlpha: no
   ```
7. Build the release archive / IPA:
   ```sh
   flutter build ipa --release
   ```

## 4. Store Listing & Assets Checklist

- [ ] App Store & Google Play descriptions emphasizing local-first privacy and zero telemetry.
- [ ] Privacy policy URL pointing to `PRIVACY.md`.
- [ ] Screenshots (Light & Dark modes) for phone and tablet sizes.
- [ ] Play Data Safety form / Apple App Privacy labels (No data collected by developer).
- [ ] Enable GitHub Private Vulnerability Reporting in repository settings (and activate `security@myfitnesstale.com` once the website/domain is live).
- [ ] GPLv3 license attribution (`LICENSE` and `APPLE_APP_STORE_EXCEPTION.md`).

## 5. Physical-Device Smoke Matrix

Verify on both a physical Android device and a physical iOS device:

1. Cold-launch splash screen (Light `#F5F5F5` & Dark `#212121`), brand icon, and `"My Fitness Tale"` display name.
2. Onboarding with starter data packs disabled and enabled (verify random Home quote).
3. All bottom-navigation, dashboard, and 14 Home quick-action destinations (including `Training Analytics`).
4. Profile, theme, units, and **recurring reminder notifications** (permission grant/deny + scheduled firing after restart).
5. Weight records, EWMA trendline + weekly rate, chart points, and weight-goal CRUD.
6. Equipment, strength/cardio exercises, filters, favorites, **strength & cardio exercise records/charts**, and strength/cardio goals (including auto-completion).
7. Strength and cardio workout creation/editing, live completion/cancellation/resume, history, and `Training Analytics` (4W/8W/12W + muscle heatmap).
8. Workout-plan creation/editing (strength & cardio, fixed & moving cycles, optional days/workouts), progress, restart, undo skip, and history.
9. Foods, recipes, macro goals, diary logging, water intake, and day/week/month nutrition views.
10. Backup export & atomic restore round-trip across `.emftbackup`, `.umftbackup`, `.json`, and **`.db` snapshot** on a clean install (plus Google Drive / iCloud Drive scheduled backup check with final signing IDs).
