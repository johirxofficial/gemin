/// URL validation for untrusted remote configuration.
///
/// HTTPS is mandatory for remote hosts. Plain HTTP is accepted only for
/// loopback/emulator development hosts, and only debug builds permit cleartext
/// traffic at the Android manifest level.
abstract final class UrlValidator {
  static const Set<String> _loopbackHosts = <String>{
    'localhost',
    '127.0.0.1',
    '::1',
    '10.0.2.2',
  };

  static final RegExp _forbiddenCharacters = RegExp(
    r'[\u0000-\u0020\u007F]',
  );

  static bool isAllowedRemoteUrl(
    String value, {
    bool allowLoopbackHttp = true,
  }) {
    final trimmed = value.trim();
    if (trimmed.isEmpty ||
        trimmed.length > 4096 ||
        _forbiddenCharacters.hasMatch(trimmed)) {
      return false;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      return false;
    }
    if (uri.userInfo.isNotEmpty) {
      return false;
    }

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    if (scheme == 'https') {
      return true;
    }
    if (scheme == 'http' &&
        allowLoopbackHttp &&
        _loopbackHosts.contains(host)) {
      return true;
    }
    return false;
  }
}
