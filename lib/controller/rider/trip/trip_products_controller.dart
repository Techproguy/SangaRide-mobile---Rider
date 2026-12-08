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
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

sealed class EndHereOutcome {
  const EndHereOutcome();
}

final class EndHereQuoted extends EndHereOutcome {
  const EndHereQuoted(this.quote);

  final EndHereQuote quote;
}

final class EndHereConfirmed extends EndHereOutcome {
  const EndHereConfirmed(this.trip);

  final Trip trip;
}

final class EndHereRequote extends EndHereOutcome {
  const EndHereRequote();
}

final class EndHereProblem extends EndHereOutcome {
  const EndHereProblem(this.message, {this.isExpired = false, this.isFinal = false});

  final String message;
  final bool isExpired;
  final bool isFinal;
}

// Round trip "End here" and hourly "End trip now" (board #392 items 7 and 8).
class TripProductsController extends GetxController {
  final _api = Get.find<ApiService>();
  final _trip = Get.find<TripController>();

  final RxBool isEndingHourly = false.obs;

  final Map<String, Mutation<Trip>> _mutations = {};

  static const String expiredMessage = 'That price expired.';

  static const Set<String> _finalCodes = {
    'action_not_allowed',
    'end_here_not_available',
    'invalid_transition',
    'not_allowed_for_trip_type',
  };

  @override
  void onClose() {
    for (final mutation in _mutations.values) {
      mutation.dispose();
    }
    _mutations.clear();
    super.onClose();
  }

  Future<EndHereOutcome> quoteEndHere(String tripId) async {
    if (LiveProblem.isOffline) return const EndHereProblem(SangaCommonCopy.offlineAnotherGo);
    try {
      final response = await _api.post(
        AppEndpoints.liveTripEndHereQuoteOf(tripId),
        key: IdempotencyKey.newFor(IdempotencyIntent.endHereQuote),
        suppressErrorToast: true,
      );
      return EndHereQuoted(EndHereQuote.fromJson(response.dataMapOrEmpty));
    } catch (e) {
      log('end here quote failed: $e');
      return _problemOf(e);
    }
  }

  Future<EndHereOutcome> confirmEndHere(String tripId, EndHereQuote quote) async {
    if (quote.isExpired) return const EndHereProblem(expiredMessage, isExpired: true);
    if (LiveProblem.isOffline) return const EndHereProblem(SangaCommonCopy.offlineAnotherGo);
    final mutation = _mutations.putIfAbsent(
      'end-here|${quote.id}',
      () => Mutation<Trip>(
        intent: IdempotencyIntent.endHere,
        run: (key) => _postForTrip(tripId, AppEndpoints.liveTripEndHereConfirmOf(tripId), key, {'quoteId': quote.id}),
        reconcile: () => _reconcile((trip) => trip.roundTrip?.isEndHerePending ?? trip.status.isTerminal),
      ),
    );
    final result = await mutation.start();
    switch (result) {
      case MutationDone<Trip>(:final value):
        _discard('end-here|${quote.id}');
        _trip.applyServerTrip(value);
        return EndHereConfirmed(value);
      case MutationRejected<Trip>(:final error):
        _discard('end-here|${quote.id}');
        final code = error.code?.toLowerCase();
        if (code == 'quote_stale' || code == 'quote_invalid' || code == 'quote_superseded') {
          return const EndHereRequote();
        }
        return _problemOf(error);
      case MutationFailed<Trip>(:final error):
        return _problemOf(error);
      case MutationUnknown<Trip>():
        unawaited(_trip.pollNow());
        return const EndHereProblem(LiveProblem.checking);
      default:
        return const EndHereProblem(LiveProblem.checking);
    }
  }

  Future<bool> endHourly(String tripId) async {
    if (isEndingHourly.value) return false;
    if (LiveProblem.isOffline) {
      LiveProblem.toastOffline();
      return false;
    }
    isEndingHourly.value = true;
    try {
      final mutation = _mutations.putIfAbsent(
        'end-hourly|$tripId',
        () => Mutation<Trip>(
          intent: IdempotencyIntent.endHourly,
          run: (key) => _postForTrip(tripId, AppEndpoints.liveTripHourlyEndOf(tripId), key, null),
          reconcile: () => _reconcile((trip) => trip.status.rank >= TripStatus.arrivedDropoff.rank),
        ),
      );
      final result = await mutation.start();
      switch (result) {
        case MutationDone<Trip>(:final value):
          _discard('end-hourly|$tripId');
          _trip.applyServerTrip(value);
          return true;
        case MutationRejected<Trip>(:final error):
          _discard('end-hourly|$tripId');
          LiveProblem.toast(error);
          unawaited(_trip.pollNow());
          return false;
        case MutationFailed<Trip>(:final error):
          LiveProblem.toast(error);
          return false;
        default:
          unawaited(_trip.pollNow());
          return false;
      }
    } finally {
      isEndingHourly.value = false;
    }
  }

  Future<Trip> _postForTrip(String tripId, String path, IdempotencyKey key, Map<String, dynamic>? data) async {
    final response = await _api.post(path, data: data, key: key, suppressErrorToast: true);
    final body = response.dataMapOrEmpty;
    return Trip.isRideShape(body) ? Trip.fromJson(body) : await _trip.loadLatest();
  }

  Future<Reconciled<Trip>> _reconcile(bool Function(Trip trip) didHappen) async {
    final trip = await _trip.pollNow();
    if (trip == null) return const ReconciledPending();
    return didHappen(trip) ? ReconciledDone(trip) : const ReconciledNotDone();
  }

  void _discard(String key) => _mutations.remove(key)?.dispose();

  EndHereProblem _problemOf(Object error) {
    if (error is ApiException && error.kind == ApiFailureKind.rejected) {
      final code = error.code?.toLowerCase();
      if (code == 'quote_expired') return const EndHereProblem(expiredMessage, isExpired: true);
      final message = error.message.trim();
      return EndHereProblem(
        message.isEmpty ? SangaCommonCopy.serverTrouble : message,
        isFinal: _finalCodes.contains(code),
      );
    }
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => const EndHereProblem(SangaCommonCopy.offlineAnotherGo),
      _ => const EndHereProblem(SangaCommonCopy.serverTrouble),
    };
  }
}
