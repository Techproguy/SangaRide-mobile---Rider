import 'package:sanga_ride/model/ride/scheduled_ride.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';

abstract final class ScheduledCopy {
  static const String noDriverTag = 'No driver found';
  static const String noDriverTitle = 'We couldn’t find you a driver';
  static const String noDriverMessage = 'No driver was free around pickup time. Book it again and we’ll look once more.';
  static const String bookAgain = 'Book again';

  // Board #389 schedule states. Null keeps today's screen unchanged.
  static String? stateLine(ScheduledRide ride) => switch (ride.scheduleState) {
    ScheduleState.booked => 'Booked. We’ll line up your driver before pickup.',
    ScheduleState.driverConfirmed || ScheduleState.confirmed || ScheduleState.checkedIn =>
      ride.driverName == null ? 'Your driver is confirmed.' : '${ride.driverName} is your driver.',
    ScheduleState.dispatching => 'Finding your driver now.',
    ScheduleState.driverReleased => 'Your driver can’t make it. We’re finding you another one at the same price.',
    ScheduleState.driverLate => 'Your driver is running late. We’re keeping an eye on it.',
    ScheduleState.noDriverFound || ScheduleState.unknown || null => null,
  };
}
