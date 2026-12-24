import 'package:flutter/material.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/view/history/widgets/history_timeline.dart';
import 'package:sanga_ride/view/history/widgets/rebook_button.dart';
import 'package:sanga_ride/view/ride/matching/widgets/driver_photo.dart';
import 'package:sanga_ride/view/trip/widgets/booking_line.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class HistoryTripCard extends StatelessWidget {
  const HistoryTripCard({super.key, required this.detail, this.onRebook});

  final HistoryDetail detail;
  final VoidCallback? onRebook;

  @override
  Widget build(BuildContext context) {
    final route = detail.route;
    return SangaListGroup(
      children: [
        Padding(padding: const EdgeInsets.all(SangaSpacing.md), child: _header()),
        if (BookingLine.of(detail.booking) case final lines when lines.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(SangaSpacing.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: SangaSpacing.sm, children: lines),
          ),
        Padding(
          padding: const EdgeInsets.all(SangaSpacing.md),
          child: SangaRouteSummary(
            pickup: route.pickup.title,
            stops: [for (final stop in route.stops) stop.title],
            dropoff: route.hasDropoff ? route.dropoff.title : 'Not set',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(SangaSpacing.md, SangaSpacing.md, SangaSpacing.md, 0),
          child: SangaTimeline(entries: historyTimelineEntries(context, detail.events)),
        ),
      ],
    );
  }

  Widget _header() {
    final driver = detail.driver?.profile;
    final rebook = onRebook == null ? null : RebookButton(onPressed: onRebook!);
    if (driver == null) {
      return Row(
        spacing: SangaSpacing.sm,
        children: [
          const SangaIconBadge(size: 40, child: Icon(Icons.person_off_outlined)),
          const Expanded(child: Text('No driver was assigned', style: SangaTextStyles.cardTitle)),
          ?rebook,
        ],
      );
    }
    return SangaPersonHeader(
      name: driver.name,
      rating: driver.rating,
      photo: driver.photo,
      isVerified: driver.isVerified,
      caption: driver.ridesLabel,
      trailing: rebook,
    );
  }
}
