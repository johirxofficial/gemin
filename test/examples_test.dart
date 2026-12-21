import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/config/bootstrap_config.dart';
import 'package:gemin/core/network/api_headers.dart';
import 'package:gemin/data/models/stream_type.dart';
import 'package:gemin/data/repositories/catalog_repository.dart';

import 'support/fixtures.dart';

Map<String, dynamic> _readJson(String path) {
  final decoded = jsonDecode(File(path).readAsStringSync());
  return Map<String, dynamic>.from(decoded as Map);
}

void main() {
  test('bootstrap URL points at the documented example app.json location', () {
    expect(
      BootstrapConfig.configUrl,
      'https://raw.githubusercontent.com/johirxofficial/gemin/main/examples/app.json',
    );
    expect(BootstrapConfig.supportedSchemaVersion, 1);
  });

  test('example app.json and channel sources are valid and load end to end',
      () async {
    final app = _readJson('examples/app.json');
    final fetcher = MapJsonFetcher(<String, Object>{
      testBootstrapUrl: app,
    });
    final sources = (app['sources'] as List).cast<Map<String, dynamic>>();
    expect(sources, hasLength(4));

    for (final source in sources) {
      final url = source['url'] as String;
      final uri = Uri.parse(url);
      expect(uri.scheme, 'https');
      final localPath = 'examples/channels/${uri.pathSegments.last}';
      expect(File(localPath).existsSync(), isTrue, reason: localPath);
      fetcher.responses[url] = _readJson(localPath);
    }

    final repository = RemoteCatalogRepository(
      bootstrapUrl: Uri.parse(BootstrapConfig.configUrl),
      fetcher: fetcher,
      clock: () => DateTime.utc(2026, 12, 21),
    );
    // Map the bootstrap URL used by the default config to the local example.
    fetcher.responses[BootstrapConfig.configUrl] = app;

    final catalog = await repository.loadCatalog();

    expect(catalog.sources, hasLength(4));
    expect(catalog.hasPartialFailure, isFalse);
    expect(catalog.loadedSources, hasLength(4));
    expect(catalog.warnings, isEmpty);
    expect(catalog.sources.every((status) => status.channelCount > 0), isTrue);
    expect(catalog.categories.length, greaterThanOrEqualTo(8));
    expect(catalog.channels.length, greaterThanOrEqualTo(18));
    expect(catalog.channels.map((c) => c.id).toSet(), hasLength(catalog.channels.length));
    expect(catalog.channelById('intl-test-news-disabled'), isNull);

    final types = catalog.channels.map((c) => c.streamType).toSet();
    expect(
      types,
      containsAll(<StreamType>[
        StreamType.hls,
        StreamType.mp4,
        StreamType.mpegTs,
        StreamType.dash,
      ]),
    );

    for (final channel in catalog.channels) {
      final uri = Uri.parse(channel.streamUrl);
      expect(uri.scheme, 'https', reason: channel.id);
      expect(channel.streamHeaders['User-Agent'], isNotNull);
      expect(
        channel.streamHeaders.keys.where((k) => k.toLowerCase() == 'user-agent'),
        hasLength(1),
      );
    }

    // Default media UA comes from app.json playback.default_headers.
    final plain = catalog.channelById('bd-test-hls-1')!;
    expect(
      plain.streamHeaders['User-Agent'],
      'Dalvik/2.1.0 (Linux; U; Android 11; Smart TV Build/RP1A.200720.011)',
    );
    expect(plain.streamHeaders['User-Agent'], NetworkIdentity.mediaUserAgent);

    // Channel-level request options.
    final withHeaders = catalog.channelById('bd-test-mp4')!;
    expect(withHeaders.streamHeaders['Referer'], 'https://example.com/');
    expect(
      withHeaders.streamHeaders['X-Playback-Token'],
      'replace-with-your-authorized-token',
    );

    // Category-level headers inherited by the racing channel.
    final racing = catalog.channelById('sports-test-racing')!;
    expect(racing.streamHeaders['Referer'], 'https://example.com/');

    expect(catalog.featuredChannels, isNotEmpty);
    expect(catalog.searchChannels('cricket').single.id, 'sports-test-cricket');
    expect(catalog.searchChannels('cinema').single.id, 'bd-test-mp4');
    repository.close();
  });
}
