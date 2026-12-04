import 'package:sanga_ride_ui/sanga_ride_ui.dart';

abstract final class AddStopCopy {
  static const String unplaceable = 'We couldn’t place that stop. Try another one.';
  static const String sameAsPickup = 'Your stop can’t be the same as your pickup.';
  static const String sameAsDropoff = 'Your stop can’t be the same as your drop off.';
  static const String alreadyOnTrip = 'That place is already on your trip.';
  static const String destinationSameAsPickup = 'Your new destination can’t be your pickup.';
  static const String destinationUnchanged = 'That’s already your destination.';
  static const String driverHasNotSeen = 'Your driver hasn’t seen the change yet';
  static const String visited = 'Visited';

  static String stopLimit(int maxStops) => 'You can add up to ${SangaPlural.count(maxStops, 'stop')}.';

  static String priceHeldFor(String remaining) => 'Price held for $remaining';
}
