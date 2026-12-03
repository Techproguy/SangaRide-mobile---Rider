import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/ride/pricing_option.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class PricingLine {
  const PricingLine({required this.code, required this.label, required this.amount});

  static PricingLine? tryFromJson(JsonReader json, {String? currency}) {
    final label = json.strOrNull('label');
    final amount = Money.tryParse(json.raw['amount'], currency: currency);
    if (label == null || amount == null) return null;
    return PricingLine(code: json.strOr('code', '').toUpperCase(), label: label, amount: amount);
  }

  final String code;
  final String label;
  final Money amount;

  String get signedAmount => amount.isNegative ? '-${amount.abs().format()}' : amount.format();
}

class PricingCard {
  const PricingCard({required this.option, required this.price, this.label, this.sublabel, this.lines = const []});

  static PricingCard? tryFromJson(JsonReader json) {
    final option = PricingOption.fromCode(json.strOrNull('code'));
    final price = json.moneyOrNull('price');
    if (option == null || price == null) return null;
    final currency = json.strOrNull('currency');
    return PricingCard(
      option: option,
      price: price,
      label: json.strOrNull('label'),
      sublabel: json.strOrNull('sublabel'),
      lines: [
        for (final line in json.listOf('lines', (item) => item)) ?PricingLine.tryFromJson(line, currency: currency),
      ],
    );
  }

  final PricingOption option;
  final Money price;
  final String? label;
  final String? sublabel;
  final List<PricingLine> lines;

  String get title => label ?? option.label;

  Money? get driverExtra {
    final code = option.extraLineCode;
    return code == null ? null : lines.where((line) => line.code == code).firstOrNull?.amount;
  }

  String? get subtitle => switch (driverExtra) {
    final extra? when extra.isPositive => '+${extra.format()}, all to your driver',
    _ => sublabel ?? option.description,
  };
}
