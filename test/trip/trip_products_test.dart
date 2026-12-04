import 'package:flutter_test/flutter_test.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/booking.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';
import 'package:sanga_ride/view/trip/products/trip_products_copy.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show Money;

TripRoundTrip _roundTrip(Map<String, dynamic> json) => TripRoundTrip.tryFrom(JsonReader.of(json), currency: 'NGN')!;

TripHourly _hourly(Map<String, dynamic> json) => TripHourly.tryFrom(JsonReader.of(json), currency: 'NGN')!;

void main() {
  group('round trip booking', () {
    test('the wait range falls back to 15 to 120 by 15 and reads the server rule when sent', () {
      expect(RoundTripWaitRule.standard.options, [15, 30, 45, 60, 75, 90, 105, 120]);
      final rules = BookingRules.fromJson({
        'scheduleLeadMinutes': 30,
        'windowDays': 7,
        'maxStops': 3,
        'roundTripWait': {'min': 30, 'max': 90, 'step': 30},
      });
      expect(rules.roundTripWait.options, [30, 60, 90]);
      final staging = BookingRules.fromJson({'scheduleLeadMinutes': 30, 'windowDays': 7, 'maxStops': 3});
      expect(staging.roundTripWait.options.first, 15);
      expect(RoundTripWaitRule.tryFrom(JsonReader.of({'min': 30, 'max': 10, 'step': 15})), isNull);
    });

    test('estimate lines render as the server sends them and the hourly notice is kept', () {
      final estimate = FareEstimate.fromJson({
        'total': 21000,
        'currency': 'NGN',
        'lines': [
          {'code': 'HOURLY_BLOCK', 'label': 'Hourly, 3 h × ₦7,000', 'amount': 21000},
        ],
        'hourly': {'includedKm': 60, 'notice': 'You pay for the booked time even if you finish early.'},
      });
      expect(estimate.hourlyNotice, 'You pay for the booked time even if you finish early.');
      expect(estimate.includedKm, 60);
      expect(FareEstimate.fromJson({'total': 100}).hourlyNotice, isNull);
    });

    test('hourly tiers show included km only when the server sends it', () {
      final withKm = HourlyPreset.fromJson(
        JsonReader.of({'durationMin': 120, 'sublabel': 'Short errands', 'price': 14000, 'includedKm': 40}),
      );
      expect(withKm.description, 'Short errands · 40 km included');
      final staging = HourlyPreset.fromJson(
        JsonReader.of({'durationMin': 120, 'sublabel': 'Short errands', 'price': 15000}),
      );
      expect(staging.description, 'Short errands');
    });
  });

  group('round trip in the car', () {
    test('phase lines come from the snapshot', () {
      final outbound = _roundTrip({
        'phase': 'outbound',
        'destination': {'address': 'Victoria Island, Lagos'},
        'plannedWaitMinutes': 45,
      });
      expect(RoundTripCopy.phaseLine(outbound), 'On the way to Victoria Island. Your driver waits 45 min there.');
      final back = _roundTrip({
        'phase': 'return',
        'origin': {'address': 'Ikeja'},
      });
      expect(RoundTripCopy.phaseLine(back), 'Heading back to Ikeja.');
      final overstay = _roundTrip({
        'phase': 'waiting_at_destination',
        'overstayStartedAt': '2026-12-04T02:38:39Z',
        'overstayMinutes': 6,
        'overstaySoFar': 350,
      });
      expect(RoundTripCopy.phaseLine(overstay), 'Extra waiting: 6 min, ₦350 so far.');
      expect(RoundTripCopy.phaseLine(_roundTrip({'phase': 'ended'})), isNull);
    });

    test('End here waits for the driver at the server price', () {
      final pending = _roundTrip({
        'phase': 'return',
        'endHere': {'status': 'pending_driver', 'total': 14050},
      });
      expect(
        RoundTripCopy.endHerePending(pending),
        'Waiting for your driver to confirm. Your price is fixed at ₦14,050.',
      );
    });

    test('reads the End here quote', () {
      final quote = EndHereQuote.fromJson({
        'quoteId': 'ehq_1.sig',
        'expiresAt': '2026-12-04T10:17:02Z',
        'total': 14050,
        'lockedTotal': 19050,
        'currency': 'NGN',
        'lines': [
          {'code': 'ROUND_TRIP_OUTBOUND', 'label': 'Outbound trip', 'amount': 8200},
          {'code': 'ROUND_TRIP_RETURN_CANCELLED', 'label': 'Return, half', 'amount': 4100},
        ],
      });
      expect(quote.total.wholeMajor, 14050);
      expect(quote.lines, hasLength(2));
      expect(quote.headline, 'End your trip here for ₦14,050 instead of ₦19,050? Your driver won’t drive you back.');
      final withNotice = EndHereQuote.fromJson({
        'quoteId': 'q',
        'expiresAt': '2026-12-04T10:17:02Z',
        'total': 2250,
        'notice': 'End your trip here for ₦2,250?',
      });
      expect(withNotice.headline, 'End your trip here for ₦2,250?');
    });
  });

  group('hourly in the car', () {
    test('km and overtime lines read the snapshot', () {
      final hourly = _hourly({
        'phase': 'overtime',
        'bookedMinutes': 180,
        'extensionMinutes': 30,
        'includedKm': 70,
        'kmUsed': 41,
        'overtimeRatePerMinute': 116.67,
      });
      expect(HourlyCopy.kmLine(hourly), '41 of 70 km used');
      expect(HourlyCopy.overtimeLine(hourly), startsWith('Overtime: ₦116.67 a minute.'));
      expect(HourlyCopy.endConfirm(hourly), 'You’ll pay for the full 3 hours 30 mins.');
      expect(HourlyCopy.kmLine(_hourly({'phase': 'block'})), isNull);
    });

    test('extensions come in 30 minute blocks up to the booking maximum', () {
      expect(
        ExtendOptions.maxExtensionFor(_hourly({'phase': 'block', 'bookedMinutes': 180, 'extensionMinutes': 30})),
        510,
      );
      expect(ExtendOptions.maxExtensionFor(_hourly({'phase': 'block', 'bookedMinutes': 705})), 0);
      expect(ExtendOptions.maxExtensionFor(null), ExtendOptions.fallbackMaxMinutes);
      final quote = ExtendQuote.fromJson(30, {'quoteId': 'x', 'minutes': 30, 'amount': 3500, 'addedKm': 10});
      expect(quote.summary, '+30 mins, +10 km, ₦3,500');
    });
  });

  group('no-show copy', () {
    test('a charged no-show names the fee and never says it is free', () {
      final message = TripCancelReason.riderNoShow.messageFor(Money.major(590));
      expect(message, contains('A no-show fee of ₦590 was charged.'));
      expect(message.contains('won’t'), isFalse);
    });
  });
}
