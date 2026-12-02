import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/core/services/rider_config.dart';
import 'package:sanga_ride/view/ride/assist_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

List<SangaFareLine> assistReviewLines(RideRequestController ride) {
  final request = ride.assistance;
  if (!(ride.option?.isAssist ?? false) || request == null) return const [];
  final summary = AssistCopy.helpSummary(request, RiderConfig.ridePreferences.value);
  return summary.isEmpty ? const [] : [SangaFareLine(AssistCopy.helpLabel, summary)];
}

class AssistFreeWaitNotice extends StatelessWidget {
  const AssistFreeWaitNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final ride = Get.find<RideRequestController>();
    return Obx(() {
      final minutes = ride.estimate?.freeWaitMinutes;
      if (!(ride.option?.isAssist ?? false) || minutes == null) return const SizedBox.shrink();
      return SangaNotice(message: AssistCopy.freeWait(minutes), tone: SangaTone.neutral, icon: Icons.schedule_rounded);
    });
  }
}
