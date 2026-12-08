import 'package:sanga_ride/core/format/clock_formats.dart';
import 'package:sanga_ride/core/format/countdown_format.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/ride_enums.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';

abstract final class RoundTripCopy {
  static String _clock(DateTime at) => ClockFormats.time(at.toLocal());

  static String? phaseLine(TripRoundTrip roundTrip) {
    final destination = roundTrip.destinationName;
    final origin = roundTrip.originName;
    final wait = roundTrip.plannedWaitMinutes;
    return switch (roundTrip.phase) {
      RoundTripPhase.outbound => [
        destination == null ? 'On the way to your destination.' : 'On the way to $destination.',
        if (wait != null) 'Your driver waits $wait min there.',
      ].join(' '),
      RoundTripPhase.waitingAtDestination when roundTrip.isOverstaying => overstayLine(roundTrip),
      RoundTripPhase.waitingAtDestination => switch (roundTrip.waitEndsAt) {
        final until? => 'Your driver waits until ${_clock(until)}.',
        null => 'Your driver is waiting for you.',
      },
      RoundTripPhase.returning => origin == null ? 'Heading back.' : 'Heading back to $origin.',
      RoundTripPhase.ended || RoundTripPhase.unknown => null,
    };
  }

  static String overstayLine(TripRoundTrip roundTrip) {
    final soFar = roundTrip.overstaySoFar;
    final minutes = roundTrip.overstayMinutes;
    return soFar == null ? 'Extra waiting: $minutes min.' : 'Extra waiting: $minutes min, ${soFar.format()} so far.';
  }

  static String waitLeft(Duration left) => 'Wait time left: ${formatCountdown(left)}';

  static String? overstayRate(TripRoundTrip roundTrip) {
    final rate = roundTrip.waitRatePerMinute;
    return rate == null ? null : 'After that, ${rate.format()} a minute.';
  }

  static String endHerePending(TripRoundTrip roundTrip) {
    final total = roundTrip.endHereTotal;
    return total == null
        ? 'Waiting for your driver to confirm.'
        : 'Waiting for your driver to confirm. Your price is fixed at ${total.format()}.';
  }
}

abstract final class HourlyCopy {
  static String timeLeft(Duration left) => 'Time left ${formatCountdown(left)}';

  static String? kmLine(TripHourly hourly) {
    final used = hourly.kmUsed;
    final included = hourly.includedKm;
    if (used == null || included == null) return null;
    return '${_km(used)} of ${_km(included)} km used';
  }

  static String overtimeLine(TripHourly hourly) {
    final rate = hourly.overtimeRatePerMinute;
    final until = hourly.overtimeEndsAt;
    return [
      rate == null ? 'Overtime.' : 'Overtime: ${rate.format()} a minute.',
      if (until != null) 'The trip ends at ${ClockFormats.time(until.toLocal())}.',
    ].join(' ');
  }

  static String extensionPending(HourlyExtensionRequest extension, Duration left) =>
      'Waiting for your driver to accept +${ExtendOptions.label(extension.minutes)}'
      '${left > Duration.zero ? ' (${formatCountdown(left)})' : ''}';

  static String endConfirm(TripHourly? hourly) {
    final booked = (hourly?.bookedMinutes ?? 0) + (hourly?.extensionMinutes ?? 0);
    return booked <= 0
        ? 'You’ll pay for the full booked time.'
        : 'You’ll pay for the full ${ExtendOptions.label(booked)}.';
  }

  static const String endRequestTitle = 'Your driver says you’re finished';
  static const String endRequestMessage = 'End the booking now? You pay for the booked time.';

  static String _km(double value) => value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1);
}
