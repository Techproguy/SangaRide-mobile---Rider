import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/trip/trip_rating_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_receipt_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_tip_controller.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/core/router/trip_wrapup_routes.dart';
import 'package:sanga_ride/model/ride/ride_match.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/rating_comment_field.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/rating_driver_header.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/rating_tag_wrap.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/tip_picker.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/wrapup_async_body.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show SkippedRatings;
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RateScreen extends StatefulWidget {
  const RateScreen({super.key, required this.tripId, this.returnsBack = false});

  final String tripId;
  final bool returnsBack;

  @override
  State<RateScreen> createState() => _RateScreenState();
}

class _RateScreenState extends State<RateScreen> {
  final _receipt = Get.find<TripReceiptController>();
  final _rating = Get.find<TripRatingController>();
  final _tips = Get.find<TripTipController>();
  final _comment = TextEditingController();
  var _isRated = false;

  @override
  void initState() {
    super.initState();
    _rating.open(widget.tripId);
    _comment.text = _rating.state.rating.comment;
    _tips.open(widget.tripId);
    unawaited(_receipt.open(widget.tripId));
    unawaited(_tips.loadConfig());
  }

  @override
  void dispose() {
    if (!_isRated) unawaited(SkippedRatings.add(widget.tripId));
    _comment.dispose();
    super.dispose();
  }

  void _leave() => widget.returnsBack ? context.pop() : context.go(SangaRoutes.home);

  Future<void> _submit(OfferDriver driver) async {
    if (!_isRated) {
      final isDone = await _rating.submit();
      if (!isDone || !mounted) return;
      setState(() => _isRated = true);
    }
    final tip = _tips.canOffer(_receipt.receipt) ? _tips.amount : null;
    if (tip != null && !await _tips.send() && _tips.state is! TipSent) return;
    if (!mounted) return;
    SangaToast.show(
      tip == null ? 'Thanks for rating ${driver.firstName}' : 'Thanks. Your tip is on its way to ${driver.firstName}.',
      tone: SangaToastTone.success,
    );
    _leave();
  }

  String _sendLabel(Money? tip) {
    if (tip == null) return _isRated ? 'Done' : 'Send rating';
    return _isRated ? 'Send ${tip.format()} tip again' : 'Send rating and ${tip.format()} tip';
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final receiptState = _receipt.state;
      final ratingState = _rating.state;
      final tags = _rating.tags;
      final driver = receiptState is ReceiptLoaded ? receiptState.receipt.driver : null;
      final isSubmitting = ratingState is RatingSubmitting || _tips.isSending;
      final isClosed = ratingState is RatingClosed;
      final receipt = _receipt.receipt;
      final canTip = driver != null && _tips.canOffer(receipt);
      final tip = canTip ? _tips.amount : null;
      final isOverLimit = canTip && TipPicker.overLimit(_tips) != null;
      return SangaPageLayout(
        title: 'Rate your driver',
        footer: Column(
          spacing: SangaSpacing.xs,
          children: [
            if (isClosed)
              SangaButton.primary(label: 'Done', onPressed: _leave)
            else ...[
              SangaButton.primary(
                label: _sendLabel(tip),
                isLoading: isSubmitting,
                onPressed: driver != null && ratingState.rating.hasStars && !isOverLimit ? () => _submit(driver) : null,
              ),
              SangaTextAction(label: 'Skip', onPressed: isSubmitting ? null : _leave, isMuted: true),
            ],
          ],
        ),
        children: [
          WrapUpAsyncBody(
            isLoading: receiptState is ReceiptLoading,
            failure: switch (receiptState) {
              ReceiptFailed(:final reason) => WrapUpFailure(
                title: reason.title,
                message: reason.message,
                onRetry: reason.canRetry ? _receipt.reload : null,
              ),
              ReceiptLoading() || ReceiptLoaded() => null,
            },
            skeletonHeights: const [96, 24, 44, 120],
            builder: (context) => driver == null
                ? const SizedBox.shrink()
                : _RateBody(
                    driver: driver,
                    isDelivery: receiptState is ReceiptLoaded && receiptState.receipt.isDelivery,
                    state: ratingState,
                    isSent: _isRated,
                    tipReceipt: canTip ? receipt : null,
                    receipt: receipt,
                    onViewReceipt: () => context.push(TripWrapUpRoutes.receiptOf(widget.tripId)),
                    tags: tags,
                    comment: _comment,
                    onStars: _rating.setStars,
                    onTag: _rating.toggleTag,
                    onComment: _rating.setComment,
                    onRetry: () => _submit(driver),
                  ),
          ),
        ],
      );
    });
  }
}

class _RateBody extends StatelessWidget {
  const _RateBody({
    required this.driver,
    required this.isDelivery,
    required this.state,
    required this.isSent,
    required this.tipReceipt,
    required this.receipt,
    required this.onViewReceipt,
    required this.tags,
    required this.comment,
    required this.onStars,
    required this.onTag,
    required this.onComment,
    required this.onRetry,
  });

  final OfferDriver driver;
  final bool isDelivery;
  final RatingState state;
  final bool isSent;
  final TripReceipt? tipReceipt;
  final TripReceipt? receipt;
  final VoidCallback onViewReceipt;
  final List<RatingTag> tags;
  final TextEditingController comment;
  final ValueChanged<int> onStars;
  final ValueChanged<RatingTag> onTag;
  final ValueChanged<String> onComment;
  final VoidCallback onRetry;

  static const double _starSize = 50;

  @override
  Widget build(BuildContext context) {
    final rating = state.rating;
    final isLocked = isSent || state is RatingSubmitting || state is RatingClosed;
    final tipReceipt = this.tipReceipt;
    final receipt = this.receipt;
    return Column(
      spacing: SangaSpacing.lg,
      children: [
        RatingDriverHeader(driver: driver, isDelivery: isDelivery),
        Column(
          spacing: SangaSpacing.sm,
          children: [
            Text(isDelivery ? 'How did it go?' : 'How was your ride?', style: SangaTextStyles.label),
            IgnorePointer(
              ignoring: isLocked,
              child: SangaStarInput(value: rating.stars, onChanged: onStars, size: _starSize),
            ),
          ],
        ),
        AnimatedSize(
          duration: SangaMotion.morph,
          curve: SangaMotion.springBlock,
          alignment: Alignment.topCenter,
          child: rating.hasStars && tags.isNotEmpty
              ? IgnorePointer(
                  ignoring: isLocked,
                  child: RatingTagWrap(
                    tags: [
                      for (final tag in tags)
                        if (tag.isOfferedFor(rating.stars) && (!isDelivery || tag.suitsDelivery)) tag,
                    ],
                    selected: rating.tags,
                    onToggle: onTag,
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        RatingCommentField(controller: comment, onChanged: onComment, isEnabled: !isLocked),
        if (tipReceipt != null) ...[
          Column(
            spacing: SangaSpacing.xxs,
            children: [
              Text('Add a tip', style: SangaTextStyles.label),
              Text('100% goes to ${driver.firstName}', style: SangaTextStyles.tileSubtitle),
            ],
          ),
          TipPicker(receipt: tipReceipt),
        ],
        if (receipt != null)
          SangaListGroup(
            children: [
              SangaListRow.action(
                icon: Icons.receipt_long_outlined,
                title: receipt.paidWith.isOwed ? 'Total owed' : 'Total paid',
                subtitle: 'View receipt',
                trailing: Text(receipt.total.format(), style: SangaTextStyles.cardValue),
                onTap: onViewReceipt,
              ),
            ],
          ),
        if (state is RatingClosed)
          const SangaInlineMessage(
            icon: Icons.event_busy_rounded,
            tone: SangaMessageTone.warning,
            title: RatingClosed.title,
            message: RatingClosed.message,
          ),
        if (state is RatingFailed)
          SangaInlineMessage(
            icon: Icons.cloud_off_rounded,
            tone: SangaMessageTone.warning,
            title: RatingFailed.title,
            message: RatingFailed.message,
            actionLabel: 'Try again',
            onAction: onRetry,
          ),
      ],
    );
  }
}
