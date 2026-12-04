import 'package:flutter/widgets.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/airport/widgets/airport_wait_copy.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_schedule_format.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

extension TripWaitCopy on Trip {
  String? enRouteWaitNotice(BuildContext context) {
    final wait = scheduledWait;
    if (wait == null) return null;
    final arriveBy = formatRideClock(context, wait.arriveByAt);
    return 'Your driver will be there by $arriveBy. ${_freeWaitSentence(context, wait)}';
  }

  // TODO(board #392): count down waiting.freeUntil and show the waiting fee so far when the owner brings it back
  String? arrivedWaitNotice(BuildContext context) {
    final assistMinutes = ((assistFreeWait?.inSeconds ?? 0) / 60).round();
    if (assistMinutes > 0) return 'Your driver will wait up to ${SangaPlural.count(assistMinutes, 'minute')} for free.';
    final wait = scheduledWait;
    if (wait != null) return _freeWaitSentence(context, wait);
    final minutes = freeWait.inMinutes;
    if (minutes <= 0) return null;
    return 'Your driver will wait up to ${SangaPlural.count(minutes, 'minute')} for you.';
  }

  String _freeWaitSentence(BuildContext context, ScheduledWait wait) {
    final flight = airport;
    if (flight == null) return wait.freeWaitSentence(context);
    return airportFreeWaitSentence(context, freeWaitUntil: wait.freeWaitUntil, landing: flight.estimatedArrival);
  }
}

extension ScheduledWaitCopy on ScheduledWait {
  String freeWaitSentence(BuildContext context) =>
      'Waiting is free until ${formatRideClock(context, freeWaitUntil)}, then ${feePerMinute.format()} a minute.';

  String arriveByValue(BuildContext context) =>
      '${formatRideClock(context, arriveByAt)} ($arriveEarlyMinutes min early)';

  String freeWaitValue(BuildContext context) =>
      'Until ${formatRideClock(context, freeWaitUntil)}, then ${feePerMinute.format()} a minute';
}
