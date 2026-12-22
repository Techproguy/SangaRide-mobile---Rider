part of 'trip_screen.dart';

extension _TripPanels on _TripScreenState {
  Widget _flightLine(TripState state) {
    final airport = switch (state) {
      TripEnRoute(:final trip) || TripArrived(:final trip) || TripVerifying(:final trip) => trip.airport,
      TripAuthenticated(:final trip) => trip.airport,
      _ => null,
    };
    if (airport == null) return const SizedBox.shrink();
    return TripFlightLine(
      airport: airport,
      onTap: () => unawaited(context.push(BookingRoutes.flightTrackingOf(widget.tripId, isTrip: true))),
    );
  }

  Widget _mapControls(TripState state) {
    if (!_isLive(state)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(SangaSpacing.gutter, 0, SangaSpacing.gutter, SangaSpacing.md),
      child: Align(
        alignment: Alignment.centerRight,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: SangaSpacing.sm,
          children: [
            ListenableBuilder(
              listenable: _camera,
              builder: (context, _) => AnimatedSwitcher(
                duration: SangaMotion.quick,
                child: !_camera.isFree
                    ? const SizedBox.shrink()
                    : SangaMapButton(
                        icon: const Icon(Icons.navigation_rounded, color: SangaColors.primary, size: 24),
                        tooltip: 'Recenter on your ride',
                        onPressed: _recenter,
                      ),
              ),
            ),
            SangaMapButton(
              icon: const Icon(Icons.shield_outlined, color: SangaColors.primary, size: 24),
              tooltip: 'Safety',
              onPressed: _openSafety,
            ),
          ],
        ),
      ),
    );
  }

  Widget _deliveryPanel(Trip trip, TripDelivery delivery, DeliveryPhase phase) {
    return DeliveryTripPanel(
      trip: trip,
      delivery: delivery,
      phase: phase,
      unreadCount: _trip.unreadCount,
      actions: DeliveryPanelActions(
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
        onShare: () => unawaited(shareTrip(trip.id, isDelivery: true)),
        onReportIssue: _openDeliveryIssue,
        onCancel: _openCancel,
        onConfirmDetails: _openDetailsCheck,
        onShowPin: () => unawaited(_showPin(trip)),
        onReportMismatch: _openReport,
        onConfirmPickup: _openConfirmPickup,
        onMakePayment: _makePayment,
        onSeeDetails: _openDetails,
        onSeeProof: _openProof,
      ),
    );
  }

  String _carLine(Trip trip) {
    final vehicle = trip.vehicle;
    final car = [vehicle.colourLabel, vehicle.make, vehicle.model].where((part) => part.isNotEmpty).join(' ');
    final line = [if (vehicle.plate.isNotEmpty) vehicle.plateLabel, if (car.isNotEmpty) car].join(' · ');
    return line.isEmpty ? trip.driver.name : line;
  }

  Widget _enRoutePeek(Trip trip) {
    SangaSheetPeek peek(String title) =>
        SangaSheetPeek(trailing: _peekMessages(), title: title, subtitle: _carLine(trip));
    final etaAt = trip.etaAt;
    if (etaAt == null) return peek('Your driver is on the way');
    return SangaCountdown(endsAt: etaAt, builder: (context, remaining) => peek(TripEtaLine.arrivalTitleFor(remaining)));
  }

  Widget? _peek(TripState state) {
    if (state case TripLoaded(:final trip) when trip.delivery != null) return null;
    return switch (state) {
      TripEnRoute(:final trip) => _enRoutePeek(trip),
      TripArrived(:final trip) => SangaSheetPeek(
        trailing: _peekMessages(),
        title: 'Your driver is at the pickup',
        subtitle: _carLine(trip),
        action: SangaButton.primary(label: 'Confirm details', onPressed: _openDetailsCheck),
      ),
      TripVerifying(:final trip) => SangaSheetPeek(
        trailing: _peekMessages(),
        title: 'Share your PIN to start the ride',
        subtitle: _carLine(trip),
        action: SangaButton.primary(label: 'Show trip PIN', onPressed: () => unawaited(_showPin(trip))),
      ),
      TripInProgress(:final trip) => SangaSheetPeek(
        trailing: _peekMessages(),
        title: 'On the way to drop off',
        subtitle: trip.dropoff.title,
      ),
      TripAtDropoff(:final trip) when trip.isPaymentSettled => SangaSheetPeek(
        trailing: _peekMessages(),
        title: TripPaymentWaitCopy.title,
        subtitle: trip.payment!.waitingMessage,
      ),
      TripAtDropoff(:final trip) => SangaSheetPeek(
        trailing: _peekMessages(),
        title: 'You’ve arrived at your drop off',
        subtitle: trip.dropoff.title,
        action: SangaButton.primary(label: 'Complete ride', onPressed: _makePayment),
      ),
      _ => null,
    };
  }

  Widget _peekMessages() => Obx(() => SangaPeekMessageButton(unreadCount: _trip.unreadCount, onPressed: _openChat));

  Widget _panel(TripState state) {
    if (state case TripLoaded(:final trip)) {
      final delivery = trip.delivery;
      final phase = trip.deliveryPhase;
      if (delivery != null && phase != null) return _deliveryPanel(trip, delivery, phase);
    }
    return switch (state) {
      TripLoading() || TripCompleted() => const TripLoadingPanel(),
      TripUpdating(:final trip) || TripRematching(:final trip) => TripUpdatingPanel(
        unreadCount: _trip.unreadCount,
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
      ),
      TripFailed(:final reason) => _failedPanel(reason),
      TripEnRoute(:final trip) => EnRoutePanel(
        trip: trip,
        unreadCount: _trip.unreadCount,
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
        onAddStops: _openAddStops,
        onChangeDestination: _openChangeDestination,
        onCancel: trip.booking.canManage && trip.canCancel ? _openCancel : null,
      ),
      TripArrived(:final trip) => ArrivedPanel(
        trip: trip,
        unreadCount: _trip.unreadCount,
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
        onConfirmDetails: _openDetailsCheck,
        onAddStops: _openAddStops,
        onChangeDestination: _openChangeDestination,
        onCancel: trip.booking.canManage && trip.canCancel ? _openCancel : null,
      ),
      TripVerifying(:final trip) => VerifyingPanel(
        trip: trip,
        unreadCount: _trip.unreadCount,
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
        onShowPin: () => unawaited(_showPin(trip)),
        onReport: _openReport,
        onAddStops: _openAddStops,
        onChangeDestination: _openChangeDestination,
        onCancel: trip.booking.canManage && trip.canCancel ? _openCancel : null,
      ),
      TripAuthenticated(:final trip) => AuthenticatedPanel(
        trip: trip,
        unreadCount: _trip.unreadCount,
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
        onMakePayment: _makePayment,
      ),
      TripInProgress(:final trip) => ActiveRidePanel(
        trip: trip,
        unreadCount: _trip.unreadCount,
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
        onShare: () => unawaited(shareTrip(trip.id)),
        onAddStops: _openAddStops,
        onChangeDestination: _openChangeDestination,
        onExtend: _openExtend,
        onEndHere: _openEndHere,
        onEndHourly: _endHourly,
        isEndingHourly: _products.isEndingHourly.value,
        onCancel: trip.booking.canManage && trip.canCancel ? _openCancel : null,
        action: SangaButton.primary(label: 'See details', onPressed: _openDetails),
      ),
      TripAtDropoff(:final trip) => ActiveRidePanel(
        trip: trip,
        unreadCount: _trip.unreadCount,
        onCall: () => _call(trip),
        onMessage: _openChat,
        onSafety: _openSafety,
        onShare: () => unawaited(shareTrip(trip.id)),
        onAddStops: _openAddStops,
        onChangeDestination: _openChangeDestination,
        onExtend: _openExtend,
        onEndHere: _openEndHere,
        onEndHourly: _endHourly,
        isEndingHourly: _products.isEndingHourly.value,
        onCancel: trip.booking.canManage && trip.canCancel ? _openCancel : null,
        action: trip.isPaymentSettled
            ? TripPaymentWait(payment: trip.payment!)
            : SangaButton.primary(label: 'Complete ride', onPressed: _makePayment),
      ),
      TripCancelled(:final reason, :final trip) => TripEndedPanel(
        reason: reason,
        message: trip.cancellationMessage,
        cancellationFee: trip.cancellationFee,
        feePayer: trip.feePayer,
        onHome: _goHome,
      ),
      TripRefused(:final trip) => TripEndedPanel(
        reason: TripCancelReason.packageRefused,
        message: trip.cancellationMessage,
        onHome: _goHome,
      ),
      TripReturned(:final trip) => TripEndedPanel(
        reason: TripCancelReason.deliveryReturned,
        message: trip.cancellationMessage,
        returnFee: trip.returnFee,
        onHome: _goHome,
      ),
    };
  }

  Widget _failedPanel(TripLoadFailure reason) {
    final saved = LastTripStore.read();
    if (!reason.canRetry || saved == null || saved.tripId != widget.tripId) {
      return TripFailedPanel(reason: reason, onRetry: _trip.retryLoad, onHome: _goHome);
    }
    return Obx(
      () => LastTripPanel(
        trip: saved,
        isRetrying: _trip.isRetryingLoad.value,
        onRetry: _trip.retryLoad,
        onSafety: _openSafety,
        onCall: (number) => unawaited(dialNumber(number, failureMessage: CallCopy.phoneAppFailed)),
      ),
    );
  }

  Widget _overlays(TripState state) {
    final isHandedOver = state is TripLoaded && state.trip.deliveryPhase == DeliveryPhase.handedOver;
    final hasToast = state is TripArrived || isHandedOver || _trip.notice != null || _trip.eventMessage != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(SangaSpacing.gutter, SangaSpacing.sm, SangaSpacing.gutter, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: SangaSpacing.sm,
          children: [
            if (!_isLive(state)) SangaMapButton.back(onPressed: _goHome),
            if (state is TripArrived)
              SangaMapToast(
                message: 'Your driver has arrived',
                detail: state.trip.isDelivery
                    ? 'Check their details before you hand over the package'
                    : 'Check their details before you share your trip PIN',
              ),
            if (isHandedOver) const SangaMapToast(message: 'Package handed over to recipient'),
            if (_trip.notice case final notice?) SangaMapToast(message: notice.message),
            if (_trip.eventMessage case final message?)
              SangaMapToast(icon: Icons.info_outline_rounded, message: message),
            if (_trip.isReconnecting)
              const SangaMapToast(icon: Icons.sync_rounded, message: 'Reconnecting. Showing your last update.')
            else if (!hasToast)
              const OfflineNotice(padding: EdgeInsets.zero),
          ],
        ),
      ),
    );
  }
}
