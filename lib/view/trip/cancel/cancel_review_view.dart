import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/cancel/widgets/cancel_breakdown_rows.dart';
import 'package:sanga_ride/view/trip/cancel/widgets/cancel_copy.dart';
import 'package:sanga_ride/view/trip/widgets/trip_driver_header.dart';
import 'package:sanga_ride/view/trip/widgets/trip_vehicle_card.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class CancelReviewView extends StatelessWidget {
  const CancelReviewView({
    super.key,
    required this.copy,
    required this.trip,
    required this.reason,
    required this.review,
    required this.isSubmitting,
    required this.onCancel,
    required this.onKeep,
    required this.onBack,
    this.feeWas,
  });

  final CancelCopy copy;
  final Trip trip;
  final CancelReason reason;
  final CancellationReview review;
  final bool isSubmitting;
  final Money? feeWas;
  final VoidCallback onCancel;
  final VoidCallback onKeep;
  final VoidCallback onBack;

  static const EdgeInsets _cell = EdgeInsets.all(SangaSpacing.md);

  String get _cancelLabel => review.hasFee ? copy.titleWithFee(review.fee.format()) : copy.title;

  Widget _feeNotice() {
    final until = review.freeUntil;
    if (review.isFree && until != null) {
      return SangaCountdown.server(
        endsAt: until,
        builder: (context, remaining) => SangaNotice(
          message: remaining == Duration.zero ? CancelCopy.freeWindowEnded : CancelCopy.freeFor(remaining),
          tone: remaining == Duration.zero ? SangaTone.warning : SangaTone.success,
          icon: Icons.timer_outlined,
        ),
      );
    }
    if (review.isFree) {
      return const SangaNotice(message: CancelCopy.freeToCancel, tone: SangaTone.success);
    }
    if (review.hasFee && review.message == null) {
      return SangaNotice(message: CancelCopy.feeGoesToDriver(review.fee.format()), tone: SangaTone.warning);
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: copy.title,
      onBack: onBack,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: SangaSpacing.sm,
        children: [
          SangaButton.danger(label: _cancelLabel, isLoading: isSubmitting, onPressed: onCancel),
          SangaButton.muted(label: copy.keepLabel, onPressed: isSubmitting ? null : onKeep),
        ],
      ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SangaSpacing.md,
          children: [
            SangaListGroup(
              children: [
                Padding(
                  padding: _cell,
                  child: Column(
                    spacing: SangaSpacing.sm,
                    children: [
                      TripDriverHeader(driver: trip.driver),
                      TripVehicleCard(trip: trip),
                    ],
                  ),
                ),
                Padding(
                  padding: _cell,
                  child: SangaRouteSummary(
                    pickup: trip.pickup.title,
                    dropoff: trip.dropoff.title,
                    stops: [for (final stop in trip.stops) stop.title],
                  ),
                ),
                Padding(
                  padding: _cell,
                  child: CancelBreakdownRows(review: review, reason: reason),
                ),
              ],
            ),
            if (feeWas != null && feeWas != review.fee)
              SangaNotice(
                message: CancelCopy.feeChanged(feeWas!.format(), review.fee.format()),
                tone: SangaTone.warning,
              ),
            if (reason.isSafety)
              const SangaNotice(message: CancelCopy.getHelpFirst, tone: SangaTone.neutral, icon: Icons.shield_outlined),
            _feeNotice(),
            if (review.hasFee && review.message != null) SangaNotice(message: review.message!),
            if (review.hasFee && review.leavesBalanceOwed)
              SangaNotice(message: CancelCopy.owedNotice(review.owed!.format()), tone: SangaTone.warning),
          ],
        ),
      ],
    );
  }
}
