import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/core/api/account_endpoints.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptEmailController extends GetxController {
  final _api = Get.find<ApiService>();

  final RxnBool _isOn = RxnBool();
  final RxBool _isSaving = false.obs;
  final RxBool _hasFailed = false.obs;
  final Epoch _epoch = Epoch();

  bool? get isOn => _isOn.value;

  bool get isSaving => _isSaving.value;

  bool get hasFailed => _hasFailed.value;

  @override
  void onClose() {
    _epoch.next();
    super.onClose();
  }

  Future<void> load() async {
    final epoch = _epoch.next();
    _hasFailed.value = false;
    try {
      final response = await _api.get(AccountEndpoints.preferences, suppressErrorToast: true);
      if (!_epoch.isCurrent(epoch)) return;
      _isOn.value = JsonReader.of(response.dataMapOrEmpty).boolOr('receiptEmails', true);
    } catch (e) {
      log('receipt email preference failed: $e');
      if (_epoch.isCurrent(epoch)) _hasFailed.value = _isOn.value == null;
    }
  }

  Future<void> set(bool value) async {
    final previous = _isOn.value;
    if (previous == null || previous == value || _isSaving.value) return;
    _epoch.next();
    _isOn.value = value;
    _isSaving.value = true;
    try {
      await _api.patch(AccountEndpoints.preferences, data: {'receiptEmails': value}, suppressErrorToast: true);
    } catch (e) {
      log('receipt email save failed: $e');
      _isOn.value = previous;
      SangaToast.show('We couldn’t save that. Give it another go.', tone: SangaToastTone.error);
    } finally {
      _isSaving.value = false;
    }
  }
}
