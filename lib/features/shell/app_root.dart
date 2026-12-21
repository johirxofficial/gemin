import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/device/device_mode_detector.dart';
import '../../core/theme/gemin_theme.dart';
import '../../state/catalog_controller.dart';
import '../startup/startup_screen.dart';
import 'phone_shell.dart';
import 'tv_shell.dart';

/// Chooses the TV or phone experience after resolving the Android device mode,
/// then switches between branded startup, fatal error, and the loaded shell.
///
/// A catalog with some failed sources still opens the shell; the shell shows
/// a warning banner listing the failed sources with retry. A catalog
/// disappears only when a launch fails before any fresh catalog exists.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  bool? _isTv;
  bool _detectStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_detectStarted) return;
    _detectStarted = true;
    _detectDevice();
  }

  Future<void> _detectDevice() async {
    final detector = context.read<DeviceModeDetector>();
    var television = false;
    try {
      television = await detector.isTelevision();
    } catch (_) {
      television = false;
    }
    if (!mounted) return;
    setState(() => _isTv = television);
  }

  @override
  Widget build(BuildContext context) {
    final catalogController = context.watch<CatalogController>();
    final catalog = catalogController.catalog;
    final isTv = _isTv ?? false;

    if (catalog == null) {
      if (_isTv != null && catalogController.status == CatalogStatus.error) {
        return StartupErrorScreen(
          isTv: isTv,
          message:
              catalogController.error ??
              'Gemin could not load its configuration. Please try again.',
          details: catalogController.errorDetails,
          onRetry: () => catalogController.load(),
        );
      }
      return StartupScreen(isTv: isTv);
    }

    if (_isTv == null) {
      // Device mode resolves in milliseconds; avoid flashing the wrong shell.
      return const Scaffold(
        backgroundColor: GeminColors.ink,
        body: Center(
          child: SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(strokeWidth: 2.6),
          ),
        ),
      );
    }

    return isTv ? const TvShell() : const PhoneShell();
  }
}
