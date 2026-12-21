import '../network/api_headers.dart';

/// Parsing and merging rules for user-supplied media request headers.
///
/// Headers are treated as untrusted input. They are never logged or persisted;
/// they live in memory for the lifetime of the loaded catalog and are handed
/// directly to the native media backend.
abstract final class StreamHeaders {
  static const int maxHeaderCount = 32;
  static const int maxNameLength = 64;
  static const int maxValueLength = 4096;

  static final RegExp _tokenPattern = RegExp(
    r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$",
  );
  static final RegExp _controlCharacters = RegExp(r'[\u0000-\u001F\u007F]');

  /// Hop-by-hop or framing headers are rejected because they can corrupt the
  /// HTTP exchange and are never needed for authorized stream playback.
  static const Set<String> blockedHeaderNames = <String>{
    'connection',
    'content-length',
    'host',
    'keep-alive',
    'proxy-connection',
    'te',
    'trailer',
    'transfer-encoding',
    'upgrade',
  };

  /// Merges [overlay] onto [base] using case-insensitive header names. The
  /// casing from the overriding layer is preserved.
  static Map<String, String> merge(
    Map<String, String> base,
    Map<String, String>? overlay,
  ) {
    final result = <String, String>{};
    final indexByLowerName = <String, String>{};

    void apply(Map<String, String>? layer) {
      if (layer == null) return;
      for (final entry in layer.entries) {
        final lower = entry.key.toLowerCase();
        final canonicalName = lower == 'user-agent' ? 'User-Agent' : entry.key;
        final previous = indexByLowerName[lower];
        if (previous != null) {
          result.remove(previous);
        }
        indexByLowerName[lower] = canonicalName;
        result[canonicalName] = entry.value;
      }
    }

    apply(base);
    apply(overlay);
    return Map<String, String>.unmodifiable(result);
  }

  /// Resolves the baseline media headers (including the Dalvik default) with
  /// application-level defaults from `app.json`.
  static Map<String, String> appDefaults(Map<String, String>? configured) {
    return merge(ApiHeaders.defaultMedia, configured);
  }

  /// Parses an optional `headers` object. Invalid entries are skipped and
  /// reported through [warnings] without echoing header values.
  static Map<String, String>? parse(
    Object? raw, {
    required String scope,
    required List<String> warnings,
  }) {
    if (raw == null) return null;
    if (raw is! Map) {
      warnings.add('$scope: "headers" must be an object — ignored.');
      return null;
    }

    final parsed = <String, String>{};
    final indexByLowerName = <String, String>{};
    var accepted = 0;

    for (final entry in raw.entries) {
      final rawName = entry.key;
      if (rawName is! String) {
        warnings.add('$scope: a header name must be text — entry ignored.');
        continue;
      }
      final name = rawName.trim();
      if (name.isEmpty ||
          name.length > maxNameLength ||
          !_tokenPattern.hasMatch(name)) {
        warnings.add('$scope: header name "$_safeName(name)" is invalid — ignored.');
        continue;
      }
      final lower = name.toLowerCase();
      if (blockedHeaderNames.contains(lower)) {
        warnings.add('$scope: header "$name" is not allowed — ignored.');
        continue;
      }

      // video_player_android only forwards the User-Agent to ExoPlayer's
      // `setUserAgent` when the key is spelled exactly "User-Agent". Keep the
      // canonical spelling so a lowercase override cannot fall back to
      // ExoPlayer's built-in identity.
      final canonicalName = lower == 'user-agent' ? 'User-Agent' : name;

      final rawValue = entry.value;
      if (rawValue is! String) {
        warnings.add('$scope: header "$name" must have a text value — ignored.');
        continue;
      }
      final value = rawValue.trim();
      if (value.isEmpty) {
        warnings.add('$scope: header "$name" has an empty value — ignored.');
        continue;
      }
      if (value.length > maxValueLength || _controlCharacters.hasMatch(value)) {
        warnings.add(
          '$scope: header "$name" contains unsupported characters or is too long — ignored.',
        );
        continue;
      }

      final previous = indexByLowerName[lower];
      if (previous != null) {
        parsed.remove(previous);
      } else {
        accepted++;
        if (accepted > maxHeaderCount) {
          warnings.add(
            '$scope: more than $maxHeaderCount headers were supplied — extra headers ignored.',
          );
          break;
        }
      }
      indexByLowerName[lower] = canonicalName;
      parsed[canonicalName] = value;
    }

    return parsed;
  }

  static String _safeName(String value) {
    if (value.length <= 32) return value;
    return '${value.substring(0, 32)}…';
  }
}
