# Gemin architecture

This document describes how the Flutter app is structured and why.

## Goals reflected in the design

- Remote-driven: branding, UI flags, sources, categories, and channels come
  from a fresh `app.json` + source JSON on every launch and manual refresh.
- No remote catalog persistence, and no logging or persistence of headers,
  cookies, tokens, or stream URLs.
- Strict separation between parsing untrusted JSON and assembling a usable
  catalog, so failures are isolated and explainable.
- Phone-first touch UI plus a fully remote-operable Android TV UI.
- A player that owns native resources carefully: one active handle at a time,
  previous handle disposed before switching, stale async results ignored.

## Layers

```text
lib/
├── main.dart                 entry point; builds GeminApp with defaults
├── app.dart                  MultiProvider wiring, remote theme, TvFocusMemoryScope
├── core/
│   ├── config/               BootstrapConfig (config URL, schema, constants)
│   ├── device/               DeviceModeDetector (MethodChannel TV detection)
│   ├── errors/               RemoteFetchException, Config/Source validation,
│   │                         CatalogLoadException
│   ├── network/              RemoteJsonClient, ApiHeaders, StreamHeaders,
│   │                         UrlValidator, JsonFetcher interface
│   ├── theme/                GeminTheme (dark palette + remote accent)
│   └── utils/                time/duration formatting
├── data/
│   ├── models/               AppConfig, UiConfig, SourceConfig, Catalog,
│   │                         ChannelCategory, Channel, StreamType, SourceCatalog
│   ├── parsers/              AppConfigParser, SourceParser, CatalogAssembler
│   ├── repositories/         CatalogRepository + RemoteCatalogRepository
│   └── local/                PreferencesStore (SharedPreferencesWrapper /
│                             MemoryPreferencesStore) and ActivityStore
│                             (HiveActivityStore / MemoryActivityStore)
├── state/                    CatalogController, PreferencesController,
│                             ActivityController (ChangeNotifier)
├── features/
│   ├── startup/              StartupScreen + fatal error screen
│   ├── shell/                AppRoot (device mode + lifecycle), PhoneShell,
│   │                         TvShell, AppSections, channel launcher helpers
│   ├── home/                 HomeScreen (rails + hero)
│   ├── categories/           CategoriesScreen + CategoryChannelsScreen
│   ├── search/               SearchScreen + TvKeyboard
│   ├── favorites/            FavoritesScreen
│   ├── recent/               RecentScreen (TV) / Home rails (phone + TV)
│   ├── settings/             SettingsScreen
│   └── player/               PlaybackEngine interface, VideoPlayerPlaybackEngine,
│                             PlayerController, PlayerScreen
└── shared/
    ├── branding/             GeminMark, GeminBrandLockup, GeminBackdrop, panels
    ├── navigation/           TvFocusMemory, TvFocusMemoryScope, TvFocusable
    └── widgets/              headers/buttons/empty states, channel grid/rails,
                              source failure banner and diagnostics dialog
```

## Startup and refresh flow

1. `main.dart` runs `GeminApp` with `RemoteCatalogRepository` (using
   `RemoteJsonClient` and `BootstrapConfig.configUri`), the SharedPreferences
   and Hive stores, the default `VideoPlayerPlaybackEngine`, and the Android
   `DeviceModeDetector`.
2. `GeminApp` creates providers. `CatalogController.load()` starts immediately.
   `PreferencesController.load()` and `ActivityController.load()` run in
   parallel and only touch local storage.
3. `AppRoot` resolves TV vs phone through `DeviceModeDetector.isTelevision()`
   (Android `UiModeManager` / Leanback features via MethodChannel). The branded
   `StartupScreen` is shown while loading.
4. `RemoteCatalogRepository.loadCatalog()`:
   - fetches `app.json` with `User-Agent: davlink` and no-cache headers plus a
     `_dl` timestamp query parameter;
   - validates it with `AppConfigParser` (fatal on failure);
   - computes baseline media headers: built-in Dalvik Smart TV `User-Agent`
     overlaid with `playback.default_headers`;
   - fetches every **enabled** source concurrently;
   - parses each source with `SourceParser` (failure isolated per source);
   - assembles a `Catalog` with `CatalogAssembler` (disabled categories and
     channels removed, duplicate global channel IDs dropped with warnings,
     per-source statuses and diagnostics preserved);
   - throws `CatalogLoadException` if the bootstrap failed or if no enabled
     source loaded.
5. `CatalogController` exposes `status`:
   - `loading` → startup screen,
   - `error` with no catalog → `StartupErrorScreen` listing what failed and a
     retry action,
   - loaded catalog (possibly with partial source failures) → `PhoneShell` or
     `TvShell`, where the shell shows `SourceFailureBanner` when
     `catalog.hasPartialFailure`.

Manual refresh calls the same `CatalogController.load()`. A new request
generation invalidates obsolete in-flight responses and stale progress
callbacks; duplicate refresh taps are ignored while a load is active. If a
refresh fails while an earlier fresh catalog is still on screen, the app keeps
that in-memory catalog and shows inline feedback with the new error.

There is no persistent cache and no bundled channel fallback. Remote data lives
only in memory for the current process.

## Parsing and validation

- `UrlValidator` requires HTTPS, rejects userinfo, control characters,
  whitespace, and unsupported schemes; plain HTTP is allowed only for loopback
  development hosts (`localhost`, `127.0.0.1`, `::1`, `10.0.2.2`) and the
  release manifest still disables cleartext traffic.
- `StreamHeaders` enforces at most 32 headers, 64-character names matching HTTP
  token syntax, 4096-character values, no control characters, no empty values,
  and blocks hop-by-hop/framing headers (`connection`, `content-length`, `host`,
  `keep-alive`, `proxy-connection`, `te`, `trailer`, `transfer-encoding`,
  `upgrade`). Header names are matched case-insensitively on merge; the
  canonical spelling `User-Agent` is enforced because
  `video_player_android` only forwards it to ExoPlayer when spelled exactly
  that way. All other names keep the casing supplied by the winning layer.
- `AppConfigParser` validates the bootstrap document. Root-shape or schema
  mismatches throw `ConfigValidationException`; invalid header entries inside
  `playback.default_headers` become warnings and are skipped.
- `SourceParser` rejects a whole source for root-shape errors (missing or
  mismatched `source_id`, missing `categories` list) and skips individual
  invalid categories/channels with secret-free warnings. It sorts categories
  and channels and retains disabled entries for the assembler.
- `CatalogAssembler` removes disabled categories/channels, enforces globally
  unique channel IDs (first kept in source/category/channel sort order), and
  produces `SourceStatus` entries for every enabled source only.

Warnings and diagnostics never include stream URLs, header values, cookies, or
tokens.

## State management

Provider-based `ChangeNotifier` controllers:

- `CatalogController` – remote catalog lifecycle, generation token, progress
  message, error and error details, partial-failure diagnostics.
- `PreferencesController` – favorite IDs, optional history-limit override,
  stream-badge visibility; writes to SharedPreferences; keeps in-memory state
  if storage fails.
- `ActivityController` – local viewing activity (Hive CE box `gemin_activity`):
  channel ID, first/last watched timestamps, watch count. Resolves IDs against
  the fresh catalog so unavailable channels are hidden but retained. Produces
  Continue Watching (most recently active live channels) and Recently Watched
  lists. Live channels always restart; no VOD resume position is stored.

## UI shells and navigation

- `PhoneShell`: `Scaffold` with a `NavigationBar` (`phone-navigation-bar`) and
  an `IndexedStack`. Destinations come from hosted flags: Home, Categories,
  Search (if enabled), Favorites (if enabled), Settings. Recently Watched and
  Continue Watching appear as Home rails.
- `TvShell`: landscape `Row` with a 252 px sidebar and an `IndexedStack` of
  screens. Destinations: Home, Categories, Search (flag), Favorites (flag),
  Recent (when either history flag is enabled), Settings.
- `AppSections` defines the enum and labels/icons; `AppDestinations.forPhone`
  and `AppDestinations.forTv` apply UI flags.
- Pushed routes: category channel lists (`CategoryChannelsScreen`) and the
  fullscreen player. `channel_launcher.dart` wraps opening the player and
  restores TV focus to the launching card after the route pops.

## TV focus system

- `TvFocusable` is a focusable D-pad/touch wrapper. It handles
  Select/Enter/NumpadEnter/GameButtonA/Space as activation, exposes focus state
  to its builder for focus rings, and records focus changes.
- `TvFocusMemory` maps stable string keys to `FocusNode`s. `TvFocusMemoryScope`
  is installed above the `Navigator` in `GeminApp`, so focus nodes survive
  route pushes/pops.
- Key conventions: `tv:nav:<section>`, `<prefix>:<channelId>` for cards and
  rails, `search:key:<token>` for the TV keyboard, `player:*` for overlay
  buttons. Screens remember their scroll state through the `IndexedStack`.
- The TV player's root focus node (`player:root`) has `skipTraversal: true`:
  it catches Left/Right zapping and Select while controls are hidden, but is
  never a directional-focus target between overlay buttons.

## Player

`features/player/` is split into:

- `PlaybackEngine` / `PlaybackHandle` / `PlaybackSnapshot`: abstraction over
  playback, with `VideoPlayerPlaybackEngine` as the production implementation
  using `video_player`. HLS maps to `VideoFormat.hls`, DASH to
  `VideoFormat.dash`, everything else uses `formatHint: null` so ExoPlayer's
  extractor pipeline handles MP4, TS, WebM, MKV, MOV, FLV, etc. Channel
  `streamHeaders` are forwarded as `httpHeaders`.
- `PlayerController`: owns at most one handle. `_load` increments a token,
  removes the old snapshot listener, awaits disposal of the previous handle
  **before** calling `engine.open`, ignores obsolete results after disposal or
  newer loads, records activity only after successful initialization, exposes
  `canSeek` only for `StreamType.mp4` with a positive duration, clamps seeks,
  and turns failures into short user-facing messages without URLs or headers.
- `PlayerScreen`: fullscreen route with top/bottom overlays. TV remote model:
  controls hidden → Left/Right zaps previous/next channel, Select shows
  controls; controls visible → D-pad moves between overlay buttons, Select
  activates, Back exits. Phone: tap toggles controls and touch controls are
  shown; a slider appears only for finite MP4. Auto-hide timer (4 s) hides
  controls only while playing and not seeking. Wakelock is best-effort.
  `dispose()` cancels timers, removes listeners, disposes the controller, and
  releases the wakelock.

## Android host

- `MainActivity.kt` routes hardware volume keys to media and exposes the
  `dev.johirxofficial.gemin/device` MethodChannel (`isTelevision`) checking
  `UI_MODE_TYPE_TELEVISION`, `FEATURE_LEANBACK`, and `FEATURE_TELEVISION`.
- `AndroidManifest.xml` declares internet/network-state permissions, optional
  Leanback/touchscreen/television features, `android:banner` TV banner,
  `LAUNCHER` + `LEANBACK_LAUNCHER` categories, and
  `usesCleartextTraffic="false"`. The debug manifest overlay enables cleartext
  for local development only.
- Gradle signing reads optional `android/key.properties`; without it, release
  falls back to the debug signing key and calls Gradle's `logger.warn(...)`
  (local verification only; confirm with `apksigner`).

## Testing strategy

- Unit tests inject `MapJsonFetcher`, memory stores, fixed clocks, and
  `FakePlaybackEngine` to test parsers, repository, controllers, and player
  sequencing deterministically.
- Widget tests pump `GeminApp` with `FixedDeviceModeDetector(television: ...)`
  and explicit phone/TV surfaces, drive real D-pad key events, and assert focus
  labels (`gemin:...`) and rendered state.
- `test/examples_test.dart` validates the checked-in example JSON end to end.
