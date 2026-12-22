import 'package:flutter/material.dart';
import 'package:sanga_ride/model/trip/last_trip.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_schedule_format.dart';
import 'package:sanga_ride/view/trip/widgets/plate_card.dart';
import 'package:sanga_ride/view/trip/widgets/trip_panel_body.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class LastTripPanel extends StatelessWidget {
  const LastTripPanel({
    super.key,
    required this.trip,
    required this.isRetrying,
    required this.onRetry,
    required this.onSafety,
    required this.onCall,
  });

  final LastTrip trip;
  final bool isRetrying;
  final VoidCallback onRetry;
  final VoidCallback onSafety;
  final ValueChanged<String> onCall;

  @override
  Widget build(BuildContext context) {
    final savedAt = formatRideMoment(context, trip.savedAt);
    final number = trip.callNumber;
    return TripPanelBody(
      children: [
        Text('Last known trip', textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        Text(
          'Saved $savedAt. It updates once we reconnect.',
          textAlign: TextAlign.center,
          style: SangaTextStyles.statusMessage,
        ),
        PlateCard(plate: trip.plate, lines: [trip.car, trip.driverName]),
        if (trip.pin case final pin?) Text('Pickup code $pin', style: SangaTextStyles.statusTitle),
        if (number != null) SangaButton.primary(label: 'Call driver', onPressed: () => onCall(number)),
        SangaButton.outline(label: 'Safety', onPressed: onSafety),
        SangaButton.muted(label: 'Try again', isLoading: isRetrying, onPressed: onRetry),
      ],
    );
  }
}
