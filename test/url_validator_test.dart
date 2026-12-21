import 'package:flutter_test/flutter_test.dart';
import 'package:gemin/core/network/url_validator.dart';

void main() {
  group('UrlValidator.isAllowedRemoteUrl', () {
    test('accepts HTTPS URLs with host and path', () {
      expect(
        UrlValidator.isAllowedRemoteUrl('https://cdn.example.com/live/a.m3u8'),
        isTrue,
      );
      expect(
        UrlValidator.isAllowedRemoteUrl('  https://example.com/app.json  '),
        isTrue,
      );
    });

    test('rejects plain HTTP for remote hosts', () {
      expect(UrlValidator.isAllowedRemoteUrl('http://example.com/a.m3u8'), isFalse);
      expect(UrlValidator.isAllowedRemoteUrl('http://192.168.1.20/a.m3u8'), isFalse);
    });

    test('allows HTTP only for loopback development hosts', () {
      expect(UrlValidator.isAllowedRemoteUrl('http://localhost:8080/x.m3u8'), isTrue);
      expect(UrlValidator.isAllowedRemoteUrl('http://127.0.0.1/x.m3u8'), isTrue);
      expect(UrlValidator.isAllowedRemoteUrl('http://10.0.2.2:8080/x.m3u8'), isTrue);
      expect(
        UrlValidator.isAllowedRemoteUrl(
          'http://localhost:8080/x.m3u8',
          allowLoopbackHttp: false,
        ),
        isFalse,
      );
    });

    test('rejects other schemes and missing hosts', () {
      expect(UrlValidator.isAllowedRemoteUrl('rtmp://example.com/live/a'), isFalse);
      expect(UrlValidator.isAllowedRemoteUrl('ftp://example.com/a.ts'), isFalse);
      expect(UrlValidator.isAllowedRemoteUrl('file:///sdcard/a.m3u8'), isFalse);
      expect(UrlValidator.isAllowedRemoteUrl('javascript:alert(1)'), isFalse);
      expect(UrlValidator.isAllowedRemoteUrl('/relative/path.m3u8'), isFalse);
      expect(UrlValidator.isAllowedRemoteUrl('https:///nohost'), isFalse);
    });

    test('rejects embedded credentials', () {
      expect(
        UrlValidator.isAllowedRemoteUrl('https://user:pass@example.com/a.m3u8'),
        isFalse,
      );
      expect(
        UrlValidator.isAllowedRemoteUrl('https://token@example.com/a.m3u8'),
        isFalse,
      );
    });

    test('rejects whitespace, control characters, empty, and overlong values', () {
      expect(UrlValidator.isAllowedRemoteUrl(''), isFalse);
      expect(UrlValidator.isAllowedRemoteUrl('   '), isFalse);
      expect(
        UrlValidator.isAllowedRemoteUrl('https://example.com/a b.m3u8'),
        isFalse,
      );
      expect(
        UrlValidator.isAllowedRemoteUrl('https://example.com/a\nb.m3u8'),
        isFalse,
      );
      expect(
        UrlValidator.isAllowedRemoteUrl('https://example.com/${'a' * 5000}'),
        isFalse,
      );
    });
  });
}
