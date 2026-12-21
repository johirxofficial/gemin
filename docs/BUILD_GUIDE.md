# Build guide

This guide records the exact toolchain used to analyze, test, and build Gemin
in the development environment, and how to reproduce it.

## Toolchain used and verified

| Tool | Version / location used |
| --- | --- |
| Flutter | 3.50.3 stable (`C:\Users\johir\tools\flutter`) |
| Dart | 3.14.3 (bundled with Flutter 3.50.3) |
| JDK | Eclipse Temurin 17.0.20.1+1 (`C:\Users\johir\tools\jdk-17.0.20.1+1`) |
| Android SDK | `C:\Users\johir\tools\android-sdk` |
| SDK platforms installed | `android-36` (used by the app's `compileSdk 36`), `android-35` (auto-installed during the build for a plugin's compile SDK), and `android-34` |
| Build-tools installed | `34.0.0`, `36.0.0` |
| CMake installed | `3.22.1` (auto-installed for a native plugin build) |
| NDK installed | `28.2.13676358` (Flutter's default `ndkVersion`) |
| Gradle | 9.5.0 (`android/gradle/wrapper/gradle-wrapper.properties`) |
| Android Gradle Plugin | 9.3.1 (`android/settings.gradle.kts`) |
| Kotlin | 2.4.20 (`android/settings.gradle.kts`) |
| Android `minSdk` / `targetSdk` / `compileSdk` | 24 / 36 / 36 (Flutter 3.50.3 defaults) |

Flutter 3.50.3 serves Material widgets through `package:material_ui/material_ui.dart`.
The app's Dart imports use that package rather than `package:flutter/material.dart`.

No Android emulator, system image, or physical device was available, so
`flutter run` on a device and `adb` installs were not exercised. Everything
below under "Verified commands" was executed in this workspace.

## 1. Environment setup (Windows PowerShell example)

```powershell
$env:FLUTTER_ROOT = 'C:\Users\johir\tools\flutter'
$env:JAVA_HOME    = 'C:\Users\johir\tools\jdk-17.0.20.1+1'
$env:ANDROID_HOME = 'C:\Users\johir\tools\android-sdk'
$env:Path         = "$env:FLUTTER_ROOT\bin;$env:JAVA_HOME\bin;$env:Path"
Set-Location C:\xampp\htdocs\gemin
```

`android/local.properties` is machine-specific and ignored by Git. It must
contain (or the environment must provide equivalents):

```properties
flutter.sdk=C:\\Users\\johir\\tools\\flutter
sdk.dir=C:\\Users\\johir\\tools\\android-sdk
```

On macOS/Linux set `JAVA_HOME`, `ANDROID_HOME`/`ANDROID_SDK_ROOT`, and add
Flutter's `bin` to `PATH`; `flutter doctor -v` should show Android toolchain
and JDK 17 without errors.

Check the toolchain:

```bash
flutter --version      # Flutter 3.50.3 • Dart 3.14.3
java -version          # openjdk 17.x
flutter doctor
```

## 2. Dependencies

`pubspec.yaml`:

| Package | Purpose |
| --- | --- |
| `material_ui` | Material widgets for Flutter 3.50.x |
| `provider` | `ChangeNotifier` wiring for catalog, preferences, activity |
| `http` | Fetching fresh remote JSON |
| `video_player` | ExoPlayer-backed playback via `video_player_android` |
| `shared_preferences` | Favorites, UI preferences, history-limit override |
| `hive_ce`, `hive_ce_flutter` | Local viewing-activity box `gemin_activity` |
| `path_provider` | Local app-support directory for Hive |
| `wakelock_plus` | Best-effort screen-on while the player is open |
| `flutter_lints` (dev) | Lint rules in `analysis_options.yaml` |

```bash
flutter pub get
```

## 3. Verified commands

Run these from the repository root, in order. Run one Flutter/Gradle process
at a time on memory-constrained machines.

```bash
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
flutter build apk --release
```

What to expect:

- `flutter analyze` finishes with `No issues found!`.
- `flutter test --concurrency=1` runs every unit and widget test. The
  `--concurrency=1` flag is strongly recommended because widget tests here
  exercise timers, fake async, and platform-channel mocks; it also keeps RAM
  use predictable.
- `flutter build apk --debug` writes
  `build/app/outputs/flutter-apk/app-debug.apk` (about 166 MB, because debug
  APKs bundle all three ABIs and unminified debug data; the first build also
  auto-installed SDK Platform 35 and CMake 3.22.1 and took about 30 minutes on
  the development machine).
- `flutter build apk --release` writes
  `build/app/outputs/flutter-apk/app-release.apk` (about 52 MB; the first
  release build took about 25 minutes). Without signing configuration it is
  signed with the Android debug key for local verification only and is not
  production-signed. The build script calls Gradle's `logger.warn(...)` for
  this fallback, but the default non-verbose Flutter console output did not
  display that line during verification, so confirm the signer with
  `apksigner` as described in [`RELEASE_SIGNING.md`](RELEASE_SIGNING.md).

### Pointing builds at your configuration

The bootstrap URL is read once at build time from
`--dart-define=APP_CONFIG_URL=...` (falling back to
`BootstrapConfig.configUrl`):

```bash
flutter run --dart-define=APP_CONFIG_URL=https://your-host.example/gemin/app.json
flutter build apk --release \
  --dart-define=APP_CONFIG_URL=https://your-host.example/gemin/app.json
```

`--dart-define` values are compile-time constants; changing the URL requires a
rebuild, not just a hot reload. The URL must pass `UrlValidator` at parse
time (HTTPS, or HTTP only for loopback development hosts in a debug build).

For local JSON hosting, see [`HOSTING_GUIDE.md`](HOSTING_GUIDE.md).

## 4. Gradle memory settings

The project ships a tuned `android/gradle.properties` instead of Flutter's
template default of `-Xmx8G`:

```properties
org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:ReservedCodeCacheSize=256m -Dfile.encoding=UTF-8
org.gradle.daemon=false
org.gradle.parallel=false
org.gradle.workers.max=2
kotlin.compiler.execution.strategy=in-process
```

This keeps builds inside a single bounded Gradle JVM and compiles Kotlin
in-process, avoiding extra daemons. It was required to complete debug and
release builds on the available machine; the template's 8 GB heap setting and
a parallel Kotlin daemon caused the build JVM to be killed. Do not raise these
values unless you have the RAM to spare, and keep `org.gradle.daemon=false` in
CI to avoid leftover daemons.

Useful commands if a build seems stuck or stale:

```bash
flutter clean
flutter pub get
# Stop only build processes you started (java/dart), then rebuild.
```

## 5. Project layout for builders

```text
lib/core/config/bootstrap_config.dart   Bootstrap URL, schema version, brand constants
android/app/src/main/AndroidManifest.xml Phone + Android TV manifest, cleartext disabled
android/app/src/debug/AndroidManifest.xml Debug-only cleartext overlay
android/app/build.gradle.kts            Application id, SDK levels, optional release signing
android/gradle.properties               Bounded-memory Gradle configuration
android/gradlew, android/gradlew.bat    Tracked Gradle 9.5.0 wrapper (so clones and CI work)
tool/generate_brand_assets.py           Regenerates branding PNGs (Pillow, optional)
tool/generate_android_assets.py         Regenerates Android launcher/TV banner assets
test/                                   Unit, widget, and example JSON tests
.github/workflows/android-build.yml     CI: analyze, test, debug + release APK builds
```

Regenerating branding assets is optional and not needed for a normal build;
the generated images are committed under `assets/branding/` and the Android
resource directories.

## 6. Continuous integration

`.github/workflows/android-build.yml` runs on pushes and pull requests to
`main` and on manual dispatch:

1. Checks out the repository, installs Temurin JDK 17, and Flutter 3.50.3
   with `subosito/flutter-action`.
2. Runs `flutter pub get`, `flutter analyze`, and
   `flutter test --concurrency=1`.
3. If all four optional signing secrets are present, decodes the keystore and
   writes `android/key.properties` for that runner only. Otherwise the release
   APK falls back to the debug key for build verification.
4. Builds the debug and release APKs and uploads them as workflow artifacts.
   The release artifact from a run without signing secrets is **not**
   production-signed.

The workflow has been executed on GitHub Actions for the public repository
[`johirxofficial/gemin`](https://github.com/johirxofficial/gemin): run
`50764953183` (commit `2e21f11`) completed with every step green — Flutter
3.50.3 setup on `ubuntu-latest`, analyze (`No issues found!`), tests
(`85 tests passed`), debug and release APK builds, certificate inspection, and
both artifact uploads (`gemin-debug-apk` and `gemin-release-apk`). No signing
secrets were configured for that run, so the signing step and certificate
inspection emitted warnings and the release artifact is debug-key-signed
(`CN=Android Debug`); it is a verification build only. The runner also printed
non-fatal deprecation notices for `actions/setup-java@v4` (in favour of v5) and
Node 20–targeted action majors; the pinned versions continue to work.

## 7. Troubleshooting

| Symptom | Fix |
| --- | --- |
| `SDK location not found` | Set `ANDROID_HOME` or create the ignored `android/local.properties` with `sdk.dir`. |
| Unsupported class file major version / Java version errors | Use JDK 17 (`JAVA_HOME` must point to the JDK, not a JRE). |
| Gradle daemon killed or machine freezes | Keep the committed memory settings; close other builds/tests; run one Gradle build at a time. |
| `No issues found!` becomes analyzer errors after editing | Use `package:material_ui/material_ui.dart` for Material widgets and keep `flutter analyze` at zero issues. |
| Loopback HTTP JSON fails on a device | Use a debug build (release sets `usesCleartextTraffic="false"`), and only `localhost`, `127.0.0.1`, `::1`, or `10.0.2.2` are accepted over HTTP. `10.0.2.2` is the Android emulator's alias for the host machine. |
| APK shows a generic network failure for a remote `app.json` | Check that the URL is HTTPS, returns JSON directly, and ignores the `_dl` query parameter. |
| `app-release.apk` signed by `CN=Android Debug` instead of your key | Expected when `android/key.properties` is absent or incomplete; the release build used the debug-key fallback. Create `android/key.properties` and verify with `apksigner`; see [`RELEASE_SIGNING.md`](RELEASE_SIGNING.md). |
