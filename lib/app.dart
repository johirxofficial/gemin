import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/config/bootstrap_config.dart';
import 'core/device/device_mode_detector.dart';
import 'core/theme/gemin_theme.dart';
import 'data/local/activity_store.dart';
import 'data/local/preferences_store.dart';
import 'data/repositories/catalog_repository.dart';
import 'features/player/playback_engine.dart';
import 'features/shell/app_root.dart';
import 'shared/navigation/tv_focus.dart';
import 'state/activity_controller.dart';
import 'state/catalog_controller.dart';
import 'state/preferences_controller.dart';

/// Root widget wiring providers, remote theme, routing, and TV focus memory.
///
/// All stores and engines are injected so tests can supply deterministic fakes.
class GeminApp extends StatefulWidget {
  const GeminApp({
    super.key,
    required this.repository,
    required this.preferencesStore,
    required this.activityStore,
    this.playbackEngine = const VideoPlayerPlaybackEngine(),
    this.deviceModeDetector = const DeviceModeDetector(),
  });

  final CatalogRepository repository;
  final PreferencesStore preferencesStore;
  final ActivityStore activityStore;
  final PlaybackEngine playbackEngine;
  final DeviceModeDetector deviceModeDetector;

  @override
  State<GeminApp> createState() => _GeminAppState();
}

class _GeminAppState extends State<GeminApp> {
  final TvFocusMemory _focusMemory = TvFocusMemory();

  @override
  void dispose() {
    _focusMemory.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<CatalogController>(
          create: (_) => CatalogController(repository: widget.repository)..load(),
        ),
        ChangeNotifierProvider<PreferencesController>(
          create: (_) =>
              PreferencesController(store: widget.preferencesStore)..load(),
        ),
        ChangeNotifierProvider<ActivityController>(
          create: (_) =>
              ActivityController(store: widget.activityStore)..load(),
        ),
        Provider<PlaybackEngine>.value(value: widget.playbackEngine),
        Provider<DeviceModeDetector>.value(value: widget.deviceModeDetector),
      ],
      child: Consumer<CatalogController>(
        builder: (context, catalogController, _) {
          final catalog = catalogController.catalog;
          final accentHex =
              catalog?.config.ui.accentColor ??
              BootstrapConfig.defaultAccentColor;
          final theme = GeminTheme.build(accentHex: accentHex);
          return MaterialApp(
            title: catalog?.config.app.name ?? BootstrapConfig.brandName,
            debugShowCheckedModeBanner: false,
            theme: theme,
            darkTheme: theme,
            themeMode: ThemeMode.dark,
            builder: (context, child) => TvFocusMemoryScope(
              memory: _focusMemory,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const AppRoot(),
          );
        },
      ),
    );
  }
}

