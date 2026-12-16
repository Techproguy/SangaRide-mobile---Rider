import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/trip/live_problem.dart';
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:sanga_ride/view/safety/widgets/dial_number.dart';
import 'package:sanga_ride/view/trip/widgets/call_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<void> callDriver(BuildContext context, {required String firstName, VoidCallback? onMessage}) async {
  final controller = Get.find<TripController>();
  if (controller.isCalling.value) return;
  if (LiveProblem.isOffline) {
    LiveProblem.toastOffline();
    return;
  }
  final navigator = Navigator.of(context);
  var isSheetOpen = true;
  final sheet = showSangaSheet<void>(
    isFrosted: true,
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (context) => PopScope(
      canPop: false,
      child: SangaStatusContent(
        status: SangaStatus.pending,
        title: CallCopy.connecting(firstName),
        message: CallCopy.connectingMessage,
        secondary: SangaBusyEscape(onClose: () => Navigator.of(context).pop()),
      ),
    ),
  );
  unawaited(sheet.whenComplete(() => isSheetOpen = false));
  final call = await controller.startCall();
  if (isSheetOpen && navigator.mounted) navigator.pop();
  await sheet;
  switch (call) {
    case TripCallPlaced(:final maskedNumber?):
      return dialNumber(maskedNumber, failureMessage: CallCopy.phoneAppFailed);
    case TripCallPlaced(isServerInitiated: true):
      SangaToast.show(CallCopy.aboutToRing(firstName), tone: SangaToastTone.success);
    case TripCallUnavailable(:final reason):
      if (!context.mounted) return;
      await _offerMessage(
        context,
        title: CallCopy.unavailableTitle,
        message: CallCopy.unavailableWithReason(reason),
        onMessage: onMessage,
      );
    case TripCallPlaced() || TripCallFailed():
      if (onMessage == null || !context.mounted) {
        SangaToast.show(CallCopy.couldNotConnect, tone: SangaToastTone.error);
        return;
      }
      await _offerMessage(
        context,
        title: CallCopy.couldNotConnectTitle,
        message: CallCopy.couldNotConnectMessage,
        onMessage: onMessage,
      );
  }
}

Future<void> _offerMessage(
  BuildContext context, {
  required String title,
  required String message,
  VoidCallback? onMessage,
}) async {
  if (onMessage == null) {
    SangaToast.show('$title. $message', tone: SangaToastTone.error);
    return;
  }
  final wantsMessage = await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: SangaStatus.failure,
    icon: Icons.phone_disabled_rounded,
    title: title,
    message: message,
    actionLabel: CallCopy.messageInstead,
    secondaryLabel: CallCopy.close,
  );
  if (wantsMessage) onMessage();
}
