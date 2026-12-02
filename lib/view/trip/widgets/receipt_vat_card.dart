import 'package:flutter/material.dart';
import 'package:sanga_ride/model/trip/receipt_vat.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptVatCard extends StatelessWidget {
  const ReceiptVatCard({super.key, required this.vat});

  final ReceiptVat vat;

  @override
  Widget build(BuildContext context) {
    return SangaFareBreakdown(
      title: 'Tax invoice',
      lines: [for (final line in vat.lines) SangaFareLine(line.label, line.value)],
      totalLabel: ReceiptVat.grossLabel.toUpperCase(),
      total: vat.gross.format(),
    );
  }
}
