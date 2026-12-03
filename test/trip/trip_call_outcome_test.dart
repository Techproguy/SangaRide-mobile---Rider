import 'package:flutter_test/flutter_test.dart';
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

void main() {
  group('TripCallUnavailable.tryFrom', () {
    test('503 calls_unavailable is told apart and keeps the server reason', () {
      final outcome = TripCallUnavailable.tryFrom(
        const ApiException(
          kind: ApiFailureKind.server,
          message: 'Calls are paused',
          statusCode: 503,
          code: 'calls_unavailable',
          data: {'code': 'calls_unavailable', 'reason': 'Calls are paused in your area.'},
        ),
      );
      expect(outcome, isNotNull);
      expect(outcome!.reason, 'Calls are paused in your area.');
    });

    test('reason can also come from the first errors entry, and is optional', () {
      final fromErrors = TripCallUnavailable.tryFrom(
        const ApiException(
          kind: ApiFailureKind.server,
          message: '',
          statusCode: 503,
          code: 'calls_unavailable',
          data: {
            'errors': [
              {'reason': 'Provider outage'},
            ],
          },
        ),
      );
      expect(fromErrors?.reason, 'Provider outage');
      final bare = TripCallUnavailable.tryFrom(
        const ApiException(kind: ApiFailureKind.server, message: '', statusCode: 503, code: 'calls_unavailable'),
      );
      expect(bare, isNotNull);
      expect(bare!.reason, isNull);
    });

    test('other failures, like 409 call_not_allowed, stay generic', () {
      expect(
        TripCallUnavailable.tryFrom(
          const ApiException(
            kind: ApiFailureKind.rejected,
            message: 'Calling is not enabled at this stage of the trip',
            statusCode: 409,
            code: 'call_not_allowed',
          ),
        ),
        isNull,
      );
      expect(TripCallUnavailable.tryFrom(StateError('boom')), isNull);
    });
  });
}
