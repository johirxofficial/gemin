# Changelog

All notable changes to Gemin are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/). The client version is read from
`app.json` (`app.version`) for display; the Flutter package version is
`1.0.0+1`.

## [1.0.0] - 2026-12-21

### Added

- Original Flutter/Dart Live TV application **Gemin** for Android phones and
  Android TV (including Android 11 Smart TV), package
  `dev.johirxofficial.gemin`.
- Remote-driven startup: every launch fetches a fresh `app.json` plus every
  enabled channel source over HTTPS. No remote catalog, channel, URL, header,
  cookie, or token is cached or persisted.
- Strict JSON validation with a single documented bootstrap URL
  (`BootstrapConfig.configUrl`, overridable with
  `--dart-define=APP_CONFIG_URL=...`) and `schema_version` 1 checks.
- Multi-source loading with isolated failure handling: partial failures keep
  the usable catalog and show a warning banner naming failed sources with
  diagnostics and retry; fatal bootstrap/all-sources failures show a dedicated
  error screen with retry.
- Configurable branding and UI: app name, tagline, description, version, logo,
  accent colour, dark theme, destination flags (`show_search`, `show_favorites`,
  `show_recently_watched`, `show_continue_watching`, `show_featured`), and
  `history_limit` (1–100, default 20).
- Native ExoPlayer playback through `video_player` for HLS (`.m3u8`), MP4, raw
  `.ts` (via HLS playlists), DASH, WebM, MKV, MOV, FLV, and auto-detected
  streams. RTSP/RTMP are not supported by the plugin and are rejected at config
  validation.
- Per-stream request options: arbitrary headers, `Referer`, `Cookie`, and auth
  tokens with a layered merge order `defaults < app < source < category <
  channel`, case-insensitive override, canonical `User-Agent`, and defensive
  validation (32 headers max, 64-character names, 4096-character values,
  control characters and hop-by-hop headers rejected).
- Fullscreen player with previous/next channel, play/pause, loading,
  buffering, error and retry states, disposal of the previous native player
  before switching channels, safe handling of obsolete loads, seek controls only
  for finite MP4 streams, and complete cleanup on dismissal.
- Android TV experience: Leanback launcher entry, landscape sidebar navigation,
  large focusable cards with focus rings, D-pad remote support, an on-screen
  D-pad keyboard for Search, and TV focus restoration after the player or
  category routes close.
- Phone experience: portrait-first layout with touch-friendly bottom
  navigation.
- Instant local Search over channel names and descriptions, Favorites,
  Recently Watched, and Continue Watching (recently active live channels, not
  VOD resume positions), all resolved against the freshly fetched catalog.
- Local persistence limited to favorites, UI preferences (history depth
  override, stream format badges), and Hive CE viewing activity records
  containing only channel id, timestamps, and watch count.
- Branding assets, launcher icons, Android TV banner, splash mark, adaptive
  icon resources, and asset generator scripts in `tool/`.
- Unit and widget test suites covering URL validation, header parsing/merging,
  config/source parsing, repository/controller behaviour, player controller
  sequencing, example JSON files, startup/shell flows, TV D-pad focus, search,
  favorites, recent history, settings, and player interactions.
- Documentation: architecture, JSON configuration, hosting guide, Android TV
  guide, build guide, release signing guide, contributing guide, and a GitHub
  Actions workflow for analyze/test/debug/release builds with optional
  secret-based signing.

### Known limitations

- Physical Android TV hardware, a TV emulator image, and physical phones were
  not available in the development environment. Playback and TV remote
  behaviour are verified through unit/widget tests with injected fakes and
  static verification of the `video_player_android` plugin source; they were
  not verified on a physical TV remote or real device.
- RTSP and RTMP streams are not supported by the chosen `video_player`/
  ExoPlayer bridge and are rejected during parsing.
- Release APKs built without `android/key.properties` or CI signing secrets
  are signed with the debug key for local verification only and must not be
  published as production releases.
