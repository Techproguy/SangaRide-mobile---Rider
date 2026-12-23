import 'package:flutter/material.dart';
import 'package:sanga_ride/model/history/history_action.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/view/widgets/card/payment_method_icon.dart';
import 'package:sanga_ride/view/history/widgets/history_format.dart';
import 'package:sanga_ride/view/trip/widgets/receipt_vat_card.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class HistoryPaymentCards extends StatelessWidget {
  const HistoryPaymentCards({super.key, required this.detail, this.isSharing = false, this.onShare});

  final HistoryDetail detail;
  final bool isSharing;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final paidWith = detail.paidWith;
    final counterOffer = detail.counterOffer;
    final distance = detail.distanceLabel;
    final duration = detail.durationLabel;
    return Column(
      spacing: SangaSpacing.md,
      children: [
        if (detail.lines.isNotEmpty || onShare != null)
          SangaFareBreakdown(
            title: 'Fare breakdown',
            lines: [for (final line in detail.lines) SangaFareLine(line.label, line.signedAmount)],
            totalLabel: 'TOTAL PAID',
            total: detail.fare.format(),
            footer: onShare == null
                ? null
                : SangaListRow.action(
                    icon: HistoryAction.shareReceipt.icon,
                    title: HistoryAction.shareReceipt.label,
                    trailing: isSharing ? SangaListRow.spinner : SangaListRow.chevron,
                    onTap: isSharing ? null : onShare,
                  ),
          ),
        if (detail.vat case final vat?) ReceiptVatCard(vat: vat),
        SangaDetailList(
          title: 'Trip details',
          rows: [
            if (paidWith != null)
              SangaDetailRow(
                icon: PaymentMethodIcon.of(paidWith.method, groupKind: paidWith.group?.kind),
                label: 'Paid with',
                value: paidWith.label,
              ),
            if (counterOffer != null)
              SangaDetailRow(icon: Icons.swap_horiz_rounded, label: 'Counter offer', value: counterOffer.format()),
            SangaDetailRow(icon: Icons.event_rounded, label: 'Date', value: formatHistoryDate(detail.occurredAt)),
            if (distance != null) SangaDetailRow(icon: Icons.route_outlined, label: 'Distance', value: distance),
            if (duration != null) SangaDetailRow(icon: Icons.schedule_rounded, label: 'Duration', value: duration),
            SangaDetailRow(icon: Icons.tag_rounded, label: 'Reference', value: detail.reference),
          ],
        ),
      ],
    );
  }
}
