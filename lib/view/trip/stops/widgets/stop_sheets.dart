import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<void> showStopUpdatingSheet(BuildContext context) {
  return showSangaSheet<void>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: SangaStatusContent(
        status: SangaStatus.pending,
        title: 'Getting your new price',
        message: 'We’re working out your new route and price',
      ),
    ),
  );
}

Future<bool> showRouteChangeFailureSheet(BuildContext context, RouteChangeFailure failure, {required String message}) {
  return showSangaStatusSheet(
    context: context,
    status: failure.resolution == RouteChangeResolution.edit || failure == RouteChangeFailure.quoteExpired
        ? SangaStatus.caution
        : SangaStatus.failure,
    title: failure.title,
    message: message,
    actionLabel: failure.primaryLabel,
    secondaryLabel: failure.secondaryLabel,
  );
}
