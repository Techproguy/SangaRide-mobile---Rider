import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/model/ride/server_deadline.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

JsonReader withCurrency(JsonReader json, String? currency) =>
    json.has('currency') || currency == null ? json : JsonReader({...json.raw, 'currency': currency});

Set<RideAction>? allowedActionsOf(JsonReader json) {
  if (json.raw['allowedActions'] is! List) return null;
  return {
    for (final code in json.strings('allowedActions'))
      if (RideAction.fromCode(code) case final action when action != RideAction.unknown) action,
  };
}

class RideTimer {
  const RideTimer({required this.code, required this.endsAt, this.startsAt, this.label});

  static RideTimer? tryFrom(JsonReader json) {
    final code = json.strOrNull('code');
    final endsAt = serverInstantOrNull(json, 'endsAt');
    if (code == null || endsAt == null) return null;
    return RideTimer(
      code: code.toLowerCase(),
      endsAt: endsAt,
      startsAt: serverInstantOrNull(json, 'startsAt'),
      label: json.strOrNull('label'),
    );
  }

  static List<RideTimer> listOf(JsonReader json) {
    final raw = json.raw['timers'];
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) ?tryFrom(JsonReader.of(item)),
    ];
  }

  final String code;
  final DateTime endsAt;
  final DateTime? startsAt;
  final String? label;
}

class RouteChangeStatus {
  const RouteChangeStatus({this.eventId, this.appliedAt, this.driverSeenAt});

  static RouteChangeStatus? tryFrom(JsonReader? json) {
    if (json == null) return null;
    return RouteChangeStatus(
      eventId: json.strOrNull('eventId'),
      appliedAt: serverInstantOrNull(json, 'appliedAt'),
      driverSeenAt: serverInstantOrNull(json, 'driverSeenAt'),
    );
  }

  final String? eventId;
  final DateTime? appliedAt;
  final DateTime? driverSeenAt;

  bool get isUnseenByDriver => appliedAt != null && driverSeenAt == null;
}

enum EndHereStatus {
  none('none'),
  pendingDriver('pending_driver'),
  confirmed('confirmed'),
  done('done'),
  unknown('unknown');

  const EndHereStatus(this.code);

  final String code;

  static EndHereStatus fromCode(String? code) =>
      code == null ? none : enumByCodeIgnoringCase(values, code, (status) => status.code, unknown);
}

class TripRoundTrip {
  const TripRoundTrip({
    required this.phase,
    this.destinationName,
    this.originName,
    this.plannedWaitMinutes,
    this.waitRatePerMinute,
    this.waitEndsAt,
    this.driverMayEndAt,
    this.overstayStartedAt,
    this.overstayMinutes = 0,
    this.overstaySoFar,
    this.endHereStatus = EndHereStatus.none,
    this.endHereTotal,
  });

  static TripRoundTrip? tryFrom(JsonReader? raw, {String? currency}) {
    if (raw == null) return null;
    final json = withCurrency(raw, currency);
    final endHere = json.objectOrNull('endHere');
    final endHereJson = endHere == null ? null : withCurrency(endHere, currency);
    return TripRoundTrip(
      phase: RoundTripPhase.fromCode(json.strOrNull('phase')),
      destinationName: _placeName(json.objectOrNull('destination')),
      originName: _placeName(json.objectOrNull('origin')),
      plannedWaitMinutes: json.intOrNull('plannedWaitMinutes') ?? json.intOrNull('waitMinutes'),
      waitRatePerMinute: json.moneyOrNull('waitRatePerMinute'),
      waitEndsAt: serverInstantOrNull(json, 'waitEndsAt'),
      driverMayEndAt: serverInstantOrNull(json, 'driverMayEndAt'),
      overstayStartedAt: serverInstantOrNull(json, 'overstayStartedAt'),
      overstayMinutes: json.intOr('overstayMinutes', 0),
      overstaySoFar: json.moneyOrNull('overstaySoFar'),
      endHereStatus: EndHereStatus.fromCode(endHereJson?.strOrNull('status')),
      endHereTotal: endHereJson?.moneyOrNull('total'),
    );
  }

  static String? _placeName(JsonReader? place) {
    final name = place?.strOrNull('name');
    if (name != null && name.trim().isNotEmpty) return name;
    final address = place?.strOrNull('address');
    return address == null || address.trim().isEmpty ? null : address.split(',').first.trim();
  }

  final RoundTripPhase phase;
  final String? destinationName;
  final String? originName;
  final int? plannedWaitMinutes;
  final Money? waitRatePerMinute;
  final DateTime? waitEndsAt;
  final DateTime? driverMayEndAt;
  final DateTime? overstayStartedAt;
  final int overstayMinutes;
  final Money? overstaySoFar;
  final EndHereStatus endHereStatus;
  final Money? endHereTotal;

  bool get isOverstaying => overstayStartedAt != null || overstayMinutes > 0;

  bool get isEndHerePending => endHereStatus == EndHereStatus.pendingDriver;
}

class HourlyExtensionRequest {
  const HourlyExtensionRequest({
    required this.id,
    required this.status,
    required this.minutes,
    this.amount,
    this.expiresAt,
  });

  static HourlyExtensionRequest? tryFrom(JsonReader? raw, {String? currency}) {
    if (raw == null) return null;
    final json = withCurrency(raw, currency);
    final id = json.strOrNull('id') ?? json.strOrNull('extensionId');
    if (id == null) return null;
    final status = json.strOrNull('status');
    return HourlyExtensionRequest(
      id: id,
      status: sameCode(status, 'pending_driver') ? ExtensionStatus.pending : ExtensionStatus.fromCode(status),
      minutes: json.intOr('minutes', 0),
      amount: json.moneyOrNull('amount'),
      expiresAt: serverInstantOrNull(json, 'expiresAt'),
    );
  }

  final String id;
  final ExtensionStatus status;
  final int minutes;
  final Money? amount;
  final DateTime? expiresAt;

  bool get isPending => status == ExtensionStatus.pending;
}

class TripHourly {
  const TripHourly({
    required this.phase,
    this.bookedMinutes,
    this.extensionMinutes = 0,
    this.endsAt,
    this.overtimeEndsAt,
    this.includedKm,
    this.kmUsed,
    this.extraKmRate,
    this.overtimeRatePerMinute,
    this.extension,
    this.endRequestExpiresAt,
    this.endedBy,
  });

  static TripHourly? tryFrom(JsonReader? raw, {String? currency}) {
    if (raw == null) return null;
    final json = withCurrency(raw, currency);
    final endRequest = json.objectOrNull('endRequest');
    return TripHourly(
      phase: HourlyPhase.fromCode(json.strOrNull('phase')),
      bookedMinutes: json.intOrNull('bookedMinutes') ?? json.intOrNull('durationMin'),
      extensionMinutes: json.intOr('extensionMinutes', 0),
      endsAt: serverInstantOrNull(json, 'endsAt'),
      overtimeEndsAt: serverInstantOrNull(json, 'overtimeEndsAt'),
      includedKm: json.doubleOrNull('includedKm'),
      kmUsed: json.doubleOrNull('kmUsed'),
      extraKmRate: json.moneyOrNull('extraKmRate'),
      overtimeRatePerMinute: json.moneyOrNull('overtimeRatePerMinute'),
      extension: HourlyExtensionRequest.tryFrom(json.objectOrNull('extension'), currency: currency),
      endRequestExpiresAt: endRequest == null ? null : serverInstantOrNull(endRequest, 'expiresAt'),
      endedBy: json.strOrNull('endedBy'),
    );
  }

  final HourlyPhase phase;
  final int? bookedMinutes;
  final int extensionMinutes;
  final DateTime? endsAt;
  final DateTime? overtimeEndsAt;
  final double? includedKm;
  final double? kmUsed;
  final Money? extraKmRate;
  final Money? overtimeRatePerMinute;
  final HourlyExtensionRequest? extension;
  final DateTime? endRequestExpiresAt;
  final String? endedBy;

  bool get isOvertime => phase == HourlyPhase.overtime;

  HourlyExtensionRequest? get pendingExtension => extension?.isPending ?? false ? extension : null;
}
