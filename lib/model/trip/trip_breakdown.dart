import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class TripBreakdown {
  const TripBreakdown({
    this.continuationRideId,
    this.continuesRideId,
    this.coveredFare,
    this.remainingFare,
    this.checkInPrompt,
  });

  // TODO(board #632): keep only the field places the backend confirms for coveredFare, remainingFare, continuationRideId and safetyCheckIn
  static TripBreakdown? tryFrom(JsonReader ride) {
    final block = ride.objectOrNull('breakdown');
    final currency = ride.strOrNull('currency');
    final priced = block == null ? ride : withCurrency(block, currency);
    final checkIn = block?.objectOrNull('safetyCheckIn');
    final continuationRideId = block?.strOrNull('continuationRideId') ?? ride.strOrNull('continuationRideId');
    final continuesRideId = ride.strOrNull('continuesRideId') ?? block?.strOrNull('continuesRideId');
    final prompt = (checkIn?.boolOr('required', false) ?? false) ? checkIn?.strOr('prompt', 'Are you OK?') : null;
    if (continuationRideId == null && continuesRideId == null && prompt == null) return null;
    return TripBreakdown(
      continuationRideId: continuationRideId,
      continuesRideId: continuesRideId,
      coveredFare: priced.moneyOrNull('coveredFare') ?? ride.moneyOrNull('coveredFare'),
      remainingFare: priced.moneyOrNull('remainingFare') ?? ride.moneyOrNull('remainingFare'),
      checkInPrompt: prompt,
    );
  }

  final String? continuationRideId;
  final String? continuesRideId;
  final Money? coveredFare;
  final Money? remainingFare;
  final String? checkInPrompt;

  bool get needsRider => continuationRideId != null || checkInPrompt != null;
}
