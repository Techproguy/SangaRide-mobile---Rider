import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride/core/api/error_handling.dart';
import 'package:sanga_ride/core/extensions/lat_lng.dart';
import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/location/place.dart';
import 'package:sanga_ride/model/ride/airport.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/model/ride/ride_match.dart';
import 'package:sanga_ride/model/ride/ride_request.dart';
import 'package:sanga_ride/model/trip/fee_payer.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';
import 'package:sanga_ride/model/trip/ride_booking.dart';
import 'package:sanga_ride/model/trip/scheduled_wait.dart';
import 'package:sanga_ride/model/trip/trip_breakdown.dart';
import 'package:sanga_ride/model/trip/server_time.dart';
import 'package:sanga_ride/model/trip/trip_delivery.dart';
import 'package:sanga_ride/model/trip/wrapup/payment.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum TripStatus {
  driverEnRoute('accepted'),
  driverArrived('driver_arrived'),
  pinVerified('pin_verified'),
  inProgress('in_progress'),
  arrivedDropoff('arrived_at_dropoff'),
  paymentPending('payment_pending'),
  completed('completed'),
  cancelled('cancelled'),
  rematching('requested'),
  unknown('unknown');

  const TripStatus(this.code);

  final String code;

  int get rank => this == unknown ? -1 : index;

  bool get isTerminal => this == completed || this == cancelled;

  static TripStatus ofRide(String? code, {required bool isPinVerified}) {
    final status = enumByCode(values, code, (status) => status.code, unknown);
    return status == driverArrived && isPinVerified ? pinVerified : status;
  }

  static TripStatus advance(TripStatus current, TripStatus incoming) {
    if (current.isTerminal) return current;
    if (incoming == unknown || incoming == rematching) return incoming;
    return incoming.rank > current.rank ? incoming : current;
  }
}

enum TripEventType {
  driverAccepted('driver_accepted', 'Driver accepted your request'),
  driverArrived('driver_arrived', 'Driver arrived at pickup'),
  detailsConfirmed('details_confirmed', 'You confirmed your driver’s details'),
  pinVerified('pin_verified', 'Driver confirmed your PIN'),
  tripStarted('trip_started', 'Trip started'),
  arrivedDropoff('arrived_dropoff', 'Arrived at drop off'),
  tripCompleted('trip_completed', 'Trip completed'),
  tripCancelled('trip_cancelled', 'Trip cancelled');

  const TripEventType(this.code, this.label);

  final String code;
  final String label;
}

class TripEvent {
  const TripEvent({required this.type, required this.at});

  final TripEventType type;
  final DateTime at;
}

enum TripIssue {
  driverNotSame('driver_not_same', 'Driver is not the same person'),
  vehicleDifferent('vehicle_different', 'Vehicle is different'),
  plateDifferent('plate_different', 'Plate number is different'),
  extraPayment('extra_payment', 'Driver asked for extra payment'),
  unsafe('unsafe', 'I feel unsafe'),
  other('other', 'Other');

  const TripIssue(this.code, this.label);

  final String code;
  final String label;
}

enum TripCancelReason {
  driverMismatch(
    'driver_mismatch',
    'Trip cancelled',
    'We’ve reported this and cancelled your trip. You won’t be charged.',
  ),
  driverCancelled('driver_cancelled', 'Your driver cancelled', 'Sorry about that. We won’t charge you.'),
  riderCancelled('rider_cancelled', 'Ride cancelled', 'You cancelled this ride.'),
  riderNoShow(
    'rider_no_show',
    'You missed your ride',
    'Your driver waited at the pickup but couldn’t find you, so the trip ended. A no show fee applies.',
  ),
  packageRefused('package_refused', 'Package not accepted', 'Your driver couldn’t take this package.'),
  deliveryCancelled('delivery_cancelled', 'Delivery cancelled', 'This delivery was cancelled.'),
  deliveryReturned(
    'delivery_returned',
    'Package returned',
    'Your driver couldn’t hand the package over, so they brought it back to the pickup.',
  ),
  other('other', 'Trip cancelled', 'This trip was cancelled.');

  const TripCancelReason(this.code, this.title, this.message);

  final String code;
  final String title;
  final String message;

  static const String _freePromise = 'won’t';

  static const String _noShowFeeApplies = 'A no show fee applies.';

  String messageFor(Money? fee) {
    if (this == riderNoShow && fee != null && fee.isPositive) {
      return message.replaceFirst(_noShowFeeApplies, 'A no-show fee of ${fee.format()} was charged.');
    }
    if (fee == null || !fee.isPositive || !message.contains(_freePromise)) return message;
    return message.split(RegExp(r'(?<=\.)\s+')).where((sentence) => !sentence.contains(_freePromise)).join(' ');
  }

  bool get offersRematch => this == driverCancelled;

  bool get didNotHappen => this == driverCancelled || this == packageRefused || this == deliveryCancelled;

  static TripCancelReason fromCode(String? code) => tryFromCode(code) ?? other;

  static TripCancelReason? tryFromCode(String? code) =>
      tryEnumByCodeIgnoringCase(values, code, (reason) => reason.code);

  static TripCancelReason? ofCancelledBy(String? who) => switch (who) {
    null => null,
    'rider' => riderCancelled,
    'driver' => driverCancelled,
    _ => other,
  };
}

enum TripLoadFailure {
  notFound('We can’t find this trip', 'It may have ended. Head back home to see what’s next.', canRetry: false),
  connection('We couldn’t load your trip', SangaCommonCopy.connectionAnotherGo, canRetry: true),
  unknown(SangaCommonCopy.somethingWentWrong, SangaCommonCopy.serverTrouble, canRetry: true);

  const TripLoadFailure(this.title, this.message, {required this.canRetry});

  final String title;
  final String message;
  final bool canRetry;

  static TripLoadFailure of(Object error) {
    if (error is ApiException && error.isGone) return notFound;
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => connection,
      _ => unknown,
    };
  }
}

LatLng _positionOf(JsonReader json) {
  final coordinates = json.objectOrNull('coordinates') ?? json;
  final latitude = coordinates.numOrNull('latitude') ?? coordinates.number('lat');
  final longitude = coordinates.numOrNull('longitude') ?? coordinates.number('lng');
  return LatLng(latitude.toDouble(), longitude.toDouble());
}

DateTime? _localTime(JsonReader json, String key) => json.timeOrNull(key)?.toLocal();

class TripPlace {
  const TripPlace({
    required this.name,
    required this.address,
    required this.position,
    this.isReached = false,
    this.isDriverThere = false,
    this.id,
    this.freeWaitEndsAt,
  });

  factory TripPlace.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    final address = reader.strOr('address', '');
    final status = StopStatus.fromCode(reader.strOrNull('status'));
    return TripPlace(
      id: reader.strOrNull('id'),
      name: reader.strOr('name', address),
      address: address,
      position: _positionOf(reader),
      isDriverThere:
          status == StopStatus.reached ||
          status == StopStatus.unknown && reader.has('arrivedAt') && !reader.has('departedAt'),
      isReached: status.isVisited || reader.has('reachedAt') || reader.has('arrivedAt'),
      freeWaitEndsAt: reader.timeOrNull('freeWaitEndsAt')?.toUtc(),
    );
  }

  final String? id;
  final String name;
  final String address;
  final LatLng position;
  final bool isReached;
  final bool isDriverThere;
  final DateTime? freeWaitEndsAt;

  Place toPlace() => Place(placeId: '', name: name, address: address, coordinates: position);

  String get title => toPlace().title;
}

class TripFare {
  const TripFare({required this.total, this.counterOffer});

  // TODO(board #270): drop the finalFare, agreedFare, riderFare precedence when rides send fare.total
  factory TripFare.fromJson(JsonReader json) => TripFare(
    total: json.moneyOrNull('finalFare') ?? json.moneyOrNull('agreedFare') ?? json.moneyOr('riderFare', Money.zero()),
  );

  final Money total;
  final Money? counterOffer;
}

class DriverPosition {
  const DriverPosition({required this.position, required this.heading});

  final LatLng position;
  final double? heading;
}

class Trip {
  const Trip({
    required this.id,
    required this.status,
    required this.rideType,
    required this.driver,
    required this.vehicle,
    required this.pickup,
    required this.stops,
    this.dropoff,
    required this.fare,
    required this.pin,
    required this.pinExpiresAt,
    required this.events,
    required this.cancellationReason,
    this.etaAt,
    this.distanceRemainingKm,
    this.driverPosition,
    this.unreadMessages = 0,
    this.cancellationMessage,
    this.waitingFee,
    this.waitingFeePerMinute,
    this.waitingFeeSoFar,
    this.returnFee,
    this.airport,
    this.delivery,
    this.recipientLink,
    this.booking = const RideBooking(),
    this.freeWaitUntil,
    this.freeWait = Duration.zero,
    this.scheduledWait,
    this.hourlyMinutes,
    this.payment,
    this.cancellationFee,
    this.feePayer = FeePayer.unknown,
    this.tripType = TripType.oneWay,
    this.version,
    this.allowedActions,
    this.timers = const [],
    this.routeChange,
    this.roundTrip,
    this.hourly,
    this.breakdown,
  });

  factory Trip.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    final pin = JsonReader.of(reader.raw['pin']);
    final isPinVerified = pin.boolOr('verified', false);
    final status = TripStatus.ofRide(reader.strOrNull('status'), isPinVerified: isPinVerified);
    final driver = JsonReader.of(reader.raw['driver']);
    final waiting = reader.objectOrNull('waiting');
    final currency = reader.strOrNull('currency');
    return Trip(
      id: reader.str('id'),
      status: status,
      rideType:
          RideCategory.values.asNameMap()[JsonReader.of(reader.raw['rideClass']).strOrNull('code')] ?? RideCategory.go,
      driver: OfferDriver.fromJson(driver.raw),
      driverPosition: _driverPositionOf(reader.objectOrNull('driverLocation') ?? driver.objectOrNull('location')),
      unreadMessages: reader.intOr('unreadMessages', 0),
      vehicle: DriverVehicle.fromJson(driver.raw['vehicle']),
      pickup: TripPlace.fromJson(reader.object('pickup').raw),
      stops: reader.listOf('stops', (item) => TripPlace.fromJson(item.raw)),
      dropoff: reader.objectOrNull('dropoff') == null ? null : TripPlace.fromJson(reader.object('dropoff').raw),
      fare: TripFare.fromJson(reader),
      pin: null,
      pinExpiresAt: deviceDeadlineOrNull(pin.strOrNull('expiresAt')),
      events: _eventsOf(
        JsonReader.of(reader.raw['timestamps']),
        status: status,
        isPinIssued: pin.has('expiresAt'),
        isPinVerified: isPinVerified,
      ),
      cancellationReason: _cancelReasonOf(reader, status),
      waitingFee: reader.moneyOrNull('waitingFee'),
      waitingFeePerMinute: waiting == null ? null : withCurrency(waiting, currency).moneyOrNull('waitingFeePerMinute'),
      waitingFeeSoFar: waiting == null ? null : withCurrency(waiting, currency).moneyOrNull('waitingFeeSoFar'),
      returnFee: reader.moneyOrNull('returnFee'),
      airport: reader.objectOrNull('airport') == null
          ? null
          : _tryRead(() => TripAirport.fromJson(reader.object('airport').raw)),
      delivery: reader.objectOrNull('delivery') != null
          ? _tryRead(() => TripDelivery.fromJson(reader.object('delivery').raw))
          : reader.objectOrNull('package') == null
          ? null
          : _tryRead(() => TripDelivery.fromPackage(reader.object('package').raw, status: status)),
      recipientLink: reader.objectOrNull('links')?.strOrNull('recipient'),
      booking: RideBooking.fromJson(reader),
      freeWaitUntil: _localTime(waiting ?? reader, 'freeWaitUntil') ?? _localTime(reader, 'freeWaitUntil'),
      freeWait: Duration(seconds: waiting?.intOr('freeWaitSeconds', 0) ?? 0),
      scheduledWait: ScheduledWait.maybeFrom(waiting ?? reader, pickupAt: _localTime(reader, 'scheduledFor')),
      hourlyMinutes: reader.intOrNull('hourlyDurationMin') ?? reader.objectOrNull('hourly')?.intOrNull('durationMin'),
      payment: TripPaymentSummary.tryFrom(reader.objectOrNull('payment')),
      cancellationFee: _cancellationFeeOf(reader),
      feePayer: FeePayer.fromJson(json),
      tripType: TripType.fromCode(reader.strOrNull('tripType')),
      version: reader.intOrNull('version'),
      allowedActions: allowedActionsOf(reader),
      timers: RideTimer.listOf(reader),
      routeChange: RouteChangeStatus.tryFrom(reader.objectOrNull('routeChange')),
      roundTrip: TripRoundTrip.tryFrom(reader.objectOrNull('roundTrip'), currency: currency),
      hourly: TripHourly.tryFrom(reader.objectOrNull('hourly'), currency: currency),
      breakdown: _tryRead<TripBreakdown?>(() => TripBreakdown.tryFrom(reader)),
    );
  }

  static DriverPosition? _driverPositionOf(JsonReader? location) {
    final latitude = location?.doubleOrNull('latitude') ?? location?.doubleOrNull('lat');
    final longitude = location?.doubleOrNull('longitude') ?? location?.doubleOrNull('lng');
    if (latitude == null || longitude == null) return null;
    return DriverPosition(position: LatLng(latitude, longitude), heading: location?.doubleOrNull('heading'));
  }

  static Money? _cancellationFeeOf(JsonReader json) {
    final cancellation = json.objectOrNull('cancellation');
    final fee = cancellation?.objectOrNull('fee');
    final fromBlock = fee == null ? null : withCurrency(fee, json.strOrNull('currency')).moneyOrNull('amount');
    if (fromBlock != null) return fromBlock;
    final cancelFee = json.moneyOrNull('cancellationFee');
    final noShowFee = json.moneyOrNull('noShowFee');
    if (cancelFee != null && cancelFee.isPositive) return cancelFee;
    if (noShowFee != null && noShowFee.isPositive) return noShowFee;
    return cancelFee ?? noShowFee;
  }

  static bool isRideShape(Map<String, dynamic> json) =>
      json['id'] is String && json['status'] is String && json['pickup'] is Map;

  static T? _tryRead<T>(T Function() parse) {
    try {
      return parse();
    } catch (_) {
      return null;
    }
  }

  static TripCancelReason? _cancelReasonOf(JsonReader json, TripStatus status) {
    if (status != TripStatus.cancelled) return null;
    return TripCancelReason.tryFromCode(json.strOrNull('cancellationReasonCode')) ??
        TripCancelReason.tryFromCode(json.strOrNull('cancellationReason')) ??
        TripCancelReason.ofCancelledBy(json.strOrNull('cancelledBy'));
  }

  static List<TripEvent> _eventsOf(
    JsonReader times, {
    required TripStatus status,
    required bool isPinIssued,
    required bool isPinVerified,
  }) {
    final accepted = _localTime(times, 'acceptedAt');
    final arrived = _localTime(times, 'arrivedAt');
    final passengerArrived = _localTime(times, 'passengerArrivedAt');
    final started = _localTime(times, 'startedAt');
    final confirmedAt = passengerArrived ?? arrived ?? accepted ?? DateTime.now();
    final candidates = <(TripEventType, DateTime?)>[
      (TripEventType.driverAccepted, accepted),
      (TripEventType.driverArrived, arrived),
      (TripEventType.detailsConfirmed, isPinIssued || isPinVerified ? confirmedAt : null),
      (TripEventType.pinVerified, isPinVerified ? started ?? confirmedAt : null),
      (TripEventType.tripStarted, started),
      (TripEventType.arrivedDropoff, _localTime(times, 'arrivedDropoffAt')),
      (TripEventType.tripCompleted, _localTime(times, 'completedAt')),
      (TripEventType.tripCancelled, status == TripStatus.cancelled ? _localTime(times, 'cancelledAt') : null),
    ];
    return [
      for (final (type, at) in candidates)
        if (at != null) TripEvent(type: type, at: at),
    ];
  }

  final String id;
  final TripStatus status;
  final RideCategory rideType;
  final OfferDriver driver;
  final DriverVehicle vehicle;
  final TripPlace pickup;
  final List<TripPlace> stops;
  final TripPlace? dropoff;
  final TripFare fare;
  final String? pin;
  final DateTime? pinExpiresAt;
  final DateTime? etaAt;
  final double? distanceRemainingKm;
  final DriverPosition? driverPosition;
  final int unreadMessages;
  final List<TripEvent> events;
  final TripCancelReason? cancellationReason;
  final String? cancellationMessage;
  final Money? waitingFee;
  final Money? waitingFeePerMinute;
  final Money? waitingFeeSoFar;
  final Money? returnFee;
  final TripAirport? airport;
  final TripDelivery? delivery;
  final String? recipientLink;
  final RideBooking booking;
  final DateTime? freeWaitUntil;
  final Duration freeWait;
  final ScheduledWait? scheduledWait;
  final int? hourlyMinutes;
  final TripPaymentSummary? payment;
  final Money? cancellationFee;
  final FeePayer feePayer;
  final TripType tripType;
  final int? version;
  final Set<RideAction>? allowedActions;
  final List<RideTimer> timers;
  final RouteChangeStatus? routeChange;
  final TripRoundTrip? roundTrip;
  final TripHourly? hourly;
  final TripBreakdown? breakdown;

  Trip withLocal({
    String? pin,
    DateTime? pinExpiresAt,
    DateTime? detailsConfirmedAt,
    TripCancelReason? cancellationReason,
    DriverPosition? livePosition,
  }) {
    final needsConfirmedEvent = detailsConfirmedAt != null && !hasEvent(TripEventType.detailsConfirmed);
    return Trip(
      id: id,
      status: status,
      rideType: rideType,
      driver: driver,
      vehicle: vehicle,
      pickup: pickup,
      stops: stops,
      dropoff: dropoff,
      fare: fare,
      pin: pin ?? this.pin,
      pinExpiresAt: pinExpiresAt ?? this.pinExpiresAt,
      events: needsConfirmedEvent
          ? [...events, TripEvent(type: TripEventType.detailsConfirmed, at: detailsConfirmedAt)]
          : events,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      etaAt: etaAt,
      distanceRemainingKm: distanceRemainingKm,
      driverPosition: livePosition ?? driverPosition,
      unreadMessages: unreadMessages,
      cancellationMessage: cancellationMessage,
      waitingFee: waitingFee,
      waitingFeePerMinute: waitingFeePerMinute,
      waitingFeeSoFar: waitingFeeSoFar,
      returnFee: returnFee,
      airport: airport,
      delivery: delivery,
      recipientLink: recipientLink,
      booking: booking,
      freeWaitUntil: freeWaitUntil,
      freeWait: freeWait,
      scheduledWait: scheduledWait,
      hourlyMinutes: hourlyMinutes,
      payment: payment,
      cancellationFee: cancellationFee,
      feePayer: feePayer,
      tripType: tripType,
      version: version,
      allowedActions: allowedActions,
      timers: timers,
      routeChange: routeChange,
      roundTrip: roundTrip,
      hourly: hourly,
      breakdown: breakdown,
    );
  }

  List<TripPlace> get route => [pickup, ...stops, ?dropoff];

  String get dropoffTitle => dropoff?.title ?? (isHourly ? 'Booked by the hour' : 'Not set');

  bool get isDelivery => delivery != null;

  bool get isPaymentSettled => payment?.isSettled ?? false;

  bool get hasServerActions => allowedActions != null;

  bool allows(RideAction action, {required bool fallback}) => allowedActions?.contains(action) ?? fallback;

  bool get canEditStops =>
      !isDelivery &&
      (allowedActions == null ||
          allowedActions!.contains(RideAction.addStop) ||
          allowedActions!.contains(RideAction.removeStop));

  bool get canAddStop => allows(RideAction.addStop, fallback: !isDelivery);

  bool get canRemoveStops => allows(RideAction.removeStop, fallback: false);

  bool get canChangeDestination => !isDelivery && allows(RideAction.changeDestination, fallback: false);

  bool get canCancel => allows(RideAction.cancel, fallback: true);

  bool get isRoundTrip => tripType == TripType.roundTrip || roundTrip != null;

  List<TripPlace> get pendingStops => [
    for (final stop in stops)
      if (!stop.isReached) stop,
  ];

  bool isNewerThan(Trip other) {
    final mine = version;
    final theirs = other.version;
    return mine == null || theirs == null || mine >= theirs;
  }

  bool get isAssist => rideType == RideCategory.assist;

  Duration? get assistFreeWait {
    final until = freeWaitUntil;
    final arrived = eventTime(TripEventType.driverArrived);
    if (!isAssist || until == null || arrived == null) return null;
    final wait = until.difference(arrived);
    return wait > Duration.zero ? wait : null;
  }

  bool get isHourly => (hourlyMinutes ?? 0) > 0 || tripType == TripType.hourly || hourly != null;

  bool get canExtend => isHourly && !isDelivery && allows(RideAction.extend, fallback: true);

  bool get canEndHourly => isHourly && allows(RideAction.endHourly, fallback: false);

  bool get canEndHere => isRoundTrip && allows(RideAction.endHere, fallback: false);

  DeliveryPhase? get deliveryPhase {
    final delivery = this.delivery;
    if (delivery == null || delivery.stage == DeliveryStage.refused || delivery.stage == DeliveryStage.returned) {
      return null;
    }
    if (delivery.stage == DeliveryStage.returning) return DeliveryPhase.returning;
    return switch (status) {
      TripStatus.driverEnRoute => DeliveryPhase.heading,
      TripStatus.driverArrived => pin == null ? DeliveryPhase.atPickup : DeliveryPhase.sharingPin,
      TripStatus.pinVerified => DeliveryPhase.afterPin(delivery),
      TripStatus.inProgress => DeliveryPhase.onTheWay,
      TripStatus.arrivedDropoff || TripStatus.paymentPending => DeliveryPhase.atDropoffOf(delivery.stage),
      TripStatus.completed || TripStatus.cancelled || TripStatus.rematching || TripStatus.unknown => null,
    };
  }

  static const double _unknownLegProgress = 0.5;
  static const double _minLegProgress = 0.1;
  static const double _maxLegProgress = 0.9;

  ({String line, TripPlace? place}) get leg {
    final phase = roundTrip?.phase;
    if (phase == RoundTripPhase.waitingAtDestination) return (line: 'Your driver is waiting for you', place: dropoff);
    if (phase == RoundTripPhase.returning) return (line: 'Heading back to pickup', place: pickup);
    final here = stops.indexWhere((stop) => stop.isDriverThere);
    if (here >= 0) return (line: 'Your driver is at stop ${here + 1}', place: stops[here]);
    final next = stops.indexWhere((stop) => !stop.isReached);
    if (next >= 0) return (line: 'On the way to stop ${next + 1}', place: stops[next]);
    if (dropoff == null) return (line: 'Your driver is with you', place: null);
    return (line: 'On the way to drop off', place: dropoff);
  }

  double get legProgress {
    if (status != TripStatus.inProgress) return 0;
    final phase = roundTrip?.phase;
    if (phase == RoundTripPhase.waitingAtDestination) return _maxLegProgress;
    final isReturning = phase == RoundTripPhase.returning;
    final remaining = distanceRemainingKm;
    final legStart = isReturning ? dropoff ?? pickup : stops.lastWhere((stop) => stop.isReached, orElse: () => pickup);
    final legEnd = isReturning ? pickup : stops.where((stop) => !stop.isReached).firstOrNull ?? dropoff;
    if (legEnd == null) return _unknownLegProgress;
    final legKm = legStart.position.metersTo(legEnd.position) / 1000;
    if (remaining == null || legKm <= 0) return _unknownLegProgress;
    return (1 - remaining / legKm).clamp(_minLegProgress, _maxLegProgress);
  }

  bool hasEvent(TripEventType type) => events.any((event) => event.type == type);

  DateTime? eventTime(TripEventType type) {
    for (final event in events) {
      if (event.type == type) return event.at;
    }
    return null;
  }
}

sealed class TripState {
  const TripState();

  factory TripState.of(Trip trip) {
    final refusal = trip.delivery?.refusal;
    if (trip.delivery?.stage == DeliveryStage.refused && refusal != null) return TripRefused(trip, refusal);
    if (trip.delivery?.stage == DeliveryStage.returned) return TripReturned(trip);
    return _byStatus(trip);
  }

  static TripState _byStatus(Trip trip) => switch (trip.status) {
    TripStatus.driverEnRoute => TripEnRoute(trip),
    TripStatus.driverArrived => trip.pin == null ? TripArrived(trip) : TripVerifying(trip),
    TripStatus.pinVerified => TripAuthenticated(trip),
    TripStatus.inProgress => TripInProgress(trip),
    TripStatus.arrivedDropoff || TripStatus.paymentPending => TripAtDropoff(trip),
    TripStatus.completed => TripCompleted(trip),
    TripStatus.cancelled => TripCancelled(trip, trip.cancellationReason ?? TripCancelReason.other),
    TripStatus.rematching => TripRematching(trip),
    TripStatus.unknown => TripUpdating(trip),
  };
}

final class TripLoading extends TripState {
  const TripLoading();
}

final class TripFailed extends TripState {
  const TripFailed(this.reason);

  final TripLoadFailure reason;
}

sealed class TripLoaded extends TripState {
  const TripLoaded(this.trip);

  final Trip trip;
}

final class TripUpdating extends TripLoaded {
  const TripUpdating(super.trip);
}

final class TripRematching extends TripLoaded {
  const TripRematching(super.trip);
}

final class TripEnRoute extends TripLoaded {
  const TripEnRoute(super.trip);
}

final class TripArrived extends TripLoaded {
  const TripArrived(super.trip);
}

final class TripVerifying extends TripLoaded {
  const TripVerifying(super.trip);
}

final class TripAuthenticated extends TripLoaded {
  const TripAuthenticated(super.trip);
}

final class TripInProgress extends TripLoaded {
  const TripInProgress(super.trip);
}

final class TripAtDropoff extends TripLoaded {
  const TripAtDropoff(super.trip);
}

final class TripCompleted extends TripLoaded {
  const TripCompleted(super.trip);
}

final class TripCancelled extends TripLoaded {
  const TripCancelled(super.trip, this.reason);

  final TripCancelReason reason;
}

final class TripRefused extends TripLoaded {
  const TripRefused(super.trip, this.refusal);

  final DeliveryRefusal refusal;
}

final class TripReturned extends TripLoaded {
  const TripReturned(super.trip);
}
