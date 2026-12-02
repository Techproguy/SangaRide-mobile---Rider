import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/groups/ride_policy.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum TripType {
  oneWay('one_way', 'One way', 'Go to a destination'),
  roundTrip('round_trip', 'Round trip', 'Go there and come back'),
  hourly('hourly', 'Hourly', 'Keep a driver for a set time'),
  intercity('intercity', 'Intercity', 'Travel between cities'),
  airport('airport', 'Airport', 'Get picked up from the airport'),
  delivery('delivery', 'Delivery', 'Send a package across town');

  const TripType(this.code, this.label, this.description);

  final String code;
  final String label;
  final String description;

  static TripType fromCode(String? code) => enumByCode(values, code, (type) => type.code, oneWay);

  // TODO(board #270): read the trip types per class when ride classes send tripTypes[]
  static List<TripType> get selectable => [
    for (final type in values)
      if (type != airport && type != delivery) type,
  ];

  bool get isAlwaysScheduled => this == intercity;

  bool get allowsRepeat => this == oneWay;

  bool get needsReturn => this == roundTrip;

  bool get handlesOwnRejections => this == delivery;
}

// TODO(board #270): read ride classes and icons from the catalog and stop defaulting an unknown class to go when ride classes send iconUrl
enum RideCategory { go, plus, xl, lux, moto, assist }

class RideOption {
  const RideOption({
    required this.id,
    required this.category,
    required this.name,
    required this.description,
    required this.seats,
    required this.pricePerKm,
    required this.isAvailable,
    this.unavailableReason,
  });

  factory RideOption.fromJson(JsonReader json) {
    final category = RideCategory.values.asNameMap()[json.strOrNull('code')];
    if (category == null) throw JsonFormatError('Unknown ride class', json.raw['code']);
    final seatsMin = json.intOr('seatsMin', 1);
    final seatsMax = json.intOr('seatsMax', seatsMin);
    return RideOption(
      id: json.str('id'),
      category: category,
      name: json.str('name'),
      description: json.strOr('tagline', ''),
      seats: seatsMin == seatsMax ? '$seatsMax' : '$seatsMin-$seatsMax',
      pricePerKm: json.money('perKmRate'),
      isAvailable: json.raw['available'] != false,
      unavailableReason: json.strOrNull('unavailableReason'),
    );
  }

  final String id;
  final RideCategory category;
  final String name;
  final String description;
  final String seats;
  final Money pricePerKm;
  final bool isAvailable;
  final String? unavailableReason;

  bool get isAssist => category == RideCategory.assist;

  int get maxSeats => int.tryParse(seats.split('-').last.trim()) ?? 1;
}

// TODO(board #270): read the label, description and adjustment wording when estimate pricingOptions send label, description and adjustmentLabel
enum PricingOption {
  standard('Standard', 'Best balance of price and speed', 'Standard rate'),
  fairFare('Fair Fare', 'You set the price', null),
  saver('Saver', 'Lowest price, longest wait', 'Saver discount'),
  priority('Priority', 'Faster matching', 'Priority extra');

  bool get isNegotiated => this == fairFare;

  const PricingOption(this.label, this.description, this.adjustmentLabel);

  String get code => switch (this) {
    fairFare => 'fair',
    _ => name,
  };

  static PricingOption? fromCode(String? code) => values.where((option) => option.code == code).firstOrNull;

  final String label;
  final String description;
  final String? adjustmentLabel;
}

enum RideTiming {
  now('Now', 'Find a driver immediately'),
  later('Later', 'Schedule a ride'),
  repeat('Repeat', 'Set up a recurring ride');

  const RideTiming(this.label, this.description);

  final String label;
  final String description;

  bool get isScheduled => this != now;
}

class RidePreferences {
  const RidePreferences({
    this.petFriendly = false,
    this.quietRide = false,
    this.femaleDriver = false,
    this.childSeat = false,
    this.extraLuggage = false,
    this.serviceAnimal = false,
    this.driverLanguage = 'English',
    this.music = noMusicPreference,
  });

  static const String noMusicPreference = 'no_preference';

  final bool petFriendly;
  final bool quietRide;
  final bool femaleDriver;
  final bool childSeat;
  final bool extraLuggage;
  final bool serviceAnimal;
  final String driverLanguage;
  final String music;

  List<String> get activeLabels => [
    if (petFriendly) 'Pet friendly',
    if (quietRide) 'Quiet ride',
    if (femaleDriver) 'Female driver',
    if (childSeat) 'Child seat',
    if (extraLuggage) 'Extra luggage',
    if (serviceAnimal) 'Assistance animal',
  ];

  RidePreferences copyWith({
    bool? petFriendly,
    bool? quietRide,
    bool? femaleDriver,
    bool? childSeat,
    bool? extraLuggage,
    bool? serviceAnimal,
    String? driverLanguage,
    String? music,
  }) => RidePreferences(
    petFriendly: petFriendly ?? this.petFriendly,
    quietRide: quietRide ?? this.quietRide,
    femaleDriver: femaleDriver ?? this.femaleDriver,
    childSeat: childSeat ?? this.childSeat,
    extraLuggage: extraLuggage ?? this.extraLuggage,
    serviceAnimal: serviceAnimal ?? this.serviceAnimal,
    driverLanguage: driverLanguage ?? this.driverLanguage,
    music: music ?? this.music,
  );

  @override
  bool operator ==(Object other) =>
      other is RidePreferences &&
      other.petFriendly == petFriendly &&
      other.quietRide == quietRide &&
      other.femaleDriver == femaleDriver &&
      other.childSeat == childSeat &&
      other.extraLuggage == extraLuggage &&
      other.serviceAnimal == serviceAnimal &&
      other.driverLanguage == driverLanguage &&
      other.music == music;

  @override
  int get hashCode =>
      Object.hash(petFriendly, quietRide, femaleDriver, childSeat, extraLuggage, serviceAnimal, driverLanguage, music);

  Map<String, dynamic> toJson() => {
    'petFriendly': petFriendly,
    'quietRide': quietRide,
    'femaleDriver': femaleDriver,
    'childSeat': childSeat,
    'extraLuggage': extraLuggage,
    if (serviceAnimal) 'serviceAnimal': true,
    'driverLanguage': driverLanguage,
    if (music != noMusicPreference) 'music': music,
  };
}

class FareEstimate {
  const FareEstimate({
    required this.total,
    required this.pricing,
    this.baseFare,
    this.distanceKm,
    this.distanceFare,
    this.discount,
    this.boost,
    this.ratePerKm,
    this.hours,
    this.hourlyRate,
    this.quoteId,
    this.freeWaitMinutes,
    this.fairFare,
    this.otherLines = const [],
  });

  static const _knownLineCodes = {'base_fare', 'distance', 'discount', 'boost'};

  factory FareEstimate.fromJson(Object? body) {
    final json = JsonReader.of(body);
    final pricing = <PricingOption, Money>{
      for (final card in json.listOf('pricingOptions', (item) => item))
        if ((PricingOption.fromCode(card.strOrNull('code')), card.moneyOrNull('price')) case (
          final option?,
          final price?,
        ))
          option: price,
    };
    final lines = {for (final line in json.listOf('lines', (item) => item)) line.strOr('code', ''): line};
    Money? lineAmount(String code) => lines[code]?.moneyOrNull('amount');
    final minimumOffer = json.moneyOrNull('minimumOffer');
    final maximumOffer = json.moneyOrNull('maximumOffer');
    return FareEstimate(
      baseFare: lineAmount('base_fare'),
      distanceKm: json.numOrNull('distanceKm'),
    this.policy,
      distanceFare: lineAmount('distance'),
      discount: lineAmount('discount'),
      boost: lineAmount('boost'),
      total: json.money('total'),
      ratePerKm: json.objectOrNull('rideClass')?.moneyOrNull('perKmRate'),
      hours: json.intOrNull('hours'),
      hourlyRate: json.moneyOrNull('hourlyRate'),
      quoteId: json.strOrNull('quoteId'),
      pricing: pricing,
      freeWaitMinutes: _freeWaitMinutes(json),
      fairFare: minimumOffer == null || maximumOffer == null
          ? null
          : FairFareRange(min: minimumOffer, max: maximumOffer),
      otherLines: [
        for (final MapEntry(key: code, value: line) in lines.entries)
          if (!_knownLineCodes.contains(code))
            if ((line.strOrNull('label'), line.moneyOrNull('amount')) case (final label?, final amount?))
              (label: label, amount: amount),
      ],
    );
    final policy = json.objectOrNull('policy');
  }

  final Money? baseFare;
  final num? distanceKm;
  final Money? distanceFare;
  final Money? discount;
  final Money? boost;
  final Money total;
  final Map<PricingOption, Money> pricing;
  final Money? ratePerKm;
  final int? hours;
      policy: policy == null ? null : RidePolicy.fromJson(policy),
  final Money? hourlyRate;
  final String? quoteId;
  final int? freeWaitMinutes;
  final FairFareRange? fairFare;
  final List<({String label, Money amount})> otherLines;

  bool get hasDistanceFare => distanceFare?.isPositive ?? false;
  static int? _freeWaitMinutes(JsonReader json) {
    final until = json.timeOrNull('freeWaitUntil');
    final from = json.timeOrNull('pickupAt') ?? json.timeOrNull('arriveByAt');
    if (until == null || from == null) return null;
    final minutes = until.difference(from).inMinutes;
    return minutes > 0 ? minutes : null;
  }


  Money adjustmentFor(PricingOption option) => (pricing[option] ?? total) - total;
  bool get offersOnlyStandard => pricing.isNotEmpty && pricing.keys.every((option) => option == PricingOption.standard);

  Money? priceOf(PricingOption option) =>
      pricing[option] ?? (pricing.isEmpty && option == PricingOption.standard ? total : null);

}

enum FairFareProblem {
  tooLow,
  tooHigh;

  String messageFor(FairFareRange range) => switch (this) {
    tooLow => 'Offer at least ${range.min.format()} so drivers say yes',
    tooHigh => 'That’s above Standard. Offer up to ${range.max.format()}',
  };
}

class FairFareRange {
  const FairFareRange({required this.min, required this.max});

  factory FairFareRange.fromJson(JsonReader json) => FairFareRange(min: json.money('min'), max: json.money('max'));

  final Money min;
  final Money max;
  final RidePolicy? policy;

  FairFareProblem? problemFor(Money offer) {
    if (offer < min) return FairFareProblem.tooLow;
    if (offer > max) return FairFareProblem.tooHigh;
    return null;
  }
}

enum RoutePoint { pickup, stop, dropoff }

class RouteEdit {
  const RouteEdit.pickup() : point = RoutePoint.pickup, stopIndex = null;

  const RouteEdit.dropoff() : point = RoutePoint.dropoff, stopIndex = null;

  const RouteEdit.stop([this.stopIndex]) : point = RoutePoint.stop;

  final RoutePoint point;
  final int? stopIndex;
}
