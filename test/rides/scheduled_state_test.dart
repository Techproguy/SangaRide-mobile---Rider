import 'package:flutter_test/flutter_test.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/model/ride/scheduled_ride.dart';
import 'package:sanga_ride/view/rides/widgets/scheduled_copy.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

import '../trip/ride_fixtures.dart';

ScheduledRide _ride(Map<String, dynamic> extra) => ScheduledRide.fromRide(
  JsonReader.of(rideJson({'status': 'scheduled', 'scheduledFor': '2026-12-05T09:00:00Z', ...extra})),
);

void main() {
  test('a scheduled ride without scheduleState keeps today’s screen', () {
    final ride = _ride({});
    expect(ride.scheduleState, isNull);
    expect(ScheduledCopy.stateLine(ride), isNull);
  });

  test('schedule states read from the ride', () {
    expect(ScheduledCopy.stateLine(_ride({'scheduleState': 'booked', 'driver': null})), startsWith('Booked.'));
    expect(ScheduledCopy.stateLine(_ride({'scheduleState': 'driver_confirmed'})), 'Chukwuemeka is your driver.');
    expect(_ride({'scheduleState': 'DISPATCHING'}).scheduleState, ScheduleState.dispatching);
    final none = _ride({'scheduleState': 'no_driver_found'});
    expect(none.hasNoDriver, isTrue);
    expect(ScheduledCopy.stateLine(none), isNull);
    expect(ScheduledCopy.stateLine(_ride({'scheduleState': 'something_new'})), isNull);
  });
}
