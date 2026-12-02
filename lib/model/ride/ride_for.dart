import 'package:sanga_ride_ui/sanga_ride_ui.dart';
import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/model/ride/ride_load_problem.dart';
import 'package:sanga_ride/model/ride/server_deadline.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride/core/api/send_codes.dart';

enum RideForKind {
  me('Me', 'You’re the one riding'),
  family('Family member', 'Book it for someone in your family group'),
  someone('Someone else', 'Send a ride to another person'),
  business('Business ride', 'Charged to your company, with a purpose');

  const RideForKind(this.label, this.description);

  final String label;
  final String? description;
}

enum PassengerGender {
  male('male', 'Male'),
  female('female', 'Female');

  const PassengerGender(this.code, this.label);

  final String code;
  final String label;

  static PassengerGender? fromCode(String? code) => values.where((gender) => gender.code == code).firstOrNull;
}

enum PassengerFailure {
  otpMismatch(ServerCode.otpMismatch, 'That code didn’t match. Give it another go.', needsNewCode: false),
  otpExpired(ServerCode.otpExpired, 'That code has expired. Tap Resend to get a new one.', needsNewCode: true),
  tooManyAttempts('too_many_attempts', 'Too many wrong tries. Tap Resend to get a new code.', needsNewCode: true),
  verificationNotFound(
    'verification_not_found',
    'We lost track of that code. Tap Resend to get a new one.',
    needsNewCode: true,
  ),
  ownNumber('own_number', 'That’s your own number. Pick Me instead.', needsNewCode: false),
  invalidPhone(ServerCode.invalidPhone, 'We can’t text that number. Check it and try again.', needsNewCode: false),
  updateRequired(ServerCode.appCheckRequired, '', needsNewCode: false),
  connection('connection', SangaCommonCopy.offlineAnotherGo, needsNewCode: false),
  unknown('unknown', SangaCommonCopy.serverTrouble, needsNewCode: false);

  const PassengerFailure(this.code, this._message, {required this.needsNewCode});

  final String code;
  final String _message;
  final bool needsNewCode;

  String get message => this == updateRequired ? SendCodes.updateMessage : _message;

  static PassengerFailure fromCode(String? code) => enumByCode(
    values,
    ServerCode.isOtpMismatch(code) ? ServerCode.otpMismatch : code,
    (failure) => failure.code,
    unknown,
  );

  static PassengerFailure of(Object error) => switch (ProblemKind.of(error)) {
    ProblemOffline() => connection,
    ProblemRejected(:final code) => fromCode(code),
    _ => unknown,
  };

  String messageWith({int? attemptsLeft}) {
    if (this != otpMismatch || attemptsLeft == null) return message;
    final tries = '${SangaPlural.count(attemptsLeft, 'try', plural: 'tries')} left';
    return 'That code didn’t match. $tries.';
  }
}

class PassengerInfo {
  const PassengerInfo({required this.name, required this.phone, this.email, this.gender});

  final String name;
  final String phone;
  final String? email;
  final PassengerGender? gender;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  Map<String, dynamic> toJson() => {'fullName': name, 'phone': phone, 'email': ?email, 'gender': ?gender?.code};
}

class PassengerVerification {
  const PassengerVerification({
    required this.id,
    required this.expiresAt,
    required this.sentAt,
    this.resendAfter = const Duration(seconds: 60),
  });

  factory PassengerVerification.fromJson(Object? body, {String? id}) {
    final json = JsonReader.of(body);
    final otp = json.objectOrNull('otp') ?? json;
    return PassengerVerification(
      id: id ?? json.object('passenger').str('id'),
      expiresAt: deviceDeadlineAt(serverInstantOf(otp, 'expiresAt')),
      sentAt: DateTime.now(),
      resendAfter: Duration(seconds: otp.intOrNull('resendInSeconds') ?? otp.intOrNull('resendInSec') ?? 60),
    );
  }

  final String id;
  final DateTime expiresAt;
  final DateTime sentAt;
  final Duration resendAfter;

  PassengerVerification restartedAfter(Duration resendAfter) =>
      PassengerVerification(id: id, expiresAt: expiresAt, sentAt: DateTime.now(), resendAfter: resendAfter);
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.name,
    required this.relationship,
    required this.phone,
    required this.isYou,
  });

  final String id;
  final String groupId;
  final String groupName;
  final String name;
  final String relationship;
  final String phone;
  final bool isYou;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  String get relationLabel =>
      relationship.isEmpty ? '' : '${relationship[0].toUpperCase()}${relationship.substring(1)}';
}

class BusinessProfile {
  const BusinessProfile({required this.id, required this.companyName, required this.role, required this.purposes});

  final String id;
  final String companyName;
  final String role;
  final List<String> purposes;
}

sealed class RideFor {
  const RideFor();

  RideForKind get kind;

  String get summary;

  String? get detail;

  Map<String, dynamic> get bookingJson;

  bool get chargesGroupWallet => switch (this) {
    RideForFamily() || RideForBusiness() => true,
    RideForMe() || RideForSomeone() => false,
  String? get groupName => switch (this) {
    RideForBusiness(:final profile) => profile.companyName,
    RideForFamily(:final member) => member.groupName,
    RideForMe() || RideForSomeone() => null,
  };

  };
}

final class RideForMe extends RideFor {
  const RideForMe();

  @override
  RideForKind get kind => RideForKind.me;

  @override
  String get summary => 'Just you';

  @override
  String? get detail => null;

  @override
  Map<String, dynamic> get bookingJson => {'bookedFor': 'self'};
}

final class RideForSomeone extends RideFor {
  const RideForSomeone({required this.passenger, required this.passengerId, required this.verifiedAt});

  final PassengerInfo passenger;
  final String passengerId;
  final DateTime verifiedAt;

  @override
  RideForKind get kind => RideForKind.someone;

  @override
  String get summary => passenger.name;

  @override
  String? get detail => 'Number checked';

  @override
  Map<String, dynamic> get bookingJson => {'bookedFor': 'other', 'passengerId': passengerId};
}

final class RideForFamily extends RideFor {
  const RideForFamily({required this.member});

  final FamilyMember member;

  @override
  RideForKind get kind => RideForKind.family;

  @override
  String get summary => member.name;

  @override
  String? get detail => member.relationLabel.isEmpty ? null : member.relationLabel;

  @override
  Map<String, dynamic> get bookingJson => {'bookedFor': 'family', 'familyMemberId': member.id};
}

final class RideForBusiness extends RideFor {
  const RideForBusiness({required this.profile, required this.purpose, this.note});

  final BusinessProfile profile;
  final String purpose;
  final String? note;

  @override
  RideForKind get kind => RideForKind.business;

  @override
  String get summary => profile.companyName;

  @override
  String? get detail => purpose;

  @override
  Map<String, dynamic> get bookingJson => {
    'bookedFor': 'business',
    'business': {'profileId': profile.id, 'purpose': purpose, 'details': ?note, 'paymentSource': 'company_wallet'},
  };
}

sealed class RideForListState<T> {
  const RideForListState();
}

final class RideForListLoading<T> extends RideForListState<T> {
  const RideForListLoading();
}

final class RideForListFailed<T> extends RideForListState<T> {
  const RideForListFailed({this.problem = RideLoadProblem.connection});

  final RideLoadProblem problem;
}

final class RideForListLoaded<T> extends RideForListState<T> {
  const RideForListLoaded(this.items);

  final List<T> items;
}

sealed class PassengerFlowState {
  const PassengerFlowState();
}

final class PassengerIdle extends PassengerFlowState {
  const PassengerIdle();
}

final class PassengerSending extends PassengerFlowState {
  const PassengerSending();
}

final class PassengerSendFailed extends PassengerFlowState {
  const PassengerSendFailed(this.failure);

  final PassengerFailure failure;
}

final class PassengerCodePending extends PassengerFlowState {
  const PassengerCodePending({
    required this.info,
    required this.verification,
    this.failure,
    this.attemptsLeft,
    this.isResending = false,
  });

  final PassengerInfo info;
  final PassengerVerification verification;
  final PassengerFailure? failure;
  final int? attemptsLeft;
  final bool isResending;

  String? get errorText => failure?.messageWith(attemptsLeft: attemptsLeft);

  bool get needsNewCode => failure?.needsNewCode ?? false;
}

final class PassengerChecking extends PassengerFlowState {
  const PassengerChecking({required this.info, required this.verification});

  final PassengerInfo info;
  final PassengerVerification verification;
}

final class PassengerVerified extends PassengerFlowState {
  const PassengerVerified({required this.rideFor, required this.verification});

  final RideForSomeone rideFor;
  final PassengerVerification verification;
}
