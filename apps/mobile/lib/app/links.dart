import '../features/venue/live_venue_data.dart';

String? notificationDestination(String? href) {
  final uri = href == null ? null : Uri.tryParse(href);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  return _destination(uri);
}

String? incomingDestination(String? link) {
  final uri = link == null ? null : Uri.tryParse(link);
  if (uri == null ||
      uri.scheme != 'slotswap' ||
      uri.host != 'open' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort) {
    return null;
  }
  return _destination(uri);
}

String? _destination(Uri uri) {
  if (!uri.path.startsWith('/') || uri.hasFragment) return null;
  if (!uri.hasQuery && uri.path == '/notifications') {
    return '/account/notifications';
  }
  if (!uri.hasQuery && uri.path == '/bookings') return '/bookings';
  final parts = uri.pathSegments;
  if (parts.length != 2 || !venueIdPattern.hasMatch(parts.last)) return null;
  if (parts.first == 'checkout' && !uri.hasQuery) {
    return '/reservation/${parts.last}/details';
  }
  if (parts.first != 'marketplace') return null;
  final query = uri.queryParametersAll;
  if (query.entries.any(
    (parameter) =>
        (parameter.key != 'branch' && parameter.key != 'slot') ||
        parameter.value.length != 1 ||
        !venueIdPattern.hasMatch(parameter.value.single),
  )) {
    return null;
  }
  return Uri(
    path: '/venues/${parts.last}',
    queryParameters: uri.hasQuery ? uri.queryParameters : null,
  ).toString();
}
