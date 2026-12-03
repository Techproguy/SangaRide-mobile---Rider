abstract final class CallCopy {
  static const String couldNotConnect = 'We couldn’t connect your call. Give it another go.';
  static const String couldNotConnectTitle = 'We couldn’t connect your call';
  static const String couldNotConnectMessage = 'Give it another go, or send a message instead.';
  static const String unavailableTitle = 'Calling isn’t available right now';
  static const String unavailableMessage = 'Send a message instead.';
  static const String messageInstead = 'Message instead';
  static const String close = 'Close';
  static const String phoneAppFailed = 'We couldn’t open your phone app.';

  static String connecting(String firstName) => 'Connecting you to $firstName';

  static const String connectingMessage = 'One moment while we set up a private line.';

  static String aboutToRing(String firstName) => 'Your phone is about to ring. Pick up to talk to $firstName.';

  static String unavailableWithReason(String? reason) =>
      reason == null ? unavailableMessage : '$reason $unavailableMessage';
}
