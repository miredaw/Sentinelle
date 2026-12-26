/// A local SOCKS5 port with a location of its own.
///
/// Unlike an [AppBinding], which is a rule inside the main tunnel, each of
/// these is a separate core: nothing is shared with the main connection or
/// with the other ports, so any of them can start and stop alone.
class SocksProxy {
  const SocksProxy({
    required this.id,
    required this.port,
    required this.serverUid,
    this.blockAds = false,
  });

  final String id;
  final int port;

  /// [ServerConfig.uid] of the location this port comes out of.
  final String serverUid;

  /// Separate from the main connection's setting.
  final bool blockAds;

  String get address => '127.0.0.1:$port';

  SocksProxy copyWith({int? port, String? serverUid, bool? blockAds}) =>
      SocksProxy(
        id: id,
        port: port ?? this.port,
        serverUid: serverUid ?? this.serverUid,
        blockAds: blockAds ?? this.blockAds,
      );

  factory SocksProxy.fromJson(Map<String, dynamic> j) => SocksProxy(
        id: j['id'] as String,
        port: j['port'] as int,
        serverUid: (j['server_uid'] ?? '') as String,
        blockAds: (j['block_ads'] ?? false) as bool,
      );

  Map<String, dynamic> toJson() =>
      {
        'id': id,
        'port': port,
        'server_uid': serverUid,
        'block_ads': blockAds,
      };
}
