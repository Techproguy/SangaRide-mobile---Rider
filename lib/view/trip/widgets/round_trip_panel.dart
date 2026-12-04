import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/view/trip/products/trip_products_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RoundTripPanel extends StatelessWidget {
  const RoundTripPanel({super.key, required this.trip, required this.onEndHere});

  final Trip trip;
  final VoidCallback onEndHere;

  @override
  Widget build(BuildContext context) {
    final roundTrip = trip.roundTrip;
    if (roundTrip == null) return const SizedBox.shrink();
    final line = RoundTripCopy.phaseLine(roundTrip);
    final waitEndsAt = roundTrip.waitEndsAt;
    final isWaiting = roundTrip.phase == RoundTripPhase.waitingAtDestination && !roundTrip.isOverstaying;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.xs,
      children: [
        if (line != null) Text(line, style: SangaTextStyles.cardTitle),
        if (isWaiting && waitEndsAt != null)
          SangaCountdown.server(
            endsAt: waitEndsAt,
            builder: (context, left) => Text(
              left == Duration.zero ? 'Updating…' : RoundTripCopy.waitLeft(left),
              style: SangaTextStyles.cardSubtitle,
            ),
          ),
        if (isWaiting && RoundTripCopy.overstayRate(roundTrip) != null)
          Text(RoundTripCopy.overstayRate(roundTrip)!, style: SangaTextStyles.cardSubtitle),
        if (roundTrip.isEndHerePending)
          SangaNotice(
            message: RoundTripCopy.endHerePending(roundTrip),
            tone: SangaTone.neutral,
            icon: Icons.hourglass_top_rounded,
          )
        else if (trip.canEndHere)
          SangaButton.outline(label: 'End here', onPressed: onEndHere),
      ],
    );
  }
}
