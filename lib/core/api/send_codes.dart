import 'package:sanga_app_check/sanga_app_check.dart';
import 'package:sanga_ride/core/api/account_endpoints.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/api/safety_endpoints.dart';
import 'package:sanga_ride/core/api/who_for_endpoints.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show ApiException, fillPath;

abstract final class SendCodes {
  static final List<String> routes = [
    AppEndpoints.signUp,
    AppEndpoints.requestOtp,
    AccountEndpoints.phone,
    WhoForEndpoints.passengerOtp,
    fillPath(WhoForEndpoints.passengerResend, {'id': '{id}'}),
    SafetyEndpoints.contacts,
  ];

  static String _updateMessage = '';

  // TODO(board #303): offer an update button beside this message when the app has a store link or update screen.
  static String get updateMessage => _updateMessage;

  static void noteRefusal(ApiException error) {
    if (error.hasCode(appCheckRequiredCode)) _updateMessage = error.message;
  }
}
