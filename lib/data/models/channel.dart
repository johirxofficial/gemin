import 'stream_type.dart';

/// A playable, enabled channel resolved against freshly fetched remote data.
final class Channel {
  Channel({
    required this.id,
    required this.name,
    required this.description,
    required this.logoUrl,
    required this.streamUrl,
    required this.streamType,
    required this.enabled,
    required this.sortOrder,
    required this.featured,
    required this.sourceId,
    required this.sourceName,
    required this.categoryId,
    required this.categoryName,
    required Map<String, String> streamHeaders,
  }) : streamHeaders = Map<String, String>.unmodifiable(streamHeaders);

  final String id;
  final String name;
  final String description;
  final String? logoUrl;
  final String streamUrl;
  final StreamType streamType;
  final bool enabled;
  final int sortOrder;
  final bool featured;
  final String sourceId;
  final String sourceName;
  final String categoryId;
  final String categoryName;

  /// Fully resolved media headers, including the default Dalvik User-Agent and
  /// any app/source/category/channel overrides. Never persisted or logged.
  final Map<String, String> streamHeaders;

  /// Composite category identity because category ids are unique per source.
  String get categoryKey => '$sourceId::$categoryId';

  static int compare(Channel a, Channel b) {
    final order = a.sortOrder.compareTo(b.sortOrder);
    if (order != 0) return order;
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  }
}
