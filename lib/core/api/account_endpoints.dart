abstract final class AccountEndpoints {
  static const String me = '/me';
  static const String profile = '/auth/me';
  static const String photo = '/me/photo';
  static const String preferences = '/users/me/preferences';
  static const String phone = '/me/phone';
  static const String phoneVerify = '/me/phone/verify';
  static const String uploads = '/uploads';
  // TODO(board #290): confirm the rider appeal and data export paths when Josh ships them, these mirror /drivers/me/appeals
  static const String appeals = '/me/appeals';
  static const String dataExport = '/me/data-export';
  static const String onboardingSkip = '/me/onboarding/skip';
  static const String onboardingDetails = '/auth/onboarding/details';
  static const String onboardingLocation = '/auth/onboarding/location';
}
