part of 'trip_screen.dart';

extension _TripBreakdownFlow on _TripScreenState {
  Future<void> _handleBreakdown(TripBreakdown breakdown) async {
    _isHandlingBreakdown = true;
    _popPagesAbove();
    final prompt = breakdown.checkInPrompt;
    if (prompt != null) await _checkIn(prompt);
    final next = breakdown.continuationRideId;
    if (next != null && mounted) await _showContinuation(breakdown);
    if (!mounted) return;
    _isHandlingBreakdown = false;
    _hasHandledBreakdown = true;
    if (next != null) return _moveToRide(next);
    _previous = const TripLoading();
    _onState(_trip.state);
  }

  Future<void> _checkIn(String prompt) async {
    while (mounted) {
      var isOk = true;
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
            action: SangaButton.primary(label: 'I’m OK', onPressed: () => Navigator.of(sheet).pop()),
            secondary: SangaButton.outline(
              label: 'I need help',
              onPressed: () {
                isOk = false;
                Navigator.of(sheet).pop();
              },
            ),
          ),
        ),
      );
      if (!mounted) return;
      final sending = _trip.answerSafetyCheck(isOk: isOk);
      if (!isOk) return SosLauncher.start(context, tripId: widget.tripId);
      if (await sending) return;
      SangaToast.show('We couldn’t send that. Give it another go.', tone: SangaToastTone.error);
    }
  }

  Future<void> _showContinuation(TripBreakdown breakdown) {
    final covered = breakdown.coveredFare;
    final remaining = breakdown.remainingFare;
    return _present(
      isDismissible: false,
      padding: SangaSheetInsets.standard,
      builder: (sheet) => PopScope(
        canPop: false,
        child: SangaStatusContent(
          status: SangaStatus.caution,
          icon: Icons.car_crash_outlined,
          title: 'Your trip was stopped',
          message: [
            'We’re getting another driver to take you the rest of the way.',
            if (covered != null && remaining != null)
              'You pay ${covered.format()} for the distance so far and ${remaining.format()} for what’s left.',
          ].join(' '),
          action: SangaButton.primary(label: 'Continue', onPressed: () => Navigator.of(sheet).pop()),
        ),
      ),
    );
  }

  Future<void> _moveToRide(String rideId) async {
    _isLeaving = true;
    _closeSheet();
    final restore = Get.find<SessionRestore>();
    final stack = await restore.retry();
    if (!mounted) return;
    final target = TripRoutes.tripOf(rideId);
    final knowsRide = stack != null && (stack.contains(target) || stack.contains(SangaRoutes.rideOffers));
    await restore.open(knowsRide ? stack : [SangaRoutes.home, target]);
  }
}
