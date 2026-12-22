import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_tip_controller.dart';
import 'package:sanga_ride/core/router/history_routes.dart';
import 'package:sanga_ride/model/history/history_action.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/model/history/history_item.dart';
import 'package:sanga_ride/model/history/lost_item.dart';
import 'package:sanga_ride/view/history/lost_item_copy.dart';
import 'package:sanga_ride/view/history/widgets/history_cancellation_card.dart';
import 'package:sanga_ride/view/history/widgets/history_delivery_cards.dart';
import 'package:sanga_ride/view/history/widgets/history_payment_cards.dart';
import 'package:sanga_ride/view/history/widgets/history_rating_card.dart';
import 'package:sanga_ride/view/history/widgets/history_rebook.dart';
import 'package:sanga_ride/view/history/widgets/history_trip_card.dart';
import 'package:sanga_ride/view/history/widgets/lost_item_sheet.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_image.dart';
import 'package:sanga_ride/view/wallet/widgets/wallet_page.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show RefreshMoments;
import 'package:sanga_ride/core/router/trip_wrapup_routes.dart';
import 'package:sanga_ride/core/services/receipt_share.dart';
import 'package:sanga_ride/view/history/widgets/history_action_row.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class HistoryDetailScreen extends StatefulWidget {
  const HistoryDetailScreen({super.key, required this.id, this.kind = HistoryKind.unknown});

  final String id;
  final HistoryKind kind;

  @override
  State<HistoryDetailScreen> createState() => _HistoryDetailScreenState();
}

class _HistoryDetailScreenState extends State<HistoryDetailScreen> {
  final _history = Get.find<RideHistoryController>();
  final _tips = Get.find<TripTipController>();
  StreamSubscription<void>? _resumeSubscription;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _resumeSubscription = RefreshMoments.stream.listen((_) => unawaited(_history.refreshDetail()));
    WidgetsBinding.instance.addPostFrameCallback((_) => _history.openDetail(widget.id));
    unawaited(_tips.loadConfig());
  }

  @override
  void dispose() {
    _resumeSubscription?.cancel();
    super.dispose();
  }

  Future<void> _share(HistoryDetail detail) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      await ReceiptShare.share(detail);
    } on Object {
      if (mounted) SangaToast.show('We couldn’t share your receipt. Give it another go.', tone: SangaToastTone.error);
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  String get _pendingTitle => switch (widget.kind) {
    HistoryKind.ride => 'Ride details',
    HistoryKind.delivery => 'Delivery details',
    HistoryKind.unknown => 'Trip details',
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _history.detailStateFor(widget.id);
      final title = state is HistoryDetailLoaded && widget.kind != HistoryKind.unknown
          ? state.detail.title
          : _pendingTitle;
      return WalletPage(
        title: title,
        body: SangaRefreshList.children(
          onRefresh: _history.refreshDetail,
          children: [
            switch (state) {
              HistoryDetailLoading() => const SangaSkeleton.list(count: 3, height: 150),
              HistoryDetailFailed(:final reason) when reason.canRetry => SangaFailureMessage(
                title: reason.title,
                message: reason.message,
                onRetry: _history.reloadDetail,
              ),
              HistoryDetailFailed(:final reason) => SangaFailureMessage(
                title: reason.title,
                message: reason.message,
                icon: Icons.search_off_rounded,
                retryLabel: 'Go back',
                onRetry: context.pop,
              ),
              HistoryDetailLoaded(:final detail, :final isStale) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: SangaSpacing.md,
                children: [
                  if (isStale) SangaStaleNotice(onRetry: _history.refreshDetail),
                  _body(context, detail),
                ],
              ),
            },
          ],
        ),
      );
    });
  }

  Widget _body(BuildContext context, HistoryDetail detail) {
    final vehicle = detail.vehicle;
    final cancellation = detail.cancellation;
    final delivery = detail.delivery;
    final actions = HistoryAction.availableFor(detail, tips: _tips.config);
    const promoted = [HistoryAction.shareReceipt, HistoryAction.addTip];
    final others = actions.where((action) => !promoted.contains(action)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        HistoryTripCard(
          detail: detail,
          onRebook: detail.canRebook ? () => rebookRide(context, detail.route, detail.category) : null,
        ),
        if (cancellation != null) HistoryCancellationCard(detail: detail, cancellation: cancellation),
        if (delivery != null) HistoryDeliveryCards(delivery: delivery, returnFee: detail.returnFee),
        if (detail.isCompleted) HistoryPaymentCards(detail: detail),
        if (vehicle != null)
          SangaVehicleInfo(
            image: detail.category.image,
            lines: [
              vehicle.name,
              if (vehicle.colour.isNotEmpty) '${vehicle.colourLabel} colour',
              'REG NO: ${vehicle.plateLabel}',
            ],
          ),
        if (detail.ratedStars case final stars?) HistoryRatingCard(stars: stars),
        if (LostItemRules.isEligible(detail, DateTime.now()))
          SangaSafetyChannelRow(
            icon: Icons.work_outline_rounded,
            title: LostItemCopy.rowTitle,
            subtitle: LostItemCopy.rowSubtitle,
            onTap: () => showLostItemSheet(context, rideId: detail.id),
          ),
        for (final action in actions.where(promoted.contains))
          HistoryActionRow(
            action: action,
            subtitle: action.subtitleFor(detail),
            isBusy: action == HistoryAction.shareReceipt && _isSharing,
            onTap: () {
              if (action == HistoryAction.shareReceipt) {
                unawaited(_share(detail));
              } else {
                unawaited(context.push(TripWrapUpRoutes.tipOf(detail.id)));
              }
            },
          ),
        if (others.isNotEmpty)
          SangaSafetyChannelRow(
            icon: Icons.more_horiz_rounded,
            title: 'More actions',
            subtitle: others.map((action) => action.label).join(', '),
            onTap: () => context.push(HistoryRoutes.actionsOf(detail.id)),
          ),
      ],
    );
  }
}
