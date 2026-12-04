import 'package:flutter/material.dart';
import 'package:sanga_ride/controller/rider/trip/add_stop_copy.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class StopQuoteView extends StatelessWidget {
  const StopQuoteView({
    super.key,
    required this.quote,
    required this.notice,
    required this.isApplying,
    required this.onConfirm,
    required this.onKeep,
    required this.onBack,
    required this.onExpired,
  });

  final RouteQuote quote;
  final RouteReviewNotice? notice;
  final bool isApplying;
  final VoidCallback onConfirm;
  final VoidCallback onKeep;
  final VoidCallback onBack;
  final VoidCallback onExpired;

  static String _clock(Duration left) {
    final minutes = left.inMinutes;
    final seconds = left.inSeconds % Duration.secondsPerMinute;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final cleared = quote.clearedWarning;
    final destination = quote.destinationName;
    return SangaPageLayout(
      title: 'New price',
      onBack: onBack,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: SangaSpacing.sm,
        children: [
          SangaButton.primary(label: 'Confirm new price', isLoading: isApplying, onPressed: onConfirm),
          SangaButton.muted(label: 'Keep my route', onPressed: isApplying ? null : onKeep),
        ],
      ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SangaSpacing.md,
          children: [
            if (notice case final notice?)
              SangaNotice(message: notice.message, tone: SangaTone.neutral, icon: Icons.info_outline_rounded),
            Text(quote.headline, textAlign: TextAlign.center, style: SangaTextStyles.tileSubtitleLarge),
            if (destination != null && quote.changeTypes.contains('change_destination'))
              Text('New destination: $destination', textAlign: TextAlign.center, style: SangaTextStyles.cardSubtitle),
            if (cleared != null) SangaNotice(message: cleared, tone: SangaTone.warning, icon: Icons.warning_amber_rounded),
            SangaFareBreakdown(
              title: 'Price',
              lines: [for (final line in quote.lines) SangaFareLine(line.label, line.amount.format())],
              totalLabel: 'NEW TOTAL',
              total: quote.newTotal.format(),
            ),
            for (final note in quote.notes)
              SangaNotice(message: note, tone: SangaTone.neutral, icon: Icons.schedule_rounded),
            SangaCountdown.server(
              endsAt: quote.expiresAt,
              onFinished: onExpired,
              builder: (context, left) => Text(
                left == Duration.zero ? 'Updating…' : AddStopCopy.priceHeldFor(_clock(left)),
                textAlign: TextAlign.center,
                style: SangaTextStyles.cardSubtitle,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
