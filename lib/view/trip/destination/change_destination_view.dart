import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ChangeDestinationView extends StatelessWidget {
  const ChangeDestinationView({super.key, required this.trip, required this.onChoose});

  final Trip trip;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Change destination',
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SangaSpacing.md,
          children: [
            SangaRouteSummary(
              pickup: trip.pickup.title,
              dropoff: trip.dropoff.title,
              stops: [for (final stop in trip.stops) stop.title],
            ),
            SangaRouteField.display(
              kind: SangaStopKind.dropoff,
              label: 'Where would you like to go instead?',
              value: 'Choose a new destination',
              isPlaceholder: true,
              onTap: onChoose,
            ),
            const SangaNotice(
              message: 'We’ll show you the new price before anything changes.',
              tone: SangaTone.neutral,
              icon: Icons.info_outline_rounded,
            ),
          ],
        ),
      ],
    );
  }
}
