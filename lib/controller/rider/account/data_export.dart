import 'dart:async';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/core/api/account_endpoints.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaToast, SangaToastTone;

abstract final class DataExport {
  static bool _isRequesting = false;

  static Future<void> request() async {
    if (_isRequesting) return;
    _isRequesting = true;
    SangaToast.show(RestrictionCopy.dataRequesting, tone: SangaToastTone.info);
    try {
      await Get.find<ApiService>().post(
        AccountEndpoints.dataExport,
        key: IdempotencyKey.newFor(IdempotencyIntent.dataExport),
        suppressErrorToast: true,
      );
      SangaToast.show(RestrictionCopy.dataRequested, tone: SangaToastTone.success);
    } catch (error) {
      log('data export failed: $error');
      SangaToast.show(RestrictionCopy.dataRequestFailed, tone: SangaToastTone.error);
    } finally {
      _isRequesting = false;
    }
  }
}
