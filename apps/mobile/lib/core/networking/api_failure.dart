import 'package:dio/dio.dart';

enum ApiFailureKind {
  configuration,
  storage,
  invalidInput,
  signIn,
  forbidden,
  notFound,
  conflict,
  rateLimited,
  unavailable,
  timeout,
  offline,
  cancelled,
  invalidResponse,
  unexpected,
}

class ApiFailure implements Exception {
  const ApiFailure(this.kind, {this.status, this.code, this.requestId});
  final ApiFailureKind kind;
  final int? status;
  final String? code, requestId;

  factory ApiFailure.fromDio(DioException error) {
    final cause = error.error;
    if (cause is ApiFailure) return cause;
    final response = error.response;
    final status = response?.statusCode;
    final data = response?.data;
    final kind = switch (error.type) {
      DioExceptionType.cancel => ApiFailureKind.cancelled,
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => ApiFailureKind.timeout,
      DioExceptionType.connectionError => ApiFailureKind.offline,
      DioExceptionType.badResponse => switch (status) {
        400 || 422 => ApiFailureKind.invalidInput,
        401 => ApiFailureKind.signIn,
        403 => ApiFailureKind.forbidden,
        404 => ApiFailureKind.notFound,
        409 => ApiFailureKind.conflict,
        429 => ApiFailureKind.rateLimited,
        502 || 503 || 504 => ApiFailureKind.unavailable,
        _ => ApiFailureKind.unexpected,
      },
      _ when cause is FormatException => ApiFailureKind.invalidResponse,
      _ => ApiFailureKind.unexpected,
    };
    final rawCode = data is Map ? (data['code'] ?? data['error']) : null;
    final rawRequestId =
        response?.headers['x-request-id']?.firstOrNull ??
        (data is Map ? data['requestId'] : null);
    return ApiFailure(
      kind,
      status: status,
      code:
          rawCode is String &&
              RegExp(r'^[A-Z][A-Z0-9_]{0,63}$').hasMatch(rawCode)
          ? rawCode
          : null,
      requestId:
          rawRequestId is String &&
              RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(rawRequestId)
          ? rawRequestId
          : null,
    );
  }

  String get message => switch (kind) {
    ApiFailureKind.configuration =>
      'Set a valid SlotSwap API origin to connect.',
    ApiFailureKind.storage => 'Session storage is temporarily unavailable.',
    ApiFailureKind.invalidInput => 'Check the submitted details and try again.',
    ApiFailureKind.signIn => 'Your session ended. Sign in again to continue.',
    ApiFailureKind.forbidden => 'This account cannot make that request.',
    ApiFailureKind.notFound => 'This item is unavailable.',
    ApiFailureKind.conflict => 'Something changed. Refresh and try again.',
    ApiFailureKind.rateLimited => 'Too many requests. Try again shortly.',
    ApiFailureKind.unavailable => 'SlotSwap is temporarily unavailable.',
    ApiFailureKind.timeout => 'The connection timed out. Try again.',
    ApiFailureKind.offline => 'Check your internet connection and try again.',
    ApiFailureKind.cancelled => 'The request was cancelled.',
    ApiFailureKind.invalidResponse =>
      'SlotSwap returned an unexpected response.',
    ApiFailureKind.unexpected => 'Could not complete the request.',
  };

  @override
  String toString() => 'ApiFailure(${kind.name}, status: $status)';
}
