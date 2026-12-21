import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Remembers TV focus nodes by stable screen/item key so D-pad focus can be
/// restored after pushing and popping routes such as the fullscreen player.
final class TvFocusMemory {
  final Map<String, FocusNode> _nodes = <String, FocusNode>{};
  String? _lastFocusedKey;

  String? get lastFocusedKey => _lastFocusedKey;

  FocusNode nodeFor(String key) {
    return _nodes.putIfAbsent(
      key,
      () => FocusNode(debugLabel: 'gemin:$key', skipTraversal: false),
    );
  }

  void remember(String key) {
    _lastFocusedKey = key;
  }

  /// Requests focus for a previously registered key if its widget is attached.
  bool requestFocus(String key) {
    final node = _nodes[key];
    if (node == null || node.context == null) return false;
    node.requestFocus();
    return true;
  }

  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    _nodes.clear();
  }
}

/// Makes the app-wide [TvFocusMemory] available to every route.
class TvFocusMemoryScope extends InheritedWidget {
  const TvFocusMemoryScope({
    super.key,
    required this.memory,
    required super.child,
  });

  final TvFocusMemory memory;

  static TvFocusMemory? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<TvFocusMemoryScope>()
        ?.memory;
  }

  /// Non-subscribing lookup for event handlers and callbacks.
  static TvFocusMemory? read(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<TvFocusMemoryScope>()
        ?.memory;
  }

  @override
  bool updateShouldNotify(TvFocusMemoryScope oldWidget) =>
      !identical(memory, oldWidget.memory);
}

/// D-pad/touch activation wrapper with a focus-driven builder.
///
/// Handles Select/Enter/Space/GameButtonA as activation, exposes focus changes
/// to [onFocusChange], records the focused [memoryKey], and provides tap
/// activation for phones. Focus traversal between items is left to Flutter's
/// directional focus algorithm.
class TvFocusable extends StatefulWidget {
  const TvFocusable({
    super.key,
    required this.builder,
    this.onActivate,
    this.memoryKey,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.canRequestFocus = true,
    this.onFocusChange,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget Function(BuildContext context, bool focused) builder;
  final VoidCallback? onActivate;
  final String? memoryKey;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final bool canRequestFocus;
  final ValueChanged<bool>? onFocusChange;
  final HitTestBehavior behavior;

  static final Set<LogicalKeyboardKey> activationKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.gameButtonA,
    LogicalKeyboardKey.space,
  };

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  final FocusNode _fallbackNode = FocusNode(debugLabel: 'gemin:fallback');
  TvFocusMemory? _memory;
  FocusNode? _resolvedNode;
  bool _focused = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _memory = TvFocusMemoryScope.maybeOf(context);
    _resolvedNode =
        widget.focusNode ??
        (widget.memoryKey != null
            ? _memory?.nodeFor(widget.memoryKey!)
            : _fallbackNode);
  }

  @override
  void didUpdateWidget(covariant TvFocusable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memoryKey != widget.memoryKey ||
        oldWidget.focusNode != widget.focusNode) {
      _resolvedNode =
          widget.focusNode ??
          (widget.memoryKey != null
              ? _memory?.nodeFor(widget.memoryKey!)
              : _fallbackNode);
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enabled || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    if (TvFocusable.activationKeys.contains(event.logicalKey)) {
      widget.onActivate?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onFocusChange(bool focused) {
    if (mounted) {
      setState(() => _focused = focused);
    } else {
      _focused = focused;
    }
    if (focused && widget.memoryKey != null) {
      _memory?.remember(widget.memoryKey!);
    }
    widget.onFocusChange?.call(focused);
  }

  @override
  void dispose() {
    _fallbackNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.canRequestFocus;
    return Focus(
      focusNode: _resolvedNode,
      autofocus: widget.autofocus && active,
      canRequestFocus: active,
      onKeyEvent: _onKeyEvent,
      onFocusChange: _onFocusChange,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.enabled ? widget.onActivate : null,
        child: widget.builder(context, _focused),
      ),
    );
  }
}
