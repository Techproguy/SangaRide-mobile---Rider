import 'dart:async';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/trip/trip_receipt_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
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
  String? _signature;

  TipConfig? get config => _config.value;

  TipState get state => _state.value;

  Money? get amount => _amount.value;

  PaymentMethod get method => _method.value;

  bool get isSending => state is TipSending;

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
    _amount.value = null;
    _method.value = PaymentPolicy.current.resolve(PaymentMethod.wallet);
    _state.value = const TipEditing();
    loadConfig();
  }

  void selectAmount(Money? value) {
    if (isSending) return;
    _amount.value = value;
    if (state is! TipEditing || (state as TipEditing).failure != null) _state.value = const TipEditing();
  }

  void selectMethod(PaymentMethod value) {
    if (!isSending) _method.value = value;
  }

  Future<bool> send() async {
    final id = _tripId;
    final tip = amount;
    if (id == null || tip == null || isSending) return false;
    _state.value = const TipSending();
    final mutation = _mutationFor(id, tip);
    final result = await mutation.start();
    switch (result) {
      case MutationDone<void>():
        _releaseMutation();
        _state.value = const TipSent();
        unawaited(Get.find<TripReceiptController>().refreshContent());
        return true;
      case MutationRejected<void>(:final error):
        _releaseMutation();
        final failure = TipFailure.of(error);
        _state.value = failure.isAlreadyTipped
            ? const TipSent()
            : TipEditing(failure: failure, serverMessage: error.message);
        return false;
      case MutationFailed<void>(:final error):
        _state.value = TipEditing(failure: TipFailure.of(error));
        return false;
      default:
        _state.value = const TipEditing(failure: TipFailure.unknown);
        return false;
    }
  }

  Mutation<void> _mutationFor(String id, Money tip) {
    final signature = '$id|${tip.minor}|${tip.currency}|${method.code}';
    final existing = _mutation;
    if (existing != null && _signature == signature) {
      existing.reset(keepKey: true);
      return existing;
    }
    existing?.dispose();
    _signature = signature;
    return _mutation = Mutation<void>(
      intent: IdempotencyIntent.tripTip,
      run: (key) async {
        await _api.post(
          AppEndpoints.rideTipOf(id),
          data: {'amount': tip.major, 'currency': tip.currency, 'paymentMethod': method.code},
          key: key,
          suppressErrorToast: true,
        );
      },
    );
  }

  void _releaseMutation() {
    _mutation?.dispose();
    _mutation = null;
    _signature = null;
  }

  @override
  void onClose() {
    _releaseMutation();
    super.onClose();
  }
}
