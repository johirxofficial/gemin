import '../../core/config/bootstrap_config.dart';
import '../../core/errors/exceptions.dart';
import '../../core/network/stream_headers.dart';
import '../../core/network/url_validator.dart';
import '../models/app_config.dart';
import '../models/source_config.dart';

/// Strict validator/parser for the remote `app.json` bootstrap document.
///
/// Required structure errors fail fast with a precise, secret-free message.
/// Unknown fields are ignored for forward compatibility. Schema versions newer
/// than [BootstrapConfig.supportedSchemaVersion] are rejected explicitly.
abstract final class AppConfigParser {
  static const int defaultHistoryLimit = 20;
  static const int minHistoryLimit = 1;
  static const int maxHistoryLimit = 100;
  static const String defaultAccent = '#FFB454';

  static final RegExp _accentPattern = RegExp(r'^#[0-9a-fA-F]{6}$');
  static final RegExp _sourceIdPattern = RegExp(r'^[a-z0-9][a-z0-9_-]{0,39}$');

  static AppConfig parse(Map<String, dynamic> json) {
    final warnings = <String>[];
    final version = _requireInt(json, 'schema_version', 'app.json');
    if (version != BootstrapConfig.supportedSchemaVersion) {
      if (version > BootstrapConfig.supportedSchemaVersion) {
        throw ConfigValidationException(
          'app.json uses schema_version $version, but this build supports '
          'schema version ${BootstrapConfig.supportedSchemaVersion}. '
          'Update the app or publish compatible configuration.',
        );
      }
      throw ConfigValidationException(
        'app.json has invalid schema_version $version; expected '
        '${BootstrapConfig.supportedSchemaVersion}.',
      );
    }

    final app = _parseApp(_requireMap(json, 'app', 'app.json'));
    final ui = _parseUi(_optionalMap(json, 'ui', 'app.json'));
    final playbackHeaders = _parsePlayback(json, warnings);

    final rawSources = json['sources'];
    if (rawSources is! List) {
      throw const ConfigValidationException(
        'app.json: "sources" must be a non-empty list.',
      );
    }
    if (rawSources.isEmpty) {
      throw const ConfigValidationException(
        'app.json: "sources" must contain at least one source.',
      );
    }

    final sources = <SourceConfig>[];
    final seenIds = <String>{};
    for (var i = 0; i < rawSources.length; i++) {
      final raw = rawSources[i];
      final path = 'app.json → sources[$i]';
      if (raw is! Map) {
        throw ConfigValidationException('$path must be an object.');
      }
      final map = Map<String, dynamic>.from(raw);
      final id = _requireText(map, 'id', path);
      if (!_sourceIdPattern.hasMatch(id)) {
        throw ConfigValidationException(
          '$path.id must be 1–40 characters of lowercase letters, digits, '
          'underscores, or hyphens, starting with a letter or digit.',
        );
      }
      if (!seenIds.add(id)) {
        throw ConfigValidationException(
          '$path.id "$id" is duplicated; every source id must be unique.',
        );
      }
      final name = _requireText(map, 'name', path);
      final url = _requireText(map, 'url', path);
      if (!UrlValidator.isAllowedRemoteUrl(url)) {
        throw ConfigValidationException(
          '$path.url must be a valid HTTPS URL (HTTP is allowed only for '
          'loopback development hosts).',
        );
      }
      final enabled = _optionalBool(map, 'enabled', path, fallback: true);
      final sortOrder = _optionalInt(map, 'sort_order', path, fallback: 0);
      sources.add(
        SourceConfig(
          id: id,
          name: name,
          url: url,
          enabled: enabled,
          sortOrder: sortOrder,
        ),
      );
    }

    if (!sources.any((source) => source.enabled)) {
      throw const ConfigValidationException(
        'app.json: at least one source must be enabled.',
      );
    }

    sources.sort(SourceConfig.compare);

    return AppConfig(
      schemaVersion: version,
      app: app,
      ui: ui,
      playbackDefaultHeaders: Map<String, String>.unmodifiable(
        playbackHeaders ?? const <String, String>{},
      ),
      sources: List<SourceConfig>.unmodifiable(sources),
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  static AppInfo _parseApp(Map<String, dynamic> map) {
    const path = 'app.json → app';
    final name = _requireText(map, 'name', path);
    final tagline = _optionalText(map, 'tagline', path, fallback: '');
    final version = _optionalText(map, 'version', path, fallback: '1.0.0');
    final description = _optionalText(map, 'description', path, fallback: '');
    return AppInfo(
      name: name,
      tagline: tagline,
      version: version,
      description: description,
      logoUrl: _optionalUrl(map, 'logo', path),
    );
  }

  static UiConfig _parseUi(Map<String, dynamic>? map) {
    const path = 'app.json → ui';
    if (map == null) {
      return const UiConfig(
        theme: 'dark',
        accentColor: defaultAccent,
        showSearch: true,
        showFavorites: true,
        showRecentlyWatched: true,
        showContinueWatching: true,
        showFeatured: true,
        historyLimit: defaultHistoryLimit,
      );
    }

    var theme = 'dark';
    final rawTheme = map['theme'];
    if (rawTheme != null) {
      if (rawTheme is! String) {
        throw const ConfigValidationException('$path.theme must be text.');
      }
      theme = rawTheme.trim().toLowerCase();
      if (theme != 'dark') {
        throw ConfigValidationException(
          'Unsupported ui.theme "$rawTheme"; this release supports only "dark".',
        );
      }
    }

    var accent = defaultAccent;
    final rawAccent = map['accent_color'];
    if (rawAccent != null) {
      if (rawAccent is! String || !_accentPattern.hasMatch(rawAccent.trim())) {
        throw const ConfigValidationException(
          '$path.accent_color must be a #RRGGBB hex color.',
        );
      }
      accent = rawAccent.trim().toUpperCase();
    }

    final historyLimit = _optionalInt(
      map,
      'history_limit',
      path,
      fallback: defaultHistoryLimit,
    );
    if (historyLimit < minHistoryLimit || historyLimit > maxHistoryLimit) {
      throw const ConfigValidationException(
        '$path.history_limit must be between $minHistoryLimit and '
        '$maxHistoryLimit.',
      );
    }

    return UiConfig(
      theme: theme,
      accentColor: accent,
      showSearch: _optionalBool(map, 'show_search', path, fallback: true),
      showFavorites: _optionalBool(map, 'show_favorites', path, fallback: true),
      showRecentlyWatched: _optionalBool(
        map,
        'show_recently_watched',
        path,
        fallback: true,
      ),
      showContinueWatching: _optionalBool(
        map,
        'show_continue_watching',
        path,
        fallback: true,
      ),
      showFeatured: _optionalBool(map, 'show_featured', path, fallback: true),
      historyLimit: historyLimit,
    );
  }

  static Map<String, String>? _parsePlayback(
    Map<String, dynamic> json,
    List<String> warnings,
  ) {
    final playback = _optionalMap(json, 'playback', 'app.json');
    if (playback == null || playback['default_headers'] == null) {
      return null;
    }
    return StreamHeaders.parse(
      playback['default_headers'],
      scope: 'app.json → playback.default_headers',
      warnings: warnings,
    );
  }

  static Map<String, dynamic> _requireMap(
    Map<String, dynamic> map,
    String key,
    String path,
  ) {
    final value = map[key];
    if (value is! Map) {
      throw ConfigValidationException('$path: "$key" must be an object.');
    }
    return Map<String, dynamic>.from(value);
  }

  static Map<String, dynamic>? _optionalMap(
    Map<String, dynamic> map,
    String key,
    String path,
  ) {
    final value = map[key];
    if (value == null) return null;
    if (value is! Map) {
      throw ConfigValidationException('$path: "$key" must be an object.');
    }
    return Map<String, dynamic>.from(value);
  }

  static int _requireInt(
    Map<String, dynamic> map,
    String key,
    String path,
  ) {
    final value = map[key];
    if (value is! int) {
      throw ConfigValidationException('$path: "$key" must be an integer.');
    }
    return value;
  }

  static int _optionalInt(
    Map<String, dynamic> map,
    String key,
    String path, {
    required int fallback,
  }) {
    final value = map[key];
    if (value == null) return fallback;
    if (value is! int) {
      throw ConfigValidationException('$path.$key must be an integer.');
    }
    return value;
  }

  static bool _optionalBool(
    Map<String, dynamic> map,
    String key,
    String path, {
    required bool fallback,
  }) {
    final value = map[key];
    if (value == null) return fallback;
    if (value is! bool) {
      throw ConfigValidationException('$path.$key must be true or false.');
    }
    return value;
  }

  static String _requireText(
    Map<String, dynamic> map,
    String key,
    String path,
  ) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw ConfigValidationException(
        '$path.$key must be a non-empty string.',
      );
    }
    return value.trim();
  }

  static String _optionalText(
    Map<String, dynamic> map,
    String key,
    String path, {
    required String fallback,
  }) {
    final value = map[key];
    if (value == null) return fallback;
    if (value is! String) {
      throw ConfigValidationException('$path.$key must be text.');
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? fallback : trimmed;
  }

  static String? _optionalUrl(
    Map<String, dynamic> map,
    String key,
    String path,
  ) {
    final value = map[key];
    if (value == null) return null;
    if (value is! String) {
      throw ConfigValidationException('$path.$key must be a URL string.');
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (!UrlValidator.isAllowedRemoteUrl(trimmed)) {
      throw ConfigValidationException(
        '$path.$key must be a valid HTTPS URL (HTTP is allowed only for '
        'loopback development hosts).',
      );
    }
    return trimmed;
  }
}
