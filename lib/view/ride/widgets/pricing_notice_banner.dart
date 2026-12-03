import 'package:flutter/material.dart';
import 'package:sanga_ride/core/format/clock_formats.dart';
import 'package:sanga_ride/model/ride/pricing_notice.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class PricingNoticeBanner extends StatelessWidget {
  const PricingNoticeBanner({super.key, required this.notice, required this.onDismiss});

  final PricingNotice notice;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final from = notice.effectiveFrom;
    return SangaNotice(
      title: notice.title,
      message: from == null ? notice.body : '${notice.body} From ${ClockFormats.dayMonth(from)}.',
      tone: SangaTone.neutral,
      icon: Icons.local_gas_station_outlined,
      actionLabel: 'Dismiss',
      onAction: onDismiss,
    );
  }
}
