import 'package:flutter/foundation.dart';

import '../core/errors/exceptions.dart';
import '../data/models/catalog.dart';
import '../data/repositories/catalog_repository.dart';

enum CatalogStatus { initial, loading, ready, error }

/// Owns the one fresh in-memory catalog for the current app session.
///
/// - Only one network load can be in flight; extra triggers are ignored.
/// - A monotonic generation token makes results from obsolete or post-dispose
///   loads get ignored.
/// - A manual refresh keeps the session's current catalog visible until the
///   new fresh copy arrives. No remote data is ever cached to disk.
final class CatalogController extends ChangeNotifier {
  CatalogController({required this._repository});

  final CatalogRepository _repository;

  Catalog? _catalog;
  CatalogStatus _status = CatalogStatus.initial;
  String? _error;
  List<String> _errorDetails = const <String>[];
  String _progressMessage = '';
  bool _busy = false;
  bool _refreshing = false;
  String? _refreshError;
  int _generation = 0;
  bool _disposed = false;

  Catalog? get catalog => _catalog;
  CatalogStatus get status => _status;
  String? get error => _error;
  List<String> get errorDetails => _errorDetails;
  String get progressMessage => _progressMessage;
  bool get isBusy => _busy;
  bool get isRefreshing => _refreshing;
  String? get refreshError => _refreshError;

  /// Loads the catalog fresh from the network.
  ///
  /// Returns true when a fresh catalog replaced the current one. Returns false
  /// when the load failed or was ignored because another load is in flight.
  Future<bool> load() async {
    if (_busy || _disposed) return false;
    _busy = true;
    _refreshing = _catalog != null;
    _refreshError = null;
    final requestGeneration = ++_generation;
    if (_catalog == null) {
      _status = CatalogStatus.loading;
      _error = null;
      _errorDetails = const <String>[];
    }
    _progressMessage = 'Contacting the hosted configuration…';
    _notify();

    try {
      final fresh = await _repository.loadCatalog(
        onProgress: (message) {
          if (_disposed || !_busy || requestGeneration != _generation) return;
          _progressMessage = message;
          _notify();
        },
      );
      if (_disposed || requestGeneration != _generation) return false;
      _catalog = fresh;
      _status = CatalogStatus.ready;
      _error = null;
      _errorDetails = const <String>[];
      _refreshError = null;
      return true;
    } on CatalogLoadException catch (exception) {
      if (_disposed || requestGeneration != _generation) return false;
      _recordFailure(exception.message, exception.details);
      return false;
    } catch (_) {
      if (_disposed || requestGeneration != _generation) return false;
      _recordFailure(
        'Gemin could not load its configuration because of an unexpected '
        'error.',
        const <String>[],
      );
      return false;
    } finally {
      if (!_disposed && requestGeneration == _generation) {
        _busy = false;
        _refreshing = false;
        _notify();
      }
    }
  }

  void _recordFailure(String message, List<String> details) {
    if (_catalog == null) {
      _status = CatalogStatus.error;
      _error = message;
      _errorDetails = List<String>.unmodifiable(details);
    } else {
      // Keep the fresh catalog already loaded in this session; report the
      // failed refresh without falling back to any persisted remote data.
      _refreshError = message;
    }
  }

  void clearRefreshError() {
    if (_refreshError == null) return;
    _refreshError = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _repository.close();
    super.dispose();
  }
}
