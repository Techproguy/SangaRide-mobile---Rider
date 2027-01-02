import 'package:sanga_ride/model/user_model.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class Account {
  const Account({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.email,
    required this.dateOfBirth,
    required this.photoUrl,
    required this.rating,
    required this.ridesCount,
    required this.memberSince,
    this.waitFeeWaiver = false,
  });

  factory Account.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return Account(
      id: reader.str('id'),
      firstName: reader.strOr('firstName', ''),
      lastName: reader.strOr('lastName', ''),
      phone: reader.str('phone'),
      email: reader.strOrNull('email'),
      dateOfBirth: _dayOf(reader.strOrNull('birthday')),
      photoUrl: reader.strOrNull('avatarUrl'),
      rating: reader.doubleOrNull('rating'),
      ridesCount: reader.intOr('ridesCount', 0),
      memberSince: reader.timeOrNull('createdAt')?.toLocal(),
      waitFeeWaiver: reader.boolOr('waitFeeWaiver', false),
    );
  }

  static DateTime? _dayOf(String? raw) => raw == null ? null : DateTime.tryParse(raw);

  final String id;
  final String firstName;
  final String lastName;
  final String phone;
  final String? email;
  final DateTime? dateOfBirth;
  final String? photoUrl;
  final double? rating;
  final int ridesCount;
  final DateTime? memberSince;
  final bool waitFeeWaiver;

  // TODO(board #637): decide New from ratingCount instead of the trip count when /auth/me serves it
  double? get shownRating => ridesCount > 0 ? rating : null;

  String get fullName => [firstName, lastName].where((part) => part.isNotEmpty).join(' ');

  Account withIdentity(UserModel user) => Account(
    id: id,
    firstName: user.firstName ?? '',
    lastName: user.lastName ?? '',
    phone: user.phone ?? phone,
    email: user.email,
    dateOfBirth: dateOfBirth,
    photoUrl: user.avatarUrl,
    rating: user.rating,
    ridesCount: user.tripCount,
    memberSince: memberSince,
    waitFeeWaiver: waitFeeWaiver,
  );
}
