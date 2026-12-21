/// One remote channel-source entry from `app.json`.
final class SourceConfig {
  const SourceConfig({
    required this.id,
    required this.name,
    required this.url,
    required this.enabled,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final String url;
  final bool enabled;
  final int sortOrder;

  static int compare(SourceConfig a, SourceConfig b) {
    final order = a.sortOrder.compareTo(b.sortOrder);
    if (order != 0) return order;
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  }
}
