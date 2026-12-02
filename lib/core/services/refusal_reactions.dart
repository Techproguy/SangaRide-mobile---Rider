import 'dart:async';

import 'package:get/get.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride/core/services/auth_config.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaToast, SangaToastTone;

abstract final class RefusalReactions {
  static bool isStandingRefusal(ApiException error) =>
      error.code == ServerCode.accountSuspended || error.code == ServerCode.accountBanned;

  static bool isPaymentRefusal(ApiException error) =>
      error.statusCode == 422 &&
      (error.code == ServerCode.paymentMethodUnavailable || error.code == ServerCode.walletUnavailable);

  static void react(ApiService api, ApiException error, {required bool wasAnnounced}) {
    if (isStandingRefusal(error) && Get.isRegistered<SessionRestore>()) {
      unawaited(Get.find<SessionRestore>().refreshQuietly());
    }
    if (!isPaymentRefusal(error)) return;
    unawaited(AuthConfig.loadServerConfig(api));
    if (!wasAnnounced) SangaToast.show(RestrictionCopy.paymentUnavailable, tone: SangaToastTone.error);
  }
}
