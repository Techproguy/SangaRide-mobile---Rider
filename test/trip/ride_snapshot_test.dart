import 'package:flutter_test/flutter_test.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';

import 'ride_fixtures.dart';

void main() {
  group('ride enums', () {
    test('codes match without regard to case or padding', () {
      expect(sameCode('RIDER_NO_SHOW', 'rider_no_show'), isTrue);
      expect(sameCode(' end_here ', 'END_HERE'), isTrue);
      expect(sameCode(null, 'x'), isFalse);
      expect(RideAction.fromCode('CHANGE_DESTINATION'), RideAction.changeDestination);
      expect(RideAction.fromCode('teleport'), RideAction.unknown);
      expect(RoundTripPhase.fromCode('return'), RoundTripPhase.returning);
      expect(HourlyPhase.fromCode('BLOCK'), HourlyPhase.block);
      expect(ScheduleState.tryFromCode(null), isNull);
      expect(ScheduleState.tryFromCode('booked'), ScheduleState.booked);
      expect(ScheduleState.tryFromCode('something_new'), ScheduleState.unknown);
      expect(StopStatus.fromCode('departed').isVisited, isTrue);
    });
  });

  group('no-show code', () {
    test('lowercase and uppercase rider_no_show both read as a no-show', () {
      expect(TripCancelReason.fromCode('rider_no_show'), TripCancelReason.riderNoShow);
      expect(TripCancelReason.fromCode('RIDER_NO_SHOW'), TripCancelReason.riderNoShow);
    });

    test('a lowercase no-show on the ride shows the no-show reason and the charged fee', () {
      final trip = Trip.fromJson(
        rideJson({
          'status': 'cancelled',
          'cancellationReasonCode': 'rider_no_show',
          'cancelledBy': 'driver',
          'cancellationFee': 0,
          'noShowFee': 590,
        }),
      );
      expect(trip.cancellationReason, TripCancelReason.riderNoShow);
      expect(trip.cancellationFee?.wholeMajor, 590);
    });

    test('the cancellation block fee wins over the flat fields', () {
      final trip = Trip.fromJson(
        rideJson({
          'status': 'cancelled',
          'cancellationReasonCode': 'rider_no_show',
          'noShowFee': 500,
          'cancellation': {
            'fee': {'amount': 590},
          },
        }),
      );
      expect(trip.cancellationFee?.wholeMajor, 590);
    });

    test('an unknown cancel code never promises a free ride', () {
      expect(TripCancelReason.fromCode('brand_new_reason'), TripCancelReason.other);
      expect(TripCancelReason.other.message.contains('won’t'), isFalse);
    });

    test('a charged driver cancel drops the free promise from the copy', () {
      final reason = TripCancelReason.driverCancelled;
      expect(reason.messageFor(null), contains('won’t charge'));
      final trip = Trip.fromJson(rideJson({'status': 'cancelled', 'cancelledBy': 'driver', 'cancellationFee': 500}));
      expect(reason.messageFor(trip.cancellationFee), 'Sorry about that.');
    });
  });

  group('ride snapshot', () {
    test('reads version, allowed actions, timers and the route change', () {
      final trip = Trip.fromJson(
        rideJson({
          'version': 7,
          'allowedActions': ['cancel', 'add_stop', 'remove_stop', 'change_destination', 'new_thing'],
          'timers': [
            {'code': 'HOURLY_END', 'startsAt': '2026-12-04T02:22:29Z', 'endsAt': '2026-12-04T04:22:29Z', 'label': 'x'},
            {'code': 'no_end'},
          ],
          'routeChange': {'eventId': 'evt_1', 'appliedAt': '2026-12-04T02:18:03Z', 'driverSeenAt': null},
          'stops': [
            {'id': 's1', 'address': 'Maryland', 'latitude': 6.57, 'longitude': 3.36, 'status': 'reached'},
            {'id': 's2', 'address': 'Ojota', 'latitude': 6.58, 'longitude': 3.38},
          ],
        }),
      );
      expect(trip.version, 7);
      expect(trip.allowedActions, {
        RideAction.cancel,
        RideAction.addStop,
        RideAction.removeStop,
        RideAction.changeDestination,
      });
      expect(trip.canEditStops, isTrue);
      expect(trip.canChangeDestination, isTrue);
      expect(trip.timers.single.code, 'hourly_end');
      expect(trip.routeChange?.isUnseenByDriver, isTrue);
      expect(trip.pendingStops.map((stop) => stop.id), ['s2']);
      expect(trip.stops.first.isReached, isTrue);
    });

    test('without allowedActions the app keeps its old gates', () {
      final trip = Trip.fromJson(rideJson());
      expect(trip.hasServerActions, isFalse);
      expect(trip.canEditStops, isTrue);
      expect(trip.canCancel, isTrue);
      expect(trip.canChangeDestination, isFalse);
      expect(trip.canEndHere, isFalse);
    });

    test('an empty allowedActions list hides every action', () {
      final trip = Trip.fromJson(rideJson({'allowedActions': <String>[]}));
      expect(trip.canEditStops, isFalse);
      expect(trip.canCancel, isFalse);
    });

    test('an older version is not newer than the one held', () {
      final older = Trip.fromJson(rideJson({'version': 3}));
      final newer = Trip.fromJson(rideJson({'version': 4}));
      final unversioned = Trip.fromJson(rideJson());
      expect(older.isNewerThan(newer), isFalse);
      expect(newer.isNewerThan(older), isTrue);
      expect(newer.isNewerThan(newer), isTrue);
      expect(unversioned.isNewerThan(newer), isTrue);
    });

    test('reads the hourly block as staging sends it', () {
      final trip = Trip.fromJson(
        rideJson({
          'tripType': 'hourly',
          'hourlyDurationMin': 120,
          'allowedActions': ['add_stop', 'end_hourly'],
          'hourly': {
            'phase': 'block',
            'bookedMinutes': 120,
            'extensionMinutes': 0,
            'endsAt': '2026-12-04T04:22:29.039Z',
            'overtimeEndsAt': '2026-12-04T04:32:29.039Z',
            'includedKm': 40,
            'kmUsed': 12.5,
            'extraKmRate': 220,
            'overtimeRatePerMinute': 116.67,
            'extension': {
              'id': 'ext-1',
              'status': 'pending_driver',
              'minutes': 30,
              'amount': 3500,
              'expiresAt': '2026-12-04T02:23:40.301Z',
            },
            'endRequest': {'expiresAt': '2026-12-04T02:23:57.188Z'},
            'endedBy': null,
          },
        }),
      );
      final hourly = trip.hourly!;
      expect(trip.isHourly, isTrue);
      expect(trip.canExtend, isFalse);
      expect(trip.canEndHourly, isTrue);
      expect(hourly.phase, HourlyPhase.block);
      expect(hourly.includedKm, 40);
      expect(hourly.kmUsed, 12.5);
      expect(hourly.extraKmRate?.wholeMajor, 220);
      expect(hourly.pendingExtension?.minutes, 30);
      expect(hourly.pendingExtension?.amount?.wholeMajor, 3500);
      expect(hourly.endRequestExpiresAt, DateTime.utc(2026, 12, 4, 2, 23, 57, 188));
    });

    test('reads the round trip block as staging sends it', () {
      final trip = Trip.fromJson(
        rideJson({
          'tripType': 'round_trip',
          'allowedActions': ['add_stop', 'end_here'],
          'roundTrip': {
            'phase': 'waiting_at_destination',
            'origin': {'address': 'Ikeja, Lagos'},
            'destination': {'address': 'Victoria Island, Lagos'},
            'plannedWaitMinutes': 45,
            'waitRatePerMinute': 58.33,
            'waitEndsAt': '2026-12-04T02:38:39.891Z',
            'overstayStartedAt': null,
            'overstayMinutes': 0,
            'overstaySoFar': 0,
            'endHere': {'status': 'pending_driver', 'total': 14050},
          },
        }),
      );
      final roundTrip = trip.roundTrip!;
      expect(trip.isRoundTrip, isTrue);
      expect(trip.canEndHere, isTrue);
      expect(roundTrip.phase, RoundTripPhase.waitingAtDestination);
      expect(roundTrip.destinationName, 'Victoria Island');
      expect(roundTrip.originName, 'Ikeja');
      expect(roundTrip.isOverstaying, isFalse);
      expect(roundTrip.isEndHerePending, isTrue);
      expect(roundTrip.endHereTotal?.wholeMajor, 14050);
      expect(EndHereStatus.fromCode('done'), EndHereStatus.done);
    });
  });
}
