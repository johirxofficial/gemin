import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/config/bootstrap_config.dart';
import 'data/local/activity_store.dart';
import 'data/local/preferences_store.dart';
import 'data/repositories/catalog_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  ActivityStore activityStore;
  try {
    activityStore = await HiveActivityStore.open();
  } catch (_) {
    // Viewing still works if the local activity box cannot be opened; only
    // local history persistence is lost for this launch.
    activityStore = MemoryActivityStore();
  }

  runApp(
    GeminApp(
      repository: RemoteCatalogRepository(
        bootstrapUrl: BootstrapConfig.configUri,
      ),
      preferencesStore: SharedPreferencesStore(),
      activityStore: activityStore,
    ),
  );
}
