import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/gemin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/channel.dart';
import '../../shared/branding/gemin_brand.dart';
import '../../shared/navigation/tv_focus.dart';
import '../../shared/widgets/gemin_widgets.dart';
import '../../state/activity_controller.dart';
import '../../state/preferences_controller.dart';
import 'playback_engine.dart';
import 'player_controller.dart';

/// Opens Gemin's integrated fullscreen player.
///
/// The caller's route remains alive underneath, so on return the caller can
/// restore TV focus to the card that launched playback.
Future<void> openGeminPlayer(
  BuildContext context, {
  required List<Channel> channels,
  required int initialIndex,
  required bool isTv,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => PlayerScreen(
        channels: channels,
        initialIndex: initialIndex,
        isTv: isTv,
      ),
    ),
  );
}

/// Fullscreen player used on both Android phones and Android TV.
///
/// TV remote model:
/// - controls hidden: Left/Right zap channels, Select/Enter shows controls;
/// - controls visible: D-pad moves between overlay buttons, Select activates;
/// - Back exits the player.
///
/// Phones: tap toggles controls; explicit touch controls are always reachable.
/// Seek controls appear only for finite MP4 streams.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.channels,
    required this.initialIndex,
    required this.isTv,
  });

  final List<Channel> channels;
  final int initialIndex;
  final bool isTv;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  static const Duration _autoHideDelay = Duration(seconds: 4);

  late final PlayerController _controller;
  final FocusNode _rootFocusNode = FocusNode(debugLabel: 'player:root');

  PlayerStatus? _lastStatus;
  bool _controlsVisible = true;
  bool _seeking = false;
  double _seekValueMs = 0;
  Timer? _hideTimer;
  static const bool _allowPop = true;

  bool get _isTv => widget.isTv;

  @override
  void initState() {
    super.initState();
    _controller = PlayerController(
      engine: context.read<PlaybackEngine>(),
      channels: widget.channels,
      initialIndex: widget.initialIndex,
      onChannelStarted: (channel) {
        unawaited(context.read<ActivityController>().recordWatch(channel));
      },
    );
    _controller.addListener(_onPlayerChanged);
    _setWakelock(true);
    unawaited(_controller.start());
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.removeListener(_onPlayerChanged);
    _controller.dispose();
    _rootFocusNode.dispose();
    _setWakelock(false);
    super.dispose();
  }

  Future<void> _setWakelock(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Wakelock is a best-effort enhancement (and unavailable in tests).
    }
  }

  TvFocusMemory? get _memory => TvFocusMemoryScope.read(context);

  void _onPlayerChanged() {
    if (!mounted) return;
    final status = _controller.status;
    final statusChanged = status != _lastStatus;
    _lastStatus = status;
    if (status == PlayerStatus.ready && _controller.isPlaying) {
      if (statusChanged || _hideTimer == null) _armHideTimer();
    } else {
      _cancelHideTimer();
    }
    if (statusChanged && _isTv && _controlsVisible) {
      if (status == PlayerStatus.ready || status == PlayerStatus.error) {
        _schedulePrimaryFocus();
      }
    }
    setState(() {});
  }

  void _schedulePrimaryFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isTv || !_controlsVisible) return;
      final key = _controller.hasError ? 'player:retry' : 'player:play';
      _memory?.requestFocus(key);
    });
  }

  void _armHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_autoHideDelay, () {
      if (!mounted || !_controlsVisible || _seeking) return;
      if (_controller.status == PlayerStatus.ready && _controller.isPlaying) {
        _hideControls();
      }
    });
  }

  void _cancelHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = null;
  }

  void _showControls({bool focusPrimary = true}) {
    if (!mounted) return;
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    if (_isTv && focusPrimary) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_controller.hasError) {
          _memory?.requestFocus('player:retry');
        } else if (_controller.status == PlayerStatus.ready) {
          _memory?.requestFocus('player:play');
        } else {
          _rootFocusNode.requestFocus();
        }
      });
    }
    if (_controller.status == PlayerStatus.ready && _controller.isPlaying) {
      _armHideTimer();
    }
  }

  void _hideControls() {
    _cancelHideTimer();
    if (!_controlsVisible) return;
    setState(() => _controlsVisible = false);
    if (_isTv) {
      _rootFocusNode.requestFocus();
    }
  }

  void _toggleControls() {
    if (_controlsVisible) {
      _hideControls();
    } else {
      _showControls();
    }
  }

  KeyEventResult _onRootKey(FocusNode node, KeyEvent event) {
    if (!_isTv || event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.mediaPlayPause &&
        _controller.status == PlayerStatus.ready) {
      unawaited(_controller.togglePlayPause());
      if (_controlsVisible) _armHideTimer();
      return KeyEventResult.handled;
    }

    if (_controlsVisible) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.arrowLeft) {
      unawaited(_controller.previousChannel());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      unawaited(_controller.nextChannel());
      return KeyEventResult.handled;
    }
    if (TvFocusable.activationKeys.contains(key)) {
      _showControls();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _afterControlAction(Future<void> Function() action) async {
    if (_controlsVisible) _armHideTimer();
    await action();
  }

  void _onSeekStart(double value) {
    _cancelHideTimer();
    setState(() {
      _seeking = true;
      _seekValueMs = value;
    });
  }

  void _onSeekChanged(double value) {
    setState(() => _seekValueMs = value);
  }

  Future<void> _onSeekEnd(double value) async {
    setState(() {
      _seeking = false;
      _seekValueMs = value;
    });
    await _controller.seekTo(Duration(milliseconds: value.round()));
    if (_controller.status == PlayerStatus.ready && _controller.isPlaying) {
      _armHideTimer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final channel = _controller.currentChannel;
    return PopScope(
      canPop: _allowPop,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          focusNode: _rootFocusNode,
          autofocus: true,
          // The root only catches remote keys while controls are hidden; it
          // must not become a directional-focus target between overlay
          // buttons when the D-pad moves across them.
          skipTraversal: true,
          onKeyEvent: _onRootKey,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _isTv ? null : _toggleControls,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const ColoredBox(color: Colors.black),
                _buildVideoSurface(),
                if (_controller.isLoading && !_controller.hasError)
                  _buildLoadingState(channel),
                if (_controller.hasError) _buildErrorState(channel),
                if (_controller.status == PlayerStatus.ready &&
                    _controller.isBuffering &&
                    !_controller.hasError)
                  const Center(
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ),
                if (_controlsVisible) ...<Widget>[
                  _buildTopOverlay(context, channel),
                  _buildBottomOverlay(context, channel),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoSurface() {
    final view = _controller.videoView;
    if (view == null) return const SizedBox.shrink();
    final aspect = _controller.aspectRatio.clamp(0.5, 3.5).toDouble();
    return Center(
      child: AspectRatio(aspectRatio: aspect, child: view),
    );
  }

  Widget _buildLoadingState(Channel channel) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 380),
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: EdgeInsets.all(_isTv ? 28 : 22),
        decoration: BoxDecoration(
          color: GeminColors.ink.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: GeminColors.outline.withValues(alpha: 0.7)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const GeminMark(size: 52),
            SizedBox(height: _isTv ? 18 : 14),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.6),
            ),
            SizedBox(height: _isTv ? 16 : 12),
            Text(
              'Tuning in to ${channel.name}',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontFamily: 'Sora',
                fontWeight: FontWeight.w700,
                fontSize: _isTv ? 19 : 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Opening ${channel.streamType.label} stream · '
              '${channel.categoryName}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: GeminColors.muted,
                fontSize: _isTv ? 13.5 : 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(Channel channel) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: _isTv ? 120 : 150),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: EdgeInsets.all(_isTv ? 28 : 22),
          decoration: BoxDecoration(
            color: GeminColors.surface.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: GeminColors.danger.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: GeminColors.danger.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.signal_wifi_connected_no_internet_4_rounded,
                  color: GeminColors.danger,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Couldn\'t play ${channel.name}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontFamily: 'Sora',
                  fontWeight: FontWeight.w700,
                  fontSize: _isTv ? 24 : 20,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _controller.error ??
                    'The stream did not start. Check the channel and try again.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: _isTv ? 15 : 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              GeminButton(
                label: 'Retry stream',
                icon: Icons.refresh_rounded,
                isTv: _isTv,
                memoryKey: 'player:retry',
                onPressed: () => _afterControlAction(_controller.retry),
              ),
              if (_controller.hasMultipleChannels) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _isTv
                      ? 'Hide controls and press Left or Right to zap channels.'
                      : 'Use Previous or Next below to try another channel.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: GeminColors.muted,
                    fontSize: _isTv ? 13 : 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopOverlay(BuildContext context, Channel channel) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final accent = Theme.of(context).colorScheme.primary;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: false,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            _isTv ? 36 : 14,
            topPadding + (_isTv ? 24 : 10),
            _isTv ? 36 : 14,
            _isTv ? 44 : 30,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.black.withValues(alpha: 0.86),
                Colors.black.withValues(alpha: 0.0),
              ],
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _PlayerCloseButton(
                isTv: _isTv,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              SizedBox(width: _isTv ? 18 : 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontFamily: 'Sora',
                        fontWeight: FontWeight.w700,
                        fontSize: _isTv ? 26 : 18,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${channel.categoryName} · ${channel.sourceName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: GeminColors.muted,
                        fontSize: _isTv ? 14 : 12,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 10),
              Padding(
                padding: EdgeInsets.only(top: _isTv ? 4 : 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    GeminPill(
                      label: _controller.canSeek ? 'VOD' : 'LIVE',
                      color: _controller.canSeek ? GeminColors.muted : accent,
                      filled: true,
                    ),
                    const SizedBox(width: 8),
                    GeminPill(
                      label: channel.streamType.label,
                      color: GeminColors.aqua,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomOverlay(BuildContext context, Channel channel) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          _isTv ? 36 : 16,
          _isTv ? 54 : 34,
          _isTv ? 36 : 16,
          bottomPadding + (_isTv ? 26 : 18),
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: <Color>[
              Colors.black.withValues(alpha: 0.90),
              Colors.black.withValues(alpha: 0.0),
            ],
          ),
        ),
        child: _isTv
            ? _buildTvControls(context, channel)
            : _buildPhoneControls(context, channel),
      ),
    );
  }

  Widget _buildTvControls(BuildContext context, Channel channel) {
    final ready = _controller.status == PlayerStatus.ready;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_controller.canSeek) ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Row(
              children: <Widget>[
                Text(
                  formatPlaybackDuration(_controller.position),
                  style: const TextStyle(
                    color: GeminColors.cream,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: _progressValue(),
                      minHeight: 6,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  formatPlaybackDuration(_controller.duration),
                  style: const TextStyle(
                    color: GeminColors.cream,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _TvOverlayButton(
              memoryKey: 'player:prev',
              icon: Icons.skip_previous_rounded,
              tooltip: 'Previous channel',
              enabled: _controller.hasMultipleChannels,
              onPressed: () =>
                  _afterControlAction(_controller.previousChannel),
            ),
            if (_controller.canSeek)
              _TvOverlayButton(
                memoryKey: 'player:rewind',
                icon: Icons.replay_10_rounded,
                tooltip: 'Back 10 seconds',
                onPressed: () => _afterControlAction(
                  () => _controller.seekBy(const Duration(seconds: -10)),
                ),
              ),
            const SizedBox(width: 8),
            _TvOverlayButton(
              memoryKey: 'player:play',
              icon: _controller.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              tooltip: _controller.isPlaying ? 'Pause' : 'Play',
              primary: true,
              large: true,
              enabled: ready,
              onPressed: () => _afterControlAction(_controller.togglePlayPause),
            ),
            const SizedBox(width: 8),
            if (_controller.canSeek)
              _TvOverlayButton(
                memoryKey: 'player:forward',
                icon: Icons.forward_10_rounded,
                tooltip: 'Forward 10 seconds',
                onPressed: () => _afterControlAction(
                  () => _controller.seekBy(const Duration(seconds: 10)),
                ),
              ),
            _TvOverlayButton(
              memoryKey: 'player:next',
              icon: Icons.skip_next_rounded,
              tooltip: 'Next channel',
              enabled: _controller.hasMultipleChannels,
              onPressed: () => _afterControlAction(_controller.nextChannel),
            ),
            const SizedBox(width: 18),
            _TvOverlayButton(
              memoryKey: 'player:favorite',
              icon: _isFavorite(channel)
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              tooltip: _isFavorite(channel)
                  ? 'Remove from favorites'
                  : 'Add to favorites',
              highlight: _isFavorite(channel),
              onPressed: () {
                context.read<PreferencesController>().toggleFavorite(channel.id);
                _armHideTimer();
                setState(() {});
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _controlsVisible && _controller.status == PlayerStatus.ready
              ? 'Select an action  ·  When controls hide, Left / Right change channel  ·  Back exits'
              : 'Loading controls…',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: GeminColors.muted.withValues(alpha: 0.9),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildPhoneControls(BuildContext context, Channel channel) {
    final ready = _controller.status == PlayerStatus.ready;
    final favorite = _isFavorite(channel);
    final accent = Theme.of(context).colorScheme.primary;
    final positionMs = _controller.position.inMilliseconds;
    final durationMs = _controller.duration.inMilliseconds;
    final sliderMax = durationMs > 0 ? durationMs.toDouble() : 1.0;
    final sliderValue = (_seeking ? _seekValueMs : positionMs.toDouble())
        .clamp(0.0, sliderMax)
        .toDouble();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_controller.canSeek) ...<Widget>[
          Row(
            children: <Widget>[
              Text(
                formatPlaybackDuration(Duration(milliseconds: sliderValue.round())),
                style: const TextStyle(
                  color: GeminColors.cream,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                    activeTrackColor: accent,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                    thumbColor: accent,
                    overlayColor: accent.withValues(alpha: 0.2),
                  ),
                  child: Slider(
                    key: const ValueKey<String>('player-seek-slider'),
                    value: sliderValue,
                    max: sliderMax,
                    onChangeStart: _onSeekStart,
                    onChanged: _onSeekChanged,
                    onChangeEnd: _onSeekEnd,
                  ),
                ),
              ),
              Text(
                formatPlaybackDuration(_controller.duration),
                style: const TextStyle(
                  color: GeminColors.cream,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: GeminColors.aqua,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  _controller.canSeek
                      ? 'Finite MP4'
                      : 'Live ${channel.streamType.label} stream',
                  style: const TextStyle(
                    color: GeminColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _PhoneOverlayButton(
              icon: Icons.skip_previous_rounded,
              tooltip: 'Previous channel',
              enabled: _controller.hasMultipleChannels,
              onPressed: () => _afterControlAction(_controller.previousChannel),
            ),
            const SizedBox(width: 18),
            _PhoneOverlayButton(
              icon: _controller.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              tooltip: _controller.isPlaying ? 'Pause' : 'Play',
              primary: true,
              large: true,
              enabled: ready,
              onPressed: () => _afterControlAction(_controller.togglePlayPause),
            ),
            const SizedBox(width: 18),
            _PhoneOverlayButton(
              icon: Icons.skip_next_rounded,
              tooltip: 'Next channel',
              enabled: _controller.hasMultipleChannels,
              onPressed: () => _afterControlAction(_controller.nextChannel),
            ),
            const SizedBox(width: 18),
            _PhoneOverlayButton(
              icon: favorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              tooltip: favorite ? 'Remove from favorites' : 'Add to favorites',
              highlight: favorite,
              onPressed: () {
                context.read<PreferencesController>().toggleFavorite(channel.id);
                _armHideTimer();
                setState(() {});
              },
            ),
          ],
        ),
      ],
    );
  }

  bool _isFavorite(Channel channel) =>
      context.read<PreferencesController>().isFavorite(channel.id);

  double _progressValue() {
    final max = _controller.duration.inMilliseconds;
    if (max <= 0) return 0;
    return (_controller.position.inMilliseconds / max).clamp(0.0, 1.0).toDouble();
  }
}

class _PlayerCloseButton extends StatelessWidget {
  const _PlayerCloseButton({required this.isTv, required this.onPressed});

  final bool isTv;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (isTv) {
      return _TvOverlayButton(
        memoryKey: 'player:close',
        icon: Icons.close_rounded,
        tooltip: 'Close player',
        onPressed: onPressed,
      );
    }
    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: 'Close player',
        icon: const Icon(Icons.close_rounded, color: GeminColors.cream),
      ),
    );
  }
}

class _TvOverlayButton extends StatelessWidget {
  const _TvOverlayButton({
    required this.memoryKey,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.enabled = true,
    this.primary = false,
    this.large = false,
    this.highlight = false,
  });

  final String memoryKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool enabled;
  final bool primary;
  final bool large;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final size = large ? 70.0 : 54.0;
    return Semantics(
      button: true,
      label: tooltip,
      child: TvFocusable(
        memoryKey: memoryKey,
        enabled: enabled,
        onActivate: onPressed,
        builder: (context, focused) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            width: size,
            height: size,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: primary
                  ? (enabled
                        ? accent
                        : GeminColors.surfaceHighest.withValues(alpha: 0.6))
                  : GeminColors.ink.withValues(alpha: 0.72),
              shape: BoxShape.circle,
              border: Border.all(
                color: focused
                    ? GeminColors.cream
                    : (highlight
                          ? accent
                          : Colors.white.withValues(alpha: 0.22)),
                width: focused ? 3 : 1.4,
              ),
              boxShadow: focused
                  ? <BoxShadow>[
                      BoxShadow(
                        color: accent.withValues(alpha: 0.55),
                        blurRadius: 22,
                        spreadRadius: 2,
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Icon(
              icon,
              size: large ? 38 : 27,
              color: primary && enabled
                  ? GeminColors.ink
                  : (enabled
                        ? (highlight ? accent : GeminColors.cream)
                        : GeminColors.muted.withValues(alpha: 0.45)),
            ),
          );
        },
      ),
    );
  }
}

class _PhoneOverlayButton extends StatelessWidget {
  const _PhoneOverlayButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.enabled = true,
    this.primary = false,
    this.large = false,
    this.highlight = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool enabled;
  final bool primary;
  final bool large;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final size = large ? 64.0 : 48.0;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: primary
            ? (enabled ? accent : GeminColors.surfaceHighest)
            : Colors.black.withValues(alpha: 0.48),
        shape: CircleBorder(
          side: BorderSide(
            color: highlight ? accent : Colors.white.withValues(alpha: 0.18),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: large ? 34 : 23,
              color: primary && enabled
                  ? GeminColors.ink
                  : (enabled
                        ? (highlight ? accent : GeminColors.cream)
                        : GeminColors.muted.withValues(alpha: 0.45)),
            ),
          ),
        ),
      ),
    );
  }
}
