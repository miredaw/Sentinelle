import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Where a connection comes out, as a site on the internet sees it.
class ExitInfo {
  const ExitInfo({
    required this.ip,
    required this.country,
    this.city = '',
    this.network = '',
    this.lat,
    this.lon,
    required this.checkedAt,
  });

  final String ip;

  /// ISO code, or empty when nobody could say.
  final String country;
  final String city;

  /// Whose address it is: the hosting company or internet provider.
  final String network;

  final double? lat;
  final double? lon;
  final DateTime checkedAt;
}

/// Asks the internet for the address a connection comes out of.
///
/// The address in a config is where the tunnel is entered. A server that
/// passes traffic on to another one comes out somewhere else entirely, and
/// only a site outside can tell. Such a site learns the exit's address and
/// nothing about the user, because the question travels through the tunnel.
class ExitLookup {
  ExitLookup._();

  /// By address, so it needs no lookup and answers with the IPv4 exit.
  static const _where = [
    'https://1.1.1.1/cdn-cgi/trace',
    'https://ipv4.icanhazip.com/cdn-cgi/trace',
  ];
  static const _who = 'https://get.geojs.io/v1/ip/geo';

  /// Null when nothing answered. [via] is a local proxy (`host:port`); without
  /// it the question takes the route any other program's would. [previous]
  /// spares a second question while the address stays the same.
  static Future<ExitInfo?> find({String? via, ExitInfo? previous}) async {
    var trace = parseTrace(await _get(_where.first, via));
    trace ??= parseTrace(await _get(_where.last, via));
    if (trace != null && previous != null && previous.ip == trace.ip &&
        previous.network.isNotEmpty) {
      return ExitInfo(
        ip: previous.ip,
        country: previous.country,
        city: previous.city,
        network: previous.network,
        lat: previous.lat,
        lon: previous.lon,
        checkedAt: DateTime.now(),
      );
    }
    final more = parseGeo(
        await _get(trace == null ? '$_who.json' : '$_who/${trace.ip}.json', via));
    if (trace == null) return more;
    return ExitInfo(
      ip: trace.ip,
      country: trace.country.isEmpty ? more?.country ?? '' : trace.country,
      city: more?.city ?? '',
      network: more?.network ?? '',
      // Two databases, two opinions: a point in another country is worse than
      // the middle of the right one.
      lat: more?.country == trace.country ? more?.lat : null,
      lon: more?.country == trace.country ? more?.lon : null,
      checkedAt: DateTime.now(),
    );
  }

  @visibleForTesting
  static ({String ip, String country})? parseTrace(String? body) {
    final fields = {
      for (final line in const LineSplitter().convert(body ?? ''))
        if (line.contains('=')) line.split('=').first: line.split('=').last,
    };
    final ip = fields['ip'] ?? '';
    if (InternetAddress.tryParse(ip) == null) return null;
    return (ip: ip, country: _country(fields['loc']));
  }

  @visibleForTesting
  static ExitInfo? parseGeo(String? body) {
    try {
      final j = jsonDecode(body ?? '') as Map<String, dynamic>;
      final ip = '${j['ip'] ?? ''}';
      if (InternetAddress.tryParse(ip) == null) return null;
      return ExitInfo(
        ip: ip,
        country: _country(j['country_code']),
        city: '${j['city'] ?? ''}',
        network: '${j['organization_name'] ?? ''}',
        lat: double.tryParse('${j['latitude']}'),
        lon: double.tryParse('${j['longitude']}'),
        checkedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  /// XX and T1 are Cloudflare's "unknown" and "Tor".
  static String _country(Object? code) {
    final c = '${code ?? ''}'.trim().toUpperCase();
    return RegExp(r'^[A-Z]{2}$').hasMatch(c) && c != 'XX' ? c : '';
  }

  static Future<String?> _get(String url, String? via) async {
    const limit = Duration(seconds: 7);
    // A client of its own each time: a kept connection would go on reporting
    // the exit it was opened through.
    final client = HttpClient()
      ..connectionTimeout = limit
      ..findProxy = (_) => via == null ? 'DIRECT' : 'PROXY $via';
    try {
      return await () async {
        final res = await (await client.getUrl(Uri.parse(url))).close();
        if (res.statusCode != 200) return null;
        return res.transform(utf8.decoder).join();
      }()
          .timeout(limit);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
