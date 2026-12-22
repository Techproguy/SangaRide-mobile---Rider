import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_fare_lines.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<void> showFareBreakdownSheet(BuildContext context) {
  return showSangaSheet<void>(
    isFrosted: true,
    scrolls: true,
    context: context,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        Text('Fare breakdown', textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        Obx(() => _breakdown(Get.find<RideRequestController>())),
        SangaButton.primary(label: 'Done', onPressed: () => Navigator.of(sheet).pop()),
      ],
    ),
  );
}

Widget _breakdown(RideRequestController ride) {
  final estimate = ride.estimate;
  final pricing = ride.pricing;
  final option = ride.option;
  final price = ride.price;
  if (estimate == null || pricing == null || option == null || price == null) return const SizedBox.shrink();
  return SangaFareBreakdown(
    title: 'Estimated fare',
    lines: rideFareLines(estimate: estimate, pricing: pricing, pricePerKm: option.pricePerKm, tripType: ride.tripType),
    totalLabel: 'TOTAL ESTIMATE',
    total: price.format(),
  );
}
