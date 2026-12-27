import 'package:sanga_ride_core/sanga_ride_core.dart';

class TripBreakdown {
  const TripBreakdown({
    this.continuationRideId,
    this.continuesRideId,
    this.checkInPrompt,
  });

  // TODO(board #632): keep only the field places the backend confirms for continuationRideId and safetyCheckIn
  static TripBreakdown? tryFrom(JsonReader ride) {
    final block = ride.objectOrNull('breakdown');
    final checkIn = block?.objectOrNull('safetyCheckIn');
    final continuationRideId = block?.strOrNull('continuationRideId') ?? ride.strOrNull('continuationRideId');
    final continuesRideId = ride.strOrNull('continuesRideId') ?? block?.strOrNull('continuesRideId');
    final prompt = (checkIn?.boolOr('required', false) ?? false) ? checkIn?.strOr('prompt', 'Are you OK?') : null;
    if (continuationRideId == null && continuesRideId == null && prompt == null) return null;
    return TripBreakdown(
      continuationRideId: continuationRideId,
      continuesRideId: continuesRideId,
      checkInPrompt: prompt,
    );
  }

  final String? continuationRideId;
  final String? continuesRideId;
  final String? checkInPrompt;

  bool get needsRider => continuationRideId != null || checkInPrompt != null;
}
