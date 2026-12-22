part of 'ride_request_controller.dart';

extension RideRequestPayload on RideRequestController {
  Map<String, dynamic> assistanceJsonFor(RideOption? target) {
    final request = target?.isAssist ?? false ? assistance : null;
    return {
      'assistance': ?request?.toJson(),
      if (request != null || preferences.serviceAnimal) 'assistanceConsent': true,
    };
  }

  Map<String, dynamic> get assistanceJson => assistanceJsonFor(option);

  Map<String, dynamic> get bookingJson => {
    'tripType': tripType.code,
    'timing': timing.name,
    if (scheduledAt case final at?) ...{'scheduledFor': at.toUtc().toIso8601String(), 'timezone': at.timeZoneName},
    if (repeatRule case final rule?) 'repeat': rule.toJson(),
    if (tripType == TripType.hourly && hours != null) ...{
      'hourlyDurationMin': hours! * Duration.minutesPerHour,
      'stayWithMe': staysWithRider,
      'hourly': {'durationMin': hours! * Duration.minutesPerHour, 'stayWithMe': staysWithRider},
    },
    if (tripType == TripType.intercity) ...{
      'fromCityId': fromCity?.id,
      'toCityId': toCity?.id,
      'intercity': {
        'fromCityId': fromCity?.id,
        'toCityId': toCity?.id,
        'departAt': ?scheduledAt?.toUtc().toIso8601String(),
      },
    },
    if (waitMinutes case final minutes? when tripType.needsReturn) 'roundTrip': {'waitMinutes': minutes},
    if (airportBooking case final booking? when tripType == TripType.airport) 'airport': booking.toJson(),
    if (deliveryBooking case final booking? when tripType == TripType.delivery) 'delivery': booking.toJson(),
  };

  Map<String, dynamic>? _deliveryPayload() {
    final pickup = this.pickup;
    final dropoff = this.dropoff;
    final booking = deliveryBooking;
    final rideClassId = option?.id ?? availableOptions.firstOrNull?.id;
    if (pickup == null || dropoff == null || booking == null || rideClassId == null) return null;
    return {
      'quoteId': booking.quoteId,
      'rideClassId': rideClassId,
      'kind': 'delivery',
      'tripType': TripType.oneWay.code,
      'timing': 'now',
      'pickup': pickup.toLocationJson(),
      'stops': [for (final stop in stops) stop.toLocationJson()],
      'dropoff': dropoff.toLocationJson(),
      'pricingOption': PricingOption.standard.code,
      ...Get.find<RideForController>().rideFor.bookingJson,
      'package': booking.toPackageJson(),
    };
  }

  Map<String, dynamic>? requestPayload() {
    if (tripType == TripType.delivery) return _deliveryPayload();
    final pickup = this.pickup;
    final dropoff = this.dropoff;
    final option = this.option;
    final pricing = this.pricing;
    final price = this.price;
    if (pickup == null || dropoff == null || option == null || pricing == null || price == null) return null;
    return {
      'quoteId': ?estimate?.quoteId,
      'rideClassId': option.id,
      'pickup': pickup.toLocationJson(),
      'stops': [for (final stop in stops) stop.toLocationJson()],
      'dropoff': dropoff.toLocationJson(),
      'preferences': preferences.toJson(),
      ...assistanceJson,
      // TODO(board #328): drop rememberAssistance and save the help needs to the profile when the server confirms the field
      if (assistance?.remember ?? false) 'rememberAssistance': true,
      'pricingOption': pricing.code,
      if (pricing == PricingOption.fairFare) 'offeredFare': price.major,
      ...Get.find<RideForController>().rideFor.bookingJson,
      ...bookingJson,
    };
  }

  Future<Map<String, dynamic>?> lockedRequestPayload() async {
    _priceLockFailed = false;
    _priceChanged = false;
    if (tripType == TripType.delivery && options.isEmpty) await loadOptions();
    final payload = requestPayload();
    if (payload == null) return null;
    if (tripType == TripType.delivery) {
      return {...payload, 'paymentMethod': await _paymentMethodFor(deliveryBooking?.fare)};
    }
    final terms = {...payload}..remove('quoteId');
    final signature = jsonEncode(terms);
    final shown = price;
    if (_lockedTerms != signature || _lockedPrice != shown) {
      final quote = await _quoteFor(terms);
      final quoteId = quote?.quoteId;
      if (quote == null || quoteId == null) {
        _priceLockFailed = true;
        return null;
      }
      if (_showNewPrice(quote, shown)) return null;
      _lockedTerms = signature;
      _lockedPrice = shown;
      _lockedQuoteId = quoteId;
      _lockedPaymentMethod = await _paymentMethodFor(shown);
    }
    return {...payload, 'quoteId': _lockedQuoteId, 'paymentMethod': _acceptedMethod(_lockedPaymentMethod)};
  }

  bool _showNewPrice(FareEstimate quote, Money? shown) {
    final option = this.option;
    final pricing = this.pricing;
    if (option == null || pricing == null || pricing.isNegotiated) return false;
    if ((quote.priceOf(pricing) ?? quote.total) == shown) return false;
    forgetLockedQuote();
    _estimate.value = quote;
    _optionFares[option.id] = quote.total;
    _priceChanged = true;
    return true;
  }

  String? _acceptedMethod(String? code) {
    final method = PaymentMethod.tryFromCode(code);
    return method == null ? code : PaymentPolicy.current.resolve(method).code;
  }

  Future<String> _paymentMethodFor(Money? fare) async {
    // TODO(board #289): drop the wallet method for group rides when the server returns payer and picks it on POST /rides
    if (Get.find<RideForController>().rideFor.chargesGroupWallet) return PaymentMethod.wallet.code;
    // TODO(board #270): drop the local wallet-or-cash choice when estimate returns paymentMethods[] with walletCovers
    if (!PaymentPolicy.current.walletEnabled) return PaymentPolicy.current.resolve(PaymentMethod.cash).code;
    final wallet = Get.find<WalletController>();
    if (wallet.state is! WalletLoaded) await wallet.open();
    final balance = wallet.balance;
    final covers = fare != null && balance != null && balance >= fare;
    return PaymentPolicy.current.resolve(covers ? PaymentMethod.wallet : PaymentMethod.cash).code;
  }

  void forgetLockedQuote() {
    _lockedTerms = null;
    _lockedPrice = null;
    _lockedQuoteId = null;
    _lockedPaymentMethod = null;
  }

  Future<FareEstimate?> _quoteFor(Map<String, dynamic> terms) async {
    try {
      final response = await _api.post(AppEndpoints.rideEstimate, data: terms, suppressErrorToast: true);
      return FareEstimate.fromJson((response.data as Map)['data']);
    } catch (e) {
      log('quote lock failed: $e');
      return null;
    }
  }

  Future<ScheduleOutcome?> scheduleBooking() async {
    if (isScheduling || !isScheduledBooking) return null;
    _isScheduling.value = true;
    try {
      final payload = await lockedRequestPayload();
      if (payload == null) {
        if (priceChanged) return const ScheduleRejected(BookingProblem.quoteExpired);
        return ScheduleRejected(priceLockFailed ? BookingProblem.priceNotLocked : BookingProblem.unknown);
      }
      final mutation = _scheduleMutationFor(payload);
      final result = await mutation.start();
      return switch (result) {
        MutationDone<ScheduledBooking>(:final value) => _scheduled(value),
        MutationRejected<ScheduledBooking>(:final error) => _scheduleRejection(error),
        MutationFailed<ScheduledBooking>(:final error) => ScheduleRejected(BookingProblem.of(error)),
        MutationUnknown<ScheduledBooking>() => const ScheduleUnconfirmed(),
        MutationIdle<ScheduledBooking>() ||
        MutationRunning<ScheduledBooking>() ||
        MutationChecking<ScheduledBooking>() => const ScheduleUnconfirmed(),
      };
    } finally {
      _isScheduling.value = false;
    }
  }

  ScheduleOutcome _scheduled(ScheduledBooking booking) {
    forgetLockedQuote();
    return ScheduleSucceeded(booking);
  }

  ScheduleOutcome _scheduleRejection(ApiException error) {
    final problem = BookingProblem.of(error);
    if (problem == BookingProblem.quoteExpired) {
      _estimate.value = null;
      forgetLockedQuote();
    }
    return ScheduleRejected(problem);
  }

  Mutation<ScheduledBooking> _scheduleMutationFor(Map<String, dynamic> payload) {
    final signature = jsonEncode(payload);
    final existing = _scheduleMutation;
    if (existing != null && _scheduleSignature == signature) return existing;
    existing?.dispose();
    _scheduleSignature = signature;
    return _scheduleMutation = Mutation<ScheduledBooking>(
      intent: IdempotencyIntent.scheduleRide,
      run: (key) async {
        final response = await _api.post(AppEndpoints.rideRequests, data: payload, key: key, suppressErrorToast: true);
        final series = JsonReader.of(response.dataMap).objectOrNull('series');
        if (series == null) return ScheduledBooking.fromJson(response.dataMap);
        final first = repeatRule?.firstRideAfter(DateTime.now()) ?? DateTime.now();
        return ScheduledBooking(id: series.str('id'), scheduledAt: first);
      },
    );
  }
}
