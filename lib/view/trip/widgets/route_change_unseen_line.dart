import 'package:flutter/material.dart';
import 'package:sanga_ride/controller/rider/trip/add_stop_copy.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RouteChangeUnseenLine extends StatelessWidget {
  const RouteChangeUnseenLine({super.key, required this.trip, required this.onCall});

  final Trip trip;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    if (!(trip.routeChange?.isUnseenByDriver ?? false)) return const SizedBox.shrink();
    return Row(
      spacing: SangaSpacing.xs,
      children: [
        const Icon(Icons.visibility_off_outlined, size: 18, color: SangaColors.textSecondary),
        const Expanded(child: Text(AddStopCopy.driverHasNotSeen, style: SangaTextStyles.cardSubtitle)),
        TextButton.icon(onPressed: onCall, icon: const Icon(Icons.phone_rounded, size: 16), label: const Text('Call')),
      ],
    );
  }
}
