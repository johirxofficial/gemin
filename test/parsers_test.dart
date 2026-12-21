import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/errors/exceptions.dart';
import 'package:gemin/core/network/api_headers.dart';
import 'package:gemin/core/network/stream_headers.dart';
import 'package:gemin/data/models/source_config.dart';
import 'package:gemin/data/models/stream_type.dart';
import 'package:gemin/data/parsers/app_config_parser.dart';
import 'package:gemin/data/parsers/catalog_assembler.dart';
import 'package:gemin/data/parsers/source_parser.dart';

import 'support/fixtures.dart';

void main() {
  group('AppConfigParser', () {
    test('parses a complete hosted app.json and sorts sources', () {
      final json = appJson(
        name: '  Gemin TV  ',
        description: '  Live channels  ',
        ui: <String, dynamic>{
          'theme': 'dark',
          'accent_color': '#5bd6c4',
          'show_search': false,
          'show_favorites': false,
          'show_recently_watched': false,
          'show_continue_watching': false,
          'show_featured': false,
          'history_limit': 15,
          'unknown_future_flag': true,
        },
        playback: <String, dynamic>{
          'default_headers': <String, dynamic>{
            'referer': 'https://app.example/',
            'connection': 'close',
          },
        },
        sources: <Map<String, dynamic>>[
          sourceEntryJson('zulu', 'Zulu', 'https://example.test/z.json', sortOrder: 20),
          sourceEntryJson('alpha', 'Alpha', 'https://example.test/a.json', sortOrder: 10),
          sourceEntryJson('disabled', 'Disabled', 'https://example.test/d.json', enabled: false),
          sourceEntryJson('bravo', 'Bravo', 'https://example.test/b.json', sortOrder: 20),
        ],
      )..['future_top_level'] = <String, dynamic>{'ignored': true};

      final config = AppConfigParser.parse(json);

      expect(config.schemaVersion, 1);
      expect(config.app.name, 'Gemin TV');
      expect(config.app.description, 'Live channels');
      expect(config.app.version, '1.0.0');
      expect(config.ui.accentColor, '#5BD6C4');
      expect(config.ui.showSearch, isFalse);
      expect(config.ui.showFavorites, isFalse);
      expect(config.ui.showRecentlyWatched, isFalse);
      expect(config.ui.showContinueWatching, isFalse);
      expect(config.ui.showFeatured, isFalse);
      expect(config.ui.historyLimit, 15);
      expect(config.ui.continueWatchingLimit, 10);
      expect(config.playbackDefaultHeaders.keys, <String>['referer']);
      expect(config.playbackDefaultHeaders['referer'], 'https://app.example/');
      expect(config.playbackDefaultHeaders.containsKey('connection'), isFalse);
      expect(config.warnings.single, contains('not allowed'));
      expect(
        config.sources.map((source) => source.id),
        <String>['disabled', 'alpha', 'bravo', 'zulu'],
      );
      expect(
        config.enabledSources.map((source) => source.id),
        <String>['alpha', 'bravo', 'zulu'],
      );
    });

    test('applies UI defaults when ui and playback are omitted', () {
      final json = appJson()
        ..remove('ui')
        ..remove('playback');
      final config = AppConfigParser.parse(json);
      expect(config.ui.accentColor, '#FFB454');
      expect(config.ui.showSearch, isTrue);
      expect(config.ui.showFavorites, isTrue);
      expect(config.ui.showRecentlyWatched, isTrue);
      expect(config.ui.showContinueWatching, isTrue);
      expect(config.ui.showFeatured, isTrue);
      expect(config.ui.historyLimit, 20);
      expect(config.playbackDefaultHeaders, isEmpty);
    });

    test('rejects unsupported schema versions explicitly', () {
      expect(
        () => AppConfigParser.parse(appJson()..['schema_version'] = 2),
        throwsA(
          isA<ConfigValidationException>().having(
            (error) => error.message,
            'message',
            contains('schema_version 2'),
          ),
        ),
      );
      expect(
        () => AppConfigParser.parse(appJson()..['schema_version'] = 0),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(appJson()..['schema_version'] = '1'),
        throwsA(isA<ConfigValidationException>()),
      );
    });

    test('rejects missing app object or name', () {
      expect(
        () => AppConfigParser.parse(appJson()..remove('app')),
        throwsA(
          isA<ConfigValidationException>().having(
            (error) => error.message,
            'message',
            contains('"app" must be an object'),
          ),
        ),
      );
      final noName = appJson();
      (noName['app'] as Map<String, dynamic>).remove('name');
      expect(
        () => AppConfigParser.parse(noName),
        throwsA(isA<ConfigValidationException>()),
      );
    });

    test('rejects unsupported theme, bad accent colors, and bad limits', () {
      Map<String, dynamic> withUi(Map<String, dynamic> ui) =>
          appJson(ui: ui);
      expect(
        () => AppConfigParser.parse(withUi(<String, dynamic>{'theme': 'light'})),
        throwsA(
          isA<ConfigValidationException>().having(
            (error) => error.message,
            'message',
            contains('Unsupported ui.theme'),
          ),
        ),
      );
      expect(
        () => AppConfigParser.parse(
          withUi(<String, dynamic>{'accent_color': 'orange'}),
        ),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(
          withUi(<String, dynamic>{'accent_color': '#FFF'}),
        ),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(
          withUi(<String, dynamic>{'history_limit': 0}),
        ),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(
          withUi(<String, dynamic>{'history_limit': 101}),
        ),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(
          withUi(<String, dynamic>{'show_search': 'yes'}),
        ),
        throwsA(isA<ConfigValidationException>()),
      );
    });

    test('validates sources: non-empty, unique ids, HTTPS, one enabled', () {
      expect(
        () => AppConfigParser.parse(appJson(sources: <Map<String, dynamic>>[])),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(
          appJson(
            sources: <Map<String, dynamic>>[
              sourceEntryJson('same', 'One', 'https://example.test/1.json'),
              sourceEntryJson('same', 'Two', 'https://example.test/2.json'),
            ],
          ),
        ),
        throwsA(
          isA<ConfigValidationException>().having(
            (error) => error.message,
            'message',
            contains('duplicated'),
          ),
        ),
      );
      expect(
        () => AppConfigParser.parse(
          appJson(
            sources: <Map<String, dynamic>>[
              sourceEntryJson('Bad Id', 'One', 'https://example.test/1.json'),
            ],
          ),
        ),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(
          appJson(
            sources: <Map<String, dynamic>>[
              sourceEntryJson('one', 'One', 'http://example.test/1.json'),
            ],
          ),
        ),
        throwsA(isA<ConfigValidationException>()),
      );
      expect(
        () => AppConfigParser.parse(
          appJson(
            sources: <Map<String, dynamic>>[
              sourceEntryJson(
                'one',
                'One',
                'https://example.test/1.json',
                enabled: false,
              ),
            ],
          ),
        ),
        throwsA(
          isA<ConfigValidationException>().having(
            (error) => error.message,
            'message',
            contains('at least one source must be enabled'),
          ),
        ),
      );
    });

    test('accepts loopback HTTP and rejects invalid logo URL', () {
      final config = AppConfigParser.parse(
        appJson(
          sources: <Map<String, dynamic>>[
            sourceEntryJson('local', 'Local', 'http://localhost:8080/channels.json'),
          ],
        ),
      );
      expect(config.sources.single.url, 'http://localhost:8080/channels.json');

      final badLogo = appJson();
      (badLogo['app'] as Map<String, dynamic>)['logo'] = 'http://example.com/logo.png';
      expect(
        () => AppConfigParser.parse(badLogo),
        throwsA(isA<ConfigValidationException>()),
      );
    });
  });

  group('SourceParser', () {
    const source = SourceConfig(
      id: 'alpha',
      name: 'Alpha Source',
      url: testAlphaUrl,
      enabled: true,
      sortOrder: 10,
    );
    final inherited = StreamHeaders.appDefaults(null);

    test('rejects mismatched or missing source ids and bad root shape', () {
      expect(
        () => SourceParser.parse(
          source: source,
          json: <String, dynamic>{'categories': <dynamic>[]},
          inheritedHeaders: inherited,
        ),
        throwsA(isA<SourceValidationException>()),
      );
      expect(
        () => SourceParser.parse(
          source: source,
          json: sourceJson('other', <Map<String, dynamic>>[]),
          inheritedHeaders: inherited,
        ),
        throwsA(isA<SourceValidationException>()),
      );
      expect(
        () => SourceParser.parse(
          source: source,
          json: <String, dynamic>{'source_id': 'alpha', 'categories': 'nope'},
          inheritedHeaders: inherited,
        ),
        throwsA(isA<SourceValidationException>()),
      );
    });

    test('parses all supported stream formats and container aliases', () {
      final parsed = SourceParser.parse(
        source: source,
        json: sourceJson('alpha', <Map<String, dynamic>>[
          categoryJson('all', 'All formats', channels: <Map<String, dynamic>>[
            channelJson('hls', 'HLS', streamType: 'hls'),
            channelJson('m3u8', 'M3U8 alias', streamType: 'm3u8'),
            channelJson('mpegurl', 'MPEGURL alias', streamType: 'mpegurl'),
            channelJson('mp4', 'MP4', streamType: 'mp4', streamUrl: 'https://x.test/a.mp4'),
            channelJson('m4v', 'M4V', streamType: 'm4v'),
            channelJson('ts', 'TS', streamType: 'ts', streamUrl: 'https://x.test/a.ts'),
            channelJson('mpegts', 'MPEGTS alias', streamType: 'mpegts'),
            channelJson('m2ts', 'M2TS', streamType: 'm2ts'),
            channelJson('dash', 'DASH', streamType: 'dash'),
            channelJson('mpd', 'MPD', streamType: 'mpd'),
            channelJson('webm', 'WebM', streamType: 'webm'),
            channelJson('mkv', 'MKV', streamType: 'mkv'),
            channelJson('matroska', 'Matroska', streamType: 'matroska'),
            channelJson('mov', 'MOV', streamType: 'mov'),
            channelJson('flv', 'FLV', streamType: 'flv'),
            channelJson('auto', 'Auto', streamType: 'auto'),
            channelJson('other', 'Other', streamType: 'other'),
          ]),
        ]),
        inheritedHeaders: inherited,
      );
      expect(parsed.warnings, isEmpty);
      final channels = parsed.categories.single.channels;
      expect(channels, hasLength(17));
      final byId = <String, StreamType>{
        for (final channel in channels) channel.id: channel.streamType,
      };
      expect(byId['hls'], StreamType.hls);
      expect(byId['m3u8'], StreamType.hls);
      expect(byId['mp4'], StreamType.mp4);
      expect(byId['ts'], StreamType.mpegTs);
      expect(byId['dash'], StreamType.dash);
      expect(byId['mpd'], StreamType.dash);
      expect(byId['webm'], StreamType.webm);
      expect(byId['mkv'], StreamType.mkv);
      expect(byId['mov'], StreamType.mov);
      expect(byId['flv'], StreamType.flv);
      expect(byId['auto'], StreamType.auto);
      expect(StreamType.mp4.isSeekable, isTrue);
      expect(StreamType.hls.isSeekable, isFalse);
      expect(StreamType.mpegTs.isSeekable, isFalse);
    });

    test('skips invalid items with warnings and never echoes tokens', () {
      final raw = sourceJson('alpha', <Map<String, dynamic>>[
        categoryJson('good', 'Good', sortOrder: 0, channels: <Map<String, dynamic>>[
          channelJson('ok', 'Okay', description: '  Clear  ', featured: true),
          channelJson('bad-url', 'Bad URL', streamUrl: 'http://remote.example/stream.m3u8'),
          channelJson('bad-scheme', 'Bad scheme', streamUrl: 'rtmp://example.test/live'),
          channelJson('bad-type', 'Bad type', streamType: 'rtmp'),
          channelJson('disabled', 'Disabled', enabled: false),
          channelJson('dupe', 'First dupe'),
          channelJson('dupe', 'Second dupe'),
          <String, dynamic>{'id': 'missing-name'},
          channelJson('secret-holder', 'Bad headers', sortOrder: 5, headers: <String, String>{
            'Authorization': 'Bearer super-secret-token-value',
            'X-Bad': 'bad\u0007value',
          }),
        ]),
        categoryJson(
          'off',
          'Disabled category',
          sortOrder: 30,
          enabled: false,
          channels: <Map<String, dynamic>>[channelJson('hidden', 'Hidden')],
        ),
        categoryJson('dupe-cat', 'First category', sortOrder: 10),
        categoryJson('dupe-cat', 'Second category', sortOrder: 11),
        <String, dynamic>{'id': '', 'name': 'No id'},
      ]);
      // A non-object channel entry must be skipped rather than crash parsing.
      final goodCategory =
          (raw['categories'] as List<dynamic>).first as Map<String, dynamic>;
      goodCategory['channels'] = <dynamic>[
        ...(goodCategory['channels'] as List<dynamic>),
        'not-an-object',
      ];
      final parsed = SourceParser.parse(
        source: source,
        json: raw,
        inheritedHeaders: inherited,
      );

      expect(parsed.categories.map((c) => c.id), <String>['good', 'dupe-cat', 'off']);
      final good = parsed.categories.first;
      // The parser keeps disabled and in-source duplicate entries out of the
      // raw list but leaves enabled-flag filtering to the assembler.
      expect(
        good.channels.map((c) => c.id),
        <String>['disabled', 'dupe', 'ok', 'secret-holder'],
      );
      final ok = good.channels.firstWhere((c) => c.id == 'ok');
      expect(ok.featured, isTrue);
      expect(ok.description, 'Clear');
      expect(good.channels.first.enabled, isFalse);
      expect(good.channels.first.name, 'Disabled');
      expect(parsed.categories.last.enabled, isFalse);
      expect(parsed.categories.last.channels.single.id, 'hidden');

      final joined = parsed.warnings.join('\n');
      expect(joined, contains('stream_url'));
      expect(joined, contains('unsupported stream_type'));
      expect(joined, contains('duplicate channel id'));
      expect(joined, contains('duplicate category id'));
      expect(joined, isNot(contains('super-secret-token-value')));
      expect(joined, isNot(contains('bad\u0007value')));
      expect(joined, isNot(contains('remote.example')));
      // The valid Authorization header is kept for playback (never logged),
      // while the malformed header value is dropped.
      expect(
        parsed.categories.first.channels.last.streamHeaders.keys,
        <String>['User-Agent', 'Authorization'],
      );
      expect(
        parsed.categories.first.channels.last.streamHeaders.containsKey('X-Bad'),
        isFalse,
      );
    });

    test('layers request headers app < source < category < channel', () {
      final parsed = SourceParser.parse(
        source: source,
        json: sourceJson(
          'alpha',
          <Map<String, dynamic>>[
            categoryJson(
              'news',
              'News',
              headers: <String, String>{
                'Referer': 'https://category.example/',
                'Cookie': 'category=1',
                'X-Category': 'yes',
              },
              channels: <Map<String, dynamic>>[
                channelJson(
                  'one',
                  'One',
                  headers: <String, String>{
                    'user-agent': 'ChannelAgent/1.0',
                    'cookie': 'channel=1',
                    'Authorization': 'Bearer channel-token',
                  },
                ),
                channelJson('two', 'Two'),
              ],
            ),
          ],
          headers: <String, String>{
            'Referer': 'https://source.example/',
            'Origin': 'https://source.example',
            'X-Source': 'yes',
          },
        ),
        inheritedHeaders: StreamHeaders.appDefaults(const <String, String>{
          'X-App': 'app-default',
          'Origin': 'https://app.example',
          'Referer': 'https://app.example/',
        }),
      );

      final one = parsed.categories.single.channels.firstWhere((c) => c.id == 'one');
      final two = parsed.categories.single.channels.firstWhere((c) => c.id == 'two');

      for (final channel in <dynamic>[one, two]) {
        expect(channel.streamHeaders['X-App'], 'app-default');
        expect(channel.streamHeaders['Referer'], 'https://category.example/');
        expect(channel.streamHeaders['Origin'], 'https://source.example');
        expect(channel.streamHeaders['X-Source'], 'yes');
        expect(
          channel.streamHeaders[channel.id == 'one' ? 'cookie' : 'Cookie'],
          channel.id == 'one' ? 'channel=1' : 'category=1',
        );
        expect(channel.streamHeaders['X-Category'], 'yes');
        // The default Dalvik Smart TV UA survives unless overridden.
        expect(
          channel.streamHeaders.keys.where((k) => k.toLowerCase() == 'user-agent'),
          hasLength(1),
        );
      }
      expect(
        two.streamHeaders['User-Agent'],
        NetworkIdentity.mediaUserAgent,
      );
      expect(one.streamHeaders['User-Agent'], 'ChannelAgent/1.0');
      expect(one.streamHeaders['cookie'], 'channel=1');
      // Only the channel that overrode the cookie sees the lowercase key.
      expect(one.streamHeaders['Authorization'], 'Bearer channel-token');
      expect(
        one.streamHeaders.keys.where((k) => k.toLowerCase() == 'user-agent'),
        hasLength(1),
      );
    });

    test('sorts categories and channels; tolerates bad optional fields', () {
      final parsed = SourceParser.parse(
        source: source,
        json: <String, dynamic>{
          'source_id': 'alpha',
          'updated_at': 'not-a-date',
          'categories': <Map<String, dynamic>>[
            categoryJson('b', 'Bravo', sortOrder: 20, channels: <Map<String, dynamic>>[
              channelJson('z', 'Zulu', sortOrder: 5),
              channelJson('a', 'alpha', sortOrder: 5),
              channelJson('first', 'First', sortOrder: 1),
              channelJson('bad-logo', 'Bad Logo', logo: 'http://insecure.example/logo.png'),
              <String, dynamic>{
                ...channelJson('good-logo', 'Good Logo', sortOrder: 9),
                'logo': 'https://cdn.example.test/logo.png',
                'description': 42,
                'featured': 'yes',
                'sort_order': 'high',
              },
            ]),
            categoryJson('a', 'Alpha', sortOrder: 1),
            categoryJson('c', 'Charlie', sortOrder: 20),
          ],
        },
        inheritedHeaders: inherited,
      );
      expect(parsed.updatedAt, isNull);
      expect(parsed.categories.map((c) => c.id), <String>['a', 'b', 'c']);
      final channels = parsed.categories[1].channels;
      expect(
        channels.map((c) => c.id),
        // Default sort_order 0 first (by name), then explicit orders 1 and 5.
        <String>['bad-logo', 'good-logo', 'first', 'a', 'z'],
      );
      expect(channels.firstWhere((c) => c.id == 'bad-logo').logoUrl, isNull);
      expect(
        channels.firstWhere((c) => c.id == 'good-logo').logoUrl,
        'https://cdn.example.test/logo.png',
      );
      expect(channels.firstWhere((c) => c.id == 'good-logo').featured, isFalse);
      expect(parsed.warnings, isNotEmpty);
    });
  });

  group('CatalogAssembler', () {
    test('sorts sources and hides disabled entries; failed sources isolated', () {
      final config = AppConfigParser.parse(
        appJson(
          sources: <Map<String, dynamic>>[
            sourceEntryJson('bravo', 'Bravo', 'https://example.test/b.json', sortOrder: 20),
            sourceEntryJson('alpha', 'Alpha', 'https://example.test/a.json', sortOrder: 10),
            sourceEntryJson('charlie', 'Charlie', 'https://example.test/c.json', sortOrder: 30),
            sourceEntryJson('off', 'Off', 'https://example.test/o.json', enabled: false),
          ],
        ),
      );
      final sourceA = config.sources.firstWhere((s) => s.id == 'alpha');
      final sourceB = config.sources.firstWhere((s) => s.id == 'bravo');
      final sourceC = config.sources.firstWhere((s) => s.id == 'charlie');

      final parsedA = SourceParser.parse(
        source: sourceA,
        json: sourceJson('alpha', <Map<String, dynamic>>[
          categoryJson('cat-a', 'Alpha News', channels: <Map<String, dynamic>>[
            channelJson('shared', 'Shared from Alpha'),
            channelJson('a-only', 'A Only', sortOrder: 2),
          ]),
        ]),
        inheritedHeaders: StreamHeaders.appDefaults(null),
      );

      final catalog = CatalogAssembler.assemble(
        config: config,
        outcomes: <SourceParseOutcome>[
          SourceParseOutcome.loaded(source: sourceC, catalog: SourceParser.parse(
            source: sourceC,
            json: sourceJson('charlie', <Map<String, dynamic>>[]),
            inheritedHeaders: StreamHeaders.appDefaults(null),
          )),
          SourceParseOutcome.failed(source: sourceB, error: 'HTTP 503'),
          SourceParseOutcome.loaded(source: sourceA, catalog: parsedA),
        ],
        fetchedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      );

      expect(catalog.sources.map((s) => s.source.id), <String>['alpha', 'bravo', 'charlie']);
      expect(catalog.sources[0].isLoaded, isTrue);
      expect(catalog.sources[1].isLoaded, isFalse);
      expect(catalog.sources[1].error, 'HTTP 503');
      expect(catalog.sources[2].isLoaded, isTrue);
      expect(catalog.loadedSources, hasLength(2));
      expect(catalog.failedSources.single.source.id, 'bravo');
      expect(catalog.hasPartialFailure, isTrue);
      expect(catalog.warnings, isEmpty);
      expect(catalog.fetchedAt, DateTime.utc(2026, 1, 2, 3, 4, 5));

      // Only Alpha's channel from the loaded source is present (Bravo failed).
      expect(catalog.channels.map((c) => c.id), <String>['shared', 'a-only']);
      expect(catalog.channels.first.name, 'Shared from Alpha');
      expect(catalog.categories.single.channels.map((c) => c.id), <String>['shared', 'a-only']);
    });

    test('keeps first sorted source channel for duplicate global ids', () {
      final config = AppConfigParser.parse(
        appJson(
          sources: <Map<String, dynamic>>[
            sourceEntryJson('bravo', 'Bravo', 'https://example.test/b.json', sortOrder: 20),
            sourceEntryJson('alpha', 'Alpha', 'https://example.test/a.json', sortOrder: 10),
          ],
        ),
      );
      final sourceA = config.sources.firstWhere((s) => s.id == 'alpha');
      final sourceB = config.sources.firstWhere((s) => s.id == 'bravo');
      final catalog = CatalogAssembler.assemble(
        config: config,
        outcomes: <SourceParseOutcome>[
          SourceParseOutcome.loaded(
            source: sourceB,
            catalog: SourceParser.parse(
              source: sourceB,
              json: sourceJson('bravo', <Map<String, dynamic>>[
                categoryJson('news', 'News', channels: <Map<String, dynamic>>[
                  channelJson('dup', 'Bravo Dup'),
                  channelJson('bravo-unique', 'Bravo Unique'),
                ]),
              ]),
              inheritedHeaders: StreamHeaders.appDefaults(null),
            ),
          ),
          SourceParseOutcome.loaded(
            source: sourceA,
            catalog: SourceParser.parse(
              source: sourceA,
              json: sourceJson('alpha', <Map<String, dynamic>>[
                categoryJson('news', 'News', channels: <Map<String, dynamic>>[
                  channelJson('dup', 'Alpha Dup'),
                ]),
              ]),
              inheritedHeaders: StreamHeaders.appDefaults(null),
            ),
          ),
        ],
        fetchedAt: DateTime.utc(2026),
      );

      expect(catalog.channels.map((c) => c.id), <String>['dup', 'bravo-unique']);
      expect(catalog.channels.first.name, 'Alpha Dup');
      expect(catalog.channels.first.sourceId, 'alpha');
      // Alpha sorts first, so its "dup" wins and Bravo's copy is dropped.
      expect(catalog.categories[0].channels.map((c) => c.id), <String>['dup']);
      expect(catalog.categories[1].channels.single.id, 'bravo-unique');
      expect(catalog.channelsById['dup']?.name, 'Alpha Dup');
      expect(catalog.sources.firstWhere((s) => s.source.id == 'bravo').channelCount, 1);
      expect(catalog.warnings.join('\n'), contains('duplicate global channel id'));
      expect(catalog.warnings.join('\n'), contains('channel "dup"'));
    });
  });
}
