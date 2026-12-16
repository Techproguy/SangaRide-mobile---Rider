import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/support/support_help_controller.dart';
import 'package:sanga_ride/core/router/support_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/safety/widgets/dial_number.dart';
import 'package:sanga_ride/view/support/support_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<void> openSupportChat(BuildContext context, {String? ticketId, String? tripId}) async {
  final help = Get.find<SupportHelpController>();
  if (help.home is! SupportHomeLoaded) await help.loadHome();
  if (!context.mounted) return;
  final contact = switch (help.home) {
    SupportHomeLoaded(:final home) => home.contact,
    _ => null,
  };
  if (contact == null || contact.chatAvailable) {
    await context.push(SupportRoutes.chatOf(ticketId: ticketId, tripId: tripId));
    return;
  }
  await showSupportChatUnavailable(context, contact);
}

Future<void> showSupportChatUnavailable(BuildContext context, SupportContact contact) async {
  final phone = contact.phone;
  final wantsCall = await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: SangaStatus.caution,
    icon: Icons.chat_bubble_outline_rounded,
    title: SupportCopy.liveChatNotAvailable,
    message: SupportCopy.reachUsInstead(contact),
    actionLabel: phone == null ? SupportCopy.close : SupportCopy.callSupport,
    secondaryLabel: phone == null ? null : SupportCopy.close,
  );
  if (wantsCall && phone != null) await dialNumber(phone, failureMessage: SupportCopy.callFailed(phone));
}
