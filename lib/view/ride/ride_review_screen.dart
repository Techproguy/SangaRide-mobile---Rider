import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/controller/rider/ride_match_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/booking.dart';
import 'package:sanga_ride/view/airport/widgets/airport_review_lines.dart';
import 'package:sanga_ride/view/ride/assist_copy.dart';
import 'package:sanga_ride/view/airport/widgets/flight_summary_card.dart';
import 'package:sanga_ride/view/ride/matching/matching_flow.dart';
import 'package:sanga_ride/core/services/rider_config.dart';
import 'package:sanga_ride/view/ride/widgets/assist_review_widgets.dart';
import 'package:sanga_ride/view/ride/widgets/fare_breakdown_sheet.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_quote.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_image.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_review_cards.dart';
import 'package:sanga_ride/view/ride/widgets/ride_payment_row.dart';
import 'package:sanga_ride/view/ride/widgets/ride_policy_notice.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_schedule_format.dart';
import 'package:sanga_ride/view/ride/widgets/scheduled_success.dart';
import 'package:sanga_ride/view/ride/who_for/widgets/ride_for_summary_row.dart';
import 'package:sanga_ride/view/ride/widgets/trip_type_icon.dart';
import 'package:sanga_ride/view/wallet/settle_owed.dart';
import 'package:sanga_ride/view/wallet/widgets/owed_notice.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RideReviewScreen extends StatefulWidget {
  const RideReviewScreen({super.key});

  @override
  State<RideReviewScreen> createState() => _RideReviewScreenState();
}

class _RideReviewScreenState extends State<RideReviewScreen> {
  final _match = Get.find<RideMatchController>();
  late final Worker _rideForWorker;
  late final Worker _timingWorker;

  @override
  void initState() {
    super.initState();
    final ride = Get.find<RideRequestController>();
    if (ride.estimate == null) WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(ride.loadQuote()));
    _rideForWorker = ever(Get.find<RideForController>().rideForRx, (_) => _requote(ride));
    _timingWorker = everAll(ride.timingChanges, (_) => _requote(ride));
  }

  void _requote(RideRequestController ride) {
    ride.forgetEstimate();
    unawaited(ride.loadQuote());
  }

  @override
  void dispose() {
    _rideForWorker.dispose();
    _timingWorker.dispose();
    if (_match.isLive) scheduleMicrotask(_match.abandon);
    super.dispose();
  }

  Future<void> _submit(RideRequestController ride) async {
    if (ride.isScheduledBooking) return _schedule(ride);
    await startMatching(context);
  }

  Future<void> _schedule(RideRequestController ride) async {
    final outcome = await ride.scheduleBooking();
    if (!mounted || outcome == null) return;
    switch (outcome) {
      case ScheduleRejected(problem: BookingProblem.owed):
        if (await showOwedSheet(context) && mounted) await _schedule(ride);
      case ScheduleRejected(:final problem):
        if (problem == BookingProblem.quoteExpired && !ride.priceChanged) unawaited(ride.refreshQuote());
        SangaToast.show(problem.message, tone: SangaToastTone.error);
      case ScheduleUnconfirmed():
        await _askAboutUnconfirmed(ride);
      case ScheduleSucceeded(:final booking):
        await _celebrate(ride, booking);
    }
  }

  Future<void> _askAboutUnconfirmed(RideRequestController ride) async {
    final tryAgain = await showSangaStatusSheet(
      isFrosted: true,
      context: context,
      status: SangaStatus.caution,
      icon: Icons.sync_problem_rounded,
      title: 'We’re not sure it booked',
      message: 'Try again and we won’t book it twice. Or check your scheduled rides first.',
      actionLabel: 'Try again',
      secondaryLabel: 'View scheduled rides',
    );
    if (!mounted) return;
    if (tryAgain) return _schedule(ride);
    unawaited(context.push(BookingRoutes.scheduledRides));
  }

  Future<void> _celebrate(RideRequestController ride, ScheduledBooking booking) async {
    final first = formatRideMoment(context, booking.scheduledAt);
    final (title, message) = switch ((ride.timing, ride.tripType)) {
      (RideTiming.repeat, _) => ('Repeat ride booked', 'Your first ride is $first.'),
      (_, TripType.intercity) => ('Intercity trip booked', 'We’ll pick you up $first.'),
      _ => ('Ride scheduled', 'Your ride is booked for $first.'),
    };
    await showScheduledSuccess(context, title: title, message: message);
  }

  @override
  Widget build(BuildContext context) {
    final ride = Get.find<RideRequestController>();
    return Obx(() => PopScope(canPop: !_match.isStarting && !ride.isScheduling, child: _layout(context, ride)));
  }

  Widget _layout(BuildContext context, RideRequestController ride) {
    return SangaPageLayout(
      title: 'Review your ride',
      footer: Obx(() => _footer(ride)),
      children: [
        Obx(() {
          final pricing = ride.pricing;
          final price = ride.price;
          return Column(
            spacing: SangaSpacing.md,
            children: [
              if (ride.airportBooking case AirportBooking(:final flight?, :final airport)
                  when ride.tripType == TripType.airport)
                FlightSummaryCard(flight: flight, airportName: airport.name),
              RideOptionRouteCard(
                pickup: ride.pickup,
                stops: ride.stops.toList(),
                dropoff: ride.dropoff,
                tags: _tags(context, ride),
              ),
              if (ride.estimate != null && price == null) ..._priceNeeded(ride),
              if (ride.option case final option?) _vehicleCard(ride, option),
              const RideForSummaryRow(),
              const AssistFreeWaitNotice(),
              if (ride.estimate?.policy case final policy? when !policy.inPolicy)
                RidePolicyNotice(
                  policy: policy,
                  group: Get.find<RideForController>().rideFor.groupName ?? 'Your group',
                ),
              if (pricing != null && price != null)
                SangaFareBreakdown(
                  title: 'Ride details',
                  lines: [
                    SangaFareLine('Pricing', pricing.label),
                    ..._tripLines(context, ride),
                    SangaFareLine('Preferences', _preferencesLabel(ride.preferences)),
                    ...assistReviewLines(ride),
                    if (ride.preferences.driverLanguage != const RidePreferences().driverLanguage)
                      SangaFareLine(
                        'Driver language',
                        RiderConfig.ridePreferences.value.languageLabel(ride.preferences.driverLanguage),
                      ),
                    if (ride.preferences.music != RidePreferences.noMusicPreference)
                      SangaFareLine(
                        AssistCopy.musicTitle,
                        RiderConfig.ridePreferences.value.musicLabel(ride.preferences.music),
                      ),
                  ],
                  totalLabel: switch ((pricing.isNegotiated, ride.timing)) {
                    (true, _) => 'YOUR FAIR FARE OFFER',
                    (false, RideTiming.repeat) => 'ESTIMATE PER RIDE',
                    (false, _) => 'TOTAL ESTIMATE',
                  },
                  total: price.format(),
                  onTotalInfo: pricing.isNegotiated ? null : () => unawaited(showFareBreakdownSheet(context)),
                  totalInfoLabel: 'Fare breakdown',
                ),
              if (ride.estimate == null && !ride.isEstimating && ride.estimateProblem != null)
                SangaFailureMessage(
                  title: 'We couldn’t load your fare',
                  message: ride.estimateProblem!.message,
                  onRetry: ride.loadQuote,
                ),
              if (ride.tripType == TripType.hourly && ride.estimate?.hourlyNotice != null)
                SangaNotice(
                  message: ride.estimate!.hourlyNotice!,
                  tone: SangaTone.neutral,
                  icon: Icons.info_outline_rounded,
                ),
            ],
          );
        }),
      ],
    );
  }

  Widget _footer(RideRequestController ride) {
    final starting = _match.state;
    final isBusy = _match.isStarting || ride.isScheduling;
    final isChecking = starting is MatchStarting && starting.isChecking;
    final isPriced = ride.estimate != null && ride.price != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const OwedNotice(padding: EdgeInsets.only(bottom: SangaSpacing.sm)),
        if (isPriced)
          Padding(
            padding: const EdgeInsets.only(bottom: SangaSpacing.sm),
            child: RidePaymentRow(
              fare: () => ride.payableFare,
              isEnabled: !isBusy && !_match.isLive && !ride.hasUnconfirmedSchedule,
            ),
          ),
        _withTimeButton(
          ride,
          isBusy: isBusy,
          child: SangaButton.primary(
            label: _submitLabel(ride),
            isLoading: isBusy,
            onPressed:
                ride.estimate == null ||
                    ride.price == null ||
                    _match.isLive ||
                    !ride.isReadyToReview ||
                    ride.paymentFor(ride.payableFare).isChecking ||
                    isBusy ||
                    (ride.estimate?.policy?.blocksBooking ?? false)
                ? null
                : () => _submit(ride),
          ),
        ),
        if (isChecking)
          const Padding(
            padding: EdgeInsets.only(top: SangaSpacing.sm),
            child: Text(
              'Making sure your request went through…',
              textAlign: TextAlign.center,
              style: SangaTextStyles.statusMessage,
            ),
          ),
        if (isBusy) SangaBusyEscape(onClose: () => context.go(SangaRoutes.home)),
      ],
    );
  }

  Widget _withTimeButton(RideRequestController ride, {required bool isBusy, required Widget child}) {
    if (!_picksTime(ride.tripType)) return child;
    return Row(
      spacing: SangaSpacing.sm,
      children: [
        Expanded(child: child),
        SangaHeaderAction(
          icon: Icons.schedule_rounded,
          tooltip: 'When',
          semanticLabel: 'When, ${_whenLabel(context, ride)}',
          onPressed: isBusy || _match.isLive ? null : () => unawaited(context.push(SangaRoutes.rideTiming)),
        ),
      ],
    );
  }

  List<Widget> _priceNeeded(RideRequestController ride) {
    final range = ride.estimate?.fairFare;
    final problem = (ride.pricing?.isNegotiated ?? false) ? ride.fairFareProblem : null;
    return [
      SangaNotice(
        message: problem != null && range != null ? problem.messageFor(range) : 'Pick a price to book this ride.',
        tone: SangaTone.warning,
        icon: Icons.error_outline_rounded,
      ),
      SangaSafetyChannelRow(
        icon: Icons.sell_outlined,
        title: 'Change your price',
        subtitle: 'Your other choices stay as they are',
        onTap: () => unawaited(context.push('${SangaRoutes.ridePricing}?edit=1')),
      ),
    ];
  }

  String _submitLabel(RideRequestController ride) {
    if (ride.estimate?.policy?.asksApproval ?? false) return 'Ask for approval';
    return ride.tripType == TripType.airport ? 'Book airport pickup' : _timingLabel(ride);
  }

  String _timingLabel(RideRequestController ride) => switch (ride.timing) {
    RideTiming.repeat => 'Book repeat ride',
    RideTiming.later => 'Schedule ride',
    RideTiming.now => ride.tripType.isAlwaysScheduled ? 'Schedule ride' : 'Find a driver',
  };

  List<({String label, IconData icon})> _tags(BuildContext context, RideRequestController ride) => [
    if (ride.tripType != TripType.oneWay) (label: ride.tripType.label, icon: ride.tripType.icon),
    if (ride.timing == RideTiming.repeat) (label: _whenLabel(context, ride), icon: Icons.event_repeat_rounded),
    if (ride.timing == RideTiming.later && !ride.tripType.isAlwaysScheduled)
      (label: _whenLabel(context, ride), icon: Icons.event_rounded),
  ];

  Widget _vehicleCard(RideRequestController ride, RideOption option) => SangaVehicleCard(
    image: option.category.image,
    name: option.name,
    description: option.description,
    seats: option.seats,
    price: _cardPrice(ride, option),
    isSelected: true,
  );

  String _cardPrice(RideRequestController ride, RideOption option) {
    final offer = ride.price;
    final isOffer = ride.pricing?.isNegotiated ?? false;
    return isOffer && offer != null ? offer.format() : ride.priceLabel(option);
  }

  List<SangaFareLine> _tripLines(BuildContext context, RideRequestController ride) {
    final waitMinutes = ride.waitMinutes;
    final rule = ride.repeatRule;
    final airport = ride.airportBooking;
    if (ride.tripType == TripType.airport) return airport == null ? const [] : airportReviewLines(context, airport);
    return [
      SangaFareLine('Trip', ride.tripType.label),
      if (ride.tripType == TripType.hourly) ...[
        if (ride.hours case final hours?) SangaFareLine('Duration', _hoursLabel(hours)),
        if (ride.estimate?.includedKm case final km?) SangaFareLine('Distance included', '${_km(km)} km'),
        SangaFareLine('Stay with me', ride.staysWithRider ? 'Yes' : 'No'),
      ],
      if (ride.tripType == TripType.intercity && ride.fromCity != null && ride.toCity != null)
        SangaFareLine('Cities', '${ride.fromCity!.name} to ${ride.toCity!.name}'),
      if (ride.tripType == TripType.intercity)
        if (ride.scheduledAt case final departure?) SangaFareLine('Departure', formatRideSchedule(context, departure)),
      if (rule?.firstRideAfter(BookingClock.now()) case final first?)
        SangaFareLine('First ride', formatRideSchedule(context, first)),
      if (waitMinutes != null && ride.tripType == TripType.roundTrip)
        SangaFareLine('Wait at destination', formatRideDuration(Duration(minutes: waitMinutes))),
    ];
  }

  bool _picksTime(TripType type) => type == TripType.oneWay || type == TripType.roundTrip || type == TripType.hourly;

  String _whenLabel(BuildContext context, RideRequestController ride) {
    final rule = ride.repeatRule;
    final scheduledAt = ride.scheduledAt;
    return switch (ride.timing) {
      RideTiming.repeat when rule != null => formatRepeatRule(context, rule),
      RideTiming.later when scheduledAt != null => formatRideSchedule(context, scheduledAt),
      RideTiming.repeat || RideTiming.later => 'Pick a time',
      RideTiming.now => RideTiming.now.label,
    };
  }

  String _hoursLabel(int hours) => SangaPlural.count(hours, 'hour');

  String _km(num km) => km == km.roundToDouble() ? '${km.round()}' : km.toStringAsFixed(1);

  String _preferencesLabel(RidePreferences preferences) {
    final labels = preferences.activeLabels;
    return labels.isEmpty ? 'None' : labels.join(', ');
  }
}
