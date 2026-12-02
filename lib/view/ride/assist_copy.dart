import 'package:sanga_ride/model/models.dart';

abstract final class AssistCopy {
  static const String helpTitle = 'What help is needed?';
  static const String loadFailedTitle = 'We couldn’t load the help options';
  static const String extraTimeLabel = 'How much extra time?';
  static const String noteLabel = 'Note (optional)';
  static const String noteHint = 'Anything that helps your driver. Don’t include medical details.';
  static const String scope =
      'Sanga Assist drivers are trained to help you in and out, store mobility aids and take extra time. '
      'They don’t lift passengers or give medical care. '
      'If you need to stay in your wheelchair, Assist isn’t the right ride yet.';
  static const String consent = 'Share these needs with your driver for this trip.';
  static const String consentNote = 'We only share what your driver needs for this trip.';
  static const String remember = 'Remember for next time';
  static const String familyHint = 'Booking for an older relative? Sanga Assist drivers help to the door.';
  static const String serviceAnimalTitle = 'Travelling with an assistance animal';
  static const String serviceAnimalSubtitle = 'Guide or service animal';
  static const String musicTitle = 'Music';
  static const String musicSubtitle = 'Your driver will try to match it.';
  static const String helpLabel = 'Help';

  static String freeWait(int minutes) => 'Your driver will wait up to $minutes minutes for free.';

  static String extraMinutes(int minutes) => '$minutes min';

  static String helpSummary(AssistRequest request, RidePreferenceOptions options) {
    final labels = [
      for (final code in request.needs)
        if (code != AssistNeed.extraTimeCode) options.needOf(code)?.label ?? code,
      if (request.extraPickupMinutes case final minutes?) 'Extra ${extraMinutes(minutes)}',
    ];
    return labels.join(' · ');
  }
}
