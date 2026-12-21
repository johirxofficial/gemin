import 'channel.dart';

/// A category belonging to one source. Category ids are unique per source, not
/// globally, so [key] combines source and category ids.
final class ChannelCategory {
  const ChannelCategory({
    required this.id,
    required this.name,
    required this.enabled,
    required this.sortOrder,
    required this.sourceId,
    required this.sourceName,
    required this.channels,
  });

  final String id;
  final String name;
  final bool enabled;
  final int sortOrder;
  final String sourceId;
  final String sourceName;

  /// Channels sorted by `sort_order`, then name, then id.
  final List<Channel> channels;

  String get key => '$sourceId::$id';

  static int compare(ChannelCategory a, ChannelCategory b) {
    final order = a.sortOrder.compareTo(b.sortOrder);
    if (order != 0) return order;
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  }
}
