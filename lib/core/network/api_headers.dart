/// Network identities used by Gemin.
///
/// `davlink` is the required User-Agent for application JSON requests.
/// Media streams default to the Dalvik Smart TV identity because many
/// authorized providers gate playback by User-Agent. Any of these defaults can
/// be overridden per app, source, category, or channel via JSON headers.
abstract final class NetworkIdentity {
  static const String appUserAgent = 'davlink';
  static const String mediaUserAgent =
      'Dalvik/2.1.0 (Linux; U; Android 11; Smart TV Build/RP1A.200720.011)';
}

/// Header sets owned by the application's networking layer.
///
/// Remote JSON is always requested fresh. The Dart HTTP client has no
/// persistent cache, and these request headers prevent intermediary caches
/// from serving stale configuration.
abstract final class ApiHeaders {
  static const Map<String, String> json = <String, String>{
    'User-Agent': NetworkIdentity.appUserAgent,
    'Accept': 'application/json',
    'Cache-Control': 'no-cache, no-store, max-age=0',
    'Pragma': 'no-cache',
    'Expires': '0',
  };

  /// Baseline headers for media playback. Configured headers are merged on top
  /// with this order: defaults < app < source < category < channel.
  static const Map<String, String> defaultMedia = <String, String>{
    'User-Agent': NetworkIdentity.mediaUserAgent,
  };

  /// Remote logos are application-controlled requests and use the app identity.
  static const Map<String, String> image = <String, String>{
    'User-Agent': NetworkIdentity.appUserAgent,
  };
}
