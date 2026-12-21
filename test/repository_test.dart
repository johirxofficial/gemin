import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/errors/exceptions.dart';
import 'package:gemin/core/network/remote_json_client.dart';
import 'package:gemin/core/network/stream_headers.dart';
import 'package:gemin/data/repositories/catalog_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fixtures.dart';

void main() {
  group('RemoteJsonClient', () {
    test('sends davlink and no-cache headers plus a cache-busting _dl param',
        () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode(<String, dynamic>{'ok': true}),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final remote = RemoteJsonClient(
        client: client,
        clock: () => DateTime.utc(2026, 12, 21, 10),
      );

      final json = await remote.fetchJson(
        Uri.parse('https://example.test/app.json?channel=test'),
      );

      expect(json, <String, dynamic>{'ok': true});
      expect(captured.headers['User-Agent'], 'davlink');
      expect(captured.headers['Accept'], 'application/json');
      expect(captured.headers['Cache-Control'], 'no-cache, no-store, max-age=0');
      expect(captured.headers['Pragma'], 'no-cache');
      expect(captured.url.queryParameters['channel'], 'test');
      expect(
        captured.url.queryParameters['_dl'],
        DateTime.utc(2026, 12, 21, 10).millisecondsSinceEpoch.toString(),
      );
      remote.close();
    });

    test('maps HTTP status failures to secret-free exceptions', () async {
      final remote = RemoteJsonClient(
        client: MockClient((_) async => http.Response('nope', 503)),
      );
      await expectLater(
        remote.fetchJson(Uri.parse('https://example.test/app.json')),
        throwsA(
          isA<RemoteFetchException>()
              .having((e) => e.kind, 'kind', RemoteFetchFailureKind.httpStatus)
              .having((e) => e.statusCode, 'statusCode', 503)
              .having((e) => e.message, 'message', 'The server responded with HTTP 503.'),
        ),
      );
      remote.close();
    });

    test('rejects invalid JSON and non-object JSON', () async {
      final invalid = RemoteJsonClient(
        client: MockClient((_) async => http.Response('{not json', 200)),
      );
      await expectLater(
        invalid.fetchJson(Uri.parse('https://example.test/app.json')),
        throwsA(
          isA<RemoteFetchException>().having(
            (e) => e.kind,
            'kind',
            RemoteFetchFailureKind.invalidJson,
          ),
        ),
      );
      invalid.close();

      final list = RemoteJsonClient(
        client: MockClient((_) async => http.Response('[1,2,3]', 200)),
      );
      await expectLater(
        list.fetchJson(Uri.parse('https://example.test/app.json')),
        throwsA(
          isA<RemoteFetchException>().having(
            (e) => e.kind,
            'kind',
            RemoteFetchFailureKind.invalidJson,
          ),
        ),
      );
      list.close();
    });

    test('maps client/network failures and timeouts', () async {
      final failing = RemoteJsonClient(
        client: MockClient((_) async => throw http.ClientException('boom')),
      );
      await expectLater(
        failing.fetchJson(Uri.parse('https://example.test/app.json')),
        throwsA(
          isA<RemoteFetchException>().having(
            (e) => e.kind,
            'kind',
            RemoteFetchFailureKind.network,
          ),
        ),
      );
      failing.close();

      final never = Completer<http.Response>();
      final slow = RemoteJsonClient(
        client: MockClient((_) => never.future),
        timeout: const Duration(milliseconds: 30),
      );
      await expectLater(
        slow.fetchJson(Uri.parse('https://example.test/app.json')),
        throwsA(
          isA<RemoteFetchException>().having(
            (e) => e.kind,
            'kind',
            RemoteFetchFailureKind.timeout,
          ),
        ),
      );
      slow.close();
    });
  });

  group('RemoteCatalogRepository', () {
    test('fetches app.json and every enabled source fresh on every call',
        () async {
      final fetcher = MapJsonFetcher(
        defaultFetcherResponses(
          app: appJson(
            sources: <Map<String, dynamic>>[
              sourceEntryJson('alpha', 'Alpha Source', testAlphaUrl, sortOrder: 10),
              sourceEntryJson('beta', 'Beta Source', testBetaUrl, sortOrder: 20),
              sourceEntryJson(
                'disabled',
                'Disabled Source',
                'https://example.test/disabled.json',
                enabled: false,
              ),
            ],
          ),
        ),
      );
      var now = DateTime.utc(2026, 12, 21, 10);
      final repository = RemoteCatalogRepository(
        bootstrapUrl: Uri.parse(testBootstrapUrl),
        fetcher: fetcher,
        clock: () => now,
      );
      final progress = <String>[];

      final first = await repository.loadCatalog(onProgress: progress.add);
      now = DateTime.utc(2026, 12, 21, 11);
      final second = await repository.loadCatalog();

      expect(fetcher.calls[testBootstrapUrl], 2);
      expect(fetcher.calls[testAlphaUrl], 2);
      expect(fetcher.calls[testBetaUrl], 2);
      expect(fetcher.calls.containsKey('https://example.test/disabled.json'), isFalse);
      expect(first.fetchedAt, DateTime.utc(2026, 12, 21, 10));
      expect(second.fetchedAt, DateTime.utc(2026, 12, 21, 11));
      expect(identical(first, second), isFalse);
      expect(progress, isNotEmpty);
      expect(progress.first, contains('app.json'));
      expect(
        first.channels.map((c) => c.id),
        <String>[
          'alpha-news',
          'alpha-world',
          'alpha-cinema',
          'beta-sports',
          'beta-music',
        ],
      );
      // Only enabled sources produce statuses; the disabled entry is hidden.
      expect(first.sources, hasLength(2));
      expect(first.sources.every((status) => status.source.enabled), isTrue);
      expect(first.loadedSources, hasLength(2));
      expect(first.hasPartialFailure, isFalse);
      expect(
        first.categories.map((c) => '${c.sourceId}:${c.id}'),
        <String>['alpha:news', 'alpha:cinema', 'beta:sports'],
      );
      // MP4 channel carries its container for seekable detection.
      expect(first.channelById('alpha-cinema')!.streamType.isSeekable, isTrue);
      expect(first.channelById('beta-sports')!.streamType.label, 'MPEG-TS');
      expect(first.channelById('alpha-news')!.featured, isTrue);
      repository.close();
      expect(fetcher.closed, isTrue);
    });

    test('isolates source failures and reports which sources failed', () async {
      final fetcher = MapJsonFetcher(
        defaultFetcherResponses(
          betaOverride: RemoteFetchException.http(503),
        ),
      );
      final repository = RemoteCatalogRepository(
        bootstrapUrl: Uri.parse(testBootstrapUrl),
        fetcher: fetcher,
        clock: () => DateTime.utc(2026),
      );

      final catalog = await repository.loadCatalog();

      expect(catalog.channels.map((c) => c.id), <String>[
        'alpha-news',
        'alpha-world',
        'alpha-cinema',
      ]);
      expect(catalog.failedSources, hasLength(1));
      expect(catalog.failedSources.single.source.id, 'beta');
      expect(catalog.failedSources.single.source.name, 'Beta Source');
      expect(catalog.failedSources.single.error, 'The server responded with HTTP 503.');
      expect(catalog.loadedSources.single.channelCount, 3);
      expect(catalog.hasPartialFailure, isTrue);
      expect(catalog.categories.every((c) => c.sourceId == 'alpha'), isTrue);
    });

    test('marks a source failed when its JSON is structurally invalid', () async {
      final fetcher = MapJsonFetcher(
        defaultFetcherResponses(
          betaOverride: <String, dynamic>{
            'source_id': 'wrong-id',
            'categories': <dynamic>[],
          },
        ),
      );
      final repository = RemoteCatalogRepository(
        bootstrapUrl: Uri.parse(testBootstrapUrl),
        fetcher: fetcher,
      );
      final catalog = await repository.loadCatalog();
      expect(catalog.loadedSources.map((s) => s.source.id), <String>['alpha']);
      expect(catalog.failedSources.single.source.id, 'beta');
      expect(
        catalog.failedSources.single.error,
        contains('does not match its configured id'),
      );
    });

    test('throws a fatal error when every enabled source fails', () async {
      final fetcher = MapJsonFetcher(
        defaultFetcherResponses(
          extra: <String, Object>{
            testAlphaUrl: RemoteFetchException.http(500),
            testBetaUrl: RemoteFetchException.http(404),
          },
        ),
      );
      final repository = RemoteCatalogRepository(
        bootstrapUrl: Uri.parse(testBootstrapUrl),
        fetcher: fetcher,
      );

      await expectLater(
        repository.loadCatalog(),
        throwsA(
          isA<CatalogLoadException>()
              .having(
                (e) => e.message,
                'message',
                contains('None of the enabled channel sources'),
              )
              .having(
                (e) => e.details.join('\n'),
                'details',
                allOf(
                  contains('Alpha Source'),
                  contains('Beta Source'),
                  contains('HTTP 500'),
                  contains('HTTP 404'),
                ),
              ),
        ),
      );
    });

    test('bootstrap failure or invalid app.json fails before any source fetch',
        () async {
      final bootstrapMissing = MapJsonFetcher(<String, Object>{});
      final repoMissing = RemoteCatalogRepository(
        bootstrapUrl: Uri.parse(testBootstrapUrl),
        fetcher: bootstrapMissing,
      );
      await expectLater(
        repoMissing.loadCatalog(),
        throwsA(
          isA<CatalogLoadException>().having(
            (e) => e.message,
            'message',
            contains('Could not load app.json'),
          ),
        ),
      );
      expect(bootstrapMissing.calls.keys, <String>[testBootstrapUrl]);

      final badSchemaFetcher = MapJsonFetcher(<String, Object>{
        testBootstrapUrl: appJson()..['schema_version'] = 99,
      });
      final repoBadSchema = RemoteCatalogRepository(
        bootstrapUrl: Uri.parse(testBootstrapUrl),
        fetcher: badSchemaFetcher,
      );
      await expectLater(
        repoBadSchema.loadCatalog(),
        throwsA(
          isA<CatalogLoadException>().having(
            (e) => e.message,
            'message',
            contains('schema_version 99'),
          ),
        ),
      );
      expect(badSchemaFetcher.calls.keys, <String>[testBootstrapUrl]);
    });

    test('resolves playback headers through every layer', () async {
      final app = appJson(
        playback: <String, dynamic>{
          'default_headers': <String, String>{
            'Referer': 'https://app.example/',
            'X-App': '1',
          },
        },
        sources: <Map<String, dynamic>>[
          sourceEntryJson('alpha', 'Alpha Source', testAlphaUrl, sortOrder: 10),
        ],
      );
      final alpha = sourceJson(
        'alpha',
        <Map<String, dynamic>>[
          categoryJson(
            'news',
            'News',
            headers: <String, String>{
              'Referer': 'https://category.example/',
              'X-Category': '1',
            },
            channels: <Map<String, dynamic>>[
              channelJson(
                'alpha-news',
                'Alpha News',
                headers: <String, String>{
                  'referer': 'https://channel.example/',
                  'Authorization': 'Bearer example',
                  'Cookie': 'a=b',
                  'user-agent': 'LayerAgent/3.0',
                },
              ),
            ],
          ),
        ],
        headers: <String, String>{'X-Source': '1'},
      );
      final fetcher = MapJsonFetcher(<String, Object>{
        testBootstrapUrl: app,
        testAlphaUrl: alpha,
      });
      final repository = RemoteCatalogRepository(
        bootstrapUrl: Uri.parse(testBootstrapUrl),
        fetcher: fetcher,
      );
      final catalog = await repository.loadCatalog();
      final channel = catalog.channels.single;
      // Header name casing from the overriding layer is preserved as supplied.
      expect(channel.streamHeaders['referer'], 'https://channel.example/');
      expect(channel.streamHeaders['X-App'], '1');
      expect(channel.streamHeaders['X-Source'], '1');
      expect(channel.streamHeaders['X-Category'], '1');
      expect(channel.streamHeaders['User-Agent'], 'LayerAgent/3.0');
      expect(channel.streamHeaders['Authorization'], 'Bearer example');
      expect(channel.streamHeaders['Cookie'], 'a=b');
      expect(
        channel.streamHeaders.keys.where((key) => key.toLowerCase() == 'user-agent'),
        <String>['User-Agent'],
      );
      expect(
        StreamHeaders.merge(channel.streamHeaders, null)['X-App'],
        '1',
      );
    });
  });
}
