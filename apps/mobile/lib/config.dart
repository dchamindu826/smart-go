/// Build-time settings. Override with --dart-define, for example:
///   flutter run --dart-define=SERVER_URL=https://my-tunnel.trycloudflare.com
class AppConfig {
  /// The live tracking server (server.js in the repository root).
  static const String serverUrl = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'https://smart-go.example.com',
  );

  /// Bus id the Live screen follows first. The bus phone uses the same id on /bus.html.
  static const String defaultBusId = String.fromEnvironment('DEFAULT_BUS', defaultValue: '138');

  /// Tile server for the map. Use your own tile provider before a public release:
  /// the OpenStreetMap servers do not allow heavy app traffic.
  static const String tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static const String packageName = 'lk.lumi.smartgo';
}
