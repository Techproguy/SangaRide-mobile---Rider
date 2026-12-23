import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/groups/group_kind.dart';

import 'dart:convert';

import 'package:sanga_ride/model/location/place.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class MemberPermissions {
  const MemberPermissions({
    required this.bookRides,
    required this.bookForOthers,
    required this.useGroupWallet,
    required this.viewHistory,
  });

  factory MemberPermissions.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return MemberPermissions(
      bookRides: reader.boolOr('bookRides', false),
      bookForOthers: reader.boolOr('bookForOthers', false),
      useGroupWallet: reader.boolOr('useWallet', false),
      viewHistory: reader.boolOr('viewHistory', false),
    );
  }

  final bool bookRides;
  final bool bookForOthers;
  final bool useGroupWallet;
  final bool viewHistory;

  MemberPermissions copyWith({bool? bookRides, bool? bookForOthers, bool? useGroupWallet, bool? viewHistory}) =>
      MemberPermissions(
        bookRides: bookRides ?? this.bookRides,
        bookForOthers: bookForOthers ?? this.bookForOthers,
        useGroupWallet: useGroupWallet ?? this.useGroupWallet,
        viewHistory: viewHistory ?? this.viewHistory,
      );

  Map<String, dynamic> toJson() => {
    'bookRides': bookRides,
    'bookForOthers': bookForOthers,
    'useWallet': useGroupWallet,
    'viewHistory': viewHistory,
  };
}

enum MemberAlertKind { tripStarted, tripEnded, sos, overLimit }

class MemberAlerts {
  const MemberAlerts({required this.tripStarted, required this.tripEnded, required this.sos, required this.overLimit});

  factory MemberAlerts.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    // TODO(board #270): drop the all-on alert defaults when group members return alerts{tripStarted,tripEnded,sos,overLimit}
    return MemberAlerts(
      tripStarted: reader.boolOr('tripStarted', true),
      tripEnded: reader.boolOr('tripEnded', true),
      sos: reader.boolOr('sos', true),
      overLimit: reader.boolOr('overLimit', true),
    );
  }

  final bool tripStarted;
  final bool tripEnded;
  final bool sos;
  final bool overLimit;

  MemberAlerts copyWith({bool? tripStarted, bool? tripEnded, bool? sos, bool? overLimit}) => MemberAlerts(
    tripStarted: tripStarted ?? this.tripStarted,
    tripEnded: tripEnded ?? this.tripEnded,
    sos: sos ?? this.sos,
    overLimit: overLimit ?? this.overLimit,
  );

  Map<String, dynamic> toJson() => {
    'tripStarted': tripStarted,
    'tripEnded': tripEnded,
    'sos': sos,
    'overLimit': overLimit,
  };
}

class TimeWindow {
  const TimeWindow({required this.from, required this.to});

  static TimeWindow? tryFromReader(JsonReader? reader) {
    final from = reader?.strOrNull('from');
    final to = reader?.strOrNull('to');
    if (from == null || to == null) return null;
    return TimeWindow(from: from, to: to);
  }

  static String encode(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  static (int, int) decode(String value) {
    final parts = value.split(':');
    return (int.parse(parts[0]), int.parse(parts[1]));
  }

  final String from;
  final String to;

  Map<String, dynamic> toJson() => {'from': from, 'to': to};
}

class ApprovedPlace {
  const ApprovedPlace({required this.id, required this.label, required this.place});

  factory ApprovedPlace.fromReader(JsonReader reader) => ApprovedPlace(
    id: reader.strOr('id', ''),
    label: reader.strOr('label', ''),
    place: Place.fromJson(reader.object('place').raw),
  );

  factory ApprovedPlace.of(Place place) {
    final spot = place.coordinates;
    final id = place.placeId.isEmpty && spot != null ? 'pin_${spot.latitude}_${spot.longitude}' : place.placeId;
    return ApprovedPlace(id: id, label: place.name, place: place);
  }

  final String id;
  final String label;
  final Place place;

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'place': place.toJson()};
}

class MemberLimits {
  const MemberLimits({
    required this.monthlySpend,
    required this.overLimit,
    required this.ridesPerDay,
    required this.timeWindow,
    required this.rideTypes,
    required this.approvedPlaces,
  });

  factory MemberLimits.fromMember(JsonReader member) {
    final extras = JsonReader.of(member.raw['limits']);
    return MemberLimits(
      monthlySpend: member.moneyOrNull('monthlySpendLimit'),
      overLimit: OverLimitAction.fromCode(member.strOrNull('overLimitAction')),
      ridesPerDay: extras.intOrNull('ridesPerDay'),
      timeWindow: TimeWindow.tryFromReader(extras.objectOrNull('timeWindow')),
      rideTypes: extras.raw['rideTypes'] is List ? extras.strings('rideTypes') : null,
      approvedPlaces: extras.listOf('approvedPlaces', ApprovedPlace.fromReader),
    );
  }

  // TODO(board #270): drop the minimum monthly spend when the group returns limits.minMonthlySpend
  static const Map<SangaRegion, int> _minimumSpendByRegion = {SangaRegion.ng: 1000, SangaRegion.us: 5};

  static Money get minimumMonthlySpend =>
      Money.major(_minimumSpendByRegion[SangaRegion.ofCurrency(SangaMoney.currency)] ?? 1);

  final Money? monthlySpend;
  final OverLimitAction overLimit;
  final int? ridesPerDay;
  final TimeWindow? timeWindow;
  final List<String>? rideTypes;
  final List<ApprovedPlace> approvedPlaces;

  MemberLimits copyWith({
    Money? Function()? monthlySpend,
    OverLimitAction? overLimit,
    int? Function()? ridesPerDay,
    TimeWindow? Function()? timeWindow,
    List<String>? Function()? rideTypes,
    List<ApprovedPlace>? approvedPlaces,
  }) => MemberLimits(
    monthlySpend: monthlySpend == null ? this.monthlySpend : monthlySpend(),
    overLimit: overLimit ?? this.overLimit,
    ridesPerDay: ridesPerDay == null ? this.ridesPerDay : ridesPerDay(),
    timeWindow: timeWindow == null ? this.timeWindow : timeWindow(),
    rideTypes: rideTypes == null ? this.rideTypes : rideTypes(),
    approvedPlaces: approvedPlaces ?? this.approvedPlaces,
  );

  Map<String, dynamic> extrasJson() => {
    'ridesPerDay': ridesPerDay,
    'timeWindow': timeWindow?.toJson(),
    'rideTypes': rideTypes,
    'approvedPlaces': [for (final place in approvedPlaces) place.toJson()],
  };
}

class GroupMember {
  const GroupMember({
    required this.id,
    this.userId = '',
    required this.name,
    required this.phone,
    required this.photoUrl,
    required this.relation,
    required this.role,
    required this.status,
    required this.permissions,
    required this.limits,
    required this.alerts,
    required this.monthSpent,
  });

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return GroupMember(
      id: reader.str('id'),
      userId: reader.strOr('userId', ''),
      name: _nameOf(reader),
      phone: reader.strOrNull('phone') ?? reader.objectOrNull('user')?.strOrNull('phone') ?? '',
      photoUrl: reader.strOrNull('photoUrl') ?? reader.objectOrNull('user')?.strOrNull('photoUrl'),
      relation: reader.strOr('relation', ''),
      role: GroupRole.fromCode(reader.strOrNull('role')),
      status: MemberStatus.fromCode(reader.strOrNull('status')),
      permissions: MemberPermissions.fromJson(reader.objectOrNull('permissions')?.raw ?? const {}),
      limits: MemberLimits.fromMember(reader),
      alerts: MemberAlerts.fromJson(reader.objectOrNull('alerts')?.raw ?? const {}),
      monthSpent: reader.money('monthSpent'),
    );
  }

  static const String fallbackName = 'Member';

  static String _nameOf(JsonReader reader) {
    final person = reader.objectOrNull('user') ?? reader;
    final full = [person.strOrNull('firstName'), person.strOrNull('lastName')].nonNulls.join(' ').trim();
    final named = reader.strOrNull('name') ?? person.strOrNull('displayName') ?? full;
    return named.trim().isEmpty ? fallbackName : named.trim();
  }

  bool get hasName => name != fallbackName;

  GroupMember named(String name) => GroupMember(
    id: id,
    userId: userId,
    name: name,
    phone: phone,
    photoUrl: photoUrl,
    relation: relation,
    role: role,
    status: status,
    permissions: permissions,
    limits: limits,
    alerts: alerts,
    monthSpent: monthSpent,
  );

  final String id;
  final String userId;
  final String name;
  final String phone;
  final String? photoUrl;
  final String relation;
  final GroupRole role;
  final MemberStatus status;
  final MemberPermissions permissions;
  final MemberLimits limits;
  final MemberAlerts alerts;
  final Money monthSpent;

  bool get isInvited => status == MemberStatus.invited;

  String get firstName => hasName ? name.trim().split(RegExp(r'\s+')).first : 'this member';

  String get caption => isInvited ? '$relation · Invited' : relation;
}

class MemberPatch {
  const MemberPatch({this.role, this.relation, this.permissions, this.limits, this.alerts});

  final GroupRole? role;
  final String? relation;
  final MemberPermissions? permissions;
  final MemberLimits? limits;
  final MemberAlerts? alerts;

  Map<String, dynamic> changesAgainst(GroupMember member) {
    return {
      if (role != null && role != member.role) 'role': role!.code,
      if (relation != null && relation != member.relation) 'relation': relation,
      if (permissions != null) ..._section('permissions', permissions!.toJson(), member.permissions.toJson()),
      if (limits != null) ..._limitChanges(limits!, member.limits),
      if (alerts != null) ..._section('alerts', alerts!.toJson(), member.alerts.toJson()),
    };
  }

  static Map<String, dynamic> _limitChanges(MemberLimits wanted, MemberLimits current) => {
    if (wanted.monthlySpend != current.monthlySpend) 'monthlySpendLimit': wanted.monthlySpend?.major,
    if (wanted.overLimit != current.overLimit) 'overLimitAction': wanted.overLimit.code,
    ..._section('limits', wanted.extrasJson(), current.extrasJson()),
  };

  static Map<String, dynamic> _section(String key, Map<String, dynamic> wanted, Map<String, dynamic> current) {
    final changed = {
      for (final entry in wanted.entries)
        if (jsonEncode(entry.value) != jsonEncode(current[entry.key])) entry.key: entry.value,
    };
    return changed.isEmpty ? const {} : {key: changed};
  }
}
