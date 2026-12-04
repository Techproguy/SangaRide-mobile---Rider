import 'package:flutter/material.dart';
import 'package:sanga_ride/core/format/countdown_format.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';
import 'package:sanga_ride/view/trip/products/trip_products_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<bool> showEndHourlySheet(BuildContext context, TripHourly? hourly) async {
  final confirmed = await showSangaSheet<bool>(
    context: context,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.sm,
      children: [
        Text('End your booking now?', textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        Text(HourlyCopy.endConfirm(hourly), textAlign: TextAlign.center, style: SangaTextStyles.statusMessage),
        const SizedBox(height: SangaSpacing.sm),
        SangaButton.danger(label: 'End trip now', onPressed: () => Navigator.of(context).pop(true)),
        SangaButton.outline(label: 'Keep my booking', onPressed: () => Navigator.of(context).pop(false)),
      ],
    ),
  );
  return confirmed ?? false;
}

// The driver asked to end the booking (hourly_end_requested). The prompt closes by itself when the server's request
// runs out; nothing changes unless the rider taps End now.
Future<bool> showHourlyEndRequestSheet(BuildContext context, DateTime expiresAt) async {
  final confirmed = await showSangaSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.sm,
      children: [
        const Text(HourlyCopy.endRequestTitle, textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        const Text(HourlyCopy.endRequestMessage, textAlign: TextAlign.center, style: SangaTextStyles.statusMessage),
        SangaCountdown.server(
          endsAt: expiresAt,
          onFinished: () {
            if (Navigator.of(context).canPop()) Navigator.of(context).pop(false);
          },
          builder: (context, left) =>
              Text(formatCountdown(left), textAlign: TextAlign.center, style: SangaTextStyles.cardSubtitle),
        ),
        const SizedBox(height: SangaSpacing.sm),
        SangaButton.danger(label: 'End now', onPressed: () => Navigator.of(context).pop(true)),
        SangaButton.outline(label: 'Keep my booking', onPressed: () => Navigator.of(context).pop(false)),
      ],
    ),
  );
  return confirmed ?? false;
}
