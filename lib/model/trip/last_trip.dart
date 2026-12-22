import 'package:sanga_ride_core/sanga_ride_core.dart';

class LastTrip {
  const LastTrip({
    required this.tripId,
    required this.driverName,
    required this.car,
    required this.plate,
    required this.savedAt,
    this.pin,
    this.callNumber,
  });

  factory LastTrip.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    return LastTrip(
      tripId: reader.str('tripId'),
      driverName: reader.strOr('driverName', ''),
      car: reader.strOr('car', ''),
      plate: reader.strOr('plate', ''),
      savedAt: reader.time('savedAt').toLocal(),
      pin: reader.strOrNull('pin'),
      callNumber: reader.strOrNull('callNumber'),
    );
  }

  final String tripId;
  final String driverName;
  final String car;
  final String plate;
  final DateTime savedAt;
  final String? pin;
  final String? callNumber;

  Map<String, dynamic> toJson() => {
    'tripId': tripId,
    'driverName': driverName,
    'car': car,
    'plate': plate,
    'savedAt': savedAt.toUtc().toIso8601String(),
    'pin': ?pin,
    'callNumber': ?callNumber,
  };

  bool hasSameFacts(LastTrip other) =>
      tripId == other.tripId &&
      driverName == other.driverName &&
      car == other.car &&
      plate == other.plate &&
      pin == other.pin &&
      callNumber == other.callNumber;
}
