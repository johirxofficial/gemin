import 'package:flutter/services.dart';

/// Resolves whether the app is running on a television device.
///
/// The default implementation asks the Android host Activity, which checks
/// `UiModeManager.currentModeType == UI_MODE_TYPE_TELEVISION` as well as the
/// Leanback and television hardware features. Widget tests inject a fixed
/// subclass instead of depending on hardware or screen size.
class DeviceModeDetector {
  const DeviceModeDetector();

  static const MethodChannel _channel = MethodChannel(
    'dev.johirxofficial.gemin/device',
  );

  Future<bool> isTelevision() async {
    try {
      final result = await _channel.invokeMethod<bool>('isTelevision');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

/// Deterministic detector for tests and previews.
final class FixedDeviceModeDetector extends DeviceModeDetector {
  const FixedDeviceModeDetector({required this.television});

  final bool television;

  @override
  Future<bool> isTelevision() async => television;
}
