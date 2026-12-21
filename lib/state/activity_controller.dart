import 'package:flutter/foundation.dart';

import '../data/local/activity_store.dart';
import '../data/models/catalog.dart';
import '../data/models/channel.dart';

/// Local viewing activity: Recently Watched and Continue Watching.
///
/// Records hold channel ids and timestamps only. They are resolved against the
/// freshly fetched [Catalog] on every read, so removed, disabled, or failed
/// source channels are hidden until they return.
final class ActivityController extends ChangeNotifier {
  ActivityController({required this._store});

  final ActivityStore _store;

  final Map<String, WatchRecord> _records = <String, WatchRecord>{};
  bool _isLoaded = false;
  bool _disposed = false;
  Future<void>? _loadFuture;

  bool get isLoaded => _isLoaded;
  int get localRecordCount => _records.length;

  /// Loads local viewing activity once per app session.
  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final records = await _store.loadAll();
      if (_disposed) return;
      for (final record in records) {
        final existing = _records[record.channelId];
        if (existing == null ||
            record.lastWatchedAt.isAfter(existing.lastWatchedAt)) {
          _records[record.channelId] = record;
        }
      }
    } catch (_) {
      // Corrupt activity should never prevent startup.
    } finally {
      _isLoaded = true;
      _notify();
    }
  }

  /// Marks [channel] as just watched, keyed by its stable channel id.
  Future<void> recordWatch(Channel channel, {DateTime? at}) async {
    final timestamp = (at ?? DateTime.now()).toUtc();
    final existing = _records[channel.id];
    final updated = WatchRecord(
      channelId: channel.id,
      firstWatchedAt: existing?.firstWatchedAt ?? timestamp,
      lastWatchedAt: timestamp,
      watchCount: (existing?.watchCount ?? 0) + 1,
    );
    _records[channel.id] = updated;
    _notify();
    try {
      await _store.save(updated);
    } catch (_) {
      // Viewing still works for this session if local storage is unavailable.
    }
  }

  Future<void> clear() async {
    _records.clear();
    _notify();
    try {
      await _store.clear();
    } catch (_) {}
  }

  WatchRecord? recordFor(String channelId) => _records[channelId];

  /// Records ordered by most recent activity first.
  List<WatchRecord> get recordsByRecency {
    final list = _records.values.toList()
      ..sort((a, b) => b.lastWatchedAt.compareTo(a.lastWatchedAt));
    return List<WatchRecord>.unmodifiable(list);
  }

  /// Most recently active channels resolved against the fresh catalog.
  List<Channel> resolveRecent(Catalog catalog, {required int limit}) {
    final resolved = <Channel>[];
    for (final record in recordsByRecency) {
      final channel = catalog.channelById(record.channelId);
      if (channel != null) {
        resolved.add(channel);
        if (resolved.length >= limit) break;
      }
    }
    return List<Channel>.unmodifiable(resolved);
  }

  /// "Continue Watching" for live TV: recently active channels to tune back
  /// into. There is no VOD resume position; the live stream always restarts.
  List<Channel> continueWatching(
    Catalog catalog, {
    required int limit,
    required int historyLimit,
  }) {
    final cap = limit < historyLimit ? limit : historyLimit;
    return resolveRecent(catalog, limit: cap);
  }

  List<Channel> recentlyWatched(Catalog catalog, {required int limit}) =>
      resolveRecent(catalog, limit: limit);

  /// Number of local records whose channel is not in the fresh catalog.
  int unavailableCount(Catalog catalog) {
    var count = 0;
    for (final id in _records.keys) {
      if (catalog.channelById(id) == null) count++;
    }
    return count;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _store.close();
    super.dispose();
  }
}
