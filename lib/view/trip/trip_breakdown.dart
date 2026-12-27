part of 'trip_screen.dart';

extension _TripBreakdownFlow on _TripScreenState {
  bool _handleBreakdown(TripLoaded next) {
    final breakdown = next.trip.breakdown;
    if (breakdown == null) return false;
    final prompt = breakdown.checkInPrompt;
    if (prompt != null && !_hasCheckedIn) {
      unawaited(_askSafetyCheck(prompt));
      return true;
    }
    final rideId = breakdown.continuationRideId;
    if (rideId == null) return false;
    if (_isPaying) return true;
    if (next is TripAtDropoff && !next.trip.isPaymentSettled) return false;
    unawaited(_moveToRide(rideId));
    return true;
  }

  // TODO(board #632): ask again after a restart when the new ride or GET /me/state carries the unanswered safety check
  Future<void> _askSafetyCheck(String prompt) async {
    _isHandlingBreakdown = true;
    _popPagesAbove();
    await _checkIn(prompt);
    if (!mounted) return;
    _isHandlingBreakdown = false;
    _hasCheckedIn = true;
    _previous = const TripLoading();
    _onState(_trip.state);
  }

  Future<void> _checkIn(String prompt) async {
    while (mounted) {
      bool? answer;
      await _present(
        isDismissible: false,
        padding: SangaSheetInsets.standard,
        builder: (sheet) => PopScope(
          canPop: false,
          child: SangaStatusContent(
            status: SangaStatus.caution,
            icon: Icons.health_and_safety_outlined,
            title: prompt,
            message: 'Your driver reported an accident.',
            action: SangaButton.primary(
              label: 'I’m OK',
              onPressed: () {
                answer = true;
                Navigator.of(sheet).pop();
              },
            ),
            secondary: SangaButton.outline(
              label: 'I need help',
              onPressed: () {
                answer = false;
                Navigator.of(sheet).pop();
              },
            ),
          ),
        ),
      );
      if (!mounted) return;
      final isOk = answer;
      if (isOk == null) continue;
      final sending = _trip.answerSafetyCheck(isOk: isOk);
      if (!isOk) return SosLauncher.start(context, tripId: widget.tripId);
      if (await sending) return;
      SangaToast.show('We couldn’t send that. Give it another go.', tone: SangaToastTone.error);
    }
  }

  Future<void> _moveToRide(String rideId) async {
    _isLeaving = true;
    _closeSheet();
    // TODO(board #632): show the covered and remaining fare split when there is a design reference for it
    SangaToast.show('Your driver had to stop. We’re getting you another one.', tone: SangaToastTone.info);
    final restore = Get.find<SessionRestore>();
    final stack = await restore.retry();
    if (!mounted) return;
    final target = TripRoutes.tripOf(rideId);
    final knowsRide = stack != null && (stack.contains(target) || stack.contains(SangaRoutes.rideOffers));
    await restore.open(knowsRide ? stack : [SangaRoutes.home, target]);
  }
}
