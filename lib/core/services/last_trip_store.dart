import 'dart:async';

import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/core/storage/draft_keys.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/trip/last_trip.dart';

abstract final class LastTripStore {
  static const Duration _refreshAfter = Duration(minutes: 1);

  static LastTrip? read() {
    final saved = SessionStorage.drafts.read(DraftKeys.lastTrip);
    if (saved == null) return null;
    try {
      return LastTrip.fromJson(saved);
    } catch (_) {
      return null;
    }
  }

  static void keep(Trip trip) {
    if (trip.status.isTerminal || trip.status == TripStatus.rematching) return forget(trip.id);
    if (trip.status == TripStatus.unknown) return;
    final saved = read();
    final same = saved?.tripId == trip.id ? saved : null;
    final vehicle = trip.vehicle;
    final next = LastTrip(
      tripId: trip.id,
      driverName: trip.driver.name,
      car: [vehicle.colourLabel, vehicle.name].where((part) => part.isNotEmpty).join(' '),
      plate: vehicle.plateLabel,
      savedAt: DateTime.now(),
      pin: trip.pin ?? (trip.status == TripStatus.driverArrived ? same?.pin : null),
      callNumber: same?.callNumber,
    );
    if (same != null && same.hasSameFacts(next) && next.savedAt.difference(same.savedAt) < _refreshAfter) return;
    _write(next);
  }

  // TODO(gaps): keep a dialable number from the first load when the server serves one with the trip, today only an earlier call gives it
  static void keepCallNumber(String tripId, String number) {
    final saved = read();
    if (saved == null || saved.tripId != tripId) return;
    _write(
      LastTrip(
        tripId: saved.tripId,
        driverName: saved.driverName,
        car: saved.car,
        plate: saved.plate,
        savedAt: saved.savedAt,
        pin: saved.pin,
        callNumber: number,
      ),
    );
  }

  static void forget(String tripId) {
    if (read()?.tripId == tripId) clear();
  }

  static void clear() => unawaited(SessionStorage.drafts.remove(DraftKeys.lastTrip));

  static void _write(LastTrip trip) => unawaited(SessionStorage.drafts.write(DraftKeys.lastTrip, trip.toJson()));
}
