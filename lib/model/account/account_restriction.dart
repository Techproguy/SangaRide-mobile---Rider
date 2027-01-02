import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum RestrictionLevel {
  suspended('suspended'),
  banned('banned');

  const RestrictionLevel(this.code);

  final String code;

  static RestrictionLevel? tryFromCode(String? code) {
    for (final level in values) {
      if (level.code == code) return level;
    }
    return null;
  }
}

class AccountRestriction {
  const AccountRestriction({
    required this.level,
    required this.appealable,
    this.reason,
    this.since,
    this.appealDeadline,
  });

  // TODO(board #290): the restriction object is not in /api-json yet, confirm level, reason, since, appealable and appealDeadline on staging
  static AccountRestriction? tryFromReader(JsonReader? reader, {String? status}) {
    final level = RestrictionLevel.tryFromCode(reader?.strOrNull('level')) ?? RestrictionLevel.tryFromCode(status);
    if (level == null) return null;
    final reason = reader?.strOrNull('reason')?.trim();
    return AccountRestriction(
      level: level,
      reason: reason == null || reason.isEmpty ? null : reason,
      since: reader?.timeOrNull('since')?.toLocal(),
      appealable: reader?.boolOr('appealable', true) ?? true,
      appealDeadline: reader?.timeOrNull('appealDeadline')?.toLocal(),
    );
  }

  final RestrictionLevel level;
  final String? reason;
  final DateTime? since;
  final bool appealable;
  final DateTime? appealDeadline;

  bool get isBanned => level == RestrictionLevel.banned;

  Map<String, dynamic> toJson() => {
    'level': level.code,
    'reason': reason,
    'since': since?.toUtc().toIso8601String(),
    'appealable': appealable,
    'appealDeadline': appealDeadline?.toUtc().toIso8601String(),
  };
}

class AccountStanding {
  const AccountStanding({this.restriction, this.outstandingBalance});

  static const List<String> _keys = ['status', 'restriction', 'outstandingBalance'];

  static Map<String, dynamic> fieldsIn(Map<String, dynamic> json) => {
    for (final key in _keys)
      if (json.containsKey(key)) key: json[key],
  };

  static AccountStanding? tryFromReader(JsonReader reader) {
    final hasStanding = reader.has('status') || reader.has('restriction') || reader.has('outstandingBalance');
    if (!hasStanding) return null;
    return AccountStanding(
      restriction: AccountRestriction.tryFromReader(
        reader.objectOrNull('restriction'),
        status: reader.strOrNull('status'),
      ),
      outstandingBalance: reader.moneyOrNull('outstandingBalance'),
    );
  }

  final AccountRestriction? restriction;
  final Money? outstandingBalance;
}
