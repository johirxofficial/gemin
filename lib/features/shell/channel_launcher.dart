import 'package:flutter/widgets.dart';

import '../../data/models/channel.dart';
import '../../shared/navigation/tv_focus.dart';
import '../player/player_screen.dart';

/// Opens the fullscreen player for [channels] at [index].
///
/// When [isTv] is true and the player is closed, focus returns to the card
/// identified by [restoreFocusKey] (the key that opened the player).
Future<void> openChannelFrom(
  BuildContext context, {
  required List<Channel> channels,
  required int index,
  required bool isTv,
  String? restoreFocusKey,
}) async {
  if (channels.isEmpty || index < 0 || index >= channels.length) return;
  final memory = TvFocusMemoryScope.read(context);
  await openGeminPlayer(
    context,
    channels: channels,
    initialIndex: index,
    isTv: isTv,
  );
  if (!isTv || restoreFocusKey == null || memory == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    memory.requestFocus(restoreFocusKey);
  });
}

/// Convenience when the caller has a [Channel] from [channels].
Future<void> openChannelObject(
  BuildContext context, {
  required List<Channel> channels,
  required Channel channel,
  required bool isTv,
  String? restoreFocusKey,
}) {
  final index = channels.indexWhere((item) => item.id == channel.id);
  return openChannelFrom(
    context,
    channels: channels,
    index: index,
    isTv: isTv,
    restoreFocusKey: restoreFocusKey,
  );
}
