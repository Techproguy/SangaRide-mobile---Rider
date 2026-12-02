import 'package:sanga_ride_core/sanga_ride_core.dart';

enum RideBookedFor {
  self('self'),
  family('family'),
  other('other'),
  business('business'),
  unknown('unknown');

  const RideBookedFor(this.code);

  final String code;

  bool get namesPassenger => this == family || this == other;

  static RideBookedFor fromCode(String? code) => enumByCode(values, code, (value) => value.code, unknown);
}

class RideBooker {
  const RideBooker({required this.name, this.id});

  final String? id;
  final String name;
}

class RideBooking {
  const RideBooking({
    this.bookedFor = RideBookedFor.unknown,
    this.passengerFirstName,
    this.booker,
    this.payerKind,
    this.payerName,
    this.passengerLink,
  });

  factory RideBooking.fromJson(JsonReader ride) {
    final passenger = ride.objectOrNull('passenger');
    final bookedBy = ride.objectOrNull('bookedBy');
    final payer = ride.objectOrNull('payer');
    final bookerName = bookedBy?.strOrNull('name');
    return RideBooking(
      bookedFor: RideBookedFor.fromCode(ride.strOrNull('bookedFor')),
      passengerFirstName: _firstWord(
        passenger?.strOrNull('firstName') ?? passenger?.strOrNull('fullName') ?? passenger?.strOrNull('name'),
      ),
      booker: bookedBy == null || (bookerName == null && bookedBy.strOrNull('id') == null)
          ? null
          : RideBooker(id: bookedBy.strOrNull('id'), name: bookerName ?? ''),
      payerKind: payer?.strOrNull('type'),
      payerName: payer?.strOrNull('name'),
      passengerLink: ride.objectOrNull('links')?.strOrNull('passenger'),
    );
  }

  static const Set<String> _companyPayers = {'company', 'business', 'group'};

  static String? _firstWord(String? name) {
    final trimmed = name?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.split(RegExp(r'\s+')).first;
  }

  final RideBookedFor bookedFor;
  final String? passengerFirstName;
  final RideBooker? booker;
  final String? payerKind;
  final String? payerName;
  final String? passengerLink;

  bool isBookedByOtherThan(String? viewerId) {
    final bookerId = booker?.id;
    return bookerId != null && viewerId != null && bookerId != viewerId;
  }

  String? get bookerLabel {
    final company = payerName;
    if (company != null && company.isNotEmpty && _companyPayers.contains(payerKind)) return company;
    final name = booker?.name;
    return name == null || name.isEmpty ? null : name;
  }

  String? get passengerLabel => bookedFor.namesPassenger ? passengerFirstName : null;
}
