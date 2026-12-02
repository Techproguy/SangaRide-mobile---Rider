import 'package:sanga_ride_ui/sanga_ride_ui.dart';
import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

enum GroupFailure {
  alreadyInGroup(
    'already_in_group',
    'You’re already in a group like this',
    'Leave your current one first, then you can start or join another.',
  ),
  nameRequired(ServerCode.nameRequired, 'Name your group', 'Give it a name so everyone knows what it is.'),
  invalidCode('invalid_code', 'That code doesn’t match', 'Check the code with whoever sent it and try again.'),
  expiredCode('expired_code', 'That code has expired', 'Ask for a fresh code and try again.'),
  phoneInGroup('phone_in_group', 'They’re already in', 'That number is already part of this group.'),
  invalidPhone(ServerCode.invalidPhone, 'We can’t text that number', 'Check the number and try again.'),
  lastAdmin('last_admin', 'Someone has to stay in charge', 'Make another person an admin first, then try again.'),
  adminCannotLeave(
    'admin_cannot_leave',
    'Admins can’t leave',
    'Admins stay in charge of the group, so this one can’t be left.',
  ),
  notAllowed('not_allowed', 'Only admins can do that', 'Ask an admin of the group to do it for you.'),
  groupNotFound('group_not_found', 'We can’t find that group', 'It may have been removed. Head back and try again.'),
  inviteNotFound('invite_not_found', 'That invite is gone', 'It may have expired or been taken back.'),
  approvalNotFound('approval_not_found', 'Already handled', 'Someone already answered that request.'),
  approvalAlreadyDecided('approval_already_decided', 'Already handled', 'Someone already answered that request.'),
  approvalExpired('approval_expired', 'That request ran out of time', 'Nobody answered in time, so it has closed.'),
  rideCancelled('ride_cancelled', 'The ride was cancelled', 'The rider cancelled before anyone answered.'),
  memberNotFound('member_not_found', 'They’re no longer here', 'That person has already left or been removed.'),
  stillListed(
    'still_listed',
    'We couldn’t do that',
    'They’re still on the list. An open invite closes on its own when it expires.',
  ),
  connection('connection', SangaCommonCopy.unreachableTitle, SangaCommonCopy.connectionAnotherGo),
  unknown('unknown', SangaCommonCopy.somethingWentWrongOurSide, SangaCommonCopy.tryAgainInAMoment),
  unconfirmed(
    'unconfirmed',
    'We’re not sure that went through',
    'We refreshed the list so you can see what happened before you try again.',
  );

  const GroupFailure(this.code, this.title, this.message);

  final String code;
  final String title;
  final String message;

  bool get isNotFound => this == groupNotFound;

  bool get closesApproval =>
      this == approvalNotFound || this == approvalAlreadyDecided || this == approvalExpired || this == rideCancelled;

  bool get isGone => this == groupNotFound || this == notAllowed;

  static GroupFailure fromCode(String? code) =>
      enumByCode(values, code?.toLowerCase(), (failure) => failure.code, GroupFailure.unknown);

  static GroupFailure of(Object error) => switch (ProblemKind.of(error)) {
    ProblemOffline() => connection,
    ProblemRejected(:final code) => fromCode(code),
    _ => unknown,
  };
}

enum GroupRideBlock {
  spendingLimitReached(
    'spending_limit_reached',
    'Over your monthly limit',
    'This ride goes past your monthly limit. Ask an admin to raise it, or pay for this one yourself.',
  ),
  outsidePolicyHours(
    'outside_policy_hours',
    'Not at this time',
    'Group rides are only allowed during set hours, and this isn’t one of them.',
    aliases: ['outside_time_window'],
  ),
  rideClassNotAllowed(
    'ride_class_not_allowed',
    'That ride type isn’t allowed',
    'Pick one of the ride types your group allows.',
    aliases: ['ride_type_not_allowed'],
  ),
  placeNotApproved(
    'outside_approved_places',
    'That place isn’t on your list',
    'Group rides can only go to places an admin approved.',
    aliases: ['place_not_approved'],
  ),
  dailyRideLimit('daily_ride_limit', 'That’s all for today', 'You’ve used up today’s group rides. Try again tomorrow.'),
  ridesNotAllowed(
    'group_rides_not_allowed',
    'Group rides are switched off',
    'An admin turned off group rides for this person.',
  ),
  approvalDeclined(
    'approval_declined',
    'Your ride wasn’t approved',
    'An admin said no to this ride. You can still book and pay another way.',
  ),
  approvalExpired(
    'approval_expired',
    'The request ran out of time',
    'Nobody answered in time. Send the ride again or ask an admin directly.',
  );

  const GroupRideBlock(this.code, this.title, this.message, {this.aliases = const []});

  final String code;
  final String title;
  final String message;
  final List<String> aliases;

  bool get offersPersonalRide => this != approvalExpired;

  String messageFor({required String group, String? startHour, String? endHour}) {
    final start = _hourLabel(startHour);
    final end = _hourLabel(endHour);
    return switch (this) {
      outsidePolicyHours when start != null && end != null => '$group rides are allowed $start to $end',
      placeNotApproved => 'This trip isn’t to or from one of $group’s approved places.',
      _ => message,
    };
  }

  static String? _hourLabel(String? hour) {
    final match = RegExp(r'^0?(\d{1,2})(?::(\d{2}))?').firstMatch(hour?.trim() ?? '');
    if (match == null) return null;
    return '${match.group(1)}:${match.group(2) ?? '00'}';
  }

  static GroupRideBlock? tryFromCode(String? code) {
    final wanted = code?.toLowerCase();
    return values.where((block) => block.code == wanted || block.aliases.contains(wanted)).firstOrNull;
  }
}
