import 'package:flutter/material.dart';
import 'package:sanga_ride/core/format/clock_formats.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptRefundsCard extends StatelessWidget {
  const ReceiptRefundsCard({super.key, required this.notes});

  final List<ReceiptCreditNote> notes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        for (final note in notes)
          SangaDetailList(
            title: 'Refund ${note.number}',
            rows: [
              SangaDetailRow(icon: Icons.undo_rounded, label: 'Amount', value: note.amount.format()),
              if (note.reason != null) SangaDetailRow(icon: Icons.notes_rounded, label: 'Reason', value: note.reason!),
              if (note.destinationLabel != null)
                SangaDetailRow(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Sent to',
                  value: note.destinationLabel!,
                ),
              if (note.issuedAt != null)
                SangaDetailRow(
                  icon: Icons.event_rounded,
                  label: 'Date',
                  value: ClockFormats.weekdayDate(note.issuedAt!),
                ),
            ],
          ),
      ],
    );
  }
}
