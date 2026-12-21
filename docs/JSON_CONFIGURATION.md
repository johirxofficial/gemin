# JSON configuration reference

Gemin is driven by two kinds of remote documents, both fetched fresh on every
launch and manual refresh:

1. the **bootstrap document** `app.json`, and
2. one or more **channel source** documents referenced from `app.json`.

All remote documents must be JSON objects encoded as UTF-8. Unknown fields are
ignored for forward compatibility. `schema_version` is currently **1**.

Requests for these JSON files are made with:

```http
User-Agent: davlink
Accept: application/json
Cache-Control: no-cache, no-store, max-age=0
Pragma: no-cache
Expires: 0
```

and a cache-busting `_dl=<epoch-ms>` query parameter is appended.

---

## 1. Bootstrap document: `app.json`

### Top-level shape

```json
{
  "schema_version": 1,
  "app": { "...": "..." },
  "ui": { "...": "..." },
  "playback": { "...": "..." },
  "sources": [ { "...": "..." } ]
}
```

| Field | Required | Type | Rules |
| --- | --- | --- | --- |
| `schema_version` | yes | integer | Must equal `1`. Newer versions are rejected with an "update the app or publish compatible configuration" message; older/other values are rejected as invalid. |
| `app` | yes | object | See below. |
| `ui` | no | object | Optional; defaults apply when omitted. |
| `playback` | no | object | Optional; `playback.default_headers` is optional. |
| `sources` | yes | array | Non-empty list of source objects. At least one source must have `enabled: true`. |

### `app`

| Field | Required | Type | Default | Rules |
| --- | --- | --- | --- | --- |
| `name` | yes | string | – | Non-empty after trimming. Shown as brand/app name. |
| `tagline` | no | string | `""` (empty → built-in "Live TV, in focus." in UI) | Text. |
| `version` | no | string | `"1.0.0"` | Text. Empty string falls back to default. |
| `description` | no | string | `""` | Text; shown on Home/Settings. |
| `logo` | no | string | `null` | If present and non-empty, must be an allowed URL (HTTPS; see URL rules). Empty string means "no logo". Invalid URL is a fatal validation error. |

### `ui`

| Field | Required | Type | Default | Rules |
| --- | --- | --- | --- | --- |
| `theme` | no | string | `"dark"` | Only `"dark"` is supported in schema 1. Any other string (case-insensitive) is rejected. |
| `accent_color` | no | string | `"#FFB454"` | Exactly `#RRGGBB` hex. Applied to Material theme and focus/accent styling. |
| `show_search` | no | boolean | `true` | Hides the Search destination (sidebar on TV, bottom nav on phone). |
| `show_favorites` | no | boolean | `true` | Hides the Favorites destination and Home rail relevance. |
| `show_recently_watched` | no | boolean | `true` | Hides the Recently Watched rail (and Recent destination when both history flags are off). |
| `show_continue_watching` | no | boolean | `true` | Hides the Continue Watching rail. |
| `show_featured` | no | boolean | `true` | Hides the Featured Channels rail on Home. |
| `history_limit` | no | integer | `20` | Must be between `1` and `100` inclusive. Used as the default history depth; a user's local Settings override takes precedence. |

### `playback`

```json
"playback": {
  "default_headers": {
    "User-Agent": "Dalvik/2.1.0 (Linux; U; Android 11; Smart TV Build/RP1A.200720.011)",
    "Referer": "https://example.com/"
  }
}
```

`playback.default_headers` is an optional object mapping header names to string
values. Invalid entries are skipped with warnings (included in the catalog
warnings shown in diagnostics); they do not fail the whole configuration.
A `playback` value that is not an object is a fatal validation error; a
`default_headers` value that is not an object is ignored with a warning.

The built-in media default is

```text
User-Agent: Dalvik/2.1.0 (Linux; U; Android 11; Smart TV Build/RP1A.200720.011)
```

A `User-Agent` supplied here overrides that default for all streams unless a
source/category/channel overrides it again.

### `sources`

```json
"sources": [
  {
    "id": "bangladesh",
    "name": "Bangladesh",
    "url": "https://config.example.com/gemin/channels/bangladesh.json",
    "enabled": true,
    "sort_order": 10
  }
]
```

| Field | Required | Type | Default | Rules |
| --- | --- | --- | --- | --- |
| `id` | yes | string | – | 1–40 characters matching `^[a-z0-9][a-z0-9_-]{0,39}$` (lowercase letters, digits, `_`, `-`, starting with a letter or digit). Must be unique across `sources`. |
| `name` | yes | string | – | Non-empty display name; used in diagnostics and channel source badges. |
| `url` | yes | string | – | Allowed HTTPS URL (or loopback HTTP for local development; see URL rules). |
| `enabled` | no | boolean | `true` | Disabled sources are never fetched. |
| `sort_order` | no | integer | `0` | Lower values first. Ties sort by lowercased `name`, then `id`. |

Errors here are fatal for that document (malformed source fields, duplicate
IDs, invalid URL, or no enabled sources). Unknown fields on a source object
are ignored for forward compatibility.

### URL rules (apply to every URL in both document types)

A URL is accepted when it:

- is at most 4096 characters, non-empty after trimming;
- contains no whitespace or control characters (`U+0000`–`U+0020`, `U+007F`);
- parses as a URI with scheme and non-empty host;
- has no userinfo (`user:pass@host` is rejected);
- uses `https`, **or** uses `http` with host exactly `localhost`, `127.0.0.1`,
  `::1`, or `10.0.2.2` (Android emulator host loopback).

URLs with credentials, other schemes (`rtsp`, `rtmp`, `file`, `data`, etc.), or
plain HTTP to remote hosts are rejected. The release Android manifest disables
cleartext traffic globally, so loopback HTTP is a debug-build development aid.

---

## 2. Channel source documents

Each enabled source URL must return a JSON object:

```json
{
  "source_id": "bangladesh",
  "updated_at": "2026-12-21T10:00:00Z",
  "headers": {
    "Referer": "https://provider.example/"
  },
  "categories": [
    {
      "id": "news",
      "name": "News",
      "enabled": true,
      "sort_order": 10,
      "headers": { "Cookie": "example=demo" },
      "channels": [
        {
          "id": "bd-news-1",
          "name": "Example News",
          "description": "Example description used by local search.",
          "logo": "https://cdn.example.com/logos/news.png",
          "stream_url": "https://streams.example.com/live/news.m3u8",
          "stream_type": "hls",
          "enabled": true,
          "sort_order": 10,
          "featured": true,
          "headers": {
            "Referer": "https://provider.example/watch",
            "Authorization": "Bearer replace-with-authorized-token"
          }
        }
      ]
    }
  ]
}
```

### Root fields

| Field | Required | Type | Rules |
| --- | --- | --- | --- |
| `source_id` | yes | string | Must exactly match the source `id` in `app.json` (trimmed). Missing or mismatched `source_id` fails the whole source. |
| `categories` | yes | array | Missing or non-list fails the whole source. An empty list is valid. Non-object entries are skipped with warnings. |
| `updated_at` | no | string | ISO-8601 timestamp; parsed for information only. Invalid values produce a warning and are ignored. |
| `headers` | no | object | Media request headers applied to every channel in this source. Invalid header entries are skipped with warnings. |

### Categories

| Field | Required | Type | Default | Notes |
| --- | --- | --- | --- | --- |
| `id` | yes | string | – | Non-empty; unique within the source. Duplicate category IDs keep the first and warn on later ones. |
| `name` | yes | string | – | Non-empty display name. |
| `enabled` | no | boolean | `true` | Disabled categories are hidden in the catalog (their channels are not available). Non-boolean values skip the category with a warning. |
| `sort_order` | no | integer | `0` | Categories sort by `sort_order`, then lowercased `name`, then `id`. Non-integer → warning + `0`. |
| `headers` | no | object | – | Headers applied to every channel in this category. |
| `channels` | no | array | `[]` | Missing → empty. Non-list → warning + empty. |

### Channels

| Field | Required | Type | Default | Notes |
| --- | --- | --- | --- | --- |
| `id` | yes | string | – | Non-empty. Unique within a source at parse time (duplicates warn and are skipped), and globally unique across the assembled catalog (first kept in sorted source/category/channel order). |
| `name` | yes | string | – | Non-empty display name. Searched locally along with `description`. |
| `stream_url` | yes | string | – | Must be an allowed URL (HTTPS / loopback rule). Invalid URLs skip the channel with a warning that never echoes the URL. |
| `stream_type` | yes | string | – | Case-insensitive; see supported values below. Missing/unsupported values skip the channel with a warning. |
| `description` | no | string | `""` | Text used for display and local search. Non-string → warning and ignored. |
| `logo` | no | string | `null` | Optional URL; invalid values warn and fall back to the branded channel avatar. |
| `enabled` | no | boolean | `true` | Disabled channels stay out of the assembled catalog. Non-boolean skips the channel with a warning. |
| `sort_order` | no | integer | `0` | Channels sort by `sort_order`, then lowercased `name`, then `id`. |
| `featured` | no | boolean | `false` | Featured enabled channels appear in the Home "Featured Channels" rail. Non-boolean → warning + `false`. |
| `headers` | no | object | – | Channel-specific media request headers. |

### Supported `stream_type` values

| Value(s) accepted | Canonical type | Playback notes |
| --- | --- | --- |
| `hls`, `m3u8`, `mpegurl` | HLS | Passed to ExoPlayer with `VideoFormat.hls`. Usually `.m3u8`. |
| `mp4`, `m4v` | MP4 | Finite stream. Only finite MP4 exposes seek controls (when duration is reported). |
| `ts`, `mpegts`, `mpeg-ts`, `m2ts` | MPEG-TS | Raw `.ts` via ExoPlayer's extractor pipeline (`formatHint: null`). Prefer direct `.ts` URLs only when the server serves them correctly. |
| `dash`, `mpd` | DASH | Passed with `VideoFormat.dash`. |
| `webm` | WebM | Handled by ExoPlayer. |
| `mkv`, `matroska` | MKV | Handled by ExoPlayer. |
| `mov`, `qt` | MOV | Handled by ExoPlayer. |
| `flv` | FLV | Handled by ExoPlayer where the container/codec is supported by the device. |
| `auto`, `other`, `stream` | Auto | No format hint; ExoPlayer inspects URL/response. |

**Not supported:** `rtsp`, `rtmp`, and other schemes outside HTTP(S) are
rejected at validation, because Flutter's `video_player`/Media3 bridge used
here does not expose those protocols.

"Raw `.ts`" in this project means an MPEG-TS stream URL chosen with
`stream_type: "ts"` (or an HLS playlist whose segments are `.ts`). The codec
must be supported by the device's ExoPlayer/MediaCodec stack; the app does not
transcode.

---

## 3. Request headers for playback

Channels receive the merged `streamHeaders` map at playback. Later layers
override earlier layers using case-insensitive header names:

```text
built-in media defaults
  < app.json playback.default_headers
    < source headers
      < category headers
        < channel headers
```

Rules enforced by `StreamHeaders`:

- At most **32** accepted headers per `headers` object; extra headers are
  ignored with a warning.
- Header names: 1–64 characters, valid HTTP token characters as defined by
  RFC 9110: ASCII letters, digits, or ``!#$%&'*+-.^_`|~``.
- Header values: non-empty strings up to 4096 characters, no control
  characters (`U+0000`–`U+001F`, `U+007F`).
- Blocked names (rejected with warning): `connection`, `content-length`,
  `host`, `keep-alive`, `proxy-connection`, `te`, `trailer`,
  `transfer-encoding`, `upgrade`.
- `User-Agent` is canonicalised to exactly `User-Agent` regardless of input
  casing (so the plugin forwards it to ExoPlayer). Other names keep the casing
  of the winning layer.
- `Referer`, `Cookie`, `Authorization`, `Origin`, `X-*`, and similar headers are
  passed through to ExoPlayer as supplied. You are responsible for using only
  headers you are authorized to send.

Header values are never written to logs, warnings, diagnostics, or local
storage.

---

## 4. Failure handling summary

| Situation | Result |
| --- | --- |
| `app.json` network/HTTP/JSON error | Fatal startup error; retry re-fetches everything. |
| `app.json` schema/validation error | Fatal startup error with a specific message; no sources are fetched. |
| One or more enabled sources fail to fetch or fail validation | The usable catalog still loads. Banner lists failed source names and details; retry/refresh re-fetches all sources. |
| All enabled sources fail | Fatal startup error ("None of the enabled channel sources could be loaded") with per-source details. |
| Invalid category/channel/header/logo within a source | Item skipped with a warning; source remains loaded. Warnings are visible in diagnostics. |
| Duplicate channel `id` | First occurrence in sorted source/category/channel order is kept; later ones are skipped with a warning naming the channel id and source. |
| Disabled source/category/channel | Never fetched (source) or hidden from the catalog (category/channel). |

On a manual refresh that fails while a previously loaded in-memory catalog is
still on screen, Gemin keeps that catalog for the session and reports the
refresh error inline.
