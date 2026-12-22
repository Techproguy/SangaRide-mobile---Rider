import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/fare_review_controller.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/core/router/safety_routes.dart';
import 'package:sanga_ride/core/router/trip_wrapup_routes.dart';
import 'package:sanga_ride/model/history/fare_review.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/model/trip/wrapup/payment.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class FareReviewScreen extends StatefulWidget {
  const FareReviewScreen({super.key, required this.id});

  final String id;

  @override
  State<FareReviewScreen> createState() => _FareReviewScreenState();
}

class _FareReviewScreenState extends State<FareReviewScreen> {
  final _review = Get.find<FareReviewController>();
  final _history = Get.find<RideHistoryController>();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _review.open(widget.id);
    WidgetsBinding.instance.addPostFrameCallback((_) => _history.openDetail(widget.id));
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool _choosesDestination(HistoryDetail? detail) =>
      SangaRegion.current == SangaRegion.ng && detail?.paidWith?.method != PaymentMethod.cash;

  Future<void> _submit(HistoryDetail? detail) => _review.submit(choosesDestination: _choosesDestination(detail));

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _review.state;
      final detailState = _history.detailStateFor(widget.id);
      final detail = detailState is HistoryDetailLoaded ? detailState.detail : null;
      if (state is FareReviewDone) return _result(context, state);
      return SangaPageLayout(
        title: 'Review fare or fees',
        subtitle: 'Tell us what looks wrong and we’ll take another look.',
        footer: SangaButton.primary(
          label: 'Send review',
          isLoading: state is FareReviewSubmitting,
          onPressed: _review.canSubmit && detail != null ? () => unawaited(_submit(detail)) : null,
        ),
        children: [
          if (detailState is HistoryDetailFailed)
            SangaFailureMessage(
              title: 'We couldn’t load this trip',
              message: 'Check your connection and try again.',
              onRetry: _history.reloadDetail,
            )
          else
            _form(state, detail),
        ],
      );
    });
  }

  Widget _form(FareReviewState state, HistoryDetail? detail) {
    if (_review.isLoadingReasons && _review.reasons.isEmpty) return const SangaSkeleton.list(count: 5, height: 56);
    if (_review.reasonsFailed) {
      return SangaFailureMessage(
        title: 'We couldn’t load the reasons',
        message: 'Check your connection and try again.',
        onRetry: _review.loadReasons,
      );
    }
    final message = state is FareReviewEditing ? state.message : null;
    final isLocked = state is FareReviewSubmitting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        SangaListGroup(
          children: [
            for (final reason in _review.reasons)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md),
                child: _ReasonRow(
                  label: reason.label,
                  isSelected: _review.reason?.code == reason.code,
                  onTap: () => _review.selectReason(reason),
                ),
              ),
          ],
        ),
        SangaTextArea(
          label: 'Add a note (optional)',
          controller: _note,
          hintText: 'A few words is plenty',
          maxLength: FareReviewController.maxNoteLength,
          isEnabled: !isLocked,
          onChanged: _review.setNote,
        ),
        if (_choosesDestination(detail)) _destinations(isLocked),
        if (message != null) SangaNotice(message: message),
      ],
    );
  }

  Widget _destinations(bool isLocked) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: SangaSpacing.sm,
      children: [
        const SangaSectionHeader('Refund to'),
        for (final destination in RefundDestination.values)
          SangaOptionCard(
            leading: SangaIconBadge(
              child: Icon(
                destination == RefundDestination.wallet
                    ? Icons.account_balance_wallet_outlined
                    : Icons.credit_card_outlined,
              ),
            ),
            title: destination.label,
            subtitle: destination.timing,
            isSelected: _review.destination == destination,
            onTap: isLocked ? null : () => _review.selectDestination(destination),
          ),
      ],
    );
  }

  Widget _result(BuildContext context, FareReviewDone done) {
    final result = done.result;
    final refund = result.refund;
    final (icon, title, message) = switch (result.status) {
      FareReviewStatus.refunded when refund != null => (
        Icons.check_circle_outline_rounded,
        '${refund.amount.format()} refunded to ${refund.destinationLabel}',
        result.message ?? 'Your refund is on its way.',
      ),
      FareReviewStatus.refunded => (Icons.check_circle_outline_rounded, 'Refunded', result.message ?? ''),
      FareReviewStatus.noChange => (Icons.info_outline_rounded, 'No change', result.message ?? ''),
      FareReviewStatus.inReview => (
        Icons.schedule_rounded,
        'We’ll reply within 24 hours',
        [?result.message, if (result.caseId != null) 'Case reference: ${result.caseId}'].join('\n'),
      ),
    };
    return SangaPageLayout(
      title: 'Review fare or fees',
      footer: Column(
        spacing: SangaSpacing.sm,
        children: [
          if (result.status == FareReviewStatus.refunded)
            SangaButton.primary(
              label: 'View credit note',
              onPressed: () => unawaited(context.push(TripWrapUpRoutes.receiptOf(widget.id))),
            ),
          if (done.askedForMoney)
            SangaButton.muted(
              label: 'Are you safe? Open Safety',
              onPressed: () => unawaited(context.push(SafetyRoutes.centreOf(tripId: widget.id))),
            ),
          SangaButton.muted(label: 'Done', onPressed: context.pop),
        ],
      ),
      children: [SangaEmptyMessage(icon: icon, title: title, message: message)],
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.label, required this.isSelected, required this.onTap});

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      button: true,
      excludeSemantics: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: SangaSpacing.md),
          child: Row(
            spacing: SangaSpacing.md,
            children: [
              Expanded(child: Text(label, style: SangaTextStyles.cardTitle)),
              SangaRadio(isSelected: isSelected),
            ],
          ),
        ),
      ),
    );
  }
}
