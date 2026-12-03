// TODO(board #385): drop the built-in label and description when every estimate pricingOptions[] sends label and sublabel
enum PricingOption {
  standard('Standard', 'Best balance of price and speed'),
  fairFare('Fair Fare', 'You set the price'),
  boost('Boost', 'Get matched faster'),
  priority('Priority', 'Faster matching');

  const PricingOption(this.label, this.description);

  final String label;
  final String description;

  bool get isNegotiated => this == fairFare;

  String get code => switch (this) {
    fairFare => 'fair',
    _ => name,
  };

  String? get extraLineCode => switch (this) {
    boost => 'BOOST',
    priority => 'PRIORITY',
    _ => null,
  };

  static PricingOption? fromCode(String? code) => values.where((option) => option.code == code).firstOrNull;
}
