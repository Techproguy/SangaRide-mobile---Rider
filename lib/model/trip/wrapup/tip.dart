import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class TipChoice {
  const TipChoice({required this.amount, this.percent});

  final Money amount;
  final num? percent;

  String get label => percent == null ? amount.format() : '${percent!.round()}%';

  String? get value => percent == null ? null : amount.format();
}

class TipConfig {
  const TipConfig({
    required this.currency,
    this.presets = const [],
    this.presetsPercent = const [],
    this.max,
    this.windowDays,
  });

  factory TipConfig.fromJson(JsonReader json) {
    List<num> numbers(String key) {
      final raw = json.raw[key];
      return raw is List
          ? [
              for (final item in raw)
                if (item is num) item,
            ]
          : const [];
    }

    return TipConfig(
      currency: json.strOrNull('currency') ?? SangaMoney.currency,
      presets: numbers('presets'),
      presetsPercent: numbers('presetsPercent'),
      max: json.numOrNull('max'),
      windowDays: json.intOrNull('windowDays'),
    );
  }

  final String currency;
  final List<num> presets;
  final List<num> presetsPercent;
  final num? max;
  final int? windowDays;

  Money? get maxAmount => max == null ? null : Money.major(max!, currency);

  List<TipChoice> choicesFor(Money fare) => [
    for (final amount in presets) TipChoice(amount: Money.major(amount, currency)),
    for (final percent in presetsPercent) TipChoice(amount: fare * (percent / 100), percent: percent),
  ];

  bool isWithinWindow(DateTime completedAt) {
    final days = windowDays;
    return days == null || DateTime.now().difference(completedAt) <= Duration(days: days);
  }
}

enum TipFailure {
  alreadyTipped(ServerCode.tipExists, 'You’ve already tipped on this trip'),
  connection('connection', 'We couldn’t send your tip. Check your connection and try again.'),
  rejected('rejected', 'We couldn’t send your tip. Try again in a moment.'),
  unconfirmed(
    'unconfirmed',
    'We couldn’t confirm your last tip. Sending it again checks it, so you won’t be charged twice.',
  ),
  unknown('unknown', SangaCommonCopy.serverTrouble);

  const TipFailure(this.code, this.message);

  final String code;
  final String message;

  bool get isAlreadyTipped => this == alreadyTipped;

  static TipFailure of(ApiException error) {
    if (error.kind == ApiFailureKind.rejected) {
      return error.code == ServerCode.tipExists ? alreadyTipped : rejected;
    }
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => connection,
      _ => unknown,
    };
  }
}

sealed class TipState {
  const TipState();
}

final class TipEditing extends TipState {
  const TipEditing({this.failure, this.serverMessage});

  final TipFailure? failure;
  final String? serverMessage;

  String? get message => failure == TipFailure.rejected ? serverMessage ?? failure!.message : failure?.message;
}

final class TipSending extends TipState {
  const TipSending();
}

final class TipSent extends TipState {
  const TipSent();
}
