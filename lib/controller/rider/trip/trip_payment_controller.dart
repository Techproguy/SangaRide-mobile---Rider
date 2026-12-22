import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/trip/live_problem.dart';
import 'package:sanga_ride/controller/rider/groups/groups_controller.dart';
import 'package:sanga_ride/controller/rider/wallet_bindings.dart';
import 'package:sanga_ride/controller/rider/wallet_controller.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/core/services/card_tokenizer.dart';
import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/core/storage/draft_keys.dart';
import 'package:sanga_ride/model/groups/group_kind.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride/model/wallet/wallet.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

part 'trip_payment_cash.dart';
part 'trip_payment_polling.dart';

class _Attempt {
  _Attempt({required this.signature, required this.method, required this.mutation, required this.key, this.cardToken});

  final String signature;
  final PaymentMethod method;
  final Mutation<TripPayment> mutation;
  final String? cardToken;
  final IdempotencyKey key;
}

class _SentPayment {
  const _SentPayment(this.method, this.key);

  static _SentPayment? tryFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final reader = JsonReader(json);
    final method = PaymentMethod.tryFromCode(reader.strOrNull('method'));
    final key = reader.strOrNull('key');
    return method == null || key == null ? null : _SentPayment(method, IdempotencyKey(key));
  }

  final PaymentMethod method;
  final IdempotencyKey key;

  Map<String, dynamic> toJson() => {'method': method.code, 'key': key.value};
}

class TripPaymentController extends GetxController {
  static const Duration pollInterval = Duration(milliseconds: 1500);

  final _api = Get.find<ApiService>();

  final _wallet = Get.find<WalletController>();

  final _tokenizer = Get.find<CardTokenizer>();

  final Rx<PaymentState> _state = Rx<PaymentState>(const PaymentLoading());

  LivePoller? _poller;

  VoidCallback? _detachLink;

  Worker? _walletWorker;

  Worker? _payerWalletWorker;

  PaymentGroup? _payer;

  Timer? _cashTimer;

  _Attempt? _attempt;

  Mutation<TripPayment>? _cancelCashMutation;

  String? _tripId;

  _SentPayment? _sent;

  final Epoch _epoch = Epoch();

  Rx<PaymentState> get stateRx => _state;

  PaymentMethod? get unconfirmedMethod => _sent?.method;

  bool _locksOut(PaymentMethod method) => _sent != null && _sent!.method != method;

  PaymentState get state => _state.value;

  TripPayment? get payment => switch (state) {
    PaymentLoaded(:final payment) => payment,
    _ => null,
  };

  WalletController get payerWallet => switch (_payer) {
    final PaymentGroup payer => WalletControllers.wallet(WalletScope.group(payer.id)),
    null => _wallet,
  };

  bool get isProcessing => state is PaymentProcessing || state is PaymentChecking;

  @override
  void onInit() {
    super.onInit();
    _walletWorker = ever(_wallet.stateRx, (_) => _onWalletChanged());
  }

  @override
  void onClose() {
    _walletWorker?.dispose();
    _payerWalletWorker?.dispose();
    _invalidate();
    super.onClose();
  }

  int _invalidate() {
    _stopPolling();
    return _epoch.next();
  }

  void stopWatching() => _stopPolling();

  bool _isRechoosing = false;

  Future<void> open(String tripId) async {
    if (_tripId != tripId) {
      _forgetAttempts();
      _forgetPayer();
      _isRechoosing = false;
      _sent = null;
    }
    _tripId = tripId;
    _sent = _SentPayment.tryFromJson(SessionStorage.drafts.read(DraftKeys.tripPayment(tripId))) ?? _sent;
    await _load();
  }

  Future<void> reload() async {
    if (_tripId == null || state is PaymentLoading) return;
    await _load();
  }

  void _forgetAttempts() {
    _attempt?.mutation.dispose();
    _attempt = null;
    _cancelCashMutation?.dispose();
    _cancelCashMutation = null;
  }

  void _forgetPayer() {
    _payerWalletWorker?.dispose();
    _payerWalletWorker = null;
    _payer = null;
  }

  Future<PaymentGroup?> _resolvePayer(String id) async {
    try {
      final ride = await _api.get(AppEndpoints.liveTripOf(id), suppressErrorToast: true);
      final kind = switch (JsonReader.of(ride.dataMapOrEmpty).strOrNull('bookedFor')) {
        'family' => GroupKind.family,
        'business' => GroupKind.business,
        _ => null,
      };
      if (kind == null) return null;
      final groups = Get.find<GroupsController>();
      await groups.open();
      final summary = groups.groupOf(kind);
      if (summary == null) return null;
      return PaymentGroup(id: summary.id, kind: summary.kind, name: summary.name);
    } catch (error) {
      log('payer lookup failed: ${error.runtimeType}', name: 'TripPayment');
      return null;
    }
  }

  void _watchPayerWallet() {
    _payerWalletWorker?.dispose();
    _payerWalletWorker = null;
    if (_payer == null) return;
    final wallet = payerWallet;
    unawaited(wallet.open());
    _payerWalletWorker = ever(wallet.stateRx, (_) => _onWalletChanged());
  }

  TripPayment _withPayer(TripPayment payment) => payment.group == null ? payment.withGroup(_payer) : payment;

  Future<void> _load() async {
    final id = _tripId;
    if (id == null) return;
    final epoch = _invalidate();
    _state.value = const PaymentLoading();
    unawaited(_wallet.open());
    try {
      final payment = await _fetchPayment(id, profile: RequestProfile.interactive);
      if (!_epoch.isCurrent(epoch)) return;
      if (_payer == null && payment.status == PaymentStatus.pending) {
        _payer = await _resolvePayer(id);
        if (!_epoch.isCurrent(epoch)) return;
        _watchPayerWallet();
      }
      _apply(_withPayer(payment), epoch);
    } catch (error) {
      log('payment load failed: ${error.runtimeType}', name: 'TripPayment');
      if (_epoch.isCurrent(epoch)) _state.value = PaymentUnavailable(PaymentProblem.of(error));
    }
  }

  Future<TripPayment> _fetchPayment(String id, {RequestProfile profile = RequestProfile.background}) async {
    final response = await _api.get(AppEndpoints.tripPaymentOf(id), suppressErrorToast: true, profile: profile);
    return _withPayer(TripPayment.fromJson(response.dataMapOrEmpty));
  }

  static const Set<PaymentStatus> _finalStatuses = {
    PaymentStatus.succeeded,
    PaymentStatus.awaitingDriver,
    PaymentStatus.declined,
    PaymentStatus.failed,
  };

  void _apply(TripPayment payment, int epoch) {
    if (_finalStatuses.contains(payment.status)) _forgetSent();
    switch (payment.status) {
      case PaymentStatus.succeeded:
        _stopPolling();
        _settleWallets(payment);
        _state.value = PaymentPaid(payment);
      case PaymentStatus.awaitingDriver when _isRechoosing:
        _stopPolling();
        _state.value = PaymentChoosing(payment, selected: _rechoiceOf(payment));
      case PaymentStatus.awaitingDriver:
        _state.value = PaymentAwaitingDriver(payment, link: _cashLinkOf(payment));
        _startPolling(epoch);
        _scheduleCashDeadline(payment);
      case PaymentStatus.declined || PaymentStatus.failed:
        _stopPolling();
        _state.value = PaymentDeclined(payment, reason: payment.declineReason ?? PaymentDeclineReason.unknown);
      case PaymentStatus.pending:
        _stopPolling();
        final sent = _sent;
        _state.value = sent == null
            ? PaymentChoosing(payment, selected: _preferredOf(payment))
            : PaymentUnconfirmed(payment, method: sent.method);
      case PaymentStatus.processing || PaymentStatus.unknown:
        _state.value = PaymentChecking(payment, method: payment.method ?? _sent?.method ?? PaymentMethod.card);
        _startPolling(epoch);
    }
  }

  void _settleWallets(TripPayment payment) {
    if (payment.method == PaymentMethod.wallet) unawaited(payerWallet.reloadQuietly());
  }

  bool _isChoosable(TripPayment payment, PaymentMethod method) =>
      payment.allowedMethods.contains(method) && PaymentPolicy.current.offers(method);

  PaymentMethod? _rechoiceOf(TripPayment payment) {
    final preferred = _preferredOf(payment);
    return preferred == PaymentMethod.cash ? null : preferred;
  }

  PaymentMethod? _preferredOf(TripPayment payment) {
    final last = payment.lastMethod ?? payment.method;
    if (last != null && _isChoosable(payment, last)) return last;
    return payment.allowedMethods.where((method) => _isChoosable(payment, method)).firstOrNull;
  }

  void _onWalletChanged() {
    final current = state;
    if (current is! PaymentChoosing || current.selected != null) return;
    final method = _isRechoosing ? _rechoiceOf(current.payment) : _preferredOf(current.payment);
    if (method != null) _state.value = PaymentChoosing(current.payment, selected: method);
  }

  void select(PaymentMethod method) {
    final current = state;
    if (current is! PaymentChoosing || !_isChoosable(current.payment, method) || _locksOut(method)) return;
    _state.value = current.withSelected(method);
  }

  void beginCard() {
    final current = state;
    if (current is PaymentChoosing) _state.value = PaymentCardEntry(current.payment);
  }

  void backToChoosing() {
    final current = state;
    final payment = current is PaymentLoaded ? current.payment : null;
    if (payment == null || isProcessing || current is PaymentAwaitingDriver || current is PaymentPaid) return;
    if (current is PaymentUnconfirmed) return;
    final kept = current is PaymentChoosing && current.selected != null && _isChoosable(payment, current.selected!)
        ? current.selected
        : _preferredOf(payment);
    final method = _sent?.method ?? kept;
    _state.value = PaymentChoosing(payment, selected: method);
  }

  void retryCard() {
    final current = state;
    if (current is PaymentDeclined || current is PaymentCardEntry) {
      _state.value = PaymentCardEntry((current as PaymentLoaded).payment);
    }
  }

  Future<void> payWallet() async {
    final current = state;
    if (current is! PaymentChoosing || current.selected != PaymentMethod.wallet) return;
    await _submit(current.payment, const PaymentRequest.wallet(), signature: 'wallet');
  }

  Future<void> payCard(CardDetails details) async {
    final current = state;
    if (current is! PaymentCardEntry) return;
    final payment = current.payment;
    if (LiveProblem.isOffline) {
      _state.value = PaymentCardEntry(payment, notice: PaymentNotice.offline);
      return;
    }
    final epoch = _invalidate();
    _state.value = PaymentProcessing(payment, method: PaymentMethod.card);
    final String token;
    try {
      token = await _tokenizer.tokenize(details);
    } catch (error) {
      log('card tokenisation failed: ${error.runtimeType}', name: 'TripPayment');
      if (_epoch.isCurrent(epoch)) {
        _state.value = PaymentCardEntry(payment, notice: PaymentNotice.of(error));
      }
      return;
    }
    if (!_epoch.isCurrent(epoch)) return;
    await _run(payment, PaymentRequest.card(token), signature: 'card|$token', epoch: epoch);
  }

  Future<void> _submit(TripPayment payment, PaymentRequest request, {required String signature}) async {
    _isRechoosing = false;
    if (LiveProblem.isOffline) {
      _state.value = PaymentChoosing(payment, selected: request.method, notice: PaymentNotice.offline);
      return;
    }
    final epoch = _invalidate();
    _state.value = PaymentProcessing(payment, method: request.method);
    await _run(payment, request, signature: signature, epoch: epoch);
  }

  Future<void> _run(
    TripPayment payment,
    PaymentRequest request, {
    required String signature,
    required int epoch,
  }) async {
    final id = _tripId;
    if (id == null || _locksOut(request.method)) return;
    final isResend = _sent != null;
    final attempt = _attemptFor(id, request, signature);
    final sent = _sent;
    if (sent != null && sent.method != PaymentMethod.card) {
      await SessionStorage.drafts.write(DraftKeys.tripPayment(id), sent.toJson());
    }
    final result = await attempt.mutation.start();
    if (!_epoch.isCurrent(epoch)) return;
    _settle(result, attempt, payment, epoch, isResend: isResend);
  }

  _Attempt _attemptFor(String id, PaymentRequest request, String signature) {
    final existing = _attempt;
    if (existing != null && existing.signature == signature) {
      _sent = _SentPayment(request.method, existing.key);
      return existing;
    }
    existing?.mutation.dispose();
    final previous = _sent;
    final key = previous != null && previous.method == request.method
        ? previous.key
        : IdempotencyKey.newFor(IdempotencyIntent.tripPay);
    _sent = _SentPayment(request.method, key);
    final mutation = Mutation<TripPayment>(
      intent: IdempotencyIntent.tripPay,
      run: (_) async {
        final response = await _api.post(
          AppEndpoints.tripPaymentOf(id),
          data: request.toJson(),
          key: key,
          suppressErrorToast: true,
        );
        return _withPayer(TripPayment.fromJson(response.dataMapOrEmpty));
      },
      reconcile: () => _reconcile(id),
    );
    final attempt = _Attempt(
      signature: signature,
      method: request.method,
      mutation: mutation,
      cardToken: request.cardToken,
      key: key,
    );
    _attempt = attempt;
    mutation.state.addListener(() => _onAttemptState(attempt));
    return attempt;
  }

  void _onAttemptState(_Attempt attempt) {
    final current = state;
    if (current is! PaymentLoaded || !identical(_attempt, attempt)) return;
    if (attempt.mutation.state.value is MutationChecking<TripPayment>) {
      _state.value = PaymentChecking(current.payment, method: attempt.method);
    }
  }

  Future<Reconciled<TripPayment>> _reconcile(String id) async {
    final fresh = await _fetchPayment(id, profile: RequestProfile.interactive);
    return switch (fresh.status) {
      PaymentStatus.pending || PaymentStatus.unknown => const ReconciledPending(),
      _ => ReconciledDone(fresh),
    };
  }

  void _settle(
    MutationState<TripPayment> result,
    _Attempt attempt,
    TripPayment payment,
    int epoch, {
    required bool isResend,
  }) {
    switch (result) {
      case MutationDone<TripPayment>(:final value):
        _dropAttempt();
        if (value.status == PaymentStatus.pending) _forgetSent();
        _apply(value, epoch);
      case MutationRejected<TripPayment>(:final error):
        _forgetSent();
        _dropAttempt();
        _onRejected(error, payment, attempt.method);
      case MutationFailed<TripPayment>(:final error) when isResend || error.outcomeUnknown:
        _state.value = PaymentUnconfirmed(payment, method: attempt.method);
      case MutationFailed<TripPayment>(:final error):
        _forgetSent();
        _onNotSent(error, payment, attempt.method);
      case MutationUnknown<TripPayment>():
        _state.value = PaymentUnconfirmed(payment, method: attempt.method);
      default:
        break;
    }
  }

  void _forgetSent() {
    final id = _tripId;
    if (_sent == null || id == null) return;
    _sent = null;
    unawaited(SessionStorage.drafts.remove(DraftKeys.tripPayment(id)));
  }

  void _dropAttempt() {
    _attempt?.mutation.dispose();
    _attempt = null;
  }

  void _onRejected(ApiException error, TripPayment payment, PaymentMethod method) {
    final code = error.code;
    if (code == ServerCode.alreadyPaid) {
      unawaited(_load());
      return;
    }
    if (error.statusCode == 402 || ServerCode.paymentDeclines.contains(code)) {
      if (code == PaymentDeclineReason.insufficientBalance.code) unawaited(_wallet.reloadQuietly());
      _state.value = PaymentDeclined(payment, reason: PaymentDeclineReason.fromCode(code));
      return;
    }
    final notice = PaymentNotice(PaymentProblem.unknown, serverMessage: ApiFailureCopy.rejectionMessage(error));
    _state.value = method == PaymentMethod.card
        ? PaymentCardEntry(payment, notice: notice)
        : PaymentChoosing(payment, selected: method, notice: notice);
  }

  void _onNotSent(ApiException error, TripPayment payment, PaymentMethod method) {
    final notice = PaymentNotice.of(error);
    _state.value = method == PaymentMethod.card
        ? PaymentCardEntry(payment, notice: notice)
        : PaymentChoosing(payment, selected: method, notice: notice);
  }

  Future<void> _checkSent() async {
    final current = state;
    final id = _tripId;
    final sent = _sent;
    if (current is! PaymentUnconfirmed || id == null || sent == null) return;
    final epoch = _invalidate();
    _state.value = PaymentChecking(current.payment, method: current.method);
    try {
      final fresh = await _fetchPayment(id, profile: RequestProfile.interactive);
      if (!_epoch.isCurrent(epoch)) return;
      if (fresh.status != PaymentStatus.pending) return _apply(fresh, epoch);
      if (!_isChoosable(fresh, sent.method)) {
        _state.value = PaymentUnconfirmed(fresh, method: sent.method);
        return;
      }
      _state.value = PaymentChoosing(
        fresh,
        selected: sent.method,
        notice: const PaymentNotice(
          PaymentProblem.unknown,
          serverMessage:
              'Your last try hasn’t reached us. Pay the same way again and you won’t be charged twice. '
              'Other ways open up once we have an answer.',
        ),
      );
    } catch (error) {
      log('payment check failed: ${error.runtimeType}', name: 'TripPayment');
      if (_epoch.isCurrent(epoch)) _state.value = PaymentUnconfirmed(current.payment, method: current.method);
    }
  }

  Future<void> checkAgain() => state is PaymentUnconfirmed ? _checkSent() : reload();
}
