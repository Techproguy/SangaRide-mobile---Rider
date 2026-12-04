import 'dart:async';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/trip/add_stop_copy.dart';
import 'package:sanga_ride/controller/rider/trip/live_problem.dart';
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

// Stops and destination changes: one quote for the whole edit, then the rider confirms it (board #392 item 1).
class RouteChangeController extends GetxController {
  final _api = Get.find<ApiService>();
  final _trip = Get.find<TripController>();
  final _rides = Get.find<RideRequestController>();

  final Rx<RouteChangeState> _state = Rx<RouteChangeState>(const RouteDrafting(StopsEdit([])));
  Mutation<Trip>? _mutation;
  String? _mutationSignature;
  String? _tripId;
  RouteChangeMode _mode = RouteChangeMode.stops;
  final Epoch _epoch = Epoch();

  Rx<RouteChangeState> get stateRx => _state;

  RouteChangeState get state => _state.value;

  RouteChangeMode get mode => _mode;

  RouteDraft get draft => state.draft;

  List<EditableStop> get draftStops => switch (draft) {
    StopsEdit(:final stops) => stops,
    DestinationEdit() => const [],
  };

  bool get isBusy => switch (state) {
    RouteQuoting() => true,
    RouteReviewing(:final isApplying) => isApplying,
    _ => false,
  };

  int? slotsLeft(Trip trip) {
    final limit = _rides.maxStops;
    if (limit == null) return null;
    final visited = trip.stops.where((stop) => stop.isReached).length;
    return limit - visited - draftStops.length;
  }

  bool canAdd(Trip trip) => trip.canAddStop && (slotsLeft(trip) ?? 1) > 0;

  bool canRemove(Trip trip, EditableStop stop) => stop.isNew || trip.canRemoveStops;

  bool hasChanges(Trip trip) => switch (draft) {
    StopsEdit edit => edit.differsFrom(trip.pendingStops),
    DestinationEdit(:final place) => place != null,
  };

  @override
  void onClose() {
    _releaseMutation();
    super.onClose();
  }

  void open(String tripId, RouteChangeMode mode) {
    _tripId = tripId;
    _mode = mode;
    unawaited(_rides.loadCatalog());
    _epoch.next();
    _releaseMutation();
    _state.value = RouteDrafting(_freshDraft());
  }

  void reset() {
    _tripId = null;
    _epoch.next();
    _releaseMutation();
    _state.value = const RouteDrafting(StopsEdit([]));
  }

  RouteDraft _freshDraft() {
    if (_mode == RouteChangeMode.destination) return const DestinationEdit(null);
    final trip = _trip.trip;
    return StopsEdit([for (final stop in trip?.pendingStops ?? const <TripPlace>[]) EditableStop.ofTrip(stop)]);
  }

  void _releaseMutation() {
    _mutation?.dispose();
    _mutation = null;
    _mutationSignature = null;
  }

  String? validate(Place place, Trip trip) {
    if (place.coordinates == null) return AddStopCopy.unplaceable;
    if (_mode == RouteChangeMode.destination) {
      if (trip.pickup.toPlace().isSameAs(place)) return AddStopCopy.destinationSameAsPickup;
      if (trip.dropoff.toPlace().isSameAs(place)) return AddStopCopy.destinationUnchanged;
      return null;
    }
    final slots = slotsLeft(trip);
    if (slots != null && slots <= 0) return AddStopCopy.stopLimit(_rides.maxStops!);
    if (trip.pickup.toPlace().isSameAs(place)) return AddStopCopy.sameAsPickup;
    if (trip.dropoff.toPlace().isSameAs(place)) return AddStopCopy.sameAsDropoff;
    final taken = [
      for (final stop in trip.stops)
        if (stop.isReached) stop.toPlace(),
      for (final stop in draftStops) stop.place,
    ];
    if (taken.any((stop) => stop.isSameAs(place))) return AddStopCopy.alreadyOnTrip;
    return null;
  }

  void choose(Place place) {
    if (state is! RouteDrafting) return;
    if (_mode == RouteChangeMode.destination) {
      _state.value = RouteDrafting(DestinationEdit(place));
      unawaited(requestQuote());
      return;
    }
    _state.value = RoutePlacing(draft, place);
  }

  void confirmPlace() {
    final current = state;
    if (current is! RoutePlacing) return;
    final edit = current.draft;
    if (edit is StopsEdit) _state.value = RouteDrafting(edit.adding(current.place));
  }

  void cancelPlace() {
    if (state is RoutePlacing) _state.value = RouteDrafting(draft);
  }

  void removeAt(int index) {
    final edit = draft;
    if (state is! RouteDrafting || edit is! StopsEdit || index < 0 || index >= edit.stops.length) return;
    _state.value = RouteDrafting(edit.removingAt(index));
  }

  void move(int from, int to) {
    final edit = draft;
    if (state is! RouteDrafting || edit is! StopsEdit || from < 0 || from >= edit.stops.length) return;
    _state.value = RouteDrafting(edit.moving(from, to));
  }

  void backToDrafting() {
    if (state is RouteReviewing && !isBusy) _state.value = RouteDrafting(_editableDraft());
  }

  RouteDraft _editableDraft() => _mode == RouteChangeMode.destination ? const DestinationEdit(null) : draft;

  Future<void> requestQuote({RouteReviewNotice? notice}) async {
    final id = _tripId;
    final edit = draft;
    final body = edit.toJson();
    if (id == null || body == null || state is RouteQuoting) return;
    if (LiveProblem.isOffline) {
      LiveProblem.toastOffline();
      return;
    }
    final epoch = _epoch.next();
    _state.value = RouteQuoting(edit);
    try {
      final response = await _api.post(
        AppEndpoints.liveTripRouteChangeQuoteOf(id),
        data: body,
        key: IdempotencyKey.newFor(IdempotencyIntent.routeChangeQuote),
        suppressErrorToast: true,
      );
      if (!_epoch.isCurrent(epoch)) return;
      _state.value = RouteReviewing(edit, RouteQuote.fromJson(response.dataMapOrEmpty), notice: notice);
    } catch (e) {
      log('route change quote failed: $e');
      if (!_epoch.isCurrent(epoch)) return;
      final failure = RouteChangeFailure.of(e);
      if (failure == RouteChangeFailure.notAllowed) unawaited(_trip.pollNow());
      _state.value = RouteFailed(failure, edit, serverMessage: RouteChangeFailure.serverMessageOf(e));
    }
  }

  void quoteRanOut() {
    final current = state;
    if (current is! RouteReviewing || current.isApplying) return;
    _state.value = RouteFailed(RouteChangeFailure.quoteExpired, current.draft, quote: current.quote);
  }

  Future<void> confirm() async {
    final current = state;
    final id = _tripId;
    if (current is! RouteReviewing || current.isApplying || id == null) return;
    if (current.quote.isExpired) return quoteRanOut();
    if (LiveProblem.isOffline) {
      LiveProblem.toastOffline();
      return;
    }
    final epoch = _epoch.next();
    _state.value = current.applying();
    final mutation = _mutationFor(id, current.quote, _trip.trip?.routeChange?.eventId);
    final result = await mutation.start();
    if (!_epoch.isCurrent(epoch)) return;
    switch (result) {
      case MutationDone<Trip>(:final value):
        _releaseMutation();
        _trip.markEventSeen(value.routeChange?.eventId);
        _trip.applyServerTrip(value);
        _trip.announce(TripNotice.routeUpdated);
        _state.value = RouteApplied(current.draft, value);
      case MutationRejected<Trip>(:final error):
        _releaseMutation();
        _settleRejection(current, error);
      case MutationFailed<Trip>(:final error):
        _state.value = RouteFailed(RouteChangeFailure.of(error), current.draft, quote: current.quote);
      case MutationUnknown<Trip>():
        unawaited(_trip.pollNow());
        _state.value = RouteFailed(RouteChangeFailure.unknown, current.draft, quote: current.quote);
      default:
        break;
    }
  }

  void _settleRejection(RouteReviewing current, ApiException error) {
    final code = error.code?.toLowerCase();
    if (RouteChangeFailure.requoteCodes.contains(code)) {
      _state.value = RouteDrafting(current.draft);
      unawaited(requestQuote(notice: RouteReviewNotice.tripChanged));
      return;
    }
    final failure = RouteChangeFailure.ofCode(code);
    if (failure == RouteChangeFailure.superseded || failure == RouteChangeFailure.notAllowed) {
      unawaited(_trip.pollNow());
    }
    _state.value = RouteFailed(
      failure,
      current.draft,
      quote: failure == RouteChangeFailure.quoteExpired ? current.quote : null,
      serverMessage: RouteChangeFailure.serverMessageOf(error),
    );
  }

  Mutation<Trip> _mutationFor(String id, RouteQuote quote, String? changeBefore) {
    final existing = _mutation;
    if (existing != null && _mutationSignature == quote.id) return existing;
    existing?.dispose();
    _mutationSignature = quote.id;
    return _mutation = Mutation<Trip>(
      intent: IdempotencyIntent.routeChange,
      run: (key) async {
        final response = await _api.post(
          AppEndpoints.liveTripRouteChangeOf(id),
          data: {'quoteId': quote.id},
          key: key,
          suppressErrorToast: true,
        );
        final body = response.dataMapOrEmpty;
        return Trip.isRideShape(body) ? Trip.fromJson(body) : await _trip.loadLatest();
      },
      reconcile: () async {
        final trip = await _trip.pollNow();
        if (trip == null) return const ReconciledPending();
        final applied = trip.routeChange?.eventId != null && trip.routeChange?.eventId != changeBefore;
        return applied ? ReconciledDone(trip) : const ReconciledNotDone();
      },
    );
  }

  // Returns true when the screen should close.
  bool resolveFailure({required bool isPrimary}) {
    final current = state;
    if (current is! RouteFailed) return false;
    switch (current.reason.resolution) {
      case RouteChangeResolution.leave:
        return true;
      case RouteChangeResolution.requote:
        if (!isPrimary) return true;
        _state.value = RouteDrafting(current.draft);
        unawaited(requestQuote());
        return false;
      case RouteChangeResolution.edit:
        if (!isPrimary && current.reason.secondaryLabel != null) return true;
        _state.value = RouteDrafting(
          _mode == RouteChangeMode.destination ? const DestinationEdit(null) : current.draft,
        );
        return false;
      case RouteChangeResolution.retry:
        if (isPrimary) {
          _retry(current);
        } else {
          final quote = current.quote;
          _state.value = quote == null ? RouteDrafting(current.draft) : RouteReviewing(current.draft, quote);
        }
        return false;
    }
  }

  void _retry(RouteFailed failed) {
    final quote = failed.quote;
    if (quote == null) {
      _state.value = RouteDrafting(failed.draft);
      unawaited(requestQuote());
    } else {
      _state.value = RouteReviewing(failed.draft, quote);
      unawaited(confirm());
    }
  }
}
