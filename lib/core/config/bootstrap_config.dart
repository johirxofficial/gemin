/// Central bootstrap configuration and app-level constants.
///
/// To point the app at your own hosted JSON, change [configUrl] here or pass
/// `--dart-define=APP_CONFIG_URL=https://your-host.example/livetv/app.json`.
/// No channel or source URL is hardcoded anywhere else in the application.
abstract final class BootstrapConfig {
  static const String configUrl = String.fromEnvironment(
    'APP_CONFIG_URL',
    defaultValue:
        'https://raw.githubusercontent.com/johirxofficial/gemin/main/examples/app.json',
  );

  static Uri get configUri => Uri.parse(configUrl);

  /// The only remote schema version this build understands.
  static const int supportedSchemaVersion = 1;

  /// Static brand fallback used before remote configuration arrives and in
  /// local documentation. Once loaded, `app.name` from app.json is displayed.
  static const String brandName = 'Gemin';
  static const String brandTagline = 'Live TV, in focus.';
  static const String defaultAccentColor = '#FFB454';
  static const String developer = 'johirxofficial';
  static const String clientVersion = '1.0.0';
  static const String repositoryUrl = 'https://github.com/johirxofficial/gemin';
  static const String appPackageId = 'dev.johirxofficial.gemin';
}
