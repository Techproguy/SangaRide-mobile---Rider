import 'package:flutter/material.dart';
import 'package:sanga_ride/core/format/clock_formats.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptHeaderCard extends StatelessWidget {
  const ReceiptHeaderCard({super.key, required this.receipt});

  final TripReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final number = receipt.receiptNumber;
    final issuer = receipt.issuer;
    // TODO(board #385): show times in the ride time zone, not the device time, when receipts send it and the owner brings it back
    final issuedAt = receipt.issuedAt ?? receipt.paidAt;
    return SangaDetailList(
      title: 'Receipt',
      trailing: receipt.isRevised ? const SangaTag.neutral(label: 'Revised') : null,
      rows: [
        if (number != null) SangaDetailRow(icon: Icons.tag_rounded, label: 'Number', value: number),
        SangaDetailRow(
          icon: Icons.event_rounded,
          label: 'Date',
          value: '${ClockFormats.weekdayDate(issuedAt)}, ${ClockFormats.time(issuedAt)}',
        ),
        if (issuer != null) ...[
          SangaDetailRow(icon: Icons.business_outlined, label: 'Issued by', value: issuer.legalName),
          if (issuer.address != null)
            SangaDetailRow(icon: Icons.place_outlined, label: 'Address', value: issuer.address!),
          if (issuer.rcNumber != null)
            SangaDetailRow(icon: Icons.badge_outlined, label: 'RC number', value: issuer.rcNumber!),
          if (issuer.tin != null) SangaDetailRow(icon: Icons.badge_outlined, label: 'TIN', value: issuer.tin!),
          if (issuer.registrationNumber case final number? when number.isNotEmpty && number != issuer.rcNumber)
            SangaDetailRow(icon: Icons.badge_outlined, label: 'Registration number', value: number),
          if (issuer.email case final email? when email.isNotEmpty)
            SangaDetailRow(icon: Icons.mail_outline_rounded, label: 'Email', value: email),
        ],
        if (receipt.driverFirstName != null)
          SangaDetailRow(
            icon: Icons.person_outline_rounded,
            label: 'Driver',
            value: [receipt.driverFirstName!, ?receipt.plateNumber].join(' · '),
          ),
      ],
    );
  }
}
