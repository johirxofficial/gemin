# Gemin

**Gemin** is an original, open-source Live TV app for **Android phones** and
**Android TV** (including Android 11 Smart TV), written in Flutter/Dart. It is
owned and maintained by [`johirxofficial`](https://github.com/johirxofficial)
under the MIT License.

Gemin is **remote-configuration driven**: the app ships with almost no channel
data. On every launch (and every manual refresh) it fetches a fresh remote
`app.json` plus each enabled channel source, then builds the whole experience —
branding, colours, destinations, categories, channels, and request headers —
from that fresh response. Nothing from the remote catalog is ever cached to
disk.

> **Repository status:** Gemin is published as a public open-source repository
> at [`johirxofficial/gemin`](https://github.com/johirxofficial/gemin). Its
> default bootstrap URL (`examples/app.json`) and example channel files are
> served live from the `main` branch via `raw.githubusercontent.com`. GitHub
> Actions builds debug and release APKs as workflow artifacts; no
> production-signed APK release has been published.

## Highlights

- **Fresh on every launch** – no remote JSON is persisted; no bundled catalog
  fallback; no stale "last good" configuration. Network requests send
  `Cache-Control: no-store`-style headers to discourage intermediary caching.
- **One configurable bootstrap URL** – `BootstrapConfig.configUrl`
  (`lib/core/config/bootstrap_config.dart`), overridable at build time with
  `--dart-define=APP_CONFIG_URL=https://your-host.example/app.json`.
- **Strict, defensive parsing** – `schema_version` checks, HTTPS URL
  validation, header limits, per-item skip warnings, and precise error states.
- **Multi-source with graceful degradation** – a failed source is reported by
  name while usable sources remain browsable; fatal errors show what failed and
  offer retry.
- **Phone + Android TV** – portrait-first phones with a touch bottom navigation
  bar; Android TV gets a landscape shell, Leanback launcher entry, sidebar
  navigation, large focusable cards, a D-pad on-screen keyboard for Search, and
  focus restoration when routes return.
- **Fullscreen ExoPlayer playback** – HLS (`.m3u8`), MP4, raw MPEG-TS (`.ts`
  carried in HLS playlists), DASH, WebM, MKV, MOV, FLV, and auto-detected
  streams via Flutter's native `video_player` / ExoPlayer bridge.
- **Per-stream request options** – arbitrary headers (`Referer`, `Cookie`,
  `Authorization`/Bearer tokens, custom headers) layered from app defaults down
  to each channel, with canonical `User-Agent` handling.
- **Live-TV-focused player** – previous/next channel, play/pause,
  loading/buffering/error/retry, previous player disposed before switching, no
  misleading seek bar for live streams, seek only for finite MP4.
- **Local only data** – favorites, UI preferences, and viewing history IDs stay
  on device. Tokens, cookies, headers, and stream URLs are never logged or
  persisted.
- **Instant local search** over channel names and descriptions, Favorites,
  Recently Watched, and Continue Watching (live channels, not VOD resume).

## Example streams (authorized test placeholders only)

The default bootstrap URL points at `examples/app.json` in this repository,
which references `examples/channels/*.json`. Those files deliberately contain
only **public demo/test streams and fictional placeholder metadata** (Mux,
Apple, W3C, Shaka, MDN, Samplelib, and Akamai sample assets) and obviously fake
header values. They are placeholders to exercise playback formats and headers,
not a real TV lineup. See [`examples/README.md`](examples/README.md).

Use only streams you are legally authorized to distribute. To run your own
lineup, host your own `app.json` and channel files (see
[`docs/HOSTING_GUIDE.md`](docs/HOSTING_GUIDE.md)).

## Requirements

| Tool | Version used and verified |
| --- | --- |
| Flutter | 3.50.3 (stable) |
| Dart | 3.14.3 (bundled with Flutter) |
| JDK | 17 (e.g. Eclipse Temurin 17.0.20.1) |
| Android SDK | Platform 36 (compile/target SDK 36 from Flutter 3.50.3), build-tools 36.0.0, NDK 28.2.13676358 (Flutter's default) |
| Minimum Android | API 24 (Android 7.0), Flutter's default `minSdk` |
| Gradle / AGP / Kotlin | Gradle wrapper 9.5.0 / Android Gradle Plugin 9.3.1 / Kotlin 2.4.20 (as configured in `android/`) |

The app displays Material widgets through `package:material_ui/material_ui.dart`
as required by Flutter 3.50.3. See [`docs/BUILD_GUIDE.md`](docs/BUILD_GUIDE.md)
for the exact environment and commands.

## Quick start

```bash
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter build apk --debug
flutter build apk --release
```

> On memory-constrained machines, run `flutter test --concurrency=1`. The
> project's `android/gradle.properties` is tuned for modest RAM (single Gradle
> process, bounded JVM heap) rather than the Flutter template's 8 GB defaults.

Point the build at your hosted configuration:

```bash
flutter run --dart-define=APP_CONFIG_URL=https://your-host.example/gemin/app.json
flutter build apk --release \
  --dart-define=APP_CONFIG_URL=https://your-host.example/gemin/app.json
```

## Configuration at a glance

`app.json` (schema version `1`) controls:

- `app` – name, tagline, version, description, optional logo URL
- `ui` – accent colour, destination flags, featured flag, history limit
- `playback.default_headers` – default media request headers (the default
  `User-Agent` is the Android 11 Smart TV Dalvik identity:
  `Dalvik/2.1.0 (Linux; U; Android 11; Smart TV Build/RP1A.200720.011)`)
- `sources` – source `id`, `name`, HTTPS `url`, `enabled`, `sort_order`

Each channel file declares `source_id` and a list of categories containing
channels (`id`, `name`, `stream_url`, `stream_type`, optional `description`,
`logo`, `enabled`, `sort_order`, `featured`, and `headers` at source, category,
or channel level).

Header merge order (case-insensitive, later wins):

```text
built-in media defaults < app playback.default_headers < source.headers
  < category.headers < channel.headers
```

See [`docs/JSON_CONFIGURATION.md`](docs/JSON_CONFIGURATION.md) for every field,
limit, fallback, and validation rule.

## Project structure

```text
lib/
  core/          bootstrap config, device detection, errors, networking,
                 theme, formatting utilities
  data/          models, local stores (SharedPreferences + Hive CE), parsers,
                 repository
  state/         ChangeNotifier controllers (catalog, preferences, activity)
  features/      startup, shells (phone/TV), home, categories, search,
                 favorites, recent, settings, fullscreen player
  shared/        branding widgets, reusable widgets, TV focus management
assets/          bundled fonts and generated branding images
tool/            reproducible asset generators (branding PNGs, Android icons)
test/            unit, widget, and example-configuration tests
examples/        example app.json and authorized public test-stream sources
docs/            architecture and operational guides
android/         Android project (phone + Android TV manifests, signing)
```

## Testing and verification

Verified in the development environment:

- `flutter analyze` – no issues.
- `flutter test --concurrency=1` – all 85 unit and widget tests pass.
- `flutter build apk --debug` and `flutter build apk --release` – APKs build
  successfully with the memory-bounded Gradle settings.

- GitHub Actions [`Android Build`](https://github.com/johirxofficial/gemin/actions/runs/50764953183)
  run for commit `2e21f11` – analyze, tests, debug and release APK builds, and
  artifact uploads all succeeded. With no signing secrets configured, the
  release artifact is debug-key-signed and is not production-signed.

Not verified: physical Android TV hardware, a TV emulator system image,
physical phones, casting, or real broadcaster streams. Hardware playback and
TV remote behaviour are covered by injected-fake tests and static review of
the `video_player_android` plugin; see [`docs/ANDROID_TV.md`](docs/ANDROID_TV.md).
A release APK built without a keystore is signed with the debug key for local
verification only and is **not** production-signed.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [JSON configuration reference](docs/JSON_CONFIGURATION.md)
- [Hosting guide](docs/HOSTING_GUIDE.md)
- [Android TV guide](docs/ANDROID_TV.md)
- [Build guide](docs/BUILD_GUIDE.md)
- [Release signing](docs/RELEASE_SIGNING.md)
- [Contributing](CONTRIBUTING.md) and [Changelog](CHANGELOG.md)

## License and legal

Gemin is released under the [MIT License](LICENSE). You are responsible for the
streams, metadata, and headers you configure and for complying with applicable
law, broadcaster terms, and provider restrictions. Gemin does not provide,
host, decrypt, or bypass access to any content.
