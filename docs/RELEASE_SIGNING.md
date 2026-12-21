# Release signing

Gemin can be built as a debug APK or a release APK. Release builds should be
signed with your own upload/release keystore before you distribute them.

> **Important:** without signing configuration, `flutter build apk --release`
> falls back to the Android **debug** signing key so the release build can be
> verified locally. The build script logs a warning via Gradle's `logger.warn`
> and the workflow logs a warning as well. A debug-signed release APK is for
> local verification only and must **not** be published or treated as a
> production-signed release. Always confirm the signer with `apksigner` (see
> section 3); the non-verbose local Flutter console output did not display the
> Gradle logger warning during verification.

## How the build chooses a signing key

`android/app/build.gradle.kts` looks for `android/key.properties`
(`rootProject.file("key.properties")`), which is **not** committed:

- If `android/key.properties` exists, the `release` signing config is created
  from its `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`
  properties and used for the release build type.
- If it does not exist, the release build type uses the debug signing config
  and calls `logger.warn(...)` with:
  `Gemin: android/key.properties not found. Release APK will be signed with the debug key for local verification only and must NOT be published as a production release.`
  (this is a Gradle logger warning inside the `release` build-type block; if
  your Flutter output does not show it, inspect the APK certificate as shown
  in section 3 rather than assuming which key signed it).

`storeFile` may be absolute or relative. Relative paths are checked against
`android/app/` first and then against `android/` (the Android project root).
If the file does not exist in either location, Gradle fails with an error.

Debug builds always use the debug key and never read `key.properties`.

## 1. Create a release keystore

Use `keytool` from JDK 17. Keep the keystore and its passwords out of the
repository and back them up securely; losing an upload key makes updating a
published app difficult or impossible (Google Play App Signing can help with
upload-key resets, but sideloaded distribution cannot).

```bash
keytool -genkeypair -v \
  -keystore gemin-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias gemin
```

Answer the prompts and choose strong passwords. Store the `.jks` file outside
the repository, for example in a password manager or an encrypted backup
location. On Windows you can run the same command with `keytool.exe` from
`%JAVA_HOME%\bin`.

## 2. Create `android/key.properties` for local builds

Create `android/key.properties` (ignored by Git; see `.gitignore` and
`android/.gitignore`):

```properties
storeFile=C:/keys/gemin-release.jks
storePassword=your-store-password
keyAlias=gemin
keyPassword=your-key-password
```

Notes:

- Use forward slashes in paths (or a Java-properties-escaped path); a
  backslash is an escape character in `.properties` files.
- Password values with backslashes, leading/trailing spaces, or newlines need
  Java properties escaping; avoid them or escape them.
- Relative example: if the keystore sits at `android/gemin-release.jks`, use
  `storeFile=../gemin-release.jks` (resolved from `android/app/`) or
  `storeFile=gemin-release.jks` (falls back to `android/`).

Then build:

```bash
flutter build apk --release \
  --dart-define=APP_CONFIG_URL=https://your-host.example/gemin/app.json
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## 3. Verify the APK signature

Use `apksigner` from Android SDK build-tools. The exact build-tools version
may differ; pick an installed one:

```powershell
# Windows PowerShell
& "$env:ANDROID_HOME\build-tools\36.0.0\apksigner.bat" verify --print-certs `
  build\app\outputs\flutter-apk\app-release.apk
```

```bash
# macOS / Linux
"$ANDROID_HOME/build-tools/36.0.0/apksigner" verify --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

The output lists the certificate DN and SHA-256 digest. With a real release
key, the DN is the one you entered in `keytool`. With the fallback, it is the
Android debug certificate (`CN=Android Debug`). `apksigner verify` fails if
the APK is unsigned or its signature is invalid.

You can also inspect it with `keytool -printcert -jarfile app-release.apk`
or `apksigner verify --verbose`.

## 4. Signing in GitHub Actions (optional)

The workflow `.github/workflows/android-build.yml` supports signing release
builds from repository secrets. Configure these in
**Settings → Secrets and variables → Actions → Secrets** (all four are
required for CI signing; partial configuration is treated as unsigned):

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64 of the `.jks` file, single line, no wrapping. |
| `ANDROID_KEYSTORE_PASSWORD` | The keystore (`storePassword`) password. |
| `ANDROID_KEY_ALIAS` | The key alias (for example `gemin`). |
| `ANDROID_KEY_PASSWORD` | The key password. |

Encode the keystore:

```powershell
# Windows PowerShell
[Convert]::ToBase64String([IO.File]::ReadAllBytes('C:\keys\gemin-release.jks'))
```

```bash
# macOS / Linux
base64 < gemin-release.jks | tr -d '\n'
```

When all four secrets exist, the workflow's "Configure optional release
signing" step writes the decoded keystore to `android/gemin-release.jks` and
creates `android/key.properties` on the ephemeral runner only:

```properties
storeFile=../gemin-release.jks
storePassword=<from secret>
keyAlias=<from secret>
keyPassword=<from secret>
```

The workflow then builds with `flutter build apk --release` and prints the
signing certificate with `apksigner verify --print-certs`.

When the secrets are absent (including on pull requests from forks, which do
not receive repository secrets), no keystore is written and the release build
uses the debug-key fallback. The signing step emits a GitHub Actions warning
when the secrets are missing, and the certificate step emits one if the APK
carries the Android debug certificate, so a debug-signed artifact is not
mistaken for a production release. Artifacts uploaded from such runs are named
`gemin-release-apk` and are verification builds only.

### Optional hosted configuration in CI

The workflow also reads an optional repository **variable**
`APP_CONFIG_URL` (Settings → Secrets and variables → Actions → Variables). If
set, both APK builds pass it as
`--dart-define=APP_CONFIG_URL=...`; if unset, builds use the default in
`BootstrapConfig.configUrl`.

## 5. What must never be committed

The repository ignores:

- `/android/key.properties`, `/key.properties`, `/android/local.properties`
- `*.jks`, `*.keystore`, `*.p12`, `*.pfx`, `*.pem`, `*.key`
- `.env`, `.env.*`, `*.secret`, `secrets.json`

Never put keystore files, base64 blobs, passwords, Play/API tokens, or private
stream credentials in Git, issues, logs, test fixtures, or screenshots. If a
key is exposed, rotate it; if you use Play App Signing, request an upload-key
reset.

## 6. Verification status

Verified in this workspace:

- `flutter build apk --release` completed **without** `android/key.properties`,
  exercising the debug-key fallback (1486.8 s, 51.7 MB). The captured
  non-verbose Flutter console log did not include the script's `logger.warn`
  line, so the signer was confirmed from the APK itself:
  `apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk`
  reported `Signer #1 certificate DN: C=US, O=Android, CN=Android Debug`
  (SHA-256 `3cfcdc744047c7f582524759dd1a63421a201a4a532398cb56b7bf5b340490b8`).
  The APK is therefore debug-key-signed and not production-signed.
- `flutter build apk --debug` completed (1800.4 s on the first build,
  165.7 MB) and `apksigner` reports the same `CN=Android Debug` certificate.
- `aapt2 dump xmltree ... AndroidManifest.xml` on the built APKs confirms
  `minSdkVersion=24`, `targetSdkVersion=36`,
  `usesCleartextTraffic=false` for release and `true` for debug, the Leanback
  feature and banner, and both `LAUNCHER` and `LEANBACK_LAUNCHER` categories.

- The GitHub Actions workflow succeeded on the public repository: run
  `50764953183` on commit `2e21f11` completed all steps with no signing
  secrets configured. The signing step emitted its expected
  `Release signing secrets are not configured…` warning, `apksigner`
  reported `certificate DN: C=US, O=Android, CN=Android Debug`
  (SHA-256 `4a629424271336abb71619f8a2e4f4ddcc585b0bf16df9f5e4e5036960ab0946`
  on that runner), and the certificate step emitted its debug-certificate
  warning. Both artifacts were uploaded (`gemin-debug-apk` and
  `gemin-release-apk`, the latter a debug-signed verification build only).
  The workflow's normal push run therefore does **not** verify the
  repository-secrets signing path.

Not verified here:

- A CI build using real repository signing secrets (all four required for
  `Configure optional release signing` to write `android/key.properties`), a
  local build using a real release keystore, or Play Console uploads. The
  signing logic is the code in `android/app/build.gradle.kts` and the workflow
  step described above; validate your first signed build with
  `apksigner verify --print-certs` and install it on a test device.
