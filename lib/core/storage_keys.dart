class SangaStorageKeys {
  SangaStorageKeys._();

  static const String user = 'user';
  static const String region = 'region';
  static const String lastCity = 'last_city';
  static const String dismissedPricingNotices = 'dismissed_pricing_notices';
  static const String permissionPrimedPrefix = 'permission_primed_';
  static const String permissionOfferedPrefix = 'permission_offered_';
}

class SangaMapsKeys {
  SangaMapsKeys._();

  // TODO(board #611): use the Android Maps key on Android, here and in build.gradle.kts, when it allows the Play and upload SHA-1s
  static const String key = 'AIzaSyC6xmUBqo4PtfIKf2iGfX3jnBqfnFXNg3o';
}
