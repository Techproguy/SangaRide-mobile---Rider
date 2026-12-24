abstract final class DraftKeys {
  static const String rideMatch = 'ride_match';
  static const String pendingRideCancels = 'pending_ride_cancels';
  static const String verificationDocument = 'verification:document';
  static const String deliveryDraft = 'delivery_draft';
  static const String sosContacts = 'sos_contacts';
  static const String lastTrip = 'last_trip';
  static const String pickedPlaces = 'picked_places';
  static const String paymentMethod = 'payment_method';

  static String tip(String tripId) => 'tip:$tripId';

  static String tripPayment(String tripId) => 'trip_payment:$tripId';

  static String topUp(String? scopeTag) => 'topup:${scopeTag ?? 'personal'}';
}

abstract final class SessionNames {
  static const String restore = 'restore';
  static const String tokens = 'tokens';
  static const String user = 'user';
  static const String drafts = 'drafts';
  static const String localCache = 'local_cache';
  static const String controllers = 'controllers';
  static const String rideMatch = 'ride_match';
}
