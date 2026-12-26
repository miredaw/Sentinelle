import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:veil_client/models/models.dart';
import 'package:veil_client/services/vpn/vpn_engine.dart';

/// path_provider has no implementation in a plain test VM.
class FakePaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  FakePaths(this.dir);
  final String dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

ServerConfig ssServer(int id, String address, int port, {String? name}) =>
    ServerConfig.fromJson({
      'id': id, 'tag': 'ss-$id', 'name': name ?? 'srv$id', 'country': 'DE',
      'protocol': 'shadowsocks', 'network': 'tcp', 'security': 'none',
      'address': address, 'port': port,
      'outbound': {
        'protocol': 'shadowsocks',
        'settings': {
          'servers': [
            {'method': 'aes-256-gcm', 'password': 'test'}
          ]
        },
      },
    });

VpnEngineOptions testOptions({
  TunnelMode mode = TunnelMode.proxy,
  String corePath = '',
  SplitMode splitMode = SplitMode.all,
  List<String> splitApps = const [],
  List<AppRoute> appRoutes = const [],
  bool coresBeside = false,
  bool blockAds = false,
}) =>
    VpnEngineOptions(
      mode: mode, socksPort: 20808, httpPort: 20809,
      dnsServers: const ['1.1.1.1', '8.8.8.8'], bypassLan: false,
      blockAds: blockAds, systemProxy: false,
      splitApps: splitApps, splitMode: splitMode,
      forceTunnel: const RoutingRules(domains: [], ips: []),
      forceDirect: const RoutingRules(domains: [], ips: []),
      corePath: corePath, appRoutes: appRoutes, coresBeside: coresBeside,
    );
