import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/ride/server_deadline.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';
import 'package:sanga_ride/model/trip/stop_change.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ExtendQuote {
  const ExtendQuote({required this.minutes, required this.added, this.id, this.addedKm, this.expiresAt});

  factory ExtendQuote.fromJson(int minutes, Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    return ExtendQuote(
      minutes: reader.intOrNull('minutes') ?? minutes,
      added:
          reader.moneyOrNull('addedFare') ??
          reader.moneyOrNull('amount') ??
          reader.moneyOrNull('price') ??
          reader.money('fare'),
      id: reader.strOrNull('quoteId'),
      addedKm: reader.numOrNull('addedKm'),
      expiresAt: serverInstantOrNull(reader, 'expiresAt'),
    );
  }

  final int minutes;
  final Money added;
  final String? id;
  final num? addedKm;
  final DateTime? expiresAt;

  String get summary {
    final km = addedKm;
    return [
      '+${ExtendOptions.label(minutes)}',
      if (km != null && km > 0) '+${km == km.roundToDouble() ? km.round() : km} km',
      added.format(),
    ].join(', ');
  }
}

abstract final class ExtendOptions {
  // Extensions come in 30-minute blocks (owner decision, 4 Dec); the server refuses anything else.
  static const int stepMinutes = 30;
  // TODO(board #390): read the booking maximum when booking-rules sends hourly.maxMinutes; hourly-tiers says 720 today
  static const int maxBookingMinutes = 720;
  static const int fallbackMaxMinutes = 240;

  static int maxExtensionFor(TripHourly? hourly) {
    final booked = hourly?.bookedMinutes;
    if (booked == null) return fallbackMaxMinutes;
    final left = maxBookingMinutes - booked - hourly!.extensionMinutes;
    return left - left % stepMinutes;
  }

  static String label(int minutes) {
    final hours = minutes ~/ Duration.minutesPerHour;
    final rest = minutes % Duration.minutesPerHour;
    final hoursLabel = SangaPlural.count(hours, 'hour');
    if (hours == 0) return SangaPlural.count(rest, 'min', plural: 'mins');
    return rest == 0 ? hoursLabel : '$hoursLabel ${SangaPlural.count(rest, 'min', plural: 'mins')}';
  }
}

// POST /rides/{id}/round-trip/end-here/quote (board #390 §4.5).
class EndHereQuote {
  const EndHereQuote({
    required this.id,
    required this.expiresAt,
    required this.total,
    required this.lines,
    this.lockedTotal,
    this.notice,
  });

  factory EndHereQuote.fromJson(Map<String, dynamic> json) {
    final root = JsonReader.of(json);
    final reader = root.objectOrNull('quote') ?? root;
    final currency = reader.strOrNull('currency');
    final money = withCurrency(reader, currency);
    final notice = reader.strOrNull('notice')?.trim();
    return EndHereQuote(
      id: reader.str('quoteId'),
      expiresAt: serverInstantOf(reader, 'expiresAt'),
      total: money.moneyOrNull('total') ?? money.money('newTotal'),
      lockedTotal: money.moneyOrNull('lockedTotal') ?? money.moneyOrNull('oldTotal'),
      lines: reader.listOf('lines', (line) => QuoteLine.fromJson(line.raw, currency: currency)),
      notice: notice == null || notice.isEmpty ? null : notice,
    );
  }

  final String id;
  final DateTime expiresAt;
  final Money total;
  final Money? lockedTotal;
  final List<QuoteLine> lines;
  final String? notice;

  String get headline {
    final notice = this.notice;
    if (notice != null) return notice;
    final locked = lockedTotal;
    return locked == null
        ? 'End your trip here for ${total.format()}? Your driver won’t drive you back.'
        : 'End your trip here for ${total.format()} instead of ${locked.format()}? Your driver won’t drive you back.';
  }

  bool get isExpired => hasServerPassed(expiresAt);
}
