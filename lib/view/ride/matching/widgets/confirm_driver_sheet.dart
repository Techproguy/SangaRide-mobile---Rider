import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/ride_match_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/matching/widgets/confirm_driver_card.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_image.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ConfirmDriverSheet extends StatelessWidget {
  const ConfirmDriverSheet({
    super.key,
    required this.hold,
    required this.onConfirm,
    required this.onExpired,
    required this.onCloseWhileConfirming,
  });

  final DriverHold hold;
  final Future<void> Function() onConfirm;
  final VoidCallback onExpired;
  final VoidCallback onCloseWhileConfirming;

  @override
  Widget build(BuildContext context) {
    final match = Get.find<RideMatchController>();
    final trip = Get.find<RideRequestController>();
    final category = trip.tripType == TripType.delivery ? RideCategory.moto : trip.option?.category ?? RideCategory.go;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        Text('Confirm driver', textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        ConfirmDriverCard(
          hold: hold,
          pickup: trip.pickup?.title ?? hold.pickup,
          dropoff: trip.dropoff?.title ?? hold.dropoff,
          stops: [for (final stop in trip.stops) stop.title],
          vehicleImage: category.image,
        ),
        Obx(() {
          final isConfirming = match.isConfirming;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SangaCountdown(
                endsAt: hold.holdExpiresAt,
                onFinished: onExpired,
                builder: (context, remaining) => SangaButton.primary(
                  label: remaining > Duration.zero
                      ? 'Confirm driver (${remaining.minutesAndSeconds})'
                      : 'Confirm driver',
                  isLoading: isConfirming,
                  onPressed: onConfirm,
                ),
              ),
              if (isConfirming) SangaBusyEscape(onClose: onCloseWhileConfirming),
            ],
          );
        }),
      ],
    );
  }
}
