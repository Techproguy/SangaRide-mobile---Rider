import 'dart:async';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/trip/trip_receipt_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/core/storage/draft_keys.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class TripTipController extends GetxController {
  static const Duration configLifetime = Duration(minutes: 30);
  static const String _tipLineCode = 'TIP';

  final _api = Get.find<ApiService>();

  final Rxn<TipConfig> _config = Rxn<TipConfig>();
  final Rx<TipState> _state = Rx<TipState>(const TipEditing());
  final Rxn<Money> _amount = Rxn<Money>();
  final Rx<PaymentMethod> _method = PaymentMethod.wallet.obs;
  DateTime? _configLoadedAt;
  String? _tripId;
  Mutation<void>? _mutation;
  _PendingTip? _pending;

  TipConfig? get config => _config.value;

  TipState get state => _state.value;

  Money? get amount => _amount.value;

  PaymentMethod get method => _method.value;

  bool get isSending => state is TipSending;

  bool get isLocked => isSending || _pending != null;

  bool hasTip(TripReceipt receipt) => receipt.lines.any((line) => line.key == _tipLineCode);

  bool canOffer(TripReceipt? receipt) => config != null && receipt != null && !hasTip(receipt);

  Future<void> loadConfig({bool force = false}) async {
    final loadedAt = _configLoadedAt;
    final isFresh = loadedAt != null && DateTime.now().difference(loadedAt) < configLifetime;
    if (config != null && isFresh && !force) return;
    try {
      final response = await _api.get(
        AppEndpoints.tipConfig,
        queryParameters: {'market': SangaRegion.current.isoCode},
        suppressErrorToast: true,
      );
      _config.value = TipConfig.fromJson(JsonReader.of(response.dataMapOrEmpty));
      _configLoadedAt = DateTime.now();
    } catch (e) {
      log('tip config failed: $e');
    }
  }

  void open(String tripId) {
    if (_tripId != tripId) _releaseMutation();
    _tripId = tripId;
    final pending = _pending = _PendingTip.tryFromJson(SessionStorage.drafts.read(DraftKeys.tip(tripId)));
    _amount.value = pending?.amount;
    _method.value = pending?.method ?? PaymentPolicy.current.resolve(PaymentMethod.wallet);
    _state.value = pending == null ? const TipEditing() : const TipEditing(failure: TipFailure.unconfirmed);
    loadConfig();
  }

  void selectAmount(Money? value) {
    if (isLocked) return;
    _amount.value = value;
    if (state is! TipEditing || (state as TipEditing).failure != null) _state.value = const TipEditing();
  }

  void selectMethod(PaymentMethod value) {
    if (!isLocked) _method.value = value;
  }

  Future<bool> send() async {
    final id = _tripId;
    final tip = amount;
    if (id == null || tip == null || isSending) return false;
    final wasUnconfirmed = _pending != null;
    final pending = _pending ??= _PendingTip(tip, method, IdempotencyKey.newFor(IdempotencyIntent.tripTip));
    _state.value = const TipSending();
    await SessionStorage.drafts.write(DraftKeys.tip(id), pending.toJson());
    final mutation = _mutationFor(id, pending);
    final result = await mutation.start();
    switch (result) {
      case MutationDone<void>():
        await _forget(id);
        _state.value = const TipSent();
        unawaited(Get.find<TripReceiptController>().refreshContent());
        return true;
      case MutationRejected<void>(:final error):
        await _forget(id);
        final failure = TipFailure.of(error);
        _state.value = failure.isAlreadyTipped
            ? const TipSent()
            : TipEditing(failure: failure, serverMessage: error.message);
        return false;
      case MutationFailed<void>(:final error) when !wasUnconfirmed:
        await _forget(id);
        _state.value = TipEditing(failure: TipFailure.of(error));
        return false;
      default:
        _state.value = const TipEditing(failure: TipFailure.unconfirmed);
        return false;
    }
  }

  Mutation<void> _mutationFor(String id, _PendingTip tip) {
    _mutation?.dispose();
    return _mutation = Mutation<void>(
      intent: IdempotencyIntent.tripTip,
      run: (_) async {
        await _api.post(
          AppEndpoints.rideTipOf(id),
          data: {'amount': tip.amount.major, 'currency': tip.amount.currency, 'paymentMethod': tip.method.code},
          key: tip.key,
          suppressErrorToast: true,
        );
      },
    );
  }

  Future<void> _forget(String id) async {
    _pending = null;
    _releaseMutation();
    await SessionStorage.drafts.remove(DraftKeys.tip(id));
  }

  void _releaseMutation() {
    _mutation?.dispose();
    _mutation = null;
  }

  @override
  void onClose() {
    _releaseMutation();
    super.onClose();
  }
}

class _PendingTip {
  const _PendingTip(this.amount, this.method, this.key);

  static _PendingTip? tryFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final reader = JsonReader(json);
    final amount = reader.moneyOrNull('amount');
    final method = PaymentMethod.values.where((method) => method.code == reader.strOrNull('method')).firstOrNull;
    final key = reader.strOrNull('key');
    return amount == null || method == null || key == null ? null : _PendingTip(amount, method, IdempotencyKey(key));
  }

  final Money amount;
  final PaymentMethod method;
  final IdempotencyKey key;

  Map<String, dynamic> toJson() => {'amount': amount.toJson(), 'method': method.code, 'key': key.value};
}
