import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/core/router/history_routes.dart';
import 'package:sanga_ride/core/router/support_routes.dart';
import 'package:sanga_ride/model/history/history_action.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/model/history/lost_item.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/history/lost_item_copy.dart';
import 'package:sanga_ride/view/history/widgets/lost_item_sheet.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class HistoryHelpCard extends StatelessWidget {
  const HistoryHelpCard({super.key, required this.detail, required this.actions, this.driverAction});

  final HistoryDetail detail;
  final List<HistoryAction> actions;
  final HistoryDriverAction? driverAction;

  String get _driverName {
    final profile = detail.driver?.profile;
    return profile != null && profile.hasName ? profile.firstName : 'this driver';
  }

  Future<void> _block(BuildContext context) async {
    final name = _driverName;
    final isConfirmed = await showSangaStatusSheet(
      isFrosted: true,
      context: context,
      status: SangaStatus.caution,
      icon: Icons.block_rounded,
      title: 'Block $name?',
      message: 'You won’t be matched again. You can unblock them from this screen anytime.',
      actionLabel: 'Block',
      secondaryLabel: 'Not now',
      isDestructive: true,
    );
    if (!isConfirmed) return;
    await _setBlocked(true, success: 'Done. You won’t be matched with $name again.');
  }

  Future<void> _unblock() =>
      _setBlocked(false, success: '${_driverName.capitalizeFirst} can be matched with you again.');

  Future<void> _setBlocked(bool isBlocked, {required String success}) async {
    final problem = await Get.find<RideHistoryController>().setDriverBlocked(isBlocked);
    SangaToast.show(problem?.message ?? success, tone: problem == null ? SangaToastTone.success : SangaToastTone.error);
  }

  Widget _row(HistoryAction action, VoidCallback onTap, {bool isBusy = false}) => SangaListRow.action(
    icon: action.icon,
    title: action.label,
    subtitle: action.subtitleFor(detail),
    isDestructive: action.isDestructive,
    trailing: isBusy ? SangaListRow.spinner : SangaListRow.chevron,
    onTap: isBusy ? null : onTap,
  );

  @override
  Widget build(BuildContext context) {
    final isDelivery = detail.kind.isDelivery;
    final isDriverBusy = driverAction != null;
    return SangaSectionCard(
      title: 'Help',
      children: [
        if (LostItemRules.isEligible(detail, DateTime.now()))
          SangaListRow.action(
            icon: Icons.work_outline_rounded,
            title: LostItemCopy.rowTitle,
            subtitle: LostItemCopy.rowSubtitle,
            trailing: SangaListRow.chevron,
            onTap: () => unawaited(showLostItemSheet(context, rideId: detail.id)),
          ),
        if (actions.contains(HistoryAction.reviewFare))
          _row(HistoryAction.reviewFare, () => context.push(HistoryRoutes.fareReviewOf(detail.id))),
        SangaListRow.action(
          icon: Icons.headset_mic_outlined,
          title: isDelivery ? 'Get help with this delivery' : 'Get help with this trip',
          trailing: SangaListRow.chevron,
          onTap: () => context.push(
            SupportRoutes.reportOf(context: isDelivery ? IssueContext.delivery : IssueContext.trip, tripId: detail.id),
          ),
        ),
        if (actions.contains(HistoryAction.blockDriver))
          _row(HistoryAction.blockDriver, () => unawaited(_block(context)), isBusy: isDriverBusy),
        if (actions.contains(HistoryAction.unblockDriver))
          _row(HistoryAction.unblockDriver, () => unawaited(_unblock()), isBusy: isDriverBusy),
      ],
    );
  }
}
