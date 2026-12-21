import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/gemin_theme.dart';
import '../../data/models/channel.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/catalog_controller.dart';
import '../../state/preferences_controller.dart';
import '../shell/channel_launcher.dart';
import 'tv_keyboard.dart';

/// Instant local search over channel name and description.
///
/// Phones use a normal text field. Android TV shows a D-pad on-screen keyboard
/// and updates results as keys are pressed; no network request is made for
/// search.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.isTv});

  final bool isTv;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _textController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _setQuery(String value) {
    setState(() => _query = value);
    if (_textController.text != value) {
      _textController.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  void _onTvKey(String token) {
    final current = _query;
    switch (token) {
      case 'clear':
        _setQuery('');
      case 'space':
        _setQuery('$current ');
      case 'backspace':
        if (current.isEmpty) return;
        final runes = current.runes.toList()..removeLast();
        _setQuery(String.fromCharCodes(runes));
      default:
        _setQuery('$current$token');
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>().catalog;
    if (catalog == null) return const SizedBox.shrink();
    final prefs = context.watch<PreferencesController>();
    final query = _query.trim();
    final results = query.isEmpty
        ? const <Channel>[]
        : catalog.searchChannels(query);
    final isTv = widget.isTv;
    final side = horizontalPaddingFor(isTv);

    return Column(
      children: <Widget>[
        GeminPageHeader(
          eyebrow: 'FIND A CHANNEL',
          title: 'Search',
          subtitle: isTv
              ? 'Use the remote keyboard below. Matches update instantly across names and descriptions.'
              : 'Search channel names and descriptions. Results update as you type.',
          isTv: isTv,
          trailing: GeminRefreshButton(
            isTv: isTv,
            memoryKey: 'search:refresh',
          ),
        ),
        if (isTv)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: GeminPanel(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: GeminColors.ink.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: _query.trim().isEmpty
                            ? GeminColors.outline.withValues(alpha: 0.8)
                            : Theme.of(context).colorScheme.primary.withValues(
                                alpha: 0.65,
                              ),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.search_rounded,
                          size: 21,
                          color: _query.trim().isEmpty
                              ? GeminColors.muted
                              : Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _query.isEmpty
                                ? 'Type a channel name with your remote…'
                                : _query,
                            key: const ValueKey<String>('tv-search-query'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: _query.isEmpty
                                      ? GeminColors.muted
                                      : GeminColors.cream,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        if (_query.isNotEmpty)
                          Text(
                            '${_query.length} char${_query.length == 1 ? '' : 's'}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: GeminColors.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TvKeyboard(onKey: _onTvKey),
                ],
              ),
            ),
          )
        else
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: TextField(
              key: const ValueKey<String>('phone-search-field'),
              controller: _textController,
              onChanged: _setQuery,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              style: const TextStyle(
                color: GeminColors.cream,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'Search channels by name or description',
                hintStyle: const TextStyle(
                  color: GeminColors.muted,
                  fontWeight: FontWeight.w500,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: GeminColors.muted,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () => _setQuery(''),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: GeminColors.muted,
                        ),
                      ),
                filled: true,
                fillColor: GeminColors.surfaceHigh,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: GeminColors.outline.withValues(alpha: 0.8),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: GeminColors.outline.withValues(alpha: 0.8),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: Theme.of(context).colorScheme.primary,
                    width: 1.8,
                  ),
                ),
              ),
            ),
          ),
        SizedBox(height: isTv ? 10 : 12),
        Expanded(
          child: query.isEmpty
              ? EmptyState(
                  icon: Icons.manage_search_rounded,
                  title: 'Find something to watch',
                  message: isTv
                      ? 'Pick letters with the D-pad and press OK to type. '
                            'Search looks at channel names and descriptions.'
                      : 'Start typing to filter every channel by name and description. '
                            'Try a category, language, or topic.',
                  isTv: isTv,
                )
              : results.isEmpty
              ? EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No channels match “$query”',
                  message:
                      'Try a shorter word, check the spelling, or search for a category or description instead.',
                  isTv: isTv,
                  actionLabel: 'Clear search',
                  onAction: () => _setQuery(''),
                  actionMemoryKey: 'search:empty-clear',
                )
              : Column(
                  children: <Widget>[
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        side,
                        isTv ? 4 : 2,
                        side,
                        isTv ? 8 : 6,
                      ),
                      child: Row(
                        children: <Widget>[
                          Text(
                            '${results.length} channel${results.length == 1 ? '' : 's'} found',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: GeminColors.cream,
                                  fontWeight: FontWeight.w700,
                                  fontSize: isTv ? 14 : 12.5,
                                ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Matching “$query” in names and descriptions',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: GeminColors.muted,
                                    fontSize: isTv ? 13 : 12,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ChannelGrid(
                        channels: results,
                        isTv: isTv,
                        memoryPrefix: 'search:result',
                        isFavorite: prefs.isFavorite,
                        showStreamBadges: prefs.showStreamBadges,
                        onFavoriteToggle: isTv
                            ? null
                            : (channel) => prefs.toggleFavorite(channel.id),
                        onPlay: (channel) => openChannelObject(
                          context,
                          channels: results,
                          channel: channel,
                          isTv: isTv,
                          restoreFocusKey: 'search:result:${channel.id}',
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
