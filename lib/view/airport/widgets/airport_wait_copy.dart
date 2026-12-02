import 'package:flutter/widgets.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_schedule_format.dart';

String airportFreeWaitSentence(BuildContext context, {required DateTime freeWaitUntil, DateTime? landing}) {
  final until = formatRideClock(context, freeWaitUntil);
  final minutes = landing == null ? 0 : freeWaitUntil.difference(landing).inMinutes;
  final after = minutes > 0 ? ' ($minutes min after landing)' : '';
  return 'Your driver waits free until $until$after.';
}
