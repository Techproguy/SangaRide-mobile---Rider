import 'dart:async';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/trip/live_problem.dart';
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

// Hourly extensions in 30-minute blocks: quote, rider confirms, then the driver accepts within 60 s (board #392 item 8).
class ExtendTripController extends GetxController {
  final _api = Get.find<ApiService>();
  final _trip = Get.find<TripController>();

  final RxInt minutes = ExtendOptions.stepMinutes.obs;
  final RxInt maxMinutes = ExtendOptions.fallbackMaxMinutes.obs;
  final Rxn<ExtendQuote> quote = Rxn<ExtendQuote>();
  final RxBool isQuoting = false.obs;
  final RxnString problem = RxnString();
  final RxBool isApplying = false.obs;

  String? _tripId;
  IdempotencyKey? _key;
  String? _keyQuoteId;
  int _request = 0;

  bool get canConfirm => quote.value != null && !isQuoting.value && !isApplying.value;

  bool get canExtendAtAll => maxMinutes.value >= ExtendOptions.stepMinutes;

  void open(String tripId) {
    _tripId = tripId;
    minutes.value = ExtendOptions.stepMinutes;
    maxMinutes.value = ExtendOptions.maxExtensionFor(_trip.trip?.hourly);
    quote.value = null;
    problem.value = null;
    isApplying.value = false;
    _key = null;
    _keyQuoteId = null;
    if (canExtendAtAll) unawaited(_quote());
  }

  void setMinutes(int value) {
    final clamped = value.clamp(ExtendOptions.stepMinutes, maxMinutes.value);
    if (clamped == minutes.value) return;
    minutes.value = clamped;
    unawaited(_quote());
  }

  void retry() => unawaited(_quote());

  Future<void> _quote() async {
    final id = _tripId;
    if (id == null) return;
    final request = ++_request;
    final wanted = minutes.value;
    isQuoting.value = true;
    problem.value = null;
    quote.value = null;
    try {
      final response = await _api.post(
        AppEndpoints.liveTripExtendQuoteOf(id),
        data: {'minutes': wanted},
        key: IdempotencyKey.newFor(IdempotencyIntent.tripExtend),
        suppressErrorToast: true,
      );
      if (_tripId != id || request != _request) return;
      quote.value = ExtendQuote.fromJson(wanted, response.dataMapOrEmpty);
    } catch (e) {
      log('extend quote for $wanted minutes failed: $e');
      if (_tripId == id && request == _request) problem.value = _messageOf(e);
    } finally {
      if (request == _request) isQuoting.value = false;
    }
  }

  String _messageOf(Object error) {
    if (error is ApiException && error.kind == ApiFailureKind.rejected && error.message.trim().isNotEmpty) {
      return error.message;
    }
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => 'Couldn’t reach Sanga. Try again.',
      _ => 'We couldn’t price that extension. Try again.',
    };
  }

  Future<bool> confirm() async {
    final id = _tripId;
    final current = quote.value;
    if (id == null || current == null || isApplying.value) return false;
    if (LiveProblem.isOffline) {
      LiveProblem.toastOffline();
      return false;
    }
    isApplying.value = true;
    try {
      final quoteKey = current.id ?? 'minutes-${current.minutes}';
      if (_keyQuoteId != quoteKey) {
        _keyQuoteId = quoteKey;
        _key = IdempotencyKey.newFor(IdempotencyIntent.tripExtend);
      }
      final response = await _api.post(
        AppEndpoints.liveTripExtendOf(id),
        data: current.id == null ? {'minutes': current.minutes} : {'quoteId': current.id},
        key: _key,
        suppressErrorToast: true,
      );
      final body = response.dataMapOrEmpty;
      final trip = Trip.isRideShape(body) ? Trip.fromJson(body) : await _trip.loadLatest();
      _trip.applyServerTrip(trip);
      if (trip.hourly?.pendingExtension == null) _trip.announce(TripNotice.fareUpdated);
      return true;
    } catch (e) {
      log('extend failed: $e');
      if (e is ApiException && e.kind == ApiFailureKind.rejected) {
        _keyQuoteId = null;
        problem.value = _messageOf(e);
        unawaited(_quote());
      } else {
        LiveProblem.toast(e);
      }
      return false;
    } finally {
      isApplying.value = false;
    }
  }
}
