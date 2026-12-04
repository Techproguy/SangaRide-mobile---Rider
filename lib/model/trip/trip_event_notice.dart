import 'package:sanga_ride/core/format/clock_formats.dart';
import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

// Ride events from #388 §10, #389 §11 and #390 §8. The envelope is {eventId, type, rideId, rideVersion, actor, ride, data};
// the socket name is ride:<name> and the push type is ride.<name>.
class RideEventEnvelope {
  const RideEventEnvelope({required this.name, required this.data, this.eventId, this.actor, this.currency});

  factory RideEventEnvelope.of(String rawName, Map<String, dynamic> payload) {
    final json = JsonReader.of(payload);
    final ride = json.objectOrNull('ride');
    return RideEventEnvelope(
      name: nameOf(json.strOrNull('type') ?? rawName),
      eventId: json.strOrNull('eventId'),
      actor: json.strOrNull('actor'),
      currency: json.objectOrNull('data')?.strOrNull('currency') ?? ride?.strOrNull('currency'),
      data: json.objectOrNull('data')?.raw ?? const {},
    );
  }

  static String nameOf(String raw) {
    final name = raw.trim().toLowerCase();
    for (final prefix in const ['ride:', 'ride.']) {
      if (name.startsWith(prefix)) return name.substring(prefix.length);
    }
    return name;
  }

  static const Set<String> mustAck = {
    'no_driver_found',
    'scheduled_driver_released',
    'extension_declined',
    'cancelled',
  };

  final String name;
  final String? eventId;
  final String? actor;
  final String? currency;
  final Map<String, dynamic> data;

  bool get needsAck => eventId != null && mustAck.contains(name);

  JsonReader get _data => withCurrency(JsonReader.of(data), currency);

  String? message({DateTime? hourlyEndsAt, String? destinationName}) {
    final data = _data;
    String? clock(String key, [DateTime? fallback]) {
      final at = data.timeOrNull(key) ?? fallback;
      return at == null ? null : ClockFormats.time(at.toLocal());
    }

    final serverMessage = data.strOrNull('message');
    switch (name) {
      case 'extension_accepted':
        final until = clock('endsAt', hourlyEndsAt);
        return until == null ? 'Your driver accepted the extension.' : 'Extended to $until.';
      case 'extension_declined':
        final until = clock('endsAt', hourlyEndsAt);
        final ends = until == null ? 'Your booking time stays the same.' : 'Your booking ends at $until.';
        return sameCode(data.strOrNull('reason'), 'timeout')
            ? 'Your driver didn’t answer. $ends'
            : 'Your driver couldn’t extend. $ends';
      case 'extension_closed' || 'hourly_max_reached':
        return serverMessage;
      case 'hourly_time_warning':
        final until = clock('endsAt', hourlyEndsAt);
        return until == null ? 'Your booking is nearly over. Extend?' : 'Your booking ends at $until. Extend?';
      case 'hourly_km_warning':
        final used = data.numOrNull('kmUsed');
        final included = data.numOrNull('includedKm');
        final rate = data.moneyOrNull('extraKmRate');
        final usage = used == null || included == null
            ? 'You’ve nearly used your included km.'
            : 'You’ve used ${_km(used)} of ${_km(included)} included km.';
        return rate == null ? usage : '$usage Extra km cost ${rate.format()} each.';
      case 'hourly_overtime_started':
        final rate = data.moneyOrNull('overtimeRatePerMinute');
        final until = clock('overtimeEndsAt');
        return [
          'Your booked time is up.',
          if (rate != null) 'Overtime is ${rate.format()} a minute.',
          if (until != null) 'The trip ends at $until.',
        ].join(' ');
      case 'hourly_auto_ended':
        return 'Your booking has ended.';
      case 'hourly_ended':
        final endedBy = data.strOrNull('endedBy');
        if (sameCode(endedBy, 'rider')) return null;
        final refund = data.moneyOrNull('refund');
        if (sameCode(endedBy, 'driver_early')) {
          return refund == null || !refund.isPositive
              ? 'Your driver ended the booking early.'
              : 'Your driver ended the booking early. ${refund.format()} for unused time is taken off your price.';
        }
        return 'Your booking has ended.';
      case 'round_trip_arrived_destination':
        final until = clock('waitEndsAt');
        final place = destinationName == null ? 'You’ve arrived.' : 'You’re at $destinationName.';
        return until == null ? place : '$place Your driver waits until $until.';
      case 'round_trip_wait_ending':
        final rate = data.moneyOrNull('overstayRatePerMinute');
        final until = clock('waitEndsAt');
        return [
          until == null ? 'Your driver’s wait is nearly over.' : 'Your driver waits until $until.',
          if (rate != null) 'After that, ${rate.format()} a minute.',
        ].join(' ');
      case 'round_trip_driver_may_end':
        return 'Your driver can now end the trip. You’d pay the trip there and the waiting, with no ride back.';
      case 'round_trip_ended':
        final total = data.moneyOrNull('total');
        if (!sameCode(data.strOrNull('endedBy'), 'driver_after_overstay')) return null;
        return total == null
            ? 'Your driver ended the trip after waiting.'
            : 'Your driver ended the trip after waiting. You paid ${total.format()}.';
      case 'route_changed':
        if (sameCode(actor, 'rider')) return null;
        final total = data.moneyOrNull('newTotal');
        return total == null
            ? 'Your route was updated.'
            : 'Your route was updated. Your new price is ${total.format()}.';
      case 'rematching':
        final total = data.moneyOrNull('total') ?? data.moneyOrNull('amount');
        return total == null
            ? 'Your driver cancelled. We’re finding you another one at the same price.'
            : 'Your driver cancelled. We’re finding you another one at the same price (${total.format()}).';
      case 'no_show_warning':
        return serverMessage ??
            'Your driver can cancel soon and charge a no-show fee. Are you on your way? Call or message them.';
      case 'stop_reached':
        final rate = data.moneyOrNull('ratePerMinute');
        final until = clock('freeWaitEndsAt');
        return [
          'Your driver is at your stop.',
          if (until != null) 'Free wait until $until${rate == null ? '.' : ', then ${rate.format()} a minute.'}',
        ].join(' ');
      case 'stop_wait_charging':
        final rate = data.moneyOrNull('ratePerMinute');
        return rate == null ? 'Waiting at this stop now costs extra.' : 'Waiting now costs ${rate.format()} a minute.';
      case 'waiting_cap_reached':
        final cap = data.intOrNull('paidMinutesCap');
        return cap == null ? 'Paid waiting has reached its limit.' : 'Paid waiting has reached the $cap-minute limit.';
      default:
        return null;
    }
  }

  static String _km(num value) => value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1);
}
