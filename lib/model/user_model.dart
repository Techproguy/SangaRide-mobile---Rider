import 'package:sanga_ride/model/account/account_restriction.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show JsonReader;
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show Money;

class UserModel {
  final String id;
  final String? firstName;
  final String? lastName;
  final String? email;
  final String? phone;
  final String? country;
  final String? avatarUrl;
  final double? rating;
  final int tripCount;
  final AccountRestriction? restriction;
  final Money? outstandingBalance;

  const UserModel({
    required this.id,
    this.firstName,
    this.lastName,
    this.email,
    this.phone,
    this.country,
    this.avatarUrl,
    this.rating,
    this.tripCount = 0,
    this.restriction,
    this.outstandingBalance,
  });

  String get displayName => [firstName, lastName].whereType<String>().where((s) => s.isNotEmpty).join(' ');

  UserModel withTripCount(int count) => UserModel(
    id: id,
    firstName: firstName,
    lastName: lastName,
    email: email,
    phone: phone,
    country: country,
    avatarUrl: avatarUrl,
    rating: rating,
    tripCount: count,
    restriction: restriction,
    outstandingBalance: outstandingBalance,
  );

  UserModel withStanding(AccountStanding standing) => UserModel(
    id: id,
    firstName: firstName,
    lastName: lastName,
    email: email,
    phone: phone,
    country: country,
    avatarUrl: avatarUrl,
    rating: rating,
    tripCount: tripCount,
    restriction: standing.restriction,
    outstandingBalance: standing.outstandingBalance,
  );

  // TODO(board #637): decide New from ratingCount instead of the trip count when /auth/me serves it
  double? get shownRating => tripCount > 0 ? rating : null;

  bool get isRestricted => restriction != null;

  bool get isProfileComplete => (firstName ?? '').isNotEmpty && (lastName ?? '').isNotEmpty;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final standing = AccountStanding.tryFromReader(JsonReader.of(json));
    return UserModel(
      id: json['id'] as String,
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      country: json['country'] as String?,
      avatarUrl: (json['photoUrl'] ?? json['avatarUrl']) as String?,
      rating: (json['rating'] as num?)?.toDouble(),
      tripCount: ((json['ridesCount'] ?? json['tripCount']) as num?)?.toInt() ?? 0,
      restriction: standing?.restriction,
      outstandingBalance: standing?.outstandingBalance,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'firstName': firstName,
    'lastName': lastName,
    'email': email,
    'phone': phone,
    'country': country,
    'photoUrl': avatarUrl,
    'rating': rating,
    'ridesCount': tripCount,
    if (restriction != null) 'restriction': restriction!.toJson(),
    if (outstandingBalance != null) 'outstandingBalance': outstandingBalance!.toJson(),
  };
}
