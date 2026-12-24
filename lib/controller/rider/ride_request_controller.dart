import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/controller/rider/trip/add_stop_copy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/booking_endpoints.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/controller/rider/wallet_controller.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/core/storage/draft_keys.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/booking.dart';
import 'package:sanga_ride/model/ride/ride_load_problem.dart';
import 'package:sanga_ride/model/ride/ride_payment.dart';
import 'package:sanga_ride/model/wallet/wallet.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

part 'ride_request_payload.dart';
part 'ride_request_route.dart';

class RideRequestController extends GetxController {
  static const Duration catalogLifetime = Duration(minutes: 10);

  final _api = Get.find<ApiService>();
  final _estimateEpoch = Epoch();
  StreamSubscription<void>? _resumeSubscription;
  DateTime? _optionsLoadedAt;
  DateTime? _catalogLoadedAt;
  Mutation<ScheduledBooking>? _scheduleMutation;
  String? _scheduleSignature;
  String? _lockedTerms;
  String? _lockedQuoteId;
  Money? _lockedPrice;
  bool _priceLockFailed = false;
  bool _priceChanged = false;

  bool get priceLockFailed => _priceLockFailed;

  bool get priceChanged => _priceChanged;
  final Rxn<PaymentMethod> _chosenPayment = Rxn<PaymentMethod>();
  final Rxn<({PaymentMethod method, Money? fare})> _heldPayment = Rxn();
  final RxBool _hasUnconfirmedSchedule = false.obs;

  final Rxn<Place> _pickup = Rxn<Place>();
  final Rxn<Place> _dropoff = Rxn<Place>();
  final RxList<Place> _stops = <Place>[].obs;
  final Rx<TripType> _tripType = TripType.oneWay.obs;
  final RxList<RideOption> _options = <RideOption>[].obs;
  final RxnString _optionId = RxnString();
  final Rx<RidePreferences> _preferences = const RidePreferences().obs;
  final Rxn<AssistRequest> _assistance = Rxn<AssistRequest>();
  final Rxn<PricingOption> _pricing = Rxn<PricingOption>();
  final Rxn<Money> _fairFareOffer = Rxn<Money>();
  final Rxn<FareEstimate> _estimate = Rxn<FareEstimate>();
  final RxMap<String, Money> _optionFares = <String, Money>{}.obs;
  final RxBool _isLoadingOptionFares = false.obs;
  RideLoadProblem? _optionFaresProblem;
  String? _optionFaresKey;
  final Rx<RideTiming> _timing = RideTiming.now.obs;
  final Rxn<DateTime> _scheduledAt = Rxn<DateTime>();
  final RxBool _isLoadingOptions = false.obs;
  final Rxn<RideLoadProblem> _optionsProblem = Rxn<RideLoadProblem>();
  final RxBool _isEstimating = false.obs;
  final Rxn<RideLoadProblem> _estimateProblem = Rxn<RideLoadProblem>();
  final RxnString _notServiceableMessage = RxnString();
  final RxBool _isRestoring = false.obs;
  final Rxn<RepeatRule> _repeatRule = Rxn<RepeatRule>();
  final RxnInt _waitMinutes = RxnInt();
  final RxnInt _hours = RxnInt();
  final RxBool _staysWithRider = true.obs;
  final RxBool _isScheduling = false.obs;
  final Rx<BookingCatalogState> _catalog = Rx<BookingCatalogState>(const CatalogLoading());
  final Rxn<AirportBooking> _airport = Rxn<AirportBooking>();
  final Rxn<DeliveryBooking> _delivery = Rxn<DeliveryBooking>();

  Place? get pickup => _pickup.value;

  Place? get dropoff => _dropoff.value;

  List<Place> get stops => _stops;

  TripType get tripType => _tripType.value;

  List<RideOption> get options => _options;

  List<RideOption> get availableOptions => [
    for (final option in _options)
      if (option.isAvailable) option,
  ];

  RideOption? get option => _options.firstWhereOrNull((option) => option.id == _optionId.value);

  RidePreferences get preferences => _preferences.value;

  AssistRequest? get assistance => _assistance.value;

  PricingOption? get pricing => _pricing.value;

  Money? get fairFareOffer => _fairFareOffer.value;

  FairFareProblem? get fairFareProblem {
    final offer = fairFareOffer;
    final range = estimate?.fairFare;
    return offer == null || range == null ? null : range.problemFor(offer);
  }

  FareEstimate? get estimate => _estimate.value;

  RideTiming get timing => _timing.value;

  DateTime? get scheduledAt => _scheduledAt.value;

  List<RxInterface<Object?>> get timingChanges => [_timing, _scheduledAt, _repeatRule];

  bool get isLoadingOptions => _isLoadingOptions.value;

  bool get optionsFailed => _optionsProblem.value != null;

  RideLoadProblem? get optionsProblem => _optionsProblem.value;

  bool get isEstimating => _isEstimating.value;

  RideLoadProblem? get estimateProblem => _estimateProblem.value;

  String? get notServiceableMessage => _notServiceableMessage.value;

  bool get isRestoring => _isRestoring.value;

  RepeatRule? get repeatRule => _repeatRule.value;

  int? get waitMinutes => _waitMinutes.value;

  RoundTripWaitRule get roundTripWait => rules?.roundTripWait ?? RoundTripWaitRule.standard;

  int? get hours => _hours.value ?? hourlyCatalog?.presets.firstOrNull?.hours;

  bool get staysWithRider => _staysWithRider.value;

  bool get isScheduling => _isScheduling.value;

  BookingCatalogState get catalog => _catalog.value;

  AirportBooking? get airportBooking => _airport.value;

  DeliveryBooking? get deliveryBooking => _delivery.value;

  Money? get payableFare => tripType == TripType.delivery ? deliveryBooking?.fare : price;

  bool get hasUnconfirmedSchedule => _hasUnconfirmedSchedule.value;

  void choosePayment(PaymentMethod method) {
    _heldPayment.value = null;
    _chosenPayment.value = method;
    unawaited(SessionStorage.drafts.write(DraftKeys.paymentMethod, {'method': method.code}));
  }

  PaymentMethod? get _rememberedPayment {
    final code = SessionStorage.drafts.read(DraftKeys.paymentMethod)?['method'];
    return PaymentMethod.values.where((method) => method.code == code).firstOrNull;
  }

  RidePayment paymentFor(Money? fare) {
    final policy = PaymentPolicy.current;
    final rideFor = Get.find<RideForController>().rideFor;
    // TODO(board #289): drop the wallet method for group rides when the server returns payer and picks it on POST /rides
    if (rideFor.chargesGroupWallet) {
      final isOwnWallet = estimate?.policy?.usesOwnWallet ?? false;
      final method = policy.resolve(PaymentMethod.wallet);
      return RidePayment(
        method: method,
        group: isOwnWallet || method != PaymentMethod.wallet ? null : rideFor.kind,
        groupName: rideFor is RideForFamily ? rideFor.member.groupName : null,
        balance: isOwnWallet ? Get.find<WalletController>().balance : null,
      );
    }
    // TODO(board #270): drop the local wallet-or-cash choice when estimate returns paymentMethods[] with walletCovers
    if (!policy.walletEnabled) return RidePayment(method: policy.resolve(PaymentMethod.cash));
    final wallet = Get.find<WalletController>();
    final state = wallet.state;
    final balance = wallet.balance;
    final shortfall = fare != null && balance != null && balance < fare ? fare - balance : null;
    final covers = fare != null && balance != null && shortfall == null;
    final fallback = policy.resolve(covers ? PaymentMethod.wallet : PaymentMethod.cash);
    final offered = policy.only([PaymentMethod.wallet, PaymentMethod.cash]);
    final held = _heldPayment.value;
    final picked = _chosenPayment.value ?? (held != null && held.fare == fare ? held.method : null);
    final remembered = _rememberedPayment;
    final needsBalance = remembered == PaymentMethod.wallet && !covers;
    final chosen = picked ?? (needsBalance ? null : remembered);
    final method = chosen != null && offered.contains(chosen) ? chosen : fallback;
    return RidePayment(
      method: method,
      choices: {...offered, method}.toList(),
      balance: balance,
      shortfall: shortfall,
      isChecking: chosen == null && state is WalletLoading,
      isBalanceUnknown: state is WalletFailed,
    );
  }

  bool fitsGroup(RideOption option) {
    final booking = airportBooking;
    return tripType != TripType.airport || booking == null || option.maxSeats >= booking.passengers;
  }

  BookingCatalog? get readyCatalog => switch (catalog) {
    CatalogReady(:final catalog) => catalog,
    CatalogLoading() || CatalogFailed() => null,
  };

  BookingRules? get rules => readyCatalog?.rules;

  int? get maxStops => rules?.maxStops;

  Future<BookingRules?> ensureRules() async {
    if (rules == null) await loadCatalog();
    return rules;
  }

  @override
  void onInit() {
    super.onInit();
    _resumeSubscription = AppLifecycle.instance.onResume.listen((_) => _expireCatalogs());
  }

  @override
  void onClose() {
    _resumeSubscription?.cancel();
    _scheduleMutation?.dispose();
    super.onClose();
  }

  void _expireCatalogs() {
    _optionsLoadedAt = null;
    _catalogLoadedAt = null;
  }

  bool _isFresh(DateTime? loadedAt) => loadedAt != null && DateTime.now().difference(loadedAt) < catalogLifetime;

  String priceLabel(RideOption option) {
    if (tripType == TripType.hourly) return rateLabel(option);
    return _optionFares[option.id]?.format() ?? rateLabel(option);
  }

  String get _fareRouteKey => [
    for (final place in [pickup, ...stops, dropoff]) place?.coordinates?.toString() ?? '',
    tripType.name,
    jsonEncode(preferences.toJson()),
  ].join('|');

  Future<void> loadOptionFares() async {
    final pickup = this.pickup;
    final dropoff = this.dropoff;
    if (pickup == null || dropoff == null || tripType == TripType.hourly || availableOptions.isEmpty) return;
    final key = _fareRouteKey;
    if (key != _optionFaresKey) {
      _optionFaresKey = key;
      _optionFares.clear();
      _notServiceableMessage.value = null;
    } else if (_isLoadingOptionFares.value) {
      return;
    }
    final missing = availableOptions.where((option) => !_optionFares.containsKey(option.id)).toList();
    _isLoadingOptionFares.value = missing.isNotEmpty;
    if (missing.isEmpty) return;
    await _fetchOptionFares(missing, key, pickup, dropoff);
    final unpriced = missing.where((option) => !_optionFares.containsKey(option.id)).toList();
    if (unpriced.isNotEmpty && _optionFaresKey == key && notServiceableMessage == null) {
      await _fetchOptionFares(unpriced, key, pickup, dropoff);
    }
    if (_optionFaresKey == key) _isLoadingOptionFares.value = false;
  }

  Future<void> _fetchOptionFares(List<RideOption> missing, String key, Place pickup, Place dropoff) async {
    await Future.wait([
      for (final option in missing)
        _api
            .post(
              AppEndpoints.rideEstimate,
              data: {
                'rideClassId': option.id,
                'pickup': pickup.toLocationJson(),
                'dropoff': dropoff.toLocationJson(),
                'stops': [for (final stop in stops) stop.toLocationJson()],
                'preferences': preferences.toJson(),
                ...assistanceJsonFor(option),
                ...bookingJson,
              },
              suppressErrorToast: true,
            )
            .then((response) {
              if (_optionFaresKey != key) return;
              _optionFares[option.id] = FareEstimate.fromJson((response.data as Map)['data']).total;
            })
            .catchError((Object e) {
              log('option fare failed: $e');
              if (_optionFaresKey != key) return;
              _optionFaresProblem = RideLoadProblem.of(e);
              _noteServiceability(e);
            }),
    ]);
  }

  RideLoadProblem? get optionFaresProblem => _optionFaresProblem;

  bool get hasMissingFares =>
      !_isLoadingOptionFares.value &&
      _optionFaresKey != null &&
      tripType != TripType.hourly &&
      availableOptions.any((option) => !_optionFares.containsKey(option.id));

  bool isPricing(RideOption option) =>
      _isLoadingOptionFares.value && tripType != TripType.hourly && !_optionFares.containsKey(option.id);

  String rateLabel(RideOption option) {
    final hourly = tripType == TripType.hourly ? readyCatalog?.hourly[option.category]?.hourlyRate : null;
    return hourly == null ? SangaMoney.perDistance(option.pricePerKm) : SangaMoney.perHourOf(hourly);
  }

  City? cityOf(Place? place) {
    final cities = readyCatalog?.intercity.cities;
    return cities == null ? null : City.nearest(cities, place?.coordinates);
  }

  City? get fromCity => cityOf(pickup);

  City? get toCity => cityOf(dropoff);

  HourlyCatalog? get hourlyCatalog {
    final category = option?.category;
    return category == null ? null : readyCatalog?.hourly[category];
  }

  Money? get hourlyRate => hourlyCatalog?.hourlyRate;

  bool get isScheduledBooking => timing.isScheduled || tripType.isAlwaysScheduled;

  bool get isReadyToReview => switch (tripType) {
    TripType.oneWay => timing != RideTiming.later || scheduledAt != null,
    TripType.roundTrip => waitMinutes != null && (timing != RideTiming.later || scheduledAt != null),
    TripType.hourly => timing != RideTiming.later || scheduledAt != null,
    TripType.intercity => scheduledAt != null,
    TripType.airport => airportBooking != null,
    TripType.delivery => deliveryBooking != null,
  };

  bool get hasRoute => pickup != null && dropoff != null;

  bool get canAddStop {
    final limit = maxStops;
    return hasRoute && (limit == null || stops.length < limit);
  }

  List<LatLng> get routePoints => [
    for (final place in [pickup, ...stops, dropoff]) ?place?.coordinates,
  ];

  Money? get price => switch (pricing) {
    null => null,
    PricingOption.fairFare => fairFareProblem == null ? fairFareOffer : null,
    final option => estimate?.priceOf(option),
  };

  void start({Place? pickup, Place? dropoff, RideCategory? category}) {
    _pickup.value = pickup;
    _dropoff.value = dropoff;
    _stops.clear();
    _tripType.value = TripType.oneWay;
    _preferences.value = const RidePreferences();
    _assistance.value = null;
    _pricing.value = null;
    _fairFareOffer.value = null;
    _estimate.value = null;
    _timing.value = RideTiming.now;
    _scheduledAt.value = null;
    _repeatRule.value = null;
    _waitMinutes.value = null;
    _hours.value = null;
    _staysWithRider.value = true;
    _airport.value = null;
    _delivery.value = null;
    _chosenPayment.value = null;
    _heldPayment.value = null;
    _hasUnconfirmedSchedule.value = false;
    _optionId.value = category == null ? null : availableOptions.firstWhereOrNull((o) => o.category == category)?.id;
    _preferredCategory = category;
    unawaited(loadCatalog());
  }

  RideCategory? _preferredCategory;

  Future<bool> restoreRoute({
    required Place pickup,
    required List<Place> stops,
    required Place dropoff,
    required RideCategory category,
  }) async {
    if (isRestoring) return false;
    _isRestoring.value = true;
    try {
      start(pickup: pickup, dropoff: dropoff, category: category);
      _stops.assignAll(stops);
      await loadOptions();
      if (option == null || !await loadEstimate()) return false;
      selectPricing(PricingOption.standard);
      return true;
    } finally {
      _isRestoring.value = false;
    }
  }

  void setTripType(TripType type) {
    if (type == tripType) return;
    final wasAlwaysScheduled = tripType.isAlwaysScheduled;
    _tripType.value = type;
    if (wasAlwaysScheduled || (!type.allowsRepeat && timing == RideTiming.repeat)) setTiming(RideTiming.now);
    if (!type.needsReturn) _waitMinutes.value = null;
    _clearQuote();
    _loadHourlyIfMissing();
  }

  void setAirportBooking(AirportBooking booking) {
    final previous = airportBooking;
    _airport.value = booking;
    if (previous == null || jsonEncode(previous.toJson()) != jsonEncode(booking.toJson())) _clearQuote();
  }

  void setDeliveryBooking(DeliveryBooking booking) => _delivery.value = booking;

  void setHours(int value) {
    final limits = hourlyCatalog;
    final clamped = limits == null ? value : value.clamp(limits.minHours, limits.maxHours);
    if (clamped == hours) return;
    _hours.value = clamped;
    _clearQuote();
  }

  void setStaysWithRider(bool value) {
    if (value == staysWithRider) return;
    _staysWithRider.value = value;
    _clearQuote();
  }

  void setWaitMinutes(int value) {
    if (value == waitMinutes) return;
    _waitMinutes.value = value;
    forgetEstimate();
  }

  void forgetEstimate() {
    final chosen = pricing;
    final offer = fairFareOffer;
    _clearQuote();
    _pricing.value = chosen;
    _fairFareOffer.value = offer;
  }

  void setRepeatRule(RepeatRule? rule) {
    _repeatRule.value = rule;
    if (rule != null) setTiming(RideTiming.repeat);
  }

  void confirmIntercityDeparture(DateTime departure) {
    _timing.value = RideTiming.later;
    _scheduledAt.value = departure;
    _repeatRule.value = null;
  }

  void selectOption(RideOption option) {
    if (option.id == _optionId.value || !option.isAvailable) return;
    _optionId.value = option.id;
    if (!option.isAssist) _assistance.value = null;
    _clearQuote();
    if (!_optionFares.containsKey(option.id)) unawaited(loadOptionFares());
  }

  void setAssistance(AssistRequest? request) {
    _assistance.value = request;
    _clearQuote();
  }

  void _clearQuote() {
    _hasUnconfirmedSchedule.value = false;
    _estimateEpoch.next();
    _isEstimating.value = false;
    _estimate.value = null;
    _estimateProblem.value = null;
    _pricing.value = null;
    _fairFareOffer.value = null;
  }

  void updatePreferences(RidePreferences preferences) {
    if (preferences == this.preferences) return;
    _preferences.value = preferences;
    _clearQuote();
  }

  void selectPricing(PricingOption option) => _pricing.value = option;

  void setFairFareOffer(Money? offer) => _fairFareOffer.value = offer;

  void setTiming(RideTiming timing, {DateTime? scheduledAt}) {
    _timing.value = timing;
    _scheduledAt.value = timing == RideTiming.later ? scheduledAt : null;
    if (timing != RideTiming.repeat) _repeatRule.value = null;
  }

  bool get _hasHourlyCatalog {
    if (tripType != TripType.hourly) return true;
    final hourly = readyCatalog?.hourly ?? const {};
    final category = option?.category;
    return hourly.isNotEmpty && (category == null || hourly.containsKey(category));
  }

  void _loadHourlyIfMissing() {
    if (tripType == TripType.hourly && _options.isNotEmpty && !_hasHourlyCatalog) unawaited(loadCatalog());
  }

  Future<MapEntry<RideCategory, HourlyCatalog>?> _loadHourlyCatalog(
    RideOption option, {
    required bool isRequired,
  }) async {
    try {
      final response = await _api.get(
        BookingEndpoints.hourlyTiersOf(option.category.name),
        suppressErrorToast: !isRequired,
      );
      return MapEntry(option.category, HourlyCatalog.fromJson(response.dataMap));
    } catch (e) {
      log('loadHourlyCatalog failed: $e');
      if (isRequired) rethrow;
      return null;
    }
  }

  Future<Map<RideCategory, HourlyCatalog>> _loadHourlyCatalogs() async {
    if (tripType != TripType.hourly) return readyCatalog?.hourly ?? const {};
    final selected = option?.id;
    final loaded = await Future.wait([
      for (final option in availableOptions) _loadHourlyCatalog(option, isRequired: option.id == selected),
    ]);
    return Map.fromEntries([for (final entry in loaded) ?entry]);
  }

  Future<void> loadCatalog({bool force = false}) async {
    if (catalog is CatalogReady && !force && _isFresh(_catalogLoadedAt) && _hasHourlyCatalog) return;
    if (catalog is! CatalogReady || !_hasHourlyCatalog) _catalog.value = const CatalogLoading();
    try {
      final responses = await Future.wait([_api.get(BookingEndpoints.cities), _api.get(BookingEndpoints.rules)]);
      final hourly = await _loadHourlyCatalogs();
      _catalog.value = CatalogReady(
        BookingCatalog(
          hourly: hourly,
          intercity: IntercityCatalog.fromJson(responses[0].dataMap),
          rules: BookingRules.fromJson(responses[1].dataMap),
        ),
      );
      _catalogLoadedAt = DateTime.now();
    } catch (e) {
      log('loadCatalog failed: $e');
      if (catalog is! CatalogReady) _catalog.value = CatalogFailed(RideLoadProblem.of(e));
    }
  }

  void _preselectOption() {
    final preferred = _preferredCategory;
    if (preferred != null && _optionId.value == null) {
      _optionId.value = availableOptions.firstWhereOrNull((o) => o.category == preferred)?.id;
    }
    _optionId.value ??= availableOptions.firstWhereOrNull(fitsGroup)?.id;
  }

  Future<void> loadOptions({bool force = false}) async {
    if (_options.isNotEmpty && !force && _isFresh(_optionsLoadedAt)) return _preselectOption();
    if (_isLoadingOptions.value) return;
    _optionsProblem.value = null;
    _isLoadingOptions.value = true;
    try {
      final response = await _api.get(AppEndpoints.rideOptions, suppressErrorToast: true);
      final loaded = JsonReader.of({'options': (response.data as Map)['data']}).listOf('options', RideOption.fromJson);
      _options.assignAll(loaded);
      _optionsLoadedAt = DateTime.now();
      _loadHourlyIfMissing();
      _preselectOption();
      unawaited(loadOptionFares());
      if (_optionId.value != null && availableOptions.every((option) => option.id != _optionId.value)) {
        _optionId.value = null;
        _clearQuote();
      }
    } catch (e) {
      log('loadOptions failed: $e');
      if (_options.isEmpty) _optionsProblem.value = RideLoadProblem.of(e);
    } finally {
      _isLoadingOptions.value = false;
    }
  }

  Future<bool> loadEstimate() async {
    final pickup = this.pickup;
    final dropoff = this.dropoff;
    final option = this.option;
    if (pickup == null || dropoff == null || option == null) return false;
    final request = _estimateEpoch.next();
    _isEstimating.value = true;
    _estimateProblem.value = null;
    _notServiceableMessage.value = null;
    try {
      final response = await _api.post(
        AppEndpoints.rideEstimate,
        data: {
          'rideClassId': option.id,
          'pickup': pickup.toLocationJson(),
          'dropoff': dropoff.toLocationJson(),
          'stops': [for (final stop in stops) stop.toLocationJson()],
          'preferences': preferences.toJson(),
          ...assistanceJson,
          ...Get.find<RideForController>().rideFor.bookingJson,
          ...bookingJson,
        },
        suppressErrorToast: true,
      );
      if (!_estimateEpoch.isCurrent(request)) return false;
      final estimate = FareEstimate.fromJson((response.data as Map)['data']);
      _estimate.value = estimate;
      return true;
    } catch (e) {
      log('loadEstimate failed: $e');
      if (_estimateEpoch.isCurrent(request)) {
        _estimateProblem.value = RideLoadProblem.of(e);
        _noteServiceability(e);
      }
      return false;
    } finally {
      if (_estimateEpoch.isCurrent(request)) _isEstimating.value = false;
    }
  }

  void _noteServiceability(Object error) {
    if (error is ApiException && error.code == ServerCode.notServiceable) _notServiceableMessage.value = error.message;
  }

  Future<void> refreshQuote() async {
    await loadEstimate();
  }
}
