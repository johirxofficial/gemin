import 'package:hive_ce_flutter/hive_flutter.dart';

/// Local viewing activity for one channel id.
///
/// Only identifiers and timestamps are stored. Remote JSON, URLs, headers,
/// cookies, and tokens are never persisted.
final class WatchRecord {
  const WatchRecord({
    required this.channelId,
    required this.firstWatchedAt,
    required this.lastWatchedAt,
    required this.watchCount,
  });

  final String channelId;
  final DateTime firstWatchedAt;
  final DateTime lastWatchedAt;
  final int watchCount;

  Map<String, Object?> toMap() => <String, Object?>{
    'channel_id': channelId,
    'first_watched_at': firstWatchedAt.toUtc().millisecondsSinceEpoch,
    'last_watched_at': lastWatchedAt.toUtc().millisecondsSinceEpoch,
    'watch_count': watchCount,
  };

  static WatchRecord? tryFromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['channel_id'];
    final first = raw['first_watched_at'];
    final last = raw['last_watched_at'];
    final count = raw['watch_count'];
    if (id is! String || id.trim().isEmpty) return null;
    if (first is! int || last is! int) return null;
    return WatchRecord(
      channelId: id,
      firstWatchedAt: DateTime.fromMillisecondsSinceEpoch(
        first,
        isUtc: true,
      ),
      lastWatchedAt: DateTime.fromMillisecondsSinceEpoch(last, isUtc: true),
      watchCount: count is int && count > 0 ? count : 1,
    );
  }
}

abstract interface class ActivityStore {
  Future<List<WatchRecord>> loadAll();

  Future<void> save(WatchRecord record);

  Future<void> clear();

  Future<void> close();
}

/// Durable Hive CE implementation. The box is named `gemin_activity` and
/// holds only [WatchRecord] maps keyed by channel id.
final class HiveActivityStore implements ActivityStore {
  HiveActivityStore._(this._box);

  static const String boxName = 'gemin_activity';

  final Box<dynamic> _box;

  static Future<HiveActivityStore> open({String? subDir}) async {
    if (subDir != null) {
      Hive.init(subDir);
    } else {
      await Hive.initFlutter();
    }
    final box = await Hive.openBox<dynamic>(boxName);
    return HiveActivityStore._(box);
  }

  @override
  Future<List<WatchRecord>> loadAll() async {
    final records = <WatchRecord>[];
    for (final key in _box.keys) {
      final record = WatchRecord.tryFromMap(_box.get(key));
      if (record != null) {
        records.add(record);
      }
    }
    return records;
  }

  @override
  Future<void> save(WatchRecord record) async {
    await _box.put(record.channelId, record.toMap());
  }

  @override
  Future<void> clear() async {
    await _box.clear();
  }

  @override
  Future<void> close() async {
    await _box.close();
  }
}

/// In-memory activity store for tests.
final class MemoryActivityStore implements ActivityStore {
  final Map<String, WatchRecord> _records = <String, WatchRecord>{};

  @override
  Future<List<WatchRecord>> loadAll() async => _records.values.toList();

  @override
  Future<void> save(WatchRecord record) async {
    _records[record.channelId] = record;
  }

  @override
  Future<void> clear() async => _records.clear();

  @override
  Future<void> close() async {}
}
