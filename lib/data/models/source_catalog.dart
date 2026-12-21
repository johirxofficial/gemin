import 'channel_category.dart';

/// Parsed content of one source file. Disabled categories and channels are
/// retained here and filtered by the catalog assembler.
final class SourceCatalog {
  const SourceCatalog({
    required this.sourceId,
    required this.updatedAt,
    required this.categories,
    required this.warnings,
  });

  final String sourceId;
  final DateTime? updatedAt;
  final List<ChannelCategory> categories;
  final List<String> warnings;
}
