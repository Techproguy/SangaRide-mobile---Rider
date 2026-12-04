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
import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class AddStopController extends GetxController {
  final _api = Get.find<ApiService>();
  final _trip = Get.find<TripController>();

  final Rx<AddStopState> _state = Rx<AddStopState>(const AddStopDrafting([]));
  Mutation<Trip>? _mutation;
  String? _mutationSignature;
  String? _tripId;
  String? _awaitingDriverMessage;
  final Epoch _epoch = Epoch();

  Rx<AddStopState> get stateRx => _state;

  AddStopState get state => _state.value;

  List<Place> get added => switch (state) {
    AddStopDrafting(:final added) ||
    AddStopPlacing(:final added) ||
    AddStopQuoting(:final added) ||
    AddStopReviewing(:final added) ||
    AddStopFailed(:final added) => added,
    AddStopApplied() => const [],
  };

  bool get isBusy => switch (state) {
    AddStopQuoting() => true,
    AddStopReviewing(:final isApplying) => isApplying,
    _ => false,
  };

  final _rides = Get.find<RideRequestController>();

  int? slotsLeft(Trip trip) {
    final limit = _rides.maxStops;
    return limit == null ? null : limit - trip.stops.length - added.length;
  }

  @override
  void onClose() {
    _releaseMutation();
    super.onClose();
  }

  void open(String tripId) {
    _tripId = tripId;
    unawaited(_rides.loadCatalog());
    _epoch.next();
    _releaseMutation();
    _state.value = const AddStopDrafting([]);
  }

  void reset() {
    _tripId = null;
    _epoch.next();
    _releaseMutation();
    _state.value = const AddStopDrafting([]);
  }

  void _releaseMutation() {
    _mutation?.dispose();
    _mutation = null;
    _mutationSignature = null;
  }

  String? validate(Place place, Trip trip) {
    if (place.coordinates == null) return AddStopCopy.unplaceable;
    final slots = slotsLeft(trip);
    if (slots != null && slots <= 0) return AddStopCopy.stopLimit(_rides.maxStops!);
    if (trip.pickup.toPlace().isSameAs(place)) return AddStopCopy.sameAsPickup;
    if (trip.dropoff.toPlace().isSameAs(place)) return AddStopCopy.sameAsDropoff;
    final taken = [for (final stop in trip.stops) stop.toPlace(), ...added];
    if (taken.any((stop) => stop.isSameAs(place))) return AddStopCopy.alreadyOnTrip;
    return null;
  }

  void choose(Place place) {
    if (state is! AddStopDrafting) return;
    _state.value = AddStopPlacing(added, place);
  }

  void confirmPlace() {
    final current = state;
    if (current is! AddStopPlacing) return;
    _state.value = AddStopDrafting([...current.added, current.place]);
  }

  void cancelPlace() {
    if (state is AddStopPlacing) _state.value = AddStopDrafting(added);
  }

  void removeAt(int index) {
    final current = state;
    if (current is! AddStopDrafting || index < 0 || index >= current.added.length) return;
    _state.value = AddStopDrafting([...current.added]..removeAt(index));
  }

  void backToDrafting() {
    if (state is AddStopReviewing && !isBusy) _state.value = AddStopDrafting(added);
  }

  // TODO(board #385): quote through POST /rides/{id}/route-change and read newQuote when the server ships it
  Future<void> requestQuote({bool isRefresh = false}) async {
    final id = _tripId;
    final stops = added;
    if (id == null || stops.isEmpty || isBusy) return;
    if (LiveProblem.isOffline) {
      LiveProblem.toastOffline();
      return;
    }
    final epoch = _epoch.next();
    _state.value = AddStopQuoting(stops);
    try {
      final responses = await Future.wait([
        for (final stop in stops)
          _api.post(AppEndpoints.liveTripStopsQuoteOf(id), data: stop.toLocationJson(), suppressErrorToast: true),
      ]);
      if (!_epoch.isCurrent(epoch)) return;
      final quote = StopQuote.ofStops([
        for (final (index, response) in responses.indexed) (_stopLabel(stops, index), response.dataMapOrEmpty),
      ]);
      _state.value = AddStopReviewing(stops, quote, isRefreshed: isRefresh);
    } catch (e) {
      log('stop quote failed: $e');
      if (_epoch.isCurrent(epoch)) {
        _state.value = AddStopFailed(AddStopFailure.of(e), stops, serverMessage: _rejection(e));
      }
    }
  }

  String? _rejection(Object error) {
    if (error is! ApiException || error.kind != ApiFailureKind.rejected) return null;
    return AddStopFailure.of(error) == AddStopFailure.unknown ? ApiFailureCopy.rejectionMessage(error) : null;
  }

  Future<void> confirm() async {
    final current = state;
    final id = _tripId;
    if (current is! AddStopReviewing || current.isApplying || id == null) return;
    if (current.quote.isExpired) return requestQuote(isRefresh: true);
    if (LiveProblem.isOffline) {
      LiveProblem.toastOffline();
      return;
    }
    final epoch = _epoch.next();
    _state.value = current.applying();
    final stopsBefore = _trip.trip?.stops.length ?? 0;
    final mutation = _mutationFor(id, current, stopsBefore);
    final result = await mutation.start();
    if (!_epoch.isCurrent(epoch)) return;
    switch (result) {
      case MutationDone<Trip>(:final value):
        _releaseMutation();
        _trip.applyServerTrip(value);
        final awaiting = _awaitingDriverMessage;
        _awaitingDriverMessage = null;
        if (awaiting == null) {
          _trip.announce(TripNotice.fareUpdated);
        } else {
          SangaToast.show(awaiting, tone: SangaToastTone.info);
        }
        _state.value = AddStopApplied(value);
      case MutationRejected<Trip>(:final error):
        _releaseMutation();
        if (error.code == ServerCode.quoteExpired) return requestQuote(isRefresh: true);
        _state.value = AddStopFailed(
          AddStopFailure.of(error),
          current.added,
          quote: current.quote,
          serverMessage: _rejection(error),
        );
      case MutationFailed<Trip>(:final error):
        _state.value = AddStopFailed(AddStopFailure.of(error), current.added, quote: current.quote);
      case MutationUnknown<Trip>():
        unawaited(_trip.pollNow());
        _state.value = AddStopFailed(AddStopFailure.unknown, current.added, quote: current.quote);
      default:
        break;
    }
  }

  // TODO(board #388): move off POST /stops to route change quote and confirm, with destination change, when the owner brings it back
  Mutation<Trip> _mutationFor(String id, AddStopReviewing reviewing, int stopsBefore) {
    final signature = reviewing.quote.id;
    final existing = _mutation;
    if (existing != null && _mutationSignature == signature) return existing;
    existing?.dispose();
    _mutationSignature = signature;
    return _mutation = Mutation<Trip>(
      intent: IdempotencyIntent.tripAddStops,
      run: (key) async {
        Map<String, dynamic> body = const {};
        for (final (index, stop) in reviewing.added.indexed) {
          final response = await _api.post(
            AppEndpoints.liveTripStopsOf(id),
            data: stop.toLocationJson(),
            key: IdempotencyKey('${key.value}-$index'),
            suppressErrorToast: true,
          );
          body = response.dataMapOrEmpty;
        }
        _awaitingDriverMessage = body['pending'] == true ? _pendingMessage(body) : null;
        return Trip.isRideShape(body) ? Trip.fromJson(body) : await _trip.loadLatest();
      },
      reconcile: () async {
        final trip = await _trip.pollNow();
        if (trip == null) return const ReconciledPending();
        final applied = trip.stops.length >= stopsBefore + reviewing.added.length;
        return applied ? ReconciledDone(trip) : const ReconciledNotDone();
      },
    );
  }

  String _pendingMessage(Map<String, dynamic> body) {
    final message = body['message'];
    return message is String && message.trim().isNotEmpty ? message : AddStopCopy.waitingForDriver;
  }

  bool resolveFailure({required bool isPrimary}) {
    final current = state;
    if (current is! AddStopFailed) return false;
    switch (current.reason.resolution) {
      case StopResolution.leave:
        return true;
      case StopResolution.restart:
        if (!isPrimary) return true;
        _state.value = const AddStopDrafting([]);
        return false;
      case StopResolution.retry:
        if (isPrimary) {
          _retry(current);
        } else {
          _state.value = current.quote == null
              ? AddStopDrafting(current.added)
              : AddStopReviewing(current.added, current.quote!);
        }
        return false;
    }
  }

  void _retry(AddStopFailed failed) {
    final quote = failed.quote;
    if (quote == null) {
      _state.value = AddStopDrafting(failed.added);
      unawaited(requestQuote());
    } else {
      _state.value = AddStopReviewing(failed.added, quote);
      unawaited(confirm());
    }
  }

  String _stopLabel(List<Place> stops, int index) {
    final number = (_trip.trip?.stops.length ?? 0) + index + 1;
    return 'Stop $number · ${stops[index].title}';
  }
}
