import 'package:sanga_ride_core/sanga_ride_core.dart' show SocialCredential, SocialSignupRequired;

class SocialPrefill {
  const SocialPrefill({this.firstName, this.lastName, this.email, this.signupToken, this.credential});

  factory SocialPrefill.of(SocialCredential credential, SocialSignupRequired reply) => SocialPrefill(
    firstName: _clean(reply.firstName ?? credential.firstName),
    lastName: _clean(reply.lastName ?? credential.lastName),
    email: _clean(reply.email ?? credential.email),
    signupToken: reply.signupToken,
    credential: credential,
  );

  final String? firstName;
  final String? lastName;
  final String? email;
  final SocialCredential? credential;
  final String? signupToken;

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

sealed class SocialOutcome {
  const SocialOutcome();
}

final class SocialSignedIn extends SocialOutcome {
  const SocialSignedIn();
}

final class SocialNeedsSignUp extends SocialOutcome {
  const SocialNeedsSignUp(this.prefill);

  final SocialPrefill prefill;
}

final class SocialStopped extends SocialOutcome {
  const SocialStopped();
}
