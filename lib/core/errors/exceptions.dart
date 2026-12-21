/// Exceptions surfaced by Gemin's data layer.
///
/// Messages are safe to show to users: they never include raw server bodies,
/// stream URLs, header values, cookies, or tokens.
sealed class GeminException implements Exception {
  const GeminException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// `app.json` is structurally invalid or uses an unsupported schema.
final class ConfigValidationException extends GeminException {
  const ConfigValidationException(super.message);
}

/// A channel source file is structurally invalid.
final class SourceValidationException extends GeminException {
  const SourceValidationException(super.message);
}

enum RemoteFetchFailureKind { timeout, network, httpStatus, invalidJson }

/// A remote JSON request failed. [statusCode] is set for HTTP failures.
final class RemoteFetchException extends GeminException {
  const RemoteFetchException._(super.message, this.kind, {this.statusCode});

  const RemoteFetchException.timeout()
    : this._(
        'The request timed out. Check your connection and try again.',
        RemoteFetchFailureKind.timeout,
      );

  const RemoteFetchException.network()
    : this._(
        'The server could not be reached. Check your internet connection.',
        RemoteFetchFailureKind.network,
      );

  RemoteFetchException.http(int status)
    : this._(
        'The server responded with HTTP $status.',
        RemoteFetchFailureKind.httpStatus,
        statusCode: status,
      );

  const RemoteFetchException.invalidJson([String? message])
    : this._(
        message ?? 'The server returned invalid JSON.',
        RemoteFetchFailureKind.invalidJson,
      );

  final RemoteFetchFailureKind kind;
  final int? statusCode;
}

/// The whole catalog could not be prepared. [details] lists per-source causes.
final class CatalogLoadException extends GeminException {
  const CatalogLoadException(super.message, {this.details = const <String>[]});

  final List<String> details;
}
