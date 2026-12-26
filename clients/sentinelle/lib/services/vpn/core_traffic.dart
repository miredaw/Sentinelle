import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

/// The local control port of one sing-box core.
///
/// It lists every open connection and its destination, so each run gets a
/// password of its own: without one, any program on the machine could read it,
/// and so could a web page that guesses the port.
class CoreApi {
  CoreApi(this.port);

  final int port;
  final String secret = [
    for (var i = 0; i < 24; i++) _random.nextInt(256).toRadixString(16)
  ].join();

  static final _random = Random.secure();

  Uri _url([String id = '']) =>
      Uri.parse('http://127.0.0.1:$port/connections$id');
  Map<String, String> get _headers => {'Authorization': 'Bearer $secret'};

  /// What the core has carried and is carrying, or null when it does not
  /// answer in time.
  Future<Map<String, dynamic>?> connections() async {
    try {
      final r = await http
          .get(_url(), headers: _headers)
          .timeout(const Duration(milliseconds: 900));
      return r.statusCode == 200
          ? jsonDecode(r.body) as Map<String, dynamic>
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> close(String id) => http
      .delete(_url('/$id'), headers: _headers)
      .timeout(const Duration(milliseconds: 900));

  static final _handedOut = <int>{};

  /// A port nothing listens on, and that no other core was just given.
  static Future<int> freePort() async {
    for (;;) {
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = s.port;
      await s.close();
      if (_handedOut.add(port)) {
        if (_handedOut.length > 200) _handedOut.remove(_handedOut.first);
        return port;
      }
    }
  }
}
