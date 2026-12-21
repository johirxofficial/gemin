import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../errors/exceptions.dart';
import 'api_headers.dart';
import 'json_fetcher.dart';

/// No-cache JSON HTTP client.
///
/// Every call sends `User-Agent: davlink`, no-cache request headers, and a
/// cache-busting `_dl` query parameter. The Dart client keeps no persistent
/// response cache, so remote JSON only ever lives in memory for this session.
final class RemoteJsonClient implements JsonFetcher {
  RemoteJsonClient({
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _clock = clock ?? DateTime.now;

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;
  final DateTime Function() _clock;

  @override
  Future<Map<String, dynamic>> fetchJson(Uri url) async {
    final requestUri = _cacheBusted(url);
    http.Response response;
    try {
      response = await _client
          .get(requestUri, headers: ApiHeaders.json)
          .timeout(timeout);
    } on TimeoutException {
      throw const RemoteFetchException.timeout();
    } on SocketException {
      throw const RemoteFetchException.network();
    } on http.ClientException {
      throw const RemoteFetchException.network();
    } on HandshakeException {
      throw const RemoteFetchException.network();
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RemoteFetchException.http(response.statusCode);
    }

    final Object? decoded;
    try {
      final text = utf8.decode(response.bodyBytes);
      decoded = jsonDecode(text);
    } on FormatException {
      throw const RemoteFetchException.invalidJson();
    }

    if (decoded is! Map) {
      throw const RemoteFetchException.invalidJson(
        'The server returned an unexpected JSON shape (expected an object).',
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  Uri _cacheBusted(Uri url) {
    final parameters = <String, String>{
      ...url.queryParameters,
      '_dl': _clock().toUtc().millisecondsSinceEpoch.toString(),
    };
    return url.replace(queryParameters: parameters);
  }

  @override
  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
