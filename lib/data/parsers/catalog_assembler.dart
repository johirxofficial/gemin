import '../models/app_config.dart';
import '../models/catalog.dart';
import '../models/channel.dart';
import '../models/channel_category.dart';
import '../models/source_catalog.dart';
import '../models/source_config.dart';

/// Result of fetching and parsing a single enabled source.
final class SourceParseOutcome {
  const SourceParseOutcome.loaded({
    required this.source,
    required SourceCatalog this.catalog,
  }) : error = null;

  const SourceParseOutcome.failed({
    required this.source,
    required String this.error,
  }) : catalog = null;

  final SourceConfig source;
  final SourceCatalog? catalog;
  final String? error;

  bool get isSuccess => catalog != null;
}

/// Merges parsed sources into the one in-memory [Catalog] for a refresh.
///
/// Responsibilities:
/// - keep the configured enabled-source order;
/// - hide disabled categories and channels;
/// - enforce globally unique channel ids (first enabled occurrence wins);
/// - preserve source/category/channel sorting;
/// - record warnings per source and globally.
abstract final class CatalogAssembler {
  static Catalog assemble({
    required AppConfig config,
    required List<SourceParseOutcome> outcomes,
    required DateTime fetchedAt,
  }) {
    final ordered = List<SourceParseOutcome>.of(outcomes)
      ..sort((a, b) => SourceConfig.compare(a.source, b.source));

    final seenChannelIds = <String>{};
    final categories = <ChannelCategory>[];
    final channels = <Channel>[];
    final statuses = <SourceStatus>[];
    final globalWarnings = <String>[...config.warnings];

    for (final outcome in ordered) {
      final parsed = outcome.catalog;
      if (parsed == null) {
        statuses.add(
          SourceStatus(
            source: outcome.source,
            state: SourceLoadState.failed,
            categoryCount: 0,
            channelCount: 0,
            error: outcome.error ?? 'The source could not be loaded.',
            warnings: const <String>[],
          ),
        );
        continue;
      }

      final sourceWarnings = <String>[...parsed.warnings];
      final sourceCategories = <ChannelCategory>[];
      var sourceChannelCount = 0;

      for (final category in parsed.categories) {
        if (!category.enabled) continue;

        final keptChannels = <Channel>[];
        for (final channel in category.channels) {
          if (!channel.enabled) continue;
          if (!seenChannelIds.add(channel.id)) {
            final warning =
                'Source "${outcome.source.name}" (${outcome.source.id}) → '
                'channel "${channel.id}": duplicate global channel id — skipped.';
            sourceWarnings.add(warning);
            globalWarnings.add(warning);
            continue;
          }
          keptChannels.add(channel);
          channels.add(channel);
          sourceChannelCount++;
        }

        final materialized = ChannelCategory(
          id: category.id,
          name: category.name,
          enabled: true,
          sortOrder: category.sortOrder,
          sourceId: category.sourceId,
          sourceName: category.sourceName,
          channels: List<Channel>.unmodifiable(keptChannels),
        );
        sourceCategories.add(materialized);
        categories.add(materialized);
      }

      globalWarnings.addAll(sourceWarnings);
      statuses.add(
        SourceStatus(
          source: outcome.source,
          state: SourceLoadState.loaded,
          categoryCount: sourceCategories.length,
          channelCount: sourceChannelCount,
          error: null,
          warnings: List<String>.unmodifiable(sourceWarnings),
        ),
      );
    }

    return Catalog(
      config: config,
      categories: List<ChannelCategory>.unmodifiable(categories),
      channels: List<Channel>.unmodifiable(channels),
      sources: List<SourceStatus>.unmodifiable(statuses),
      warnings: List<String>.unmodifiable(globalWarnings),
      fetchedAt: fetchedAt.toUtc(),
    );
  }
}
