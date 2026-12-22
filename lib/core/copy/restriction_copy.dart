abstract final class RestrictionCopy {
  static const String onHold = 'Your account is on hold, so you can’t book rides right now.';
  static const String closed = 'Your account is closed.';
  static const String appeal = 'Appeal';
  static const String support = 'Support';
  static const String whatYouOwe = 'What you owe';
  static String owedMessage(String amount) => 'You owe $amount. Contact Support to pay it off.';
  static const String owedTitle = 'Ride fee to settle';
  static const String owedAction = 'Contact Support';
  static const String paymentUnavailable = 'That payment method isn’t available in your country. Pay by card.';
  static const String walletUnavailable = 'Wallet isn’t available in your country yet.';
  static const String downloadMyData = 'Download my data';
  static const String dataRequesting = 'Sending your request…';
  static const String dataRequested = 'Request sent. We’ll tell you when your data is ready.';
  static const String dataRequestFailed = 'We couldn’t send that request. Give it another go.';

  static const String appealTitle = 'Appeal this decision';
  static const String appealIntro = 'Tell us what happened and our team will take another look.';
  static String appealUntil(String date) => 'You can appeal until $date.';
  static const String appealWindowClosed = 'The appeal window has closed. Contact Support.';
  static const String appealReasonLabel = 'Why this happened';
  static const String appealMessageLabel = 'What happened';
  static const String appealAddPhoto = 'Add a photo (optional)';
  static const String appealChangePhoto = 'Change photo';
  static const String appealRemovePhoto = 'Remove photo';
  static const String appealSend = 'Send appeal';
  static const String appealStatusTitle = 'Your appeal';
  static const String appealSent = 'Appeal sent. We’ll update you here.';
  static const String appealLoadFailed = 'We couldn’t load your appeal';
  static const String appealPhotoFailed = 'We couldn’t add that photo. Try another one.';
  static const String appealNothingToAppeal = 'There is nothing to appeal on your account right now.';
  static String appealTooShort(int length) => 'Tell us a little more, at least $length characters.';
}
