import 'package:flutter/foundation.dart';

import '../data/local/preferences_store.dart';

/// Local preferences: favorites, history depth override, and display options.
/// Remote JSON is never stored here.
final class PreferencesController extends ChangeNotifier {
  PreferencesController({required this._store});

  final PreferencesStore _store;

  Set<String> _favorites = <String>{};
  int? _historyLimitOverride;
  bool _showStreamBadges = true;
  bool _isLoaded = false;
  bool _disposed = false;
  Future<void>? _loadFuture;

  Set<String> get favorites => Set<String>.unmodifiable(_favorites);
  int? get historyLimitOverride => _historyLimitOverride;
  bool get showStreamBadges => _showStreamBadges;
  bool get isLoaded => _isLoaded;
  int get favoriteCount => _favorites.length;

  int effectiveHistoryLimit(int hostedDefault) =>
      (_historyLimitOverride ?? hostedDefault).clamp(1, 100);

  bool isFavorite(String channelId) => _favorites.contains(channelId);

  /// Loads persisted local preferences exactly once for the app session.
  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final stored = await _store.load();
      if (_disposed) return;
      _favorites = Set<String>.of(stored.favorites);
      _historyLimitOverride = stored.historyLimitOverride;
      _showStreamBadges = stored.showStreamBadges;
    } catch (_) {
      // Corrupt local preferences fall back to safe in-memory defaults.
    } finally {
      _isLoaded = true;
      _notify();
    }
  }

  Future<void> toggleFavorite(String channelId) async {
    if (_favorites.contains(channelId)) {
      _favorites.remove(channelId);
    } else {
      _favorites.add(channelId);
    }
    _notify();
    try {
      await _store.saveFavorites(_favorites);
    } catch (_) {
      // The in-memory favorite still works for this session.
    }
  }

  Future<void> clearFavorites() async {
    _favorites = <String>{};
    _notify();
    try {
      await _store.saveFavorites(_favorites);
    } catch (_) {
      // Keep the session state even if disk persistence fails.
    }
  }

  /// Sets a local override for viewing-history depth. Passing null, or the
  /// hosted default, restores the hosted `ui.history_limit`.
  Future<void> setHistoryLimit({
    required int value,
    required int hostedDefault,
  }) async {
    final clamped = value.clamp(1, 100);
    final next = clamped == hostedDefault.clamp(1, 100) ? null : clamped;
    if (next == _historyLimitOverride) return;
    _historyLimitOverride = next;
    _notify();
    try {
      await _store.saveHistoryLimitOverride(next);
    } catch (_) {
      // Keep the session state even if disk persistence fails.
    }
  }

  Future<void> resetHistoryLimit() async {
    if (_historyLimitOverride == null) return;
    _historyLimitOverride = null;
    _notify();
    try {
      await _store.saveHistoryLimitOverride(null);
    } catch (_) {
      // Keep the session state even if disk persistence fails.
    }
  }

  Future<void> setShowStreamBadges(bool value) async {
    if (_showStreamBadges == value) return;
    _showStreamBadges = value;
    _notify();
    try {
      await _store.saveShowStreamBadges(value);
    } catch (_) {}
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
