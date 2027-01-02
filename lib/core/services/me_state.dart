import 'package:sanga_ride/model/account/account_restriction.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

enum OnboardingStep {
  aboutYou('about_you'),
  selfie('selfie'),
  homePlace('home');

  const OnboardingStep(this.code);

  final String code;

  static OnboardingStep? tryFromCode(String? code) {
    for (final step in values) {
      if (step.code == code) return step;
    }
    return null;
  }
}

class StatedTrip {
  const StatedTrip({required this.id});

  final String id;
}

class StatedRideRequest {
  const StatedRideRequest({required this.id});

  final String id;
}

class PendingTopUp {
  const PendingTopUp({required this.id, required this.scope, required this.status, this.groupId});

  final String id;
  final String scope;
  final String status;
  final String? groupId;
}

class MeState {
  const MeState({
    this.activeTrip,
    this.tripNeedingPayment,
    this.tripNeedingRating,
    this.activeRideRequest,
    this.activeSosId,
    this.pendingTopUps = const [],
    this.onboardingStep,
    this.serverTime,
    this.standing,
    this.standingFields = const {},
    this.outstandingBlocksBooking = false,
  });

  factory MeState.fromEnvelope(Object? body) {
    final data = JsonReader.of(body).objectOrNull('data') ?? JsonReader.of(null);
    return MeState(
      activeTrip: _tryRead(data, 'activeTrip', (item) => StatedTrip(id: item.str('id'))),
      tripNeedingPayment: data.strOrNull('tripNeedingPayment'),
      tripNeedingRating: data.strOrNull('tripNeedingRating'),
      activeRideRequest: _tryRead(data, 'activeRideRequest', (item) => StatedRideRequest(id: item.str('id'))),
      activeSosId: _tryRead(data, 'activeSos', (item) => item.str('id')),
      pendingTopUps: data.listOf(
        'pendingTopUps',
        (item) => PendingTopUp(
          id: item.str('id'),
          scope: item.strOr('scope', 'personal'),
          status: item.strOr('status', ''),
          groupId: item.strOrNull('groupId'),
        ),
      ),
      onboardingStep: OnboardingStep.tryFromCode(data.objectOrNull('onboarding')?.strOrNull('nextStep')),
      serverTime: data.timeOrNull('serverTime'),
      // TODO(board #290): confirm /me/state carries status, restriction and outstandingBalance, else the profile fetch stays the only source
      standing: AccountStanding.tryFromReader(data),
      standingFields: AccountStanding.fieldsIn(data.raw),
      outstandingBlocksBooking: data.boolOr('outstandingBlocksBooking', false),
    );
  }

  final StatedTrip? activeTrip;
  final String? tripNeedingPayment;
  final String? tripNeedingRating;
  final StatedRideRequest? activeRideRequest;
  final String? activeSosId;
  final List<PendingTopUp> pendingTopUps;
  final OnboardingStep? onboardingStep;
  final DateTime? serverTime;
  final AccountStanding? standing;
  final Map<String, dynamic> standingFields;
  final bool outstandingBlocksBooking;

  static T? _tryRead<T>(JsonReader data, String key, T Function(JsonReader item) parse) {
    final item = data.objectOrNull(key);
    if (item == null) return null;
    try {
      return parse(item);
    } on JsonFormatError {
      return null;
    }
  }
}
