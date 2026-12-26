import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../models/models.dart' show countryName;
import 'exit_lookup.dart';

/// Compares the device's clock offset against the one the exit country
/// implies.
///
/// This is the leak nobody thinks about: every browser hands
/// `Intl.DateTimeFormat().resolvedOptions().timeZone` and `getTimezoneOffset()`
/// to any page that asks, and a Frankfurt exit paired with a UTC+03:30 clock
/// narrows the user down to one country immediately.
///
/// It **reports** rather than enforces, deliberately. No VPN can change the
/// operating system's timezone, and pretending otherwise would be worse than
/// saying plainly that the mismatch exists and what to do about it.
class TimezoneGuard {
  /// Representative standard-time offsets, in minutes from UTC, for the
  /// countries the app knows about.
  ///
  /// Countries that span several zones get the one their population centre
  /// uses — the check is "is this plausible", not "is this exact".
  static const _offsetMinutes = <String, int>{
    'AE': 240, 'AM': 240, 'AR': -180, 'AT': 60, 'AU': 600, 'AZ': 240,
    'BE': 60, 'BG': 120, 'BR': -180, 'CA': -300, 'CH': 60, 'CL': -240,
    'CN': 480, 'CY': 120, 'CZ': 60, 'DE': 60, 'DK': 60, 'EE': 120,
    'ES': 60, 'FI': 120, 'FR': 60, 'GB': 0, 'GE': 240, 'GR': 120,
    'HK': 480, 'HR': 60, 'HU': 60, 'ID': 420, 'IE': 0, 'IL': 120,
    'IN': 330, 'IR': 210, 'IS': 0, 'IT': 60, 'JP': 540, 'KR': 540,
    'KZ': 300, 'LT': 120, 'LU': 60, 'LV': 120, 'MD': 120, 'MX': -360,
    'MY': 480, 'NL': 60, 'NO': 60, 'NZ': 720, 'PL': 60, 'PT': 0,
    'QA': 180, 'RO': 120, 'RS': 60, 'RU': 180, 'SA': 180, 'SE': 60,
    'SG': 480, 'SI': 60, 'SK': 60, 'TH': 420, 'TR': 180, 'TW': 480,
    'UA': 120, 'US': -300, 'UZ': 300, 'VN': 420, 'ZA': 120,
  };

  /// How far apart the two may be before it is worth mentioning.
  ///
  /// Wide enough to absorb daylight saving on either side and countries that
  /// straddle zones, narrow enough that a genuinely revealing mismatch — the
  /// half-hour and three-quarter-hour offsets especially — still trips it.
  static const toleranceMinutes = 90;

  static ({GuardState state, String? detail}) check(String? exitCountry) {
    if (exitCountry == null || exitCountry.trim().isEmpty) {
      return (state: GuardState.enforced, detail: 'No exit country to compare');
    }
    final expected = _offsetMinutes[exitCountry.toUpperCase()];
    if (expected == null) {
      return (
        state: GuardState.enforced,
        detail: 'No reference offset for $exitCountry',
      );
    }

    final device = DateTime.now().timeZoneOffset.inMinutes;
    final drift = (device - expected).abs();
    // 24h wrap: UTC+13 and UTC-11 are the same moment.
    final wrapped = drift > 720 ? 1440 - drift : drift;

    if (wrapped <= toleranceMinutes) {
      return (
        state: GuardState.verified,
        detail: 'Device ${format(device)} matches $exitCountry',
      );
    }
    return (
      state: GuardState.leaking,
      detail: 'Device is ${format(device)} but $exitCountry is '
          '${format(expected)} — sites can read this and tell where you are. '
          'Set your system clock to the exit\'s timezone to hide it.',
    );
  }

  /// 210 → "UTC+03:30"
  static String format(int minutes) {
    final sign = minutes < 0 ? '-' : '+';
    final abs = minutes.abs();
    final h = (abs ~/ 60).toString().padLeft(2, '0');
    final m = (abs % 60).toString().padLeft(2, '0');
    return 'UTC$sign$h:$m';
  }
}

/// Outcome of a single guard.
enum GuardState {
  /// The user turned this guard off.
  off,

  /// Enforced by the core's configuration, not yet verified this session.
  enforced,

  /// Enforced and a probe confirmed it is holding.
  verified,

  /// A probe got through. Something is escaping the tunnel.
  leaking,

  /// Not checked yet.
  checking,
}

extension GuardStateLabel on GuardState {
  bool get isGood => this == GuardState.verified || this == GuardState.enforced;
  bool get isBad => this == GuardState.leaking;
}

/// A snapshot of every guard, as shown on the connect page.
class LeakReport {
  const LeakReport({
    this.dns = GuardState.checking,
    this.ipv6 = GuardState.checking,
    this.webrtc = GuardState.checking,
    this.timezone = GuardState.checking,
    this.lan = GuardState.checking,
    this.quic = GuardState.checking,
    this.exitIp = GuardState.checking,
    this.timezoneDetail,
    this.exitDetail,
    this.checkedAt,
  });

  final GuardState dns;
  final GuardState ipv6;
  final GuardState webrtc;

  /// The device's clock offset against the one the exit country implies.
  /// Nothing in a VPN can change the system timezone, so this one reports
  /// rather than enforces — but an unnoticed mismatch identifies a user just
  /// as well as an IP address does.
  final GuardState timezone;

  /// Local network discovery — mDNS, NetBIOS, SSDP, LLMNR — which broadcasts
  /// the device's real hostname and addresses to whatever network it is on.
  final GuardState lan;

  /// QUIC. Browsers prefer UDP/443, and a tunnel that carries UDP poorly ends
  /// up with connections quietly going direct.
  final GuardState quic;

  /// Whether the world actually sees the exit rather than the real address.
  final GuardState exitIp;

  /// Human-readable specifics for the two guards where the *why* matters.
  final String? timezoneDetail;
  final String? exitDetail;

  final DateTime? checkedAt;

  static const unknown = LeakReport();

  /// Everything off, which is what we show while disconnected — the guards
  /// only mean anything when there is a tunnel to leak around.
  static const idle = LeakReport(
    dns: GuardState.off,
    ipv6: GuardState.off,
    webrtc: GuardState.off,
    timezone: GuardState.off,
    lan: GuardState.off,
    quic: GuardState.off,
    exitIp: GuardState.off,
  );

  bool get anyLeaking =>
      dns.isBad ||
      ipv6.isBad ||
      webrtc.isBad ||
      timezone.isBad ||
      lan.isBad ||
      quic.isBad ||
      exitIp.isBad;

  LeakReport copyWith({
    GuardState? dns,
    GuardState? ipv6,
    GuardState? webrtc,
    GuardState? timezone,
    GuardState? lan,
    GuardState? quic,
    GuardState? exitIp,
    String? timezoneDetail,
    String? exitDetail,
    DateTime? checkedAt,
  }) =>
      LeakReport(
        dns: dns ?? this.dns,
        ipv6: ipv6 ?? this.ipv6,
        webrtc: webrtc ?? this.webrtc,
        timezone: timezone ?? this.timezone,
        lan: lan ?? this.lan,
        quic: quic ?? this.quic,
        exitIp: exitIp ?? this.exitIp,
        timezoneDetail: timezoneDetail ?? this.timezoneDetail,
        exitDetail: exitDetail ?? this.exitDetail,
        checkedAt: checkedAt ?? this.checkedAt,
      );
}

/// Which way the app's own sockets leave the machine, and so what a probe sent
/// from one of them can prove.
enum ProbePath {
  /// Into the tunnel, like every other app's.
  tunnel,

  /// Straight out. Proxy mode only carries what is handed to the proxy, and
  /// that never includes UDP — for a browser's WebRTC any more than for us.
  proxy,

  /// Straight out, because the user tunnels chosen apps only and this is not
  /// one of them. A probe says nothing about the apps that are.
  excluded,
}

/// Verifies that the leak guards configured into the core are actually
/// holding.
///
/// The cores are told to block these paths (see `XrayConfigBuilder` and
/// `SingBoxConfigBuilder`); this probes from the app's own sockets, which take
/// exactly the same route as any other app's would. A guard that is enforced
/// in config but leaking in practice is the failure worth surfacing, and it is
/// invisible without an active check.
class LeakGuard {
  /// Hosts that only publish AAAA records. Reaching one means IPv6 traffic is
  /// escaping a v4-only tunnel.
  static const _ipv6Only = [
    'ipv6.google.com',
    'ipv6.test-ipv6.com',
  ];

  /// Public STUN endpoints — the first thing WebRTC reaches for when it wants
  /// to discover the real address behind a NAT.
  static const _stun = [
    ('stun.l.google.com', 19302),
    ('stun.cloudflare.com', 3478),
  ];

  /// Ports the local network uses to announce and discover devices. Each one
  /// tells the LAN the device's real hostname, and some of them its addresses.
  static const lanDiscoveryPorts = <(String, int)>[
    ('mDNS', 5353),
    ('LLMNR', 5355),
    ('SSDP', 1900),
    ('NetBIOS', 137),
  ];

  static Future<LeakReport> check({
    required bool dnsEnabled,
    required bool ipv6Enabled,
    required bool webrtcEnabled,
    required bool timezoneEnabled,
    required bool lanEnabled,
    required bool quicEnabled,
    ProbePath path = ProbePath.tunnel,
    String? exitCountry,
  }) async {
    final results = await Future.wait([
      dnsEnabled ? _checkDns(path) : Future.value(GuardState.off),
      ipv6Enabled ? _checkIpv6() : Future.value(GuardState.off),
      webrtcEnabled ? _checkWebRtc(path) : Future.value(GuardState.off),
      quicEnabled ? _checkQuic(path) : Future.value(GuardState.off),
    ]);

    final tz = timezoneEnabled
        ? TimezoneGuard.check(exitCountry)
        : const (state: GuardState.off, detail: null);

    return LeakReport(
      dns: results[0],
      ipv6: results[1],
      webrtc: results[2],
      quic: results[3],
      // The LAN guard is a routing rule, not something the app can probe from
      // inside its own sandbox: a successful mDNS send says nothing about
      // whether the core forwarded it. Reported as enforced when configured.
      lan: lanEnabled ? GuardState.enforced : GuardState.off,
      timezone: tz.state,
      timezoneDetail: tz.detail,
      checkedAt: DateTime.now(),
    );
  }

  /// Whether programs come out where the tunnel does. [program] is what an
  /// ordinary one gets, or null where that cannot be told apart.
  static ({GuardState state, String? detail}) judgeExit({
    required ExitInfo? tunnel,
    ExitInfo? program,
  }) {
    if (tunnel == null) {
      return (state: GuardState.checking, detail: 'Could not be read');
    }
    if (program != null && program.ip != tunnel.ip) {
      return (
        state: GuardState.leaking,
        detail: 'Programs come out at ${program.ip}, not at ${tunnel.ip}',
      );
    }
    final seen = [
      tunnel.ip,
      if (tunnel.country.isNotEmpty) countryName(tunnel.country),
    ].join(', ');
    return (state: GuardState.verified, detail: seen);
  }


  /// Knocks on UDP/443 at two hosts that are known to speak QUIC.
  ///
  /// Any answer means a browser would get one too. Outside a full tunnel the
  /// question has no answer from here: the browser hands its traffic to a proxy
  /// that has no UDP, which rules QUIC out by itself.
  static Future<GuardState> _checkQuic(ProbePath path) async {
    if (path != ProbePath.tunnel) return GuardState.enforced;
    for (final host in const ['cloudflare.com', 'www.google.com']) {
      final id = _randomBytes(8);
      final reply = await _udpAsk(host, 443, quicProbe(id));
      // The server echoes our connection id, so a stray packet cannot pass for
      // an answer.
      if (reply != null && _contains(reply, id)) return GuardState.leaking;
    }
    return GuardState.verified;
  }

  /// A QUIC long-header packet in a version nobody implements (RFC 9000 §15
  /// reserves the pattern for this). A server must reply with the versions it
  /// does support, which costs neither side a handshake.
  @visibleForTesting
  static Uint8List quicProbe(List<int> sourceId) {
    final b = BytesBuilder()
      ..addByte(0xC0)
      ..add(const [0x1a, 0x2a, 0x3a, 0x4a])
      ..addByte(8)
      ..add(_randomBytes(8))
      ..addByte(sourceId.length)
      ..add(sourceId);
    // Servers ignore anything shorter than 1200 bytes.
    b.add(Uint8List(1200 - b.length));
    return b.toBytes();
  }

  /// Is the core answering DNS, or is something else?
  ///
  /// The proof is a question put to the far end of the tunnel's own link. No
  /// resolver lives there and the address does not exist outside this machine,
  /// so the only thing that can answer is the core taking over a query that was
  /// addressed to someone else — which is the guard. Android's core forwards
  /// lookups instead of answering them, and in proxy mode nothing is taken
  /// over, so there the guard is reported as configured and not as proven.
  static Future<GuardState> _checkDns(ProbePath path) async {
    if (path != ProbePath.tunnel || Platform.isAndroid) {
      return GuardState.enforced;
    }
    final id = _randomBytes(2);
    final reply = await _udpAsk(tunnelPeer, 53, dnsProbe(id));
    return reply != null && _isReply(reply, id)
        ? GuardState.verified
        : GuardState.enforced;
  }

  /// The other address in the /30 the sing-box TUN device is given.
  static const tunnelPeer = '172.19.0.2';

  static bool _isReply(Uint8List r, List<int> id) =>
      r.length >= 12 && r[0] == id[0] && r[1] == id[1] && (r[2] & 0x80) != 0;

  /// An A query for cloudflare.com.
  @visibleForTesting
  static Uint8List dnsProbe(List<int> id) {
    final b = BytesBuilder()
      ..add(id)
      ..add(const [0x01, 0x00, 0, 1, 0, 0, 0, 0, 0, 0]);
    for (final label in const ['cloudflare', 'com']) {
      b
        ..addByte(label.length)
        ..add(label.codeUnits);
    }
    b.add(const [0, 0, 1, 0, 1]);
    return b.toBytes();
  }

  /// Reaching an IPv6-only host means packets are leaving outside the tunnel.
  static Future<GuardState> _checkIpv6() async {
    for (final host in _ipv6Only) {
      try {
        final socket = await Socket.connect(host, 80,
            timeout: const Duration(seconds: 4));
        final remote = socket.remoteAddress.type;
        socket.destroy();
        if (remote == InternetAddressType.IPv6) return GuardState.leaking;
      } on SocketException {
        // Refused, unreachable or unresolvable — all mean blocked.
        continue;
      } catch (_) {
        continue;
      }
    }
    return GuardState.verified;
  }

  /// Asks a STUN server for our address, over UDP, the way a browser does.
  ///
  /// An answer means a page could learn it too. That holds in proxy mode as
  /// well: browsers send WebRTC around the proxy, and the core never sees it.
  static Future<GuardState> _checkWebRtc(ProbePath path) async {
    if (path == ProbePath.excluded) return GuardState.enforced;
    for (final (host, port) in _stun) {
      final id = _randomBytes(12);
      final reply = await _udpAsk(host, port, stunProbe(id));
      if (reply != null && _contains(reply, id)) return GuardState.leaking;
    }
    return GuardState.verified;
  }

  /// A STUN binding request (RFC 5389).
  @visibleForTesting
  static Uint8List stunProbe(List<int> transactionId) => Uint8List.fromList(
      [0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42, ...transactionId]);

  // ── UDP ────────────────────────────────────────────────────────────────────

  static final _random = Random.secure();

  static Uint8List _randomBytes(int n) =>
      Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));

  static bool _contains(Uint8List data, List<int> needle) {
    outer:
    for (var i = 0; i + needle.length <= data.length; i++) {
      for (var j = 0; j < needle.length; j++) {
        if (data[i + j] != needle[j]) continue outer;
      }
      return true;
    }
    return false;
  }

  /// Sends [packet] twice, a second apart, and returns the first datagram to
  /// come back — or null when nothing does. Twice because UDP loses packets,
  /// and a lost probe would read as a guard that holds.
  static Future<Uint8List?> _udpAsk(String host, int port, Uint8List packet,
      {Duration timeout = const Duration(seconds: 3)}) async {
    RawDatagramSocket? socket;
    Timer? again;
    try {
      final address = InternetAddress.tryParse(host) ??
          (await InternetAddress.lookup(host, type: InternetAddressType.IPv4)
                  .timeout(const Duration(seconds: 4)))
              .first;
      final s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket = s;
      final answer = Completer<Uint8List?>();
      void finish(Uint8List? v) {
        if (!answer.isCompleted) answer.complete(v);
      }

      s.listen(
        (e) {
          if (e != RawSocketEvent.read) return;
          final d = s.receive();
          if (d != null) finish(d.data);
        },
        onError: (Object _) => finish(null),
        onDone: () => finish(null),
      );
      s.send(packet, address, port);
      again = Timer(const Duration(seconds: 1), () {
        if (!answer.isCompleted) s.send(packet, address, port);
      });
      return await answer.future.timeout(timeout, onTimeout: () => null);
    } catch (_) {
      return null;
    } finally {
      again?.cancel();
      socket?.close();
    }
  }
}
