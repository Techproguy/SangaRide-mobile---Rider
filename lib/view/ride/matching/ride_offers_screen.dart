import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_match_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/core/router/trip_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/matching/matching_flow.dart';
import 'package:sanga_ride/view/ride/matching/searching_sheet.dart';
import 'package:sanga_ride/view/ride/matching/widgets/offer_card.dart';
import 'package:sanga_ride/view/ride/matching/widgets/searching_sheet_content.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RideOffersScreen extends StatefulWidget {
  const RideOffersScreen({super.key});

  @override
  State<RideOffersScreen> createState() => _RideOffersScreenState();
}

class _RideOffersScreenState extends State<RideOffersScreen> {
  final _match = Get.find<RideMatchController>();
  Worker? _worker;
  bool _isCancelling = false;
  bool _isAskingToLeave = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_begin()));
  }

  @override
  void dispose() {
    _worker?.dispose();
    if (_match.isConfirming) _match.leaveWhileConfirming();
    _match.stopOffersRefresh();
    super.dispose();
  }

  Future<void> _begin() async {
    await _match.resume();
    if (!mounted) return;
    _worker = ever(_match.stateRx, _onState);
    _onState(_match.state);
  }

  void _onState(RideMatchState state) {
    if (!mounted) return;
    if (state is MatchOffersReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_match.loadOffers());
      });
    } else if (state is MatchBrowsing) {
      _match.startOffersRefresh();
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(SangaRoutes.home);
    }
  }

  Future<void> _leave() async {
    if (!_match.isLive) return _close();
    if (_match.isConfirming) return _leaveWhileConfirming();
    if (_match.isConfirmUnclear) {
      _match.leaveUnclear();
      return context.go(SangaRoutes.home);
    }
    _isAskingToLeave = true;
    final shouldStop = await showSangaPromptSheet(
      isFrosted: true,
      context: context,
      icon: Icons.close_rounded,
      title: 'Stop looking?',
      message: 'If you go back, we’ll cancel this request and these drivers will be gone.',
      actionLabel: 'Yes, go back',
      dismissLabel: 'Stay here',
    );
    _isAskingToLeave = false;
    if (!shouldStop || !mounted) return;
    _match.abandon();
    _close();
  }

  Future<void> _accept(DriverOffer offer) async {
    if (_match.isConfirming) return;
    final held = _match.holding;
    if (held?.offerId == offer.id) return _confirm();
    if (_match.isConfirmUnclear) return _askToFinishFirstDriver();
    if (held != null) unawaited(_match.releaseHold());
    final shownFare = offer.counterOffer ?? offer.fare ?? Get.find<RideRequestController>().price;
    if (!await _match.hold(offer) || !mounted || _isAskingToLeave) return;
    final fare = _match.holding?.fare;
    if (fare == null) return;
    if (shownFare != null && fare != shownFare) {
      SangaToast.show('The price changed. Check it before you accept.', tone: SangaToastTone.warning);
      return;
    }
    await _confirm();
  }

  void _askToFinishFirstDriver() => SangaToast.show(
    'Your first driver may already be booked. Tap Accept on them again to check.',
    tone: SangaToastTone.warning,
  );

  void _ignore(DriverOffer offer) {
    if (_match.isConfirming) return;
    if (_match.isConfirmUnclear) return _askToFinishFirstDriver();
    if (_match.holding != null) unawaited(_match.releaseHold());
    unawaited(_match.ignore(offer));
  }

  Future<void> _expireHold() async {
    if (_match.isConfirming || _match.isConfirmUnclear || _match.state is! MatchHolding) return;
    await _match.expireHold();
  }

  void _leaveWhileConfirming() {
    SangaToast.show('We’re still confirming. Your trip will show on Home.', tone: SangaToastTone.info);
    context.go(SangaRoutes.home);
  }

  Future<void> _confirm() async {
    final isDelivery = Get.find<RideRequestController>().tripType == TripType.delivery;
    final isConfirmed = await _match.confirm();
    final state = _match.state;
    if (!isConfirmed) {
      if (mounted &&
          state is MatchHolding &&
          !_match.isConfirmUnclear &&
          !state.hold.holdExpiresAt.isAfter(DateTime.now())) {
        unawaited(_expireHold());
      }
      return;
    }
    if (state is! MatchConfirmed) return;
    SangaToast.show(isDelivery ? 'Delivery accepted' : 'Ride accepted', tone: SangaToastTone.success);
    if (mounted) context.go(TripRoutes.tripOf(state.trip.tripId));
  }

  Future<void> _cancelSearch() async {
    if (_isCancelling) return;
    setState(() => _isCancelling = true);
    await _match.cancelRequest();
    if (mounted) setState(() => _isCancelling = false);
  }

  @override
  Widget build(BuildContext context) {
    return SangaBackScope(
      canPop: false,
      onBack: _leave,
      child: SangaPageLayout(
        title: 'Available drivers',
        onBack: _leave,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: searchingSheetOpen,
            builder: (context, isSheetOpen, _) => Obx(() => _body(context, isSheetOpen: isSheetOpen)),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, {required bool isSheetOpen}) {
    final state = _match.state;
    if (isSheetOpen && state is MatchSearching) return const SizedBox.shrink();
    return switch (state) {
      MatchBrowsing() => _buildOffers(context, state),
      MatchOffersLoading() ||
      MatchOffersReady() ||
      MatchResuming() ||
      MatchStarting() => const SangaSkeleton.list(count: 3, height: 150),
      MatchOffersFailed(:final problem) => SangaFailureMessage(
        title: 'We couldn’t load your drivers',
        message: problem.message,
        onRetry: _match.loadOffers,
      ),
      MatchSearching(:final request, :final isReconnecting) => Padding(
        padding: const EdgeInsets.only(top: SangaSpacing.xl),
        child: SearchingSheetContent(
          steps: request.stepLabels,
          doneCount: request.stepsDone,
          continueAt: null,
          isReconnecting: isReconnecting,
          isCancelling: _isCancelling,
          onCancel: _cancelSearch,
          onContinue: () {},
        ),
      ),
      MatchAwaitingApproval() => const SangaEmptyMessage(
        title: 'Waiting for approval',
        message: 'An admin has to say yes before this ride goes out. We’ll carry on the moment they do.',
      ),
      MatchNoDriver() => SangaEmptyMessage(
        title: MatchFailure.noDriverFound.title,
        message: MatchFailure.noDriverFound.message,
        actionLabel: SangaCommonCopy.backToHome,
        onAction: _close,
      ),
      MatchFailed(:final reason) => SangaFailureMessage(
        title: reason.title,
        message: reason.message,
        retryLabel: 'Check again',
        onRetry: _match.recheck,
      ),
      MatchCancelled() || MatchIdle() || MatchBlocked() || MatchScheduled() || MatchConfirmed() => SangaEmptyMessage(
        title: 'This request has ended',
        message: 'Start a new one whenever you’re ready.',
        actionLabel: SangaCommonCopy.backToHome,
        onAction: () => context.go(SangaRoutes.home),
      ),
    };
  }

  Widget _buildOffers(BuildContext context, MatchBrowsing state) {
    if (state.rows.isEmpty) {
      return SangaEmptyMessage(
        title: 'No more offers yet',
        message: 'Want us to keep looking? We’ll send your request out again.',
        actionLabel: 'Keep searching',
        onAction: () => startMatching(context, replacingOffers: true),
      );
    }
    final acceptingId = state is MatchOffersListed ? state.acceptingOfferId : null;
    final held = state is MatchHolding ? state.hold : null;
    final isConfirming = _match.isConfirming;
    return Column(
      children: [
        for (final row in state.rows)
          OfferCard(
            key: ValueKey(row.offer.id),
            offer: row.offer,
            isLeaving: row.isLeaving,
            isAccepting: acceptingId == row.offer.id || (isConfirming && held?.offerId == row.offer.id),
            isBusy: acceptingId != null || isConfirming,
            hold: held?.offerId == row.offer.id ? held : null,
            onExpired: () => unawaited(_expireHold()),
            onIgnore: () => _ignore(row.offer),
            onAccept: () => unawaited(_accept(row.offer)),
          ),
        if (isConfirming) SangaBusyEscape(onClose: _leaveWhileConfirming),
      ],
    );
  }
}
