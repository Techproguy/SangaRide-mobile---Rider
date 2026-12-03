import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/ride/ride_match.dart';
import 'package:sanga_ride/model/ride/ride_request.dart';
import 'package:sanga_ride/model/trip/receipt_vat.dart';
import 'package:sanga_ride/model/trip/ride_booking.dart';
import 'package:sanga_ride/model/trip/trip_delivery.dart';
import 'package:sanga_ride/model/trip/wrapup/payment.dart';
import 'package:sanga_ride/model/trip/wrapup/receipt_documents.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptPlace {
  const ReceiptPlace({required this.name, required this.address});

  factory ReceiptPlace.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    final address = reader.strOr('address', '');
    return ReceiptPlace(name: reader.strOr('name', address), address: address);
  }

  final String name;
  final String address;
}

class ReceiptLine {
  const ReceiptLine({required this.key, required this.label, required this.amount});

  factory ReceiptLine.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    return ReceiptLine(
      key: reader.strOrNull('code') ?? reader.strOr('key', ''),
      label: reader.str('label'),
      amount: reader.money('amount'),
    );
  }

  final String key;
  final String label;
  final Money amount;

  String get signedAmount => amount.isNegative ? '-${amount.abs().format()}' : amount.format();
}

class ReceiptPayment {
  const ReceiptPayment({required this.method, this.last4, this.brand, this.group, this.display, this.isOwed = false});

  factory ReceiptPayment.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    final group = reader.objectOrNull('group');
    return ReceiptPayment(
      method: PaymentMethod.tryFromCode(reader.strOrNull('method')),
      last4: reader.strOrNull('last4'),
      brand: reader.strOrNull('brand'),
      group: group == null ? null : _groupOf(group),
      display: reader.strOrNull('display'),
      isOwed: reader.strOrNull('status') == 'owed',
    );
  }

  static PaymentGroup? _groupOf(JsonReader reader) {
    try {
      return PaymentGroup.fromJson(reader.raw);
    } catch (_) {
      return null;
    }
  }

  final PaymentMethod? method;
  final String? last4;
  final String? brand;
  final PaymentGroup? group;
  final String? display;
  final bool isOwed;

  String get label => switch ((method, group)) {
    (PaymentMethod.card, _) when last4 != null => [?_brandLabel, '•••• $last4'].join(' '),
    (PaymentMethod.wallet, final group?) => '${group.name} wallet',
    (final PaymentMethod method?, _) => method.label,
    _ => display ?? 'Paid',
  };

  String? get _brandLabel => switch (brand) {
    final value? when value.isNotEmpty => '${value[0].toUpperCase()}${value.substring(1)}',
    _ => null,
  };
}

class ReceiptDelivery {
  const ReceiptDelivery({
    required this.tier,
    required this.itemName,
    required this.recipientName,
    required this.deliveredAt,
    required this.proofPhotoUrl,
    this.packageSize,
  });

  factory ReceiptDelivery.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    return ReceiptDelivery(
      tier: reader.strOr('tier', 'standard'),
      itemName: reader.objectOrNull('item')?.strOr('name', '') ?? '',
      recipientName: reader.objectOrNull('recipient')?.strOr('name', '') ?? '',
      deliveredAt: reader.timeOrNull('deliveredAt')?.toLocal(),
      proofPhotoUrl: reader.strOrNull('proofOfDeliveryUrl'),
      packageSize: reader.strOrNull('packageSize'),
    );
  }

  final String tier;
  final String itemName;
  final String recipientName;
  final DateTime? deliveredAt;
  final String? proofPhotoUrl;
  final String? packageSize;

  String get packageSizeLabel => switch (packageSize) {
    final size? when size.isNotEmpty => '${size[0].toUpperCase()}${size.substring(1)}',
    _ => '',
  };

  String get tierLabel => DeliveryTier.labelOf(tier);
}

class TripReceipt {
  const TripReceipt({
    required this.tripId,
    required this.pickup,
    required this.dropoff,
    required this.stops,
    required this.distanceKm,
    required this.durationMinutes,
    required this.lines,
    required this.total,
    required this.paidWith,
    required this.paidAt,
    required this.driver,
    required this.vehicle,
    required this.category,
    required this.ratedStars,
    this.delivery,
    this.rideClassName,
    this.knowsCategory = false,
    this.booking = const RideBooking(),
    this.vat,
    this.receiptNumber,
    this.revision = 1,
    this.issuer,
    this.issuedAt,
    this.timeZone,
    this.routeMapUrl,
    this.driverFirstName,
    this.driverPlate,
    this.creditNotes = const [],
  });

  factory TripReceipt.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    final isRide = reader.strOrNull('kind') == 'ride';
    final delivery = isRide ? null : reader.objectOrNull('delivery');
    final payment = reader.objectOrNull('payment');
    final rideClass = reader.objectOrNull('rideClass');
    final classCategory = RideCategory.values.asNameMap()[rideClass?.strOrNull('code')];
    final category = classCategory ?? RideCategory.values.asNameMap()[reader.strOrNull('category')];
    return TripReceipt(
      tripId: reader.str('rideId'),
      pickup: ReceiptPlace.fromJson(reader.objectOrNull('pickup')?.raw ?? const {}),
      dropoff: ReceiptPlace.fromJson(reader.objectOrNull('dropoff')?.raw ?? const {}),
      stops: reader.listOf('stops', (stop) => ReceiptPlace.fromJson(stop.raw)),
      distanceKm: reader.doubleOrNull('distanceKm'),
      durationMinutes: reader.intOrNull('durationMin'),
      lines: reader.listOf('lines', (line) => ReceiptLine.fromJson(line.raw)),
      // TODO(board #385): drop the totalPaid fallback when receipts v2 send total on every receipt
      total: reader.moneyOrNull('total') ?? reader.money('totalPaid'),
      paidWith: ReceiptPayment.fromJson(payment?.raw ?? const {}),
      paidAt: (payment?.timeOrNull('paidAt') ?? reader.timeOrNull('completedAt'))?.toLocal() ?? DateTime.now(),
      driver: OfferDriver.fromJson(reader.raw['driver']),
      vehicle: DriverVehicle.fromJson(reader.raw['vehicle']),
      category: category ?? RideCategory.go,
      knowsCategory: category != null,
      rideClassName: rideClass?.strOrNull('name'),
      ratedStars: reader.objectOrNull('rating')?.intOrNull('stars'),
      delivery: delivery == null || delivery.raw.isEmpty ? null : ReceiptDelivery.fromJson(delivery.raw),
      booking: RideBooking.fromJson(reader),
      vat: ReceiptVat.tryFrom(reader),
      receiptNumber: reader.strOrNull('receiptNumber'),
      revision: reader.intOr('revision', 1),
      issuer: ReceiptIssuer.tryFrom(reader.objectOrNull('issuer')),
      issuedAt: reader.timeOrNull('issuedAt')?.toLocal(),
      timeZone: reader.strOrNull('timeZone'),
      routeMapUrl: reader.strOrNull('routeMapUrl'),
      driverFirstName: reader.objectOrNull('driver')?.strOrNull('firstName'),
      driverPlate: reader.objectOrNull('driver')?.strOrNull('plateNumber'),
      creditNotes: [for (final note in reader.listOf('creditNotes', (item) => item)) ?ReceiptCreditNote.tryFrom(note)],
    );
  }

  final String tripId;
  final ReceiptPlace pickup;
  final ReceiptPlace dropoff;
  final List<ReceiptPlace> stops;
  final double? distanceKm;
  final int? durationMinutes;
  final List<ReceiptLine> lines;
  final Money total;
  final ReceiptPayment paidWith;
  final DateTime paidAt;
  final OfferDriver driver;
  final DriverVehicle vehicle;
  final RideCategory category;
  final int? ratedStars;
  final ReceiptDelivery? delivery;
  final String? rideClassName;
  final bool knowsCategory;
  final RideBooking booking;
  final ReceiptVat? vat;
  final String? receiptNumber;
  final int revision;
  final ReceiptIssuer? issuer;
  final DateTime? issuedAt;
  final String? timeZone;
  final String? routeMapUrl;
  final String? driverFirstName;
  final String? driverPlate;
  final List<ReceiptCreditNote> creditNotes;

  bool get isRevised => revision > 1;

  String? get plateNumber => driverPlate ?? (vehicle.plate.isEmpty ? null : vehicle.plateLabel);

  bool get isDelivery => delivery != null;

  TripReceipt withCategory(RideCategory value) => TripReceipt(
    tripId: tripId,
    pickup: pickup,
    dropoff: dropoff,
    stops: stops,
    distanceKm: distanceKm,
    durationMinutes: durationMinutes,
    lines: lines,
    total: total,
    paidWith: paidWith,
    paidAt: paidAt,
    driver: driver,
    vehicle: vehicle,
    category: value,
    ratedStars: ratedStars,
    delivery: delivery,
    rideClassName: rideClassName,
    knowsCategory: true,
    booking: booking,
    vat: vat,
    receiptNumber: receiptNumber,
    revision: revision,
    issuer: issuer,
    issuedAt: issuedAt,
    timeZone: timeZone,
    routeMapUrl: routeMapUrl,
    driverFirstName: driverFirstName,
    driverPlate: driverPlate,
    creditNotes: creditNotes,
  );

  bool get isRated => ratedStars != null;

  String? get distanceLabel => distanceKm == null ? null : SangaDistance.fromKilometers(distanceKm!);

  String? get durationLabel => durationMinutes == null ? null : SangaPlural.count(durationMinutes!, 'minute');
}

enum ReceiptFailure {
  notReady('payment_pending', 'Your receipt isn’t ready yet', 'It shows up as soon as your payment is confirmed.'),
  notFound('trip_not_found', 'We can’t find this receipt', 'This trip may have been removed. Head back and try again.'),
  connection('connection', 'We couldn’t load your receipt', 'Check your connection and try again.'),
  unknown('unknown', SangaCommonCopy.somethingWentWrong, SangaCommonCopy.serverTrouble);

  const ReceiptFailure(this.code, this.title, this.message);

  final String code;
  final String title;
  final String message;

  bool get canRetry => this != notFound;

  static ReceiptFailure fromCode(String? code) => enumByCode(values, code, (failure) => failure.code, unknown);

  static ReceiptFailure of(Object error) {
    if (error is ApiException && error.kind == ApiFailureKind.rejected) {
      return error.statusCode == 404 ? notFound : fromCode(error.code);
    }
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => connection,
      _ => unknown,
    };
  }
}

sealed class ReceiptState {
  const ReceiptState();
}

final class ReceiptLoading extends ReceiptState {
  const ReceiptLoading();
}

final class ReceiptLoaded extends ReceiptState {
  const ReceiptLoaded(this.receipt);

  final TripReceipt receipt;
}

final class ReceiptFailed extends ReceiptState {
  const ReceiptFailed(this.reason);

  final ReceiptFailure reason;
}
