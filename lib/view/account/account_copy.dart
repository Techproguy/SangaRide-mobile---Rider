import 'package:intl/intl.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

abstract final class AccountCopy {
  static final DateFormat _month = DateFormat('MMMM y');

  static String get _graceWindow {
    final days = ServerConfig.current.deletionGraceDays;
    return days == null ? 'the grace period' : SangaPlural.count(days, 'day');
  }

  static List<String> get deletionConsequences => [
    'Your account is scheduled for deletion and disappears after $_graceWindow',
    'Log back in during that time and your account stays right where it was',
    'Your ride history and saved places go with it',
    'Records we must keep by law stay with us',
  ];

  static String get deletionWindow => 'Log in within $_graceWindow to keep your account.';
  static String get removedAfterGraceWindow => 'Removed after $_graceWindow';
  static const String checkAgain = 'Check again';
  static const String email = 'Email';
  static const String save = 'Save';
  static const String accessibilitySection = 'Accessibility';
  static const String extraTimeTitle = 'I need extra time to get in and out';
  static const String extraTimeConsent =
      'Wait fees are never charged on any class. We only use this to waive wait fees.';

  static String tripsLine(Account account) {
    final rides = account.ridesCount;
    return SangaPlural.count(rides, 'trip');
  }

  static String memberLine(Account account) {
    final since = account.memberSince;
    return since == null ? tripsLine(account) : 'Riding with Sanga since ${_month.format(since)}';
  }

  static String verificationLabel(VerificationStatus status) => switch (status) {
    VerificationStatus.verified => 'Verified',
    VerificationStatus.pending => 'In review',
    VerificationStatus.rejected || VerificationStatus.actionNeeded => 'Action needed',
    VerificationStatus.unverified => 'Not verified',
  };

  static String unreadLabel(int count) => count > 99 ? '99+' : '$count';
}
