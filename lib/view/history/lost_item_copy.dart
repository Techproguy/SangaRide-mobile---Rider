abstract final class LostItemCopy {
  static const String rowTitle = 'I lost an item';
  static const String rowSubtitle = 'Tell us what you left in the car';
  static const String sheetTitle = 'Left something behind?';
  static const String sheetMessage =
      'Message support to reach your driver. Still can’t get it back? Tell us what you left.';
  static const String messageSupport = 'Message support';
  static const String reportItem = 'Report the item';
  static const String screenTitle = 'Report a lost item';
  static const String screenSubtitle = 'We’ll pass this to your driver.';
  static const String descriptionLabel = 'What did you leave?';
  static const String descriptionHint = 'What is it, colour, where in the car?';
  static const String phoneLabel = 'Contact phone (optional)';
  static const String phoneHint = '+234 801 234 5678';
  static const String submit = 'Send report';
  static const String reportedTitle = 'We’ve got it';
  static const String alreadyReportedTitle = 'You’ve already reported this';
  static const String alreadyReportedMessage = 'We’re already on it. You can follow the case in My reports.';
  static const String viewCase = 'View case';
  static const String done = 'Done';

  static String reportedMessage(String? reference) => reference == null
      ? 'We’ll contact the driver within 24 hours.'
      : 'Ref $reference. We’ll contact the driver within 24 hours.';
}
