import '../../core/errors/exceptions.dart';
import '../../core/network/stream_headers.dart';
import '../../core/network/url_validator.dart';
import '../models/channel.dart';
import '../models/channel_category.dart';
import '../models/source_catalog.dart';
import '../models/source_config.dart';
import '../models/stream_type.dart';

/// Validator/parser for one channel source file.
///
/// Root-shape errors reject the source with [SourceValidationException].
/// Item-level mistakes (bad channel, unsupported stream type, invalid optional
/// logo/header) skip only the affected item and produce a clear warning.
/// Warnings never contain stream URLs, header values, cookies, or tokens.
abstract final class SourceParser {
  static SourceCatalog parse({
    required SourceConfig source,
    required Map<String, dynamic> json,
    required Map<String, String> inheritedHeaders,
  }) {
    final rawSourceId = json['source_id'];
    if (rawSourceId is! String || rawSourceId.trim().isEmpty) {
      throw SourceValidationException(
        'Source "${source.id}": missing required "source_id".',
      );
    }
    if (rawSourceId.trim() != source.id) {
      throw SourceValidationException(
        'Source "${source.id}": declared source_id "${_short(rawSourceId)}" '
        'does not match its configured id.',
      );
    }

    final warnings = <String>[];
    final rawCategories = json['categories'];
    if (rawCategories is! List) {
      throw SourceValidationException(
        'Source "${source.id}": "categories" must be a list.',
      );
    }

    DateTime? updatedAt;
    final rawUpdatedAt = json['updated_at'];
    if (rawUpdatedAt != null) {
      if (rawUpdatedAt is! String) {
        warnings.add('Source "${source.id}": "updated_at" must be ISO-8601 text — ignored.');
      } else {
        updatedAt = DateTime.tryParse(rawUpdatedAt.trim())?.toUtc();
        if (updatedAt == null) {
          warnings.add('Source "${source.id}": "updated_at" is not a valid ISO-8601 date — ignored.');
        }
      }
    }

    final sourceHeaders = StreamHeaders.merge(
      inheritedHeaders,
      StreamHeaders.parse(
        json['headers'],
        scope: 'Source "${source.id}" → headers',
        warnings: warnings,
      ),
    );

    final categories = <ChannelCategory>[];
    final seenCategoryIds = <String>{};
    final seenChannelIds = <String>{};

    for (var i = 0; i < rawCategories.length; i++) {
      final rawCategory = rawCategories[i];
      if (rawCategory is! Map) {
        warnings.add('Category #${i + 1}: expected an object — skipped.');
        continue;
      }
      final categoryMap = Map<String, dynamic>.from(rawCategory);
      final categoryId = _requiredText(categoryMap, 'id');
      final categoryName = _requiredText(categoryMap, 'name');
      if (categoryId == null || categoryName == null) {
        warnings.add(
          'Category #${i + 1}: missing required text field "id" or "name" — skipped.',
        );
        continue;
      }
      final categoryLabel = 'Category "${_short(categoryId)}"';
      if (!seenCategoryIds.add(categoryId)) {
        warnings.add('$categoryLabel: duplicate category id — skipped.');
        continue;
      }

      final categoryEnabled = categoryMap['enabled'] ?? true;
      if (categoryEnabled is! bool) {
        warnings.add('$categoryLabel: "enabled" must be true or false — skipped.');
        continue;
      }

      final sortOrder = _readSortOrder(categoryMap, categoryLabel, warnings);
      final categoryHeaders = StreamHeaders.merge(
        sourceHeaders,
        StreamHeaders.parse(
          categoryMap['headers'],
          scope: '$categoryLabel → headers',
          warnings: warnings,
        ),
      );

      final rawChannelsValue = categoryMap['channels'];
      final List<dynamic> rawChannels;
      if (rawChannelsValue == null) {
        rawChannels = const <dynamic>[];
      } else if (rawChannelsValue is List) {
        rawChannels = rawChannelsValue;
      } else {
        warnings.add(
          '$categoryLabel: "channels" must be a list — treated as empty.',
        );
        rawChannels = const <dynamic>[];
      }

      final channels = <Channel>[];
      for (var j = 0; j < rawChannels.length; j++) {
        final rawChannel = rawChannels[j];
        if (rawChannel is! Map) {
          warnings.add('$categoryLabel → channel #${j + 1}: expected an object — skipped.');
          continue;
        }
        final channelMap = Map<String, dynamic>.from(rawChannel);
        final channelId = _requiredText(channelMap, 'id');
        final channelName = _requiredText(channelMap, 'name');
        if (channelId == null || channelName == null) {
          warnings.add(
            '$categoryLabel → channel #${j + 1}: missing required text field "id" or "name" — skipped.',
          );
          continue;
        }
        final channelLabel = '$categoryLabel → channel "${_short(channelId)}"';
        if (!seenChannelIds.add(channelId)) {
          warnings.add('$channelLabel: duplicate channel id — skipped.');
          continue;
        }

        final channelEnabled = channelMap['enabled'] ?? true;
        if (channelEnabled is! bool) {
          warnings.add('$channelLabel: "enabled" must be true or false — skipped.');
          continue;
        }

        final rawUrl = channelMap['stream_url'];
        if (rawUrl is! String || !UrlValidator.isAllowedRemoteUrl(rawUrl.trim())) {
          warnings.add(
            '$channelLabel: "stream_url" must be a valid HTTPS URL — skipped.',
          );
          continue;
        }

        final rawType = channelMap['stream_type'];
        if (rawType is! String) {
          warnings.add('$channelLabel: missing required "stream_type" — skipped.');
          continue;
        }
        final streamType = StreamType.tryParse(rawType);
        if (streamType == null) {
          warnings.add(
            '$channelLabel: unsupported stream_type "${_short(rawType, 28)}" — skipped.',
          );
          continue;
        }

        final rawDescription = channelMap['description'];
        var description = '';
        if (rawDescription != null) {
          if (rawDescription is String) {
            description = rawDescription.trim();
          } else {
            warnings.add('$channelLabel: "description" must be text — ignored.');
          }
        }

        String? logoUrl;
        final rawLogo = channelMap['logo'];
        if (rawLogo != null) {
          if (rawLogo is! String) {
            warnings.add('$channelLabel: "logo" must be a URL string — ignored.');
          } else if (rawLogo.trim().isNotEmpty) {
            if (UrlValidator.isAllowedRemoteUrl(rawLogo.trim())) {
              logoUrl = rawLogo.trim();
            } else {
              warnings.add(
                '$channelLabel: "logo" is not a valid HTTPS URL — fallback icon will be used.',
              );
            }
          }
        }

        final channelSortOrder = _readSortOrder(
          channelMap,
          channelLabel,
          warnings,
        );

        final rawFeatured = channelMap['featured'];
        var featured = false;
        if (rawFeatured != null) {
          if (rawFeatured is bool) {
            featured = rawFeatured;
          } else {
            warnings.add('$channelLabel: "featured" must be true or false — ignored.');
          }
        }

        final channelHeaders = StreamHeaders.parse(
          channelMap['headers'],
          scope: '$channelLabel → headers',
          warnings: warnings,
        );

        channels.add(
          Channel(
            id: channelId,
            name: channelName,
            description: description,
            logoUrl: logoUrl,
            streamUrl: rawUrl.trim(),
            streamType: streamType,
            enabled: channelEnabled,
            sortOrder: channelSortOrder,
            featured: featured,
            sourceId: source.id,
            sourceName: source.name,
            categoryId: categoryId,
            categoryName: categoryName,
            streamHeaders: StreamHeaders.merge(categoryHeaders, channelHeaders),
          ),
        );
      }

      channels.sort(Channel.compare);
      categories.add(
        ChannelCategory(
          id: categoryId,
          name: categoryName,
          enabled: categoryEnabled,
          sortOrder: sortOrder,
          sourceId: source.id,
          sourceName: source.name,
          channels: List<Channel>.unmodifiable(channels),
        ),
      );
    }

    categories.sort(ChannelCategory.compare);
    return SourceCatalog(
      sourceId: source.id,
      updatedAt: updatedAt,
      categories: List<ChannelCategory>.unmodifiable(categories),
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  static int _readSortOrder(
    Map<String, dynamic> map,
    String scope,
    List<String> warnings,
  ) {
    final value = map['sort_order'];
    if (value == null) return 0;
    if (value is int) return value;
    warnings.add('$scope: "sort_order" must be an integer — using 0.');
    return 0;
  }

  static String? _requiredText(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _short(String value, [int max = 32]) {
    final cleaned = value.replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ').trim();
    if (cleaned.length <= max) return cleaned;
    return '${cleaned.substring(0, max)}…';
  }
}
