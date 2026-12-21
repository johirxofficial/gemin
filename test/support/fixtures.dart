import 'dart:async';

import 'package:gemin/core/errors/exceptions.dart';
import 'package:gemin/core/network/api_headers.dart';
import 'package:gemin/core/network/json_fetcher.dart';
import 'package:gemin/data/models/app_config.dart';
import 'package:gemin/data/models/catalog.dart';
import 'package:gemin/data/models/channel.dart';
import 'package:gemin/data/models/channel_category.dart';
import 'package:gemin/data/models/source_config.dart';
import 'package:gemin/data/models/stream_type.dart';

const String testBootstrapUrl = 'https://example.test/app.json';
const String testAlphaUrl = 'https://example.test/alpha.json';
const String testBetaUrl = 'https://example.test/beta.json';

/// In-memory JSON fetcher. Values may be a JSON map, a [RemoteFetchException],
/// or a `Future<Map<String, dynamic>> Function()` for controlled async tests.
final class MapJsonFetcher implements JsonFetcher {
  MapJsonFetcher(this.responses);

  final Map<String, Object> responses;
  final Map<String, int> calls = <String, int>{};
  bool closed = false;

  @override
  Future<Map<String, dynamic>> fetchJson(Uri url) async {
    final key = url.toString();
    calls[key] = (calls[key] ?? 0) + 1;
    final value = responses[key];
    if (value == null) {
      throw RemoteFetchException.http(404);
    }
    if (value is RemoteFetchException) throw value;
    if (value is Future<Map<String, dynamic>> Function()) {
      return value();
    }
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw StateError('Unsupported fake fetch response for $key');
  }

  @override
  void close() {
    closed = true;
  }
}

Map<String, dynamic> channelJson(
  String id,
  String name, {
  String description = '',
  String? logo,
  String streamUrl = 'https://streams.example.test/live/channel.m3u8',
  String streamType = 'hls',
  bool enabled = true,
  int sortOrder = 0,
  bool featured = false,
  Map<String, String>? headers,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    if (description.isNotEmpty) 'description': description,
    'logo': ?logo,
    'stream_url': streamUrl,
    'stream_type': streamType,
    'enabled': enabled,
    'sort_order': sortOrder,
    'featured': featured,
    'headers': ?headers,
  };
}

Map<String, dynamic> categoryJson(
  String id,
  String name, {
  bool enabled = true,
  int sortOrder = 0,
  List<Map<String, dynamic>> channels = const <Map<String, dynamic>>[],
  Map<String, String>? headers,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'enabled': enabled,
    'sort_order': sortOrder,
    'headers': ?headers,
    'channels': channels,
  };
}

Map<String, dynamic> sourceJson(
  String sourceId,
  List<Map<String, dynamic>> categories, {
  Map<String, String>? headers,
  String? updatedAt,
}) {
  return <String, dynamic>{
    'source_id': sourceId,
    'updated_at': ?updatedAt,
    'headers': ?headers,
    'categories': categories,
  };
}

Map<String, dynamic> sourceEntryJson(
  String id,
  String name,
  String url, {
  bool enabled = true,
  int sortOrder = 0,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'url': url,
    'enabled': enabled,
    'sort_order': sortOrder,
  };
}

Map<String, dynamic> appJson({
  String name = 'Gemin',
  String tagline = 'Live TV, in focus.',
  String version = '1.0.0',
  String description = 'Remote-driven Live TV.',
  Map<String, dynamic>? ui,
  Map<String, dynamic>? playback,
  List<Map<String, dynamic>>? sources,
}) {
  return <String, dynamic>{
    'schema_version': 1,
    'app': <String, dynamic>{
      'name': name,
      'tagline': tagline,
      'version': version,
      'description': description,
    },
    'ui':
        ui ??
        <String, dynamic>{
          'theme': 'dark',
          'accent_color': '#FFB454',
          'show_search': true,
          'show_favorites': true,
          'show_recently_watched': true,
          'show_continue_watching': true,
          'show_featured': true,
          'history_limit': 20,
        },
    'playback':
        playback ??
        <String, dynamic>{
          'default_headers': <String, String>{
            'User-Agent': NetworkIdentity.mediaUserAgent,
          },
        },
    'sources':
        sources ??
        <Map<String, dynamic>>[
          sourceEntryJson('alpha', 'Alpha Source', testAlphaUrl, sortOrder: 10),
        ],
  };
}

/// Default two-source fixture used by widget tests.
Map<String, Object> defaultFetcherResponses({
  List<Map<String, dynamic>>? categoriesAlpha,
  List<Map<String, dynamic>>? categoriesBeta,
  Map<String, dynamic>? app,
  Object? betaOverride,
  Map<String, Object> extra = const <String, Object>{},
}) {
  return <String, Object>{
    testBootstrapUrl:
        app ??
        appJson(
          sources: <Map<String, dynamic>>[
            sourceEntryJson('alpha', 'Alpha Source', testAlphaUrl, sortOrder: 10),
            sourceEntryJson('beta', 'Beta Source', testBetaUrl, sortOrder: 20),
          ],
        ),
    testAlphaUrl:
        sourceJson(
          'alpha',
          categoriesAlpha ??
              <Map<String, dynamic>>[
                categoryJson(
                  'news',
                  'News',
                  sortOrder: 10,
                  channels: <Map<String, dynamic>>[
                    channelJson(
                      'alpha-news',
                      'Alpha News 24',
                      description: 'Rolling headlines from Alpha.',
                      sortOrder: 10,
                      featured: true,
                    ),
                    channelJson(
                      'alpha-world',
                      'Alpha World',
                      description: 'Global affairs and analysis.',
                      sortOrder: 20,
                    ),
                  ],
                ),
                categoryJson(
                  'cinema',
                  'Cinema',
                  sortOrder: 20,
                  channels: <Map<String, dynamic>>[
                    channelJson(
                      'alpha-cinema',
                      'Alpha Cinema',
                      description: 'Classic films all day.',
                      sortOrder: 10,
                      streamUrl: 'https://streams.example.test/movies/feature.mp4',
                      streamType: 'mp4',
                    ),
                  ],
                ),
              ],
        ),
    testBetaUrl:
        betaOverride ??
        sourceJson(
          'beta',
          categoriesBeta ??
              <Map<String, dynamic>>[
                categoryJson(
                  'sports',
                  'Sports',
                  sortOrder: 10,
                  channels: <Map<String, dynamic>>[
                    channelJson(
                      'beta-sports',
                      'Beta Sports Live',
                      description: 'Live cricket and football.',
                      sortOrder: 10,
                      streamUrl: 'https://streams.example.test/sports/live.ts',
                      streamType: 'ts',
                    ),
                    channelJson(
                      'beta-music',
                      'Beta Music',
                      description: 'Nonstop music videos.',
                      sortOrder: 20,
                    ),
                  ],
                ),
              ],
        ),
    ...extra,
  };
}

AppConfig testAppConfig({String accent = '#FFB454', int historyLimit = 20}) {
  return AppConfig(
    schemaVersion: 1,
    app: const AppInfo(
      name: 'Gemin',
      tagline: 'Live TV, in focus.',
      version: '1.0.0',
      description: 'Remote-driven Live TV.',
      logoUrl: null,
    ),
    ui: UiConfig(
      theme: 'dark',
      accentColor: accent,
      showSearch: true,
      showFavorites: true,
      showRecentlyWatched: true,
      showContinueWatching: true,
      showFeatured: true,
      historyLimit: historyLimit,
    ),
    playbackDefaultHeaders: const <String, String>{},
    sources: const <SourceConfig>[
      SourceConfig(
        id: 'alpha',
        name: 'Alpha Source',
        url: testAlphaUrl,
        enabled: true,
        sortOrder: 10,
      ),
    ],
    warnings: const <String>[],
  );
}

Channel testChannel(
  String id, {
  String? name,
  String description = '',
  StreamType streamType = StreamType.hls,
  String? streamUrl,
  String sourceId = 'alpha',
  String sourceName = 'Alpha Source',
  String categoryId = 'news',
  String categoryName = 'News',
  int sortOrder = 0,
  bool featured = false,
  Map<String, String>? headers,
}) {
  return Channel(
    id: id,
    name: name ?? id,
    description: description,
    logoUrl: null,
    streamUrl: streamUrl ?? 'https://streams.example.test/$id.m3u8',
    streamType: streamType,
    enabled: true,
    sortOrder: sortOrder,
    featured: featured,
    sourceId: sourceId,
    sourceName: sourceName,
    categoryId: categoryId,
    categoryName: categoryName,
    streamHeaders:
        headers ??
        const <String, String>{
          'User-Agent': NetworkIdentity.mediaUserAgent,
        },
  );
}

ChannelCategory testCategory(
  String id,
  String name,
  List<Channel> channels, {
  String sourceId = 'alpha',
  String sourceName = 'Alpha Source',
  int sortOrder = 0,
}) {
  return ChannelCategory(
    id: id,
    name: name,
    enabled: true,
    sortOrder: sortOrder,
    sourceId: sourceId,
    sourceName: sourceName,
    channels: channels,
  );
}

Catalog testCatalog({
  List<Channel>? channels,
  List<ChannelCategory>? categories,
  List<SourceStatus>? sources,
  UiConfig? ui,
  bool includeBeta = false,
}) {
  final resolvedChannels =
      channels ??
      <Channel>[
        testChannel('news-1', name: 'News One', description: 'Breaking news.'),
        testChannel(
          'movie-1',
          name: 'Movie One',
          description: 'Films in the evening.',
          streamType: StreamType.mp4,
          streamUrl: 'https://streams.example.test/movie.mp4',
          categoryId: 'movies',
          categoryName: 'Movies',
        ),
      ];
  final resolvedCategories =
      categories ??
      <ChannelCategory>[
        testCategory(
          'news',
          'News',
          resolvedChannels
              .where((channel) => channel.categoryId == 'news')
              .toList(),
        ),
        testCategory(
          'movies',
          'Movies',
          resolvedChannels
              .where((channel) => channel.categoryId == 'movies')
              .toList(),
          sortOrder: 10,
        ),
      ];
  final baseConfig = testAppConfig();
  final config = ui == null
      ? baseConfig
      : AppConfig(
          schemaVersion: baseConfig.schemaVersion,
          app: baseConfig.app,
          ui: ui,
          playbackDefaultHeaders: baseConfig.playbackDefaultHeaders,
          sources: baseConfig.sources,
          warnings: baseConfig.warnings,
        );
  final resolvedSources =
      sources ??
      <SourceStatus>[
        SourceStatus(
          source: const SourceConfig(
            id: 'alpha',
            name: 'Alpha Source',
            url: testAlphaUrl,
            enabled: true,
            sortOrder: 10,
          ),
          state: SourceLoadState.loaded,
          categoryCount: resolvedCategories.length,
          channelCount: resolvedChannels.length,
          error: null,
          warnings: const <String>[],
        ),
        if (includeBeta)
          const SourceStatus(
            source: SourceConfig(
              id: 'beta',
              name: 'Beta Source',
              url: testBetaUrl,
              enabled: true,
              sortOrder: 20,
            ),
            state: SourceLoadState.loaded,
            categoryCount: 0,
            channelCount: 0,
            error: null,
            warnings: <String>[],
          ),
      ];
  return Catalog(
    config: config,
    categories: List<ChannelCategory>.unmodifiable(resolvedCategories),
    channels: List<Channel>.unmodifiable(resolvedChannels),
    sources: List<SourceStatus>.unmodifiable(resolvedSources),
    warnings: const <String>[],
    fetchedAt: DateTime.utc(2026, 12, 21, 10, 30),
  );
}

/// Completer-based future helper for async sequencing in tests.
Future<T> Function() deferred<T>(Completer<T> completer) => () => completer.future;
