import 'app_config.dart';
import 'channel.dart';
import 'channel_category.dart';
import 'source_config.dart';

enum SourceLoadState { loaded, failed }

/// Outcome of loading one enabled source in the current refresh.
final class SourceStatus {
  const SourceStatus({
    required this.source,
    required this.state,
    required this.categoryCount,
    required this.channelCount,
    required this.error,
    required this.warnings,
  });

  final SourceConfig source;
  final SourceLoadState state;

  /// Enabled categories contributed by this source.
  final int categoryCount;

  /// Enabled and globally unique channels contributed by this source.
  final int channelCount;
  final String? error;
  final List<String> warnings;

  bool get isLoaded => state == SourceLoadState.loaded;
}

/// The complete in-memory catalog for one fresh fetch. It is never persisted.
final class Catalog {
  Catalog({
    required this.config,
    required this.categories,
    required this.channels,
    required this.sources,
    required this.warnings,
    required this.fetchedAt,
  }) : channelsById = Map<String, Channel>.unmodifiable(<String, Channel>{
         for (final channel in channels) channel.id: channel,
       }),
       categoriesByKey = Map<String, ChannelCategory>.unmodifiable(
         <String, ChannelCategory>{
           for (final category in categories) category.key: category,
         },
       );

  final AppConfig config;

  /// Enabled categories in source order, then category sort order.
  final List<ChannelCategory> categories;

  /// All enabled, globally unique channels in catalog order.
  final List<Channel> channels;
  final Map<String, Channel> channelsById;
  final Map<String, ChannelCategory> categoriesByKey;

  /// One status for every enabled source, including failed sources.
  final List<SourceStatus> sources;
  final List<String> warnings;
  final DateTime fetchedAt;

  List<SourceStatus> get failedSources => List<SourceStatus>.unmodifiable(
    sources.where((source) => !source.isLoaded),
  );

  List<SourceStatus> get loadedSources => List<SourceStatus>.unmodifiable(
    sources.where((source) => source.isLoaded),
  );

  bool get hasPartialFailure => failedSources.isNotEmpty;

  List<Channel> get featuredChannels => List<Channel>.unmodifiable(
    channels.where((channel) => channel.featured),
  );

  /// Channel for [id] if it is currently enabled and available.
  Channel? channelById(String? id) => id == null ? null : channelsById[id];

  List<Channel> channelsForCategory(String categoryKey) {
    final category = categoriesByKey[categoryKey];
    return category?.channels ?? const <Channel>[];
  }

  /// Instant local search over channel name and description. Every
  /// whitespace-separated token must appear in the name or description.
  List<Channel> searchChannels(String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return const <Channel>[];
    final tokens = query.split(RegExp(r'\s+'));
    return List<Channel>.unmodifiable(
      channels.where((channel) {
        final haystack =
            '${channel.name}\n${channel.description}'.toLowerCase();
        return tokens.every(haystack.contains);
      }),
    );
  }
}
