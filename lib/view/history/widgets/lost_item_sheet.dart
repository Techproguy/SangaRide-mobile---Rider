import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/core/router/history_routes.dart';
import 'package:sanga_ride/view/history/lost_item_copy.dart';
import 'package:sanga_ride/view/support/widgets/support_chat_gate.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum _LostItemChoice { messageSupport, report }

// TODO(board #418): offer the masked call to the driver here when the server allows calls after a ride is completed

Future<void> showLostItemSheet(BuildContext context, {required String rideId}) async {
  final choice = await showSangaSheet<_LostItemChoice>(
    isFrosted: true,
    context: context,
    builder: (sheetContext) => SangaStatusContent(
      status: SangaStatus.question,
      icon: Icons.work_outline_rounded,
      title: LostItemCopy.sheetTitle,
      message: LostItemCopy.sheetMessage,
      action: SangaButton.primary(
        label: LostItemCopy.reportItem,
        onPressed: () => Navigator.of(sheetContext).pop(_LostItemChoice.report),
      ),
      secondary: SangaButton.outline(
        label: LostItemCopy.messageSupport,
        onPressed: () => Navigator.of(sheetContext).pop(_LostItemChoice.messageSupport),
      ),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case _LostItemChoice.report:
      await context.push(HistoryRoutes.lostItemOf(rideId));
    case _LostItemChoice.messageSupport:
      await openSupportChat(context, tripId: rideId);
    case null:
      break;
  }
}
