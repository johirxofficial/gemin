# Example remote configuration and channel sources

Everything in this folder is **example configuration for Gemin**. It is the
default bootstrap target only so a fresh checkout has something valid to load:

- `app.json` – bootstrap document (`schema_version` 1). It points at the four
  channel files below using their public `raw.githubusercontent.com` URLs.
- `channels/bangladesh.json`, `channels/international.json`,
  `channels/sports.json`, `channels/entertainment.json` – example sources.

## Stream URLs are placeholders for authorized testing only

The channels in these files are **not** a real TV lineup and do not claim to be
official broadcaster feeds. Every `stream_url` is a public test/demo stream
published by its provider for testing (for example Mux, Apple, W3C, Shaka
Player, MDN, Samplelib, and Akamai demo assets). They are included only to
exercise playback formats and request headers:

- HLS (`.m3u8`)
- raw MPEG-TS (`.ts` carried in an HLS variant/segment playlist)
- MP4 (finite VOD streams)
- DASH (`.mpd`)

Treat every URL here as a placeholder. Before publishing your own `app.json`,
replace the sources with streams you are legally authorized to distribute, and
check each provider's terms of service and geo-restrictions.

## Illustrative headers only

The `Referer`, `Cookie`, `Authorization`, and custom header examples use
obviously fake values (`example.test`, `demo=...`, `token=...`). They exist to
demonstrate per-source, per-category, and per-channel request headers. They are
not credentials and are never logged or persisted by Gemin.

## Hosting your own copy

Do not publish your production lineup in this repository unless you intend it
to be public. Fork or create a separate configuration repository/page and build
with:

```bash
flutter build apk --release \
  --dart-define=APP_CONFIG_URL=https://your-host.example/gemin/app.json
```

See `docs/HOSTING_GUIDE.md` and `docs/JSON_CONFIGURATION.md` for the full
schema and operational guidance.
