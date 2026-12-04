import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final apiConfigProvider = Provider<ApiConfig>(
  (ref) => ApiConfig.fromValue(
    const String.fromEnvironment('SLOTSWAP_API_ORIGIN'),
    allowLocalHttp:
        kDebugMode && const bool.fromEnvironment('SLOTSWAP_ALLOW_LOCAL_HTTP'),
  ),
);

class ApiConfig {
  const ApiConfig._(this.configured, this.origin);

  final bool configured;
  final Uri? origin;

  factory ApiConfig.fromValue(String value, {bool allowLocalHttp = false}) {
    if (value.isEmpty) return const ApiConfig._(false, null);
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.authority.contains('@') ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.scheme != 'https' &&
            !(allowLocalHttp && uri.scheme == 'http' && _local(uri.host)))) {
      return const ApiConfig._(true, null);
    }
    return ApiConfig._(true, Uri.parse(uri.origin));
  }

  static bool _local(String host) {
    if (host == 'localhost' || host == '::1' || host.endsWith('.local')) {
      return true;
    }
    final octets = host.split('.').map(int.tryParse).toList();
    if (octets.length != 4 ||
        octets.any((number) => number == null || number < 0 || number > 255)) {
      return false;
    }
    final a = octets[0]!;
    final b = octets[1]!;
    return a == 10 ||
        a == 127 ||
        (a == 192 && b == 168) ||
        (a == 172 && b >= 16 && b <= 31);
  }
}
