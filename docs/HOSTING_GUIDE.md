# Hosting guide

Gemin reads its bootstrap document and channel sources from the network on
every launch. This guide covers where to host them, how to point the app at
them, and how to verify delivery.

## 1. What you need to host

A directory tree (any static host works), for example:

```text
https://your-host.example/gemin/
├── app.json
└── channels/
    ├── bangladesh.json
    ├── international.json
    ├── sports.json
    └── entertainment.json
```

- `app.json` references each channel file by its absolute HTTPS URL.
- Stream URLs inside channel files can point to any HTTPS origin you are
  authorized to use. They do not need to be on the same host.
- The example files in `examples/` use URLs under
  `https://raw.githubusercontent.com/johirxofficial/gemin/main/examples/`,
  which are served live from the public `johirxofficial/gemin` repository on
  branch `main`. Replace them with your own HTTPS URLs for production.

> Keep your production lineup in a repository or bucket you control. A public
> `app.json` is visible to anyone who knows its URL.

## 2. Hosting choices

Any HTTPS static host that serves files with `Content-Type: application/json`
or `text/plain` works:

- GitHub Pages or a public GitHub repository (`raw.githubusercontent.com`)
- Cloudflare R2 / Pages, Netlify, Vercel, Firebase Hosting
- Amazon S3 + CloudFront
- Your own web server with a TLS certificate

Requirements and tips:

- **HTTPS is mandatory** for any non-loopback host. The app rejects HTTP URLs
  for remote hosts and release builds block cleartext traffic at the manifest
  level.
- **Do not enable aggressive server caching** for `app.json` or channel files,
  or ensure caches revalidate. Gemin already sends `Cache-Control: no-cache,
  no-store, max-age=0`, `Pragma: no-cache`, `Expires: 0`, and appends a unique
  `_dl` query parameter to every JSON request. Make sure your host ignores
  unknown query parameters when resolving the file (GitHub raw, object stores,
  and typical static hosts do).
- Return the JSON document directly as the response body (no HTML wrapper, no
  redirect to a login page). Non-2xx status codes are treated as failures.
- Keep responses reasonably small. Sources are fetched concurrently and parsed
  in memory.

### GitHub raw example

```text
https://raw.githubusercontent.com/<owner>/<repo>/<branch>/config/app.json
```

`raw.githubusercontent.com` is served over HTTPS, supports arbitrary `_dl`
query parameters, and is fine for public configurations. Remember that
`raw.githubusercontent.com` caching can lag behind commits by a few minutes;
for faster propagation use Pages/Netlify/R2 or add a cache-busting deploy path.

### Local development

For testing against files on your machine, serve over loopback HTTP (allowed
only for `localhost`, `127.0.0.1`, `::1`, `10.0.2.2`):

```bash
# from the repository root
python -m http.server 8080 --directory examples
```

Then run a debug build pointed at it:

```bash
flutter run --dart-define=APP_CONFIG_URL=http://localhost:8080/app.json
```

Notes:

- From the Android emulator, host loopback is `http://10.0.2.2:8080/app.json`.
- From a physical device on your LAN, use an HTTPS tunnel or host; a LAN IP
  over plain HTTP is rejected by URL validation, and release builds block
  cleartext traffic.
- `examples/app.json` references `raw.githubusercontent.com` URLs for its
  channel files, so a local `app.json` test will still fetch those sources from
  the internet unless you create a local copy whose source URLs point at
  `http://localhost:8080/channels/...`.

## 3. Pointing Gemin at your hosted `app.json`

The bootstrap URL lives in one documented place:
`lib/core/config/bootstrap_config.dart` → `BootstrapConfig.configUrl`.

- **Compile-time override (recommended):**

  ```bash
  flutter build apk --release \
    --dart-define=APP_CONFIG_URL=https://your-host.example/gemin/app.json
  ```

- **Change the default in source:** edit `BootstrapConfig.configUrl`'s
  `defaultValue`. Keep it HTTPS and keep the value documented for your
  deployment.

- **Debug run:** `flutter run --dart-define=APP_CONFIG_URL=...`.

The URL is validated when parsed. Only the bootstrap URL is compiled in;
nothing else is hardcoded.

## 4. CORS and platforms

Gemin is an Android app; it issues native HTTP requests, so browser CORS does
not apply to the app itself. If you also host a web preview, configure CORS on
your JSON endpoints. Playback requests are made by ExoPlayer on-device, so
providers may require specific `User-Agent`, `Referer`, `Origin`, `Cookie`, or
token headers (see `docs/JSON_CONFIGURATION.md`).

## 5. Publishing checklist

1. Replace example URLs and placeholder metadata with your own content.
2. Validate every URL uses HTTPS and is reachable from a mobile network.
3. Check provider authorization/terms for every stream you include.
4. Verify `schema_version` is `1`.
5. Test a debug build first:
   - open the app with network access and confirm all sources load,
   - tap **Refresh** to confirm a second fresh fetch succeeds,
   - toggle airplane mode and confirm the fatal error screen explains the
     network failure and **Try again** recovers once back online,
   - temporarily break one source URL to confirm the partial-failure banner
     names it and the rest of the catalog still works.
6. Build release with `--dart-define=APP_CONFIG_URL=...` and proper signing
   (see `docs/RELEASE_SIGNING.md`).
7. Serve your hosted files over HTTPS only and monitor availability; if your
   configuration host is down, new launches fail (the app has no stale cache
   by design).

## 6. Operational notes

- **Every launch is a cold fetch.** Expect one request to `app.json` plus one
  request per enabled source each time the app starts or the user taps
  Refresh. Cache-busting means each request has a new `_dl` parameter.
- **Partial outage behaviour:** if one source returns 5xx, malformed JSON, or
  times out (12-second timeout per request), the other sources still load and
  the shell shows a banner naming the failed source with **Details** and
  **Retry**.
- **Total outage behaviour:** if `app.json` fails or every enabled source
  fails, the startup error screen lists what failed and offers **Try again**.
- **Never put secrets in URLs or client-side JSON that you would not want
  exposed.** Header values configured in JSON are delivered to the device; they
  are not logged or stored by Gemin, but anyone who can fetch your JSON can
  read them. Prefer short-lived, provider-issued tokens or your own signed
  redirect service if you need stronger protection.
- **Diagnostics** shown in-app include source names, error messages, skipped
  item counts, and warnings. They never include stream URLs or header values.
