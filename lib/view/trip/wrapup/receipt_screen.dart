import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/core/router/history_routes.dart';
import 'package:sanga_ride/controller/rider/trip/trip_receipt_controller.dart';
import 'package:sanga_ride/core/services/receipt_share.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride/view/trip/widgets/booking_line.dart';
import 'package:sanga_ride/view/trip/widgets/receipt_vat_card.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/receipt_delivery_card.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/receipt_header_card.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/receipt_paid_with.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/receipt_refunds_card.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/receipt_route_map.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/receipt_route_card.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/wrapup_async_body.dart';
import 'package:sanga_ride/view/wallet/widgets/wallet_page.dart';
import 'package:sanga_ride/view/widgets/feedback/refresh_feedback.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum _Export { pdf, share }

class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({super.key, required this.tripId});

  final String tripId;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final _receipt = Get.find<TripReceiptController>();

  @override
  void initState() {
    super.initState();
    unawaited(_receipt.open(widget.tripId));
  }

  _Export? _exporting;

  Future<void> _export(_Export kind, Future<void> Function() run) async {
    if (_exporting != null) return;
    setState(() => _exporting = kind);
    try {
      await run();
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  Widget _icon(_Export kind, IconData icon) => SangaBusySwap(
    isBusy: _exporting == kind,
    idle: Icon(icon, color: SangaColors.textPrimary),
    busy: const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
  );

  Future<void> _share(TripReceipt receipt) async {
    try {
      await ReceiptShare.shareTrip(widget.tripId, receipt);
    } catch (_) {
      SangaToast.show('We couldn’t share your receipt. Give it another go.', tone: SangaToastTone.error);
    }
  }

  Future<void> _downloadPdf(TripReceipt receipt) async {
    try {
      await ReceiptShare.sharePdf(widget.tripId, fileName: receipt.receiptNumber);
    } catch (_) {
      SangaToast.show('We couldn’t download your receipt. Give it another go.', tone: SangaToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _receipt.state;
      return WalletPage(
        title: state is ReceiptLoaded && state.receipt.isDelivery ? 'Delivery receipt' : 'Trip receipt',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Download PDF',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 41, height: 41),
              icon: _icon(_Export.pdf, Icons.picture_as_pdf_outlined),
              onPressed: state is ReceiptLoaded
                  ? () => unawaited(_export(_Export.pdf, () => _downloadPdf(state.receipt)))
                  : null,
            ),
            IconButton(
              tooltip: 'Share receipt',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 41, height: 41),
              icon: _icon(_Export.share, Icons.ios_share_rounded),
              onPressed: state is ReceiptLoaded
                  ? () => unawaited(_export(_Export.share, () => _share(state.receipt)))
                  : null,
            ),
          ],
        ),
        body: SangaRefreshList.children(
          onRefresh: () => refreshWithFeedback(_receipt.refreshContent),
          children: [
            WrapUpAsyncBody(
              isLoading: state is ReceiptLoading,
              failure: switch (state) {
                ReceiptFailed(:final reason) => WrapUpFailure(
                  title: reason.title,
                  message: reason.message,
                  onRetry: reason.canRetry ? _receipt.reload : null,
                ),
                ReceiptLoading() || ReceiptLoaded() => null,
              },
              skeletonHeights: const [150, 160, 80],
              builder: (context) => state is ReceiptLoaded
                  ? _ReceiptBody(tripId: widget.tripId, receipt: state.receipt)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    });
  }
}

class _ReceiptBody extends StatelessWidget {
  const _ReceiptBody({required this.tripId, required this.receipt});

  final String tripId;
  final TripReceipt receipt;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: SangaSpacing.md,
      children: [
        if (BookingLine.of(receipt.booking) case final lines when lines.isNotEmpty)
          Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: SangaSpacing.sm, children: lines),
        ReceiptHeaderCard(receipt: receipt),
        if (receipt.routeMapUrl case final url?) ReceiptRouteMap(url: url),
        ReceiptRouteCard(receipt: receipt),
        if (receipt.delivery case final ReceiptDelivery delivery) ReceiptDeliveryCard(delivery: delivery),
        SangaFareBreakdown(
          title: 'Fare breakdown',
          lines: [for (final line in receipt.lines) SangaFareLine(line.label, line.signedAmount)],
          totalLabel: receipt.paidWith.isOwed ? 'TOTAL OWED' : 'TOTAL PAID',
          total: receipt.total.format(),
        ),
        if (receipt.creditNotes.isNotEmpty) ReceiptRefundsCard(notes: receipt.creditNotes),
        if (receipt.vat case final vat?) ReceiptVatCard(vat: vat),
        ReceiptPaidWith(paidWith: receipt.paidWith, paidAt: receipt.paidAt),
        SangaListGroup(
          children: [
            SangaListRow.action(
              icon: Icons.headset_mic_outlined,
              title: receipt.isDelivery ? 'Help with this delivery' : 'Help with this trip',
              trailing: SangaListRow.chevron,
              onTap: () => context.push(HistoryRoutes.detailOf(tripId)),
            ),
          ],
        ),
      ],
    );
  }
}
