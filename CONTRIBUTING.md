# Contributing to Gemin

Thanks for your interest in improving Gemin. This project is maintained by
`johirxofficial` and is an original codebase. By contributing you agree that
your contributions are licensed under the MIT License in this repository.

## Ground rules

- **Do not reuse another Live TV app's code, assets, or branding.** Gemin is
  built from scratch.
- **Design for phones and Android TV together.** Every interactive screen must
  remain usable with a D-pad remote (focus rings, Select, Back, no pointer/touch
  only affordances) and with touch on phones.
- **Never commit secrets.** No keystores, `key.properties`, tokens, cookies,
  private stream URLs, or signing passwords belong in the repository.
- **Do not add remote-catalog caching.** `app.json` and channel sources are
  fetched fresh on every launch and manual refresh. Only favorites, device
  preferences, and viewing-activity identifiers/timestamps may be persisted.
- **Do not log or persist request headers, tokens, cookies, or stream URLs.**
  Error messages, warnings, diagnostics, and tests must avoid echoing them.
- **Only include streams you are authorized to distribute** in examples or
  tests. Example data must stay clearly labeled as public test placeholders.
- **Scanning untrusted JSON and URLs is a hard requirement.** Keep validation
  strict and add tests for new fields.

## Development workflow

1. Fork or create a branch in your own copy.
2. Follow the environment described in [docs/BUILD_GUIDE.md](docs/BUILD_GUIDE.md).
3. Install dependencies and run the checks before opening a change:

   ```bash
   flutter pub get
   flutter analyze
   flutter test --concurrency=1
   ```

4. For changes touching Android code, manifests, plugins, or build files, also
   run the debug and release builds:

   ```bash
   flutter build apk --debug
   flutter build apk --release
   ```

5. Update documentation (`README.md`, `docs/*`, `CHANGELOG.md`) when behaviour,
   configuration fields, or build steps change.

## Coding style

- Use `package:material_ui/material_ui.dart` for Material widgets (required by
  Flutter 3.50.3) rather than importing `package:flutter/material.dart`
  directly.
- Prefer small, testable classes in `lib/core`, `lib/data`, and `lib/features`.
  Business logic belongs outside widgets so unit tests can inject fakes.
- Keep `flutter analyze` at **zero issues** (infos included).
- Add or update unit/widget tests for every bug fix or behaviour change.
- Preserve the existing public API and error-handling conventions unless a
  change is intentional and documented.

## Adding a JSON configuration field

1. Parse it defensively in `AppConfigParser` or `SourceParser` with a precise,
   secret-free error/warning.
2. Add model support and defaults.
3. Cover the happy path, missing/optional value, wrong type, and boundary
   limits in `test/parsers_test.dart` and `test/examples_test.dart`.
4. Document it in `docs/JSON_CONFIGURATION.md`.

## Adding a stream format

`video_player` on Android forwards playback to ExoPlayer/Media3. Before adding a
new `StreamType` value:

- Confirm the format is actually supported by the `video_player_android`
  plugin version in `pubspec.lock` (for example RTSP/RTMP are not).
- Add the enum value, parser aliases, UI label, and tests.
- Update `docs/JSON_CONFIGURATION.md`, `docs/ANDROID_TV.md`, and the Settings
  screen copy if needed.

## Tests and CI

The GitHub Actions workflow in `.github/workflows/android-build.yml`
analyses, tests, and builds debug/release APKs. Pull requests should keep it
green. Optional signing secrets are documented in
[docs/RELEASE_SIGNING.md](docs/RELEASE_SIGNING.md); pull requests from forks do
not receive secrets, and the workflow falls back to a debug-signed release APK
for build verification only.

## Reporting issues

Include:

- device type (phone or Android TV) and Android version,
- steps to reproduce,
- expected and actual behaviour,
- relevant non-secret log lines (never include tokens, cookies, header values,
  or private stream URLs),
- the minimal `app.json`/channel snippet that reproduces the problem if it is a
  configuration parsing issue.

## Code of conduct

Be respectful and constructive. Harassment or discrimination is not tolerated.
Maintainers may remove content or contributions that violate these guidelines
or that facilitate unauthorized access to content.
