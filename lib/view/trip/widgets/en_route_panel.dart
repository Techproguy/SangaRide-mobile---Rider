import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/trip_booking_copy.dart';
import 'package:sanga_ride/view/trip/trip_wait_copy.dart';
import 'package:sanga_ride/view/trip/widgets/trip_action_tiles.dart';
import 'package:sanga_ride/view/trip/widgets/trip_booking_lines.dart';
import 'package:sanga_ride/view/trip/widgets/trip_driver_header.dart';
import 'package:sanga_ride/view/trip/widgets/trip_eta_line.dart';
import 'package:sanga_ride/view/trip/widgets/route_change_unseen_line.dart';
import 'package:sanga_ride/view/trip/widgets/trip_panel_body.dart';
import 'package:sanga_ride/view/trip/widgets/trip_vehicle_card.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class EnRoutePanel extends StatelessWidget {
  const EnRoutePanel({
    super.key,
    required this.trip,
    required this.unreadCount,
    required this.onCall,
    required this.onMessage,
    required this.onSafety,
    required this.onAddStops,
    this.onChangeDestination,
    required this.onCancel,
  });

  final Trip trip;
  final int unreadCount;
  final VoidCallback onCall;
  final VoidCallback onMessage;
  final VoidCallback onSafety;
  final VoidCallback onAddStops;
  final VoidCallback? onChangeDestination;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return TripPanelBody(
      children: [
        TripVehicleCard(trip: trip),
        TripDriverHeader(driver: trip.driver),
        const TripPanelDivider(),
        if (trip.booking.hasLines) TripBookingLines(booking: trip.booking),
        RouteChangeUnseenLine(trip: trip, onCall: onCall),
        DriverApproachEta(trip: trip),
        TripActionTiles(
          unreadCount: unreadCount,
          onCall: onCall,
          onMessage: onMessage,
          onSafety: onSafety,
          onAddStops: trip.canEditStops ? onAddStops : null,
          onChangeDestination: trip.canChangeDestination ? onChangeDestination : null,
          onCancel: onCancel,
        ),
        SangaNotice(
          message: trip.enRouteWaitNotice(context) ?? 'Your driver is heading to your pickup, please be ready',
          tone: SangaTone.neutral,
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }
}
