import 'package:shared_preferences/shared_preferences.dart';

/// Local-only user preferences. Remote JSON, stream URLs, and request headers
/// are never written through this store.
final class LocalPreferences {
  const LocalPreferences({
    this.favorites = const <String>{},
    this.historyLimitOverride,
    this.showStreamBadges = true,
  });

  final Set<String> favorites;

  /// Null means "use the hosted `ui.history_limit`".
  final int? historyLimitOverride;
  final bool showStreamBadges;
}

abstract interface class PreferencesStore {
  Future<LocalPreferences> load();

  Future<void> saveFavorites(Set<String> favoriteIds);

  Future<void> saveHistoryLimitOverride(int? value);

  Future<void> saveShowStreamBadges(bool value);
}

final class SharedPreferencesStore implements PreferencesStore {
  static const String _favoritesKey = 'gemin.favorites.v1';
  static const String _historyLimitKey = 'gemin.history_limit_override.v1';
  static const String _streamBadgesKey = 'gemin.show_stream_badges.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<LocalPreferences> load() async {
    final prefs = await _prefs;
    final rawFavorites = prefs.getStringList(_favoritesKey) ?? const <String>[];
    final rawLimit = prefs.getInt(_historyLimitKey);
    final override = rawLimit != null && rawLimit >= 1 && rawLimit <= 100
        ? rawLimit
        : null;
    return LocalPreferences(
      favorites: rawFavorites
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toSet(),
      historyLimitOverride: override,
      showStreamBadges: prefs.getBool(_streamBadgesKey) ?? true,
    );
  }

  @override
  Future<void> saveFavorites(Set<String> favoriteIds) async {
    final prefs = await _prefs;
    final sorted = favoriteIds.toList()..sort();
    await prefs.setStringList(_favoritesKey, sorted);
  }

  @override
  Future<void> saveHistoryLimitOverride(int? value) async {
    final prefs = await _prefs;
    if (value == null) {
      await prefs.remove(_historyLimitKey);
    } else {
      await prefs.setInt(_historyLimitKey, value.clamp(1, 100));
    }
  }

  @override
  Future<void> saveShowStreamBadges(bool value) async {
    final prefs = await _prefs;
    await prefs.setBool(_streamBadgesKey, value);
  }
}

/// Volatile store for unit and widget tests.
final class MemoryPreferencesStore implements PreferencesStore {
  MemoryPreferencesStore([this._value = const LocalPreferences()]);

  LocalPreferences _value;

  @override
  Future<LocalPreferences> load() async => _value;

  @override
  Future<void> saveFavorites(Set<String> favoriteIds) async {
    _value = LocalPreferences(
      favorites: Set<String>.unmodifiable(favoriteIds),
      historyLimitOverride: _value.historyLimitOverride,
      showStreamBadges: _value.showStreamBadges,
    );
  }

  @override
  Future<void> saveHistoryLimitOverride(int? value) async {
    _value = LocalPreferences(
      favorites: _value.favorites,
      historyLimitOverride: value,
      showStreamBadges: _value.showStreamBadges,
    );
  }

  @override
  Future<void> saveShowStreamBadges(bool value) async {
    _value = LocalPreferences(
      favorites: _value.favorites,
      historyLimitOverride: _value.historyLimitOverride,
      showStreamBadges: value,
    );
  }
}
