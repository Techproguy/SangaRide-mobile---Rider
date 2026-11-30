import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

extension MoneyJson on JsonReader {
  String? get _currency => switch (raw['currency']) {
    final String code when code.isNotEmpty => code,
    _ => null,
  };

  Money money(String key) => Money.parse(raw[key], currency: _currency);

  Money? moneyOrNull(String key) => Money.tryParse(raw[key], currency: _currency);

  Money moneyOr(String key, Money fallback) => moneyOrNull(key) ?? fallback;
}
