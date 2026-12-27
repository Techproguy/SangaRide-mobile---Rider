part of 'trip_screen.dart';

const EdgeInsets _sheetPadding = EdgeInsets.all(SangaSpacing.gutter);

extension _TripSheets on _TripScreenState {
  Future<void> _present({
    required WidgetBuilder builder,
    bool isDismissible = true,
    EdgeInsets padding = _sheetPadding,
    bool scrolls = false,
  }) async {
    _closeSheet();
    if (!mounted) return;
    await showSangaSheet<void>(
      isFrosted: true,
      context: context,
      isDismissible: isDismissible,
      enableDrag: isDismissible,
      padding: padding,
      scrolls: scrolls,
      builder: builder,
    );
  }

  void _openDetailsCheck() {
    final trip = _trip.trip;
    if (trip == null) return;
    unawaited(
      _present(
        scrolls: true,
        builder: (_) => Obx(
          () => DetailsCheckSheet(
            trip: trip,
            unreadCount: _trip.unreadCount,
            isConfirming: _trip.isConfirmingDetails.value,
            onCall: () => _call(trip),
            onMessage: _openChat,
            onConfirm: _trip.confirmDetails,
            onReport: _openReport,
          ),
        ),
      ),
    );
  }

  Future<void> _showPin(Trip initial) {
    var latest = initial;
    return _present(
      scrolls: true,
      builder: (sheet) {
        _pinRoute = ModalRoute.of(sheet);
        return Obx(() {
          if (_trip.state case TripVerifying(:final trip)) latest = trip;
          return PinSheet(
            trip: latest,
            isRefreshing: _trip.isRefreshingPin.value,
            onRefresh: _trip.refreshPin,
            onExpired: () => unawaited(_trip.pollNow()),
          );
        });
      },
    );
  }

  void _openReport() {
    unawaited(
      _present(
        scrolls: true,
        builder: (_) => Obx(
          () => ReportSheet(
            isReporting: _trip.isReporting.value,
            onReport: _trip.reportIssue,
            onDismiss: _closeSheet,
            onSafety: _openSafety,
          ),
        ),
      ),
    );
  }

  void _showAuthenticated() {
    _closeSheet();
    unawaited(HapticFeedback.mediumImpact());
    SangaToast.show('Ride authenticated', tone: SangaToastTone.success);
  }

  Future<void> _startPickupConfirmation(Trip trip) async {
    _closeSheet();
    if (trip.deliveryPhase != DeliveryPhase.confirmPickup || !mounted) return;
    await context.push(DeliveryLiveRoutes.confirmPickupOf(trip.id));
  }

  Future<void> _showPickedUp() async {
    if (!mounted) return;
    _closeSheet();
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) {
      _trip.announce(TripNotice.packagePickedUp);
      return;
    }
    await _present(
      isDismissible: false,
      padding: SangaSheetInsets.standard,
      builder: (_) => PopScope(
        canPop: false,
        child: SangaStatusContent(
          status: SangaStatus.success,
          title: 'Package picked up',
          message: 'Make your payment and your driver will be on their way.',
          action: SangaButton.primary(label: 'Make payment', onPressed: _makePayment),
        ),
      ),
    );
  }

  Future<void> _showRefused(DeliveryRefusal refusal) {
    return _present(
      isDismissible: false,
      padding: SangaSheetInsets.standard,
      builder: (_) => PopScope(
        canPop: false,
        child: DeliveryRefusedContent(refusal: refusal, onHome: _goHome),
      ),
    );
  }

  Future<void> _showCancelled(Trip trip, TripCancelReason reason) {
    return _present(
      isDismissible: false,
      padding: SangaSheetInsets.standard,
      builder: (_) => PopScope(
        canPop: false,
        child: reason.offersRematch && !trip.isDelivery && trip.dropoff != null
            ? Obx(() => _rematchContent(trip, reason))
            : SangaStatusContent(
                status: reason.didNotHappen ? SangaStatus.failure : SangaStatus.caution,
                title: reason.title,
                message: trip.cancellationMessage ?? reason.messageFor(trip.cancellationFee),
                action: SangaButton.primary(label: SangaCommonCopy.backToHome, onPressed: _goHome),
              ),
      ),
    );
  }

  Widget _rematchContent(Trip trip, TripCancelReason reason) {
    return SangaStatusContent(
      status: SangaStatus.failure,
      title: reason.title,
      message: trip.cancellationMessage ?? reason.messageFor(trip.cancellationFee),
      action: SangaButton.primary(
        // TODO(board #392): call POST /rides/{id}/rematch to keep the locked price when it is live and the owner brings it back
        label: 'Find another driver',
        isLoading: _ride.isRestoring,
        onPressed: () => unawaited(_findAnotherDriver(trip)),
      ),
      secondary: SangaButton.muted(label: SangaCommonCopy.backToHome, onPressed: _goHome),
    );
  }

  Future<void> _findAnotherDriver(Trip trip) async {
    final dropoff = trip.dropoff;
    if (dropoff == null) return;
    final isReady = await _ride.restoreRoute(
      pickup: trip.pickup.toPlace(),
      stops: [for (final stop in trip.stops) stop.toPlace()],
      dropoff: dropoff.toPlace(),
      category: trip.rideType,
    );
    if (!mounted) return;
    if (!isReady) return SangaToast.show('We couldn’t set that up. Give it another go.', tone: SangaToastTone.error);
    _isLeaving = true;
    _closeSheet();
    final paidWith = trip.payment?.method;
    if (paidWith != null) _ride.choosePayment(paidWith);
    final keepsPayment = paidWith != null && _ride.paymentFor(_ride.price).method == paidWith;
    if (keepsPayment && _ride.price == trip.fare.total) {
      await startMatching(context);
      final match = Get.find<RideMatchController>().state;
      final needsReview =
          match is MatchFailed &&
          (match.reason == MatchFailure.quoteExpired ||
              match.reason == MatchFailure.owed ||
              match.reason.isWalletShort);
      if (!mounted || !needsReview) return;
    } else {
      SangaToast.show('Check the price and payment, then book.', tone: SangaToastTone.info);
    }
    context.pushReplacement(SangaRoutes.rideReview);
  }
}
