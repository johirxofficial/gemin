import '../../core/errors/exceptions.dart';
import '../../core/network/json_fetcher.dart';
import '../../core/network/remote_json_client.dart';
import '../../core/network/stream_headers.dart';
import '../models/app_config.dart';
import '../models/catalog.dart';
import '../parsers/app_config_parser.dart';
import '../parsers/catalog_assembler.dart';
import '../parsers/source_parser.dart';

/// Loads the remote configuration and every enabled source fresh, in memory.
abstract interface class CatalogRepository {
  Future<Catalog> loadCatalog({void Function(String message)? onProgress});

  void close();
}

/// Default remote repository for Gemin.
///
/// Nothing returned by this class is written to Hive, SharedPreferences, or
/// the file system. Every [loadCatalog] call fetches `app.json` and all enabled
/// source files anew. Source failures are isolated and reported; a failed
/// bootstrap or a total source wipeout throws [CatalogLoadException].
final class RemoteCatalogRepository implements CatalogRepository {
  RemoteCatalogRepository({
    required this.bootstrapUrl,
    JsonFetcher? fetcher,
    DateTime Function()? clock,
  }) : _fetcher = fetcher ?? RemoteJsonClient(),
       _clock = clock ?? DateTime.now;

  final Uri bootstrapUrl;
  final JsonFetcher _fetcher;
  final DateTime Function() _clock;

  @override
  Future<Catalog> loadCatalog({
    void Function(String message)? onProgress,
  }) async {
    onProgress?.call('Fetching fresh app.json…');

    final Map<String, dynamic> rawApp;
    try {
      rawApp = await _fetcher.fetchJson(bootstrapUrl);
    } on RemoteFetchException catch (error) {
      throw CatalogLoadException('Could not load app.json. ${error.message}');
    } catch (_) {
      throw const CatalogLoadException(
        'Could not load app.json because of an unexpected network error.',
      );
    }

    final AppConfig config;
    try {
      config = AppConfigParser.parse(rawApp);
    } on ConfigValidationException catch (error) {
      throw CatalogLoadException(error.message);
    } catch (_) {
      throw const CatalogLoadException(
        'app.json is invalid and could not be read.',
      );
    }

    final enabledSources = config.enabledSources;
    final count = enabledSources.length;
    onProgress?.call(
      'Loading $count channel source${count == 1 ? '' : 's'}…',
    );

    final inheritedHeaders = StreamHeaders.appDefaults(
      config.playbackDefaultHeaders,
    );

    // Fetch enabled sources concurrently, isolating each failure.
    final outcomes = await Future.wait<SourceParseOutcome>(
      enabledSources.map((source) async {
        try {
          final raw = await _fetcher.fetchJson(Uri.parse(source.url));
          final parsed = SourceParser.parse(
            source: source,
            json: raw,
            inheritedHeaders: inheritedHeaders,
          );
          return SourceParseOutcome.loaded(source: source, catalog: parsed);
        } on RemoteFetchException catch (error) {
          return SourceParseOutcome.failed(source: source, error: error.message);
        } on SourceValidationException catch (error) {
          return SourceParseOutcome.failed(source: source, error: error.message);
        } catch (_) {
          return SourceParseOutcome.failed(
            source: source,
            error:
                'The source returned invalid or unexpected data and was skipped.',
          );
        }
      }),
    );

    final catalog = CatalogAssembler.assemble(
      config: config,
      outcomes: outcomes,
      fetchedAt: _clock(),
    );

    if (catalog.loadedSources.isEmpty) {
      throw CatalogLoadException(
        'None of the enabled channel sources could be loaded.',
        details: List<String>.unmodifiable(
          catalog.failedSources.map(
            (status) => '${status.source.name}: ${status.error}',
          ),
        ),
      );
    }
    return catalog;
  }

  @override
  void close() => _fetcher.close();
}
