import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/cancel/widgets/cancel_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class CancelFeeNotice extends StatelessWidget {
  const CancelFeeNotice({super.key, required this.review, this.isBeforeReason = false});

  final CancellationReview review;
  final bool isBeforeReason;

  @override
  Widget build(BuildContext context) {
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
      return SangaNotice(
        message: isBeforeReason ? CancelCopy.freeUntilReason : CancelCopy.freeToCancel,
        tone: SangaTone.success,
      );
    }
    if (!review.hasFee) return const SizedBox.shrink();
    final fee = review.fee.format();
    return SangaNotice(
      message: isBeforeReason ? CancelCopy.feeMayApply(fee) : CancelCopy.feeGoesToDriver(fee),
      tone: SangaTone.warning,
    );
  }
}
