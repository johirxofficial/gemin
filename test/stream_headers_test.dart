import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/network/api_headers.dart';
import 'package:gemin/core/network/stream_headers.dart';

void main() {
  group('StreamHeaders.parse', () {
    test('accepts typical playback request options', () {
      final warnings = <String>[];
      final parsed = StreamHeaders.parse(
        <String, dynamic>{
          'Referer': 'https://player.example.com/',
          'Origin': 'https://player.example.com',
          'Cookie': 'session=abc123; preference=hd',
          'Authorization': 'Bearer demo-token-value',
          'X-Playback-Token': 'demo-token',
        },
        scope: 'test',
        warnings: warnings,
      );
      expect(warnings, isEmpty);
      expect(parsed, isNotNull);
      expect(parsed!['Referer'], 'https://player.example.com/');
      expect(parsed['Origin'], 'https://player.example.com');
      expect(parsed['Cookie'], 'session=abc123; preference=hd');
      expect(parsed['Authorization'], 'Bearer demo-token-value');
      expect(parsed['X-Playback-Token'], 'demo-token');
    });

    test('returns null for absent or non-object headers', () {
      final warnings = <String>[];
      expect(StreamHeaders.parse(null, scope: 's', warnings: warnings), isNull);
      expect(warnings, isEmpty);

      expect(
        StreamHeaders.parse('not-a-map', scope: 's', warnings: warnings),
        isNull,
      );
      expect(warnings.single, contains('"headers" must be an object'));
    });

    test('canonicalizes User-Agent casing for the ExoPlayer bridge', () {
      final warnings = <String>[];
      final parsed = StreamHeaders.parse(
        <String, dynamic>{
          'user-agent': 'CustomPlayer/1.0',
          'USER-AGENT': 'CustomPlayer/2.0',
        },
        scope: 's',
        warnings: warnings,
      )!;
      expect(warnings, isEmpty);
      expect(parsed.keys, <String>['User-Agent']);
      expect(parsed['User-Agent'], 'CustomPlayer/2.0');
    });

    test('rejects hop-by-hop and framing headers', () {
      final warnings = <String>[];
      final parsed = StreamHeaders.parse(
        <String, dynamic>{
          'Host': 'evil.example',
          'Connection': 'keep-alive',
          'Content-Length': '10',
          'Transfer-Encoding': 'chunked',
          'Upgrade': 'websocket',
          'TE': 'trailers',
          'Keep-Alive': 'timeout=5',
          'Proxy-Connection': 'keep-alive',
          'Trailer': 'Expires',
          'Referer': 'https://ok.example/',
        },
        scope: 's',
        warnings: warnings,
      )!;
      expect(parsed.keys, <String>['Referer']);
      expect(warnings, hasLength(9));
      expect(warnings.join('\n'), isNot(contains('evil.example')));
    });

    test('skips invalid names, non-string values, controls, and empty values',
        () {
      final warnings = <String>[];
      final parsed = StreamHeaders.parse(
        <String, dynamic>{
          'Bad Header': 'value',
          'X-Bad\nName': 'value',
          'BadValue': 123,
          'Control': 'line1\r\nInjected: yes',
          'Nul': 'a\u0000b',
          'Empty': '   ',
          'X-Good': '  kept  ',
        },
        scope: 's',
        warnings: warnings,
      )!;
      expect(parsed, <String, String>{'X-Good': 'kept'});
      expect(warnings, hasLength(6));
    });

    test('caps header count at 32 unique headers', () {
      final warnings = <String>[];
      final raw = <String, dynamic>{
        for (var i = 0; i < 40; i++) 'X-H$i': 'value-$i',
      };
      final parsed = StreamHeaders.parse(raw, scope: 's', warnings: warnings)!;
      expect(parsed, hasLength(StreamHeaders.maxHeaderCount));
      expect(warnings.single, contains('more than 32'));
    });

    test('rejects long names and overlong values', () {
      final warnings = <String>[];
      final parsed = StreamHeaders.parse(
        <String, dynamic>{
          'X-${'a' * 70}': 'v',
          'X-Long': 'v' * (StreamHeaders.maxValueLength + 1),
          'X-Ok': 'v' * StreamHeaders.maxValueLength,
        },
        scope: 's',
        warnings: warnings,
      )!;
      expect(parsed.keys, <String>['X-Ok']);
      expect(warnings, hasLength(2));
    });

    test('later case-insensitive duplicates replace earlier casing', () {
      final warnings = <String>[];
      final parsed = StreamHeaders.parse(
        <String, dynamic>{
          'referer': 'https://one.example/',
          'Referer': 'https://two.example/',
        },
        scope: 's',
        warnings: warnings,
      )!;
      expect(warnings, isEmpty);
      expect(parsed.keys, <String>['Referer']);
      expect(parsed['Referer'], 'https://two.example/');
    });
  });

  group('StreamHeaders.merge', () {
    test('layers case-insensitively with later layers winning', () {
      final merged = StreamHeaders.merge(
        const <String, String>{
          'User-Agent': 'default-agent',
          'Referer': 'https://default.example/',
        },
        const <String, String>{
          'user-agent': 'channel-agent',
          'Cookie': 'a=1',
        },
      );
      expect(merged.keys, containsAll(<String>['User-Agent', 'Referer', 'Cookie']));
      expect(merged['User-Agent'], 'channel-agent');
      expect(merged['Referer'], 'https://default.example/');
      expect(merged['Cookie'], 'a=1');
      expect(() => merged['X'] = 'y', throwsUnsupportedError);
    });

    test('appDefaults starts from Dalvik Smart TV UA and applies overrides', () {
      final defaults = StreamHeaders.appDefaults(const <String, String>{
        'Referer': 'https://app.example/',
      });
      expect(
        defaults['User-Agent'],
        'Dalvik/2.1.0 (Linux; U; Android 11; Smart TV Build/RP1A.200720.011)',
      );
      expect(defaults['Referer'], 'https://app.example/');

      final overridden = StreamHeaders.appDefaults(const <String, String>{
        'user-agent': 'MyAgent/2.0',
      });
      expect(overridden.keys.where((k) => k.toLowerCase() == 'user-agent'), hasLength(1));
      expect(overridden['User-Agent'], 'MyAgent/2.0');
    });

    test('JSON request defaults still use davlink and no-cache headers', () {
      expect(ApiHeaders.json['User-Agent'], 'davlink');
      expect(ApiHeaders.json['Cache-Control'], contains('no-cache'));
      expect(ApiHeaders.json['Pragma'], 'no-cache');
    });
  });
}
