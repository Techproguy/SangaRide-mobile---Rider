import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/trip/trip_event_notice.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

import 'ride_fixtures.dart';

Map<String, dynamic> _stagingQuote([Map<String, dynamic> extra = const {}]) => {
  'quoteId': '631af503-2321-4feb-b144-f3b777f7469f.bf57d9ee6ee74532b426634c311d2988',
  'rideId': 'ride-1',
  'changeTypes': ['add_stop'],
  'oldTotal': 4550,
  'newTotal': 4900,
  'difference': 350,
  'currency': 'NGN',
  'lines': [
    {'code': 'BASE_FARE', 'label': 'Base fare', 'amount': 600, 'currency': 'NGN'},
    {'code': 'DISTANCE', 'label': 'Distance (14.24 km × 220/km)', 'amount': 3150, 'currency': 'NGN'},
    {'code': 'TIME', 'label': 'Time (34 min × 25/min)', 'amount': 850, 'currency': 'NGN'},
    {'code': 'STOP', 'label': 'Stop: Maryland QA', 'amount': 300, 'currency': 'NGN'},
  ],
  'distanceKm': 14.24,
  'durationMin': 34,
  'destination': null,
  'expiresAt': '2026-12-04T02:19:54.287Z',
  'serverTime': '2026-12-04T02:17:54.293Z',
  ...extra,
};

Place _place(String name, double lat, double lng) =>
    Place(placeId: '', name: name, address: name, coordinates: LatLng(lat, lng));

void main() {
  group('RouteQuote', () {
    test('reads the staging route-change quote', () {
      final quote = RouteQuote.fromJson(_stagingQuote());
      expect(quote.id, startsWith('631af503'));
      expect(quote.oldTotal.wholeMajor, 4550);
      expect(quote.newTotal.wholeMajor, 4900);
      expect(quote.lines.map((line) => line.code), ['BASE_FARE', 'DISTANCE', 'TIME', 'STOP']);
      expect(quote.lines.last.amount.wholeMajor, 300);
      expect(quote.expiresAt, DateTime.utc(2026, 12, 4, 2, 19, 54, 287));
      expect(quote.clearedWarning, isNull);
      expect(quote.headline, contains('goes from'));
    });

    test('the server summary, notes and cleared stops are shown as sent', () {
      final quote = RouteQuote.fromJson({
        'newQuote': _stagingQuote({
          'currentTotal': 8600,
          'oldTotal': null,
          'newTotal': 9950,
          'summary': 'Your price goes from ₦8,600 to ₦9,950.',
          'notes': ['Your driver waits 3 minutes free at each stop, then ₦30 a minute.', ' '],
          'stopsCleared': [
            {'name': 'Yaba'},
            'Obalende',
          ],
          'changeTypes': ['change_destination'],
          'destination': {'address': 'Ikoyi'},
        }),
      });
      expect(quote.oldTotal.wholeMajor, 8600);
      expect(quote.headline, 'Your price goes from ₦8,600 to ₦9,950.');
      expect(quote.notes, hasLength(1));
      expect(quote.clearedWarning, 'Your stops at Yaba and Obalende will be removed.');
      expect(quote.destinationName, 'Ikoyi');
    });

    test('an unchanged price says it stays', () {
      final quote = RouteQuote.fromJson(_stagingQuote({'newTotal': 4550, 'difference': 0}));
      expect(quote.headline, contains('stays at'));
    });
  });

  group('route drafts', () {
    test('existing stops keep their id and new ones go by location', () {
      final trip = Trip.fromJson(
        rideJson({
          'stops': [
            {'id': 's1', 'address': 'Maryland', 'latitude': 6.57, 'longitude': 3.36},
          ],
        }),
      );
      final draft = StopsEdit([
        for (final stop in trip.pendingStops) EditableStop.ofTrip(stop),
      ]).adding(_place('Ojota', 6.58, 3.38));
      final body = draft.toJson()['stops'] as List;
      expect(body.first['id'], 's1');
      expect(body.first['latitude'], 6.57);
      expect(body.last.containsKey('id'), isFalse);
      expect(body.last['address'], 'Ojota');
      expect(draft.differsFrom(trip.pendingStops), isTrue);
      expect(StopsEdit([EditableStop.ofTrip(trip.stops.single)]).differsFrom(trip.pendingStops), isFalse);
      expect(StopsEdit(const []).differsFrom(trip.pendingStops), isTrue);
    });

    test('stops can be reordered and removed', () {
      final draft = StopsEdit([
        EditableStop(place: _place('A', 1, 1)),
        EditableStop(place: _place('B', 2, 2)),
        EditableStop(place: _place('C', 3, 3)),
      ]);
      expect(draft.moving(2, 0).stops.map((stop) => stop.place.name), ['C', 'A', 'B']);
      expect(draft.removingAt(1).stops.map((stop) => stop.place.name), ['A', 'C']);
    });

    test('a destination change sends only the destination', () {
      expect(const DestinationEdit(null).toJson(), isNull);
      final body = DestinationEdit(_place('Ikoyi', 6.45, 3.42)).toJson()!;
      expect(body.keys, ['destination']);
      expect(body['destination']['address'], 'Ikoyi');
    });
  });

  group('RouteChangeFailure', () {
    test('maps the quote and rule codes', () {
      expect(RouteChangeFailure.ofCode('quote_expired'), RouteChangeFailure.quoteExpired);
      expect(RouteChangeFailure.ofCode('QUOTE_SUPERSEDED'), RouteChangeFailure.superseded);
      expect(RouteChangeFailure.ofCode('action_not_allowed'), RouteChangeFailure.notAllowed);
      expect(RouteChangeFailure.ofCode('destination_too_close'), RouteChangeFailure.rule);
      expect(RouteChangeFailure.ofCode('stop_already_reached'), RouteChangeFailure.rule);
      expect(RouteChangeFailure.ofCode('who_knows'), RouteChangeFailure.unknown);
      expect(RouteChangeFailure.requoteCodes, containsAll(['quote_stale', 'quote_invalid']));
    });

    test('shows the server message, but not a bare validation error', () {
      const rejected = ApiException(
        kind: ApiFailureKind.rejected,
        message: 'That destination is too close to change to',
        statusCode: 400,
        code: 'destination_too_close',
      );
      expect(RouteChangeFailure.of(rejected), RouteChangeFailure.rule);
      expect(RouteChangeFailure.serverMessageOf(rejected), 'That destination is too close to change to');
      const validation = ApiException(
        kind: ApiFailureKind.rejected,
        message: 'Validation failed',
        statusCode: 400,
        code: 'validation_failed',
      );
      expect(RouteChangeFailure.serverMessageOf(validation), isNull);
    });
  });

  group('RideEventEnvelope', () {
    test('strips the socket and push prefixes and knows what to ack', () {
      expect(RideEventEnvelope.nameOf('ride:route_changed'), 'route_changed');
      expect(RideEventEnvelope.nameOf('ride.no_driver_found'), 'no_driver_found');
      final declined = RideEventEnvelope.of('ride:extension_declined', {
        'eventId': 'evt_9',
        'data': {'reason': 'timeout'},
      });
      expect(declined.needsAck, isTrue);
      expect(declined.message(), startsWith('Your driver didn’t answer.'));
      expect(RideEventEnvelope.of('ride:extension_declined', {'data': {}}).needsAck, isFalse);
    });

    test('a route change the rider made is not announced twice', () {
      final own = RideEventEnvelope.of('ride:route_changed', {
        'eventId': 'evt_1',
        'actor': 'rider',
        'data': {'newTotal': 9950, 'currency': 'NGN'},
      });
      expect(own.message(), isNull);
      final support = RideEventEnvelope.of('ride:route_changed', {
        'actor': 'support',
        'data': {'newTotal': 9950, 'currency': 'NGN'},
      });
      expect(support.message(), 'Your route was updated. Your new price is ₦9,950.');
    });

    test('hourly and round trip messages read their amounts from the event', () {
      final early = RideEventEnvelope.of('ride:hourly_ended', {
        'data': {'endedBy': 'driver_early', 'refund': 5250, 'currency': 'NGN'},
      });
      expect(early.message(), contains('₦5,250 for unused time'));
      final afterOverstay = RideEventEnvelope.of('ride:round_trip_ended', {
        'data': {'endedBy': 'driver_after_overstay', 'total': 11725, 'currency': 'NGN'},
      });
      expect(afterOverstay.message(), 'Your driver ended the trip after waiting. You paid ₦11,725.');
      final rematch = RideEventEnvelope.of('ride:rematching', {
        'data': {'total': 8200, 'currency': 'NGN'},
      });
      expect(rematch.message(), contains('same price (₦8,200)'));
      expect(RideEventEnvelope.of('ride:something_else', const {}).message(), isNull);
    });
  });
}
