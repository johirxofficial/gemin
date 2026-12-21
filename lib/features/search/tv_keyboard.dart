import 'package:material_ui/material_ui.dart';

import '../../core/theme/gemin_theme.dart';
import '../../shared/navigation/tv_focus.dart';

/// On-screen D-pad keyboard used by TV Search. Every key is a [TvFocusable]
/// with a stable focus-memory key, so typing never loses remote focus while
/// search results update live underneath.
class TvKeyboard extends StatelessWidget {
  const TvKeyboard({
    super.key,
    required this.onKey,
    this.memoryPrefix = 'search:key',
  });

  /// Receives a lowercase character, `'space'`, `'backspace'`, or `'clear'`.
  final ValueChanged<String> onKey;
  final String memoryPrefix;

  static const List<List<String>> _rows = <List<String>>[
    <String>['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    <String>['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
    <String>['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'],
    <String>['Z', 'X', 'C', 'V', 'B', 'N', 'M'],
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 6.0;
        final keyWidth = ((constraints.maxWidth - gap * 9) / 10)
            .clamp(38.0, 56.0)
            .toDouble();
        const keyHeight = 44.0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final row in _rows)
              Padding(
                padding: const EdgeInsets.only(bottom: gap),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    for (var i = 0; i < row.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: gap),
                      _TvKey(
                        token: row[i].toLowerCase(),
                        label: row[i],
                        width: keyWidth,
                        height: keyHeight,
                        memoryKey: '$memoryPrefix:${row[i].toLowerCase()}',
                        onPressed: () => onKey(row[i].toLowerCase()),
                      ),
                    ],
                  ],
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                _TvKey(
                  token: 'clear',
                  label: 'Clear',
                  icon: Icons.close_rounded,
                  width: keyWidth * 2 + gap,
                  height: keyHeight,
                  memoryKey: '$memoryPrefix:clear',
                  onPressed: () => onKey('clear'),
                ),
                const SizedBox(width: gap),
                _TvKey(
                  token: 'space',
                  label: 'Space',
                  icon: Icons.space_bar_rounded,
                  width: keyWidth * 4 + gap * 3,
                  height: keyHeight,
                  memoryKey: '$memoryPrefix:space',
                  onPressed: () => onKey('space'),
                ),
                const SizedBox(width: gap),
                _TvKey(
                  token: 'backspace',
                  label: 'Backspace',
                  icon: Icons.backspace_outlined,
                  width: keyWidth * 2 + gap,
                  height: keyHeight,
                  memoryKey: '$memoryPrefix:backspace',
                  onPressed: () => onKey('backspace'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _TvKey extends StatelessWidget {
  const _TvKey({
    required this.token,
    required this.label,
    required this.width,
    required this.height,
    required this.memoryKey,
    required this.onPressed,
    this.icon,
  });

  final String token;
  final String label;
  final double width;
  final double height;
  final String memoryKey;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: 'Keyboard $label',
      child: TvFocusable(
        memoryKey: memoryKey,
        onActivate: onPressed,
        builder: (context, focused) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: focused ? accent : GeminColors.surfaceHigh,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: focused
                    ? GeminColors.cream
                    : GeminColors.outline.withValues(alpha: 0.75),
                width: focused ? 2.2 : 1,
              ),
              boxShadow: focused
                  ? <BoxShadow>[
                      BoxShadow(
                        color: accent.withValues(alpha: 0.45),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            alignment: Alignment.center,
            child: icon != null
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        icon,
                        size: 15,
                        color: focused ? GeminColors.ink : GeminColors.cream,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(
                            color: focused
                                ? GeminColors.ink
                                : GeminColors.cream,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  )
                : Text(
                    label,
                    style: text.titleMedium?.copyWith(
                      fontFamily: 'Sora',
                      color: focused ? GeminColors.ink : GeminColors.cream,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
          );
        },
      ),
    );
  }
}
