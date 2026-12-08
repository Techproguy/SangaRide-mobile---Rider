import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/view/trip/products/trip_products_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class HourlyPanel extends StatelessWidget {
  const HourlyPanel({super.key, required this.trip, required this.onEndNow, required this.isEnding});

  final Trip trip;
  final VoidCallback onEndNow;
  final bool isEnding;

  @override
  Widget build(BuildContext context) {
    final hourly = trip.hourly;
    if (hourly == null || hourly.phase == HourlyPhase.ended) return const SizedBox.shrink();
    final endsAt = hourly.endsAt;
    final km = HourlyCopy.kmLine(hourly);
    final extension = hourly.pendingExtension;
    final extensionEndsAt = extension?.expiresAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.xs,
      children: [
        if (hourly.isOvertime)
          Text(HourlyCopy.overtimeLine(hourly), style: SangaTextStyles.cardTitle.copyWith(color: SangaColors.warning))
        else if (endsAt != null)
          SangaCountdown.server(
            endsAt: endsAt,
            builder: (context, left) =>
                Text(left == Duration.zero ? 'Updating…' : HourlyCopy.timeLeft(left), style: SangaTextStyles.cardTitle),
          ),
        if (km != null) Text(km, style: SangaTextStyles.cardSubtitle),
        if (extension != null)
          extensionEndsAt == null
              ? Text(HourlyCopy.extensionPending(extension, Duration.zero), style: SangaTextStyles.cardSubtitle)
              : SangaCountdown.server(
                  endsAt: extensionEndsAt,
                  builder: (context, left) =>
                      Text(HourlyCopy.extensionPending(extension, left), style: SangaTextStyles.cardSubtitle),
                ),
        if (trip.canEndHourly) SangaButton.outline(label: 'End trip now', isLoading: isEnding, onPressed: onEndNow),
      ],
    );
  }
}
