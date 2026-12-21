/// Minimal abstraction over remote JSON retrieval for testability.
abstract interface class JsonFetcher {
  Future<Map<String, dynamic>> fetchJson(Uri url);

  /// Releases any underlying HTTP client resources.
  void close();
}
