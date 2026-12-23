import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_tip_controller.dart';
import 'package:sanga_ride/model/history/history_action.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/model/history/history_item.dart';
import 'package:sanga_ride/view/history/widgets/history_cancellation_card.dart';
import 'package:sanga_ride/view/history/widgets/history_delivery_cards.dart';
import 'package:sanga_ride/view/history/widgets/history_help_card.dart';
import 'package:sanga_ride/view/history/widgets/history_payment_cards.dart';
import 'package:sanga_ride/view/history/widgets/history_rating_card.dart';
import 'package:sanga_ride/view/history/widgets/history_rebook.dart';
import 'package:sanga_ride/view/history/widgets/history_trip_card.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_image.dart';
import 'package:sanga_ride/view/wallet/widgets/wallet_page.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show RefreshMoments;
import 'package:sanga_ride/core/router/router.dart';
import 'package:sanga_ride/core/router/trip_wrapup_routes.dart';
import 'package:sanga_ride/core/services/receipt_share.dart';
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
              HistoryDetailLoaded(:final detail, :final isStale, :final driverAction) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: SangaSpacing.md,
                children: [
                  if (isStale) SangaStaleNotice(onRetry: _history.refreshDetail),
                  _body(context, detail, driverAction),
                ],
              ),
            },
          ],
        ),
      );
    });
  }

  Future<void> _rate(HistoryDetail detail) async {
    if (SangaRouter.isStacked(TripWrapUpRoutes.rateOf(detail.id))) {
      return Navigator.of(context).popUntil((route) => route.isFirst || route.settings.name == TripWrapUpRoutes.rate);
    }
    await context.push(TripWrapUpRoutes.rateFromHistoryOf(detail.id));
    if (mounted) unawaited(_history.refreshDetail());
  }

  Widget _body(BuildContext context, HistoryDetail detail, HistoryDriverAction? driverAction) {
    final vehicle = detail.vehicle;
    final cancellation = detail.cancellation;
    final delivery = detail.delivery;
    final actions = HistoryAction.availableFor(detail, tips: _tips.config);
    final canShare = actions.contains(HistoryAction.shareReceipt);
    final canTip = actions.contains(HistoryAction.addTip);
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
        if (detail.isCompleted)
          HistoryPaymentCards(
            detail: detail,
            isSharing: _isSharing,
            onShare: canShare ? () => unawaited(_share(detail)) : null,
          ),
        if (vehicle != null)
          SangaVehicleInfo(
            image: detail.category.image,
            lines: [
              vehicle.name,
              if (vehicle.colour.isNotEmpty) '${vehicle.colourLabel} colour',
              'REG NO: ${vehicle.plateLabel}',
            ],
          ),
        if (detail.ratedStars != null || detail.canRate || canTip)
          HistoryRatingCard(
            stars: detail.ratedStars,
            onRate: detail.canRate ? () => unawaited(_rate(detail)) : null,
            onAddTip: canTip ? () => unawaited(context.push(TripWrapUpRoutes.tipOf(detail.id))) : null,
          ),
        HistoryHelpCard(detail: detail, actions: actions, driverAction: driverAction),
      ],
    );
  }
}
