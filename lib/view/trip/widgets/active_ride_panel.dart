import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/trip_booking_copy.dart';
import 'package:sanga_ride/view/trip/widgets/trip_action_tiles.dart';
import 'package:sanga_ride/view/trip/widgets/trip_booking_lines.dart';
import 'package:sanga_ride/view/trip/widgets/trip_driver_header.dart';
import 'package:sanga_ride/view/trip/widgets/hourly_panel.dart';
import 'package:sanga_ride/view/trip/widgets/round_trip_panel.dart';
import 'package:sanga_ride/view/trip/widgets/route_change_unseen_line.dart';
import 'package:sanga_ride/view/trip/widgets/trip_panel_body.dart';
import 'package:sanga_ride/view/trip/widgets/trip_progress_bar.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ActiveRidePanel extends StatelessWidget {
  const ActiveRidePanel({
    super.key,
    required this.trip,
    required this.unreadCount,
    required this.onCall,
    required this.onMessage,
    required this.onShare,
    required this.onSafety,
    required this.onAddStops,
    this.onChangeDestination,
    required this.onExtend,
    required this.onCancel,
    required this.action,
    this.onEndHere,
    this.onEndHourly,
    this.isEndingHourly = false,
  });

  final Trip trip;
  final int unreadCount;
  final VoidCallback onCall;
  final VoidCallback onMessage;
  final VoidCallback onShare;
  final VoidCallback onSafety;
  final VoidCallback onAddStops;
  final VoidCallback? onChangeDestination;
  final VoidCallback onExtend;
  final VoidCallback? onCancel;
  final Widget action;
  final VoidCallback? onEndHere;
  final VoidCallback? onEndHourly;
  final bool isEndingHourly;

  @override
  Widget build(BuildContext context) {
    return TripPanelBody(
      children: [
        Text('Active ride', textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        TripDriverHeader(
          driver: trip.driver,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: SangaSpacing.xs,
            children: [
              SangaActionTile(
                icon: Icons.chat_bubble_rounded,
                label: 'Message',
                onPressed: onMessage,
                badgeCount: unreadCount,
              ),
              SangaActionTile(icon: Icons.phone_rounded, label: 'Call', onPressed: onCall),
            ],
          ),
        ),
        const TripPanelDivider(),
        if (trip.booking.hasLines) TripBookingLines(booking: trip.booking),
        RouteChangeUnseenLine(trip: trip, onCall: onCall),
        if (trip.roundTrip != null && onEndHere != null) RoundTripPanel(trip: trip, onEndHere: onEndHere!),
        if (trip.hourly != null && onEndHourly != null)
          HourlyPanel(trip: trip, onEndNow: onEndHourly!, isEnding: isEndingHourly),
        TripProgressBar(status: trip.status, nextStop: trip.nextStopNumber, legProgress: trip.legProgress),
        const TripPanelDivider(),
        TripActionTiles(
          onShare: onShare,
          onSafety: onSafety,
          onAddStops: trip.canEditStops ? onAddStops : null,
          onChangeDestination: trip.canChangeDestination ? onChangeDestination : null,
          onExtend: trip.canExtend ? onExtend : null,
          onCancel: onCancel,
        ),
        action,
      ],
    );
  }
}
