import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride/model/account/account_problem.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaAuthCopy, SangaCommonCopy, SangaPlainValidation;

export 'package:sanga_ride_core/sanga_ride_core.dart' show ApiException, ApiFailureKind;

extension ApiExceptionStatus on ApiException {
  bool get isNotFound => statusCode == 404;

  bool get isGone => statusCode == 404 || statusCode == 410;
}

abstract final class ApiFailureCopy {
  static const String offline = 'You are offline. Check your connection and try again.';
  static const String timedOut = 'That took too long. Give it another go.';
  static const String outcomeUnknown = 'We did not hear back in time. Check before you try again.';
  static const String server = SangaCommonCopy.serverTrouble;
  static const String accountClosed = 'Your account is closed.';
  static const String unexpectedReply = 'We got a reply we could not read. Try again in a moment.';
  static const String notAllowed = 'Your account can’t open this right now. If that seems wrong, contact support.';

  static String? toastFor(ApiException error, {required bool isAuthPath}) {
    return switch (error.kind) {
      ApiFailureKind.offline => offline,
      ApiFailureKind.timeout => timedOut,
      ApiFailureKind.noResponse => error.outcomeUnknown ? outcomeUnknown : timedOut,
      ApiFailureKind.server => error.outcomeUnknown ? outcomeUnknown : server,
      ApiFailureKind.parse => unexpectedReply,
      ApiFailureKind.rejected => _rejection(error, isAuthPath: isAuthPath),
      ApiFailureKind.unauthorized => isAuthPath && error.message.isNotEmpty ? rejectionMessage(error) : null,
    };
  }

  static String? _rejection(ApiException error, {required bool isAuthPath}) {
    if (error.statusCode == 403 && error.code == null && _isFrameworkText(error.message)) return notAllowed;
    if (error.message.isEmpty && error.code == null) return null;
    if (error.isNotFound) return SangaCommonCopy.notFound;
    return rejectionMessage(error);
  }

  /// A refusal says why when the server wrote the reason for people; the framework's bare default doesn't.
  static bool _isFrameworkText(String message) => _frameworkRefusals.contains(message.trim().toLowerCase());

  static const Set<String> _frameworkRefusals = {
    '',
    'forbidden',
    'forbidden resource',
    'access denied',
    'unauthorized',
  };

  static String rejectionMessage(ApiException error) {
    final conflict = AccountProblem.conflictOf(error);
    if (conflict != null) return conflict.message;
    final problem = AccountProblem.of(error);
    if (problem != AccountProblem.unknown && problem != AccountProblem.connection) return problem.message;
    return switch (error.code) {
      ServerCode.rateLimited ||
      ServerCode.tooManyAttempts ||
      ServerCode.otpTooManyAttempts ||
      ServerCode.otpTooSoon => _rateLimitMessage(error),
      ServerCode.accountSuspended => SangaCommonCopy.accountOnHold,
      ServerCode.accountBanned => accountClosed,
      ServerCode.paymentMethodUnavailable || ServerCode.walletUnavailable => RestrictionCopy.paymentUnavailable,
      ServerCode.sessionRevoked || ServerCode.tokenExpired => SangaCommonCopy.sessionEnded,
      ServerCode.accountNotFound => SangaAuthCopy.noAccountForNumber,
      ServerCode.validationFailed => _validationMessage(error),
      _ => _byStatus(error),
    };
  }

  static String _rateLimitMessage(ApiException error) {
    final errors = error.data['errors'];
    final first = errors is List && errors.isNotEmpty && errors.first is Map ? errors.first as Map : const {};
    final seconds = first['retryAfterSec'];
    return seconds is int && seconds > 0
        ? SangaCommonCopy.rateLimitedWaitFor(seconds)
        : SangaCommonCopy.rateLimitedWait;
  }

  static String _byStatus(ApiException error) => switch (error.statusCode) {
    429 => _rateLimitMessage(error),
    410 => SangaCommonCopy.expiredStartOver,
    400 || 422 => _firstFieldMessage(error) ?? SangaCommonCopy.detailsDontLookRight,
    _ => SangaCommonCopy.rejectedTryAgain,
  };

  static String _validationMessage(ApiException error) {
    final errors = error.data['errors'];
    final first = errors is List && errors.isNotEmpty && errors.first is Map ? errors.first as Map : const {};
    return switch (first['field']) {
      'email' => AccountProblem.invalidEmail.message,
      'phone' => AccountProblem.invalidPhone.message,
      'firstName' || 'lastName' => AccountProblem.nameRequired.message,
      _ => _firstFieldMessage(error) ?? SangaCommonCopy.detailsDontLookRight,
    };
  }

  static String? _firstFieldMessage(ApiException error) {
    final errors = error.data['errors'];
    if (errors is! List) return null;
    for (final entry in errors) {
      final message = entry is Map ? entry['message'] : null;
      if (message is String && message.isNotEmpty) return SangaPlainValidation.of(message);
    }
    return null;
  }
}
