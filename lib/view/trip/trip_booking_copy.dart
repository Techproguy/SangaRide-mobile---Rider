import 'package:get/get.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/model/trip/ride_booking.dart';

abstract final class TripBookingCopy {
  static String forPassenger(String firstName) => 'For $firstName';

  static String bookedBy(String name) => 'Booked by $name';

  static String shareWith(String firstName) => 'Share trip with $firstName';
}

extension RideBookingViewer on RideBooking {
  bool get isBookedByOther => isBookedByOtherThan(Get.find<UserController>().user?.id);

  bool get canManage => !isBookedByOther;

  String? get forLine {
    final name = passengerLabel;
    return name == null || isBookedByOther ? null : TripBookingCopy.forPassenger(name);
  }

  String? get bookedByLine {
    final name = bookerLabel;
    return name == null || !isBookedByOther ? null : TripBookingCopy.bookedBy(name);
  }

  String? get shareableLink => isBookedByOther || passengerLabel == null ? null : passengerLink;

  bool get hasLines => forLine != null || bookedByLine != null || shareableLink != null;
}
