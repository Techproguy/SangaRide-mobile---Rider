import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/trip_booking_copy.dart';
import 'package:sanga_ride/view/trip/trip_wait_copy.dart';
import 'package:sanga_ride/view/trip/widgets/trip_action_tiles.dart';
import 'package:sanga_ride/view/trip/widgets/trip_booking_lines.dart';
import 'package:sanga_ride/view/trip/widgets/trip_driver_header.dart';
import 'package:sanga_ride/view/trip/widgets/route_change_unseen_line.dart';
import 'package:sanga_ride/view/trip/widgets/trip_panel_body.dart';
import 'package:sanga_ride/view/trip/widgets/trip_vehicle_card.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ArrivedPanel extends StatelessWidget {
  const ArrivedPanel({
    super.key,
    required this.trip,
    required this.unreadCount,
    required this.onCall,
    required this.onMessage,
    required this.onSafety,
    required this.onAddStops,
    this.onChangeDestination,
    required this.onCancel,
    required this.onConfirmDetails,
  });

  final Trip trip;
  final int unreadCount;
  final VoidCallback onCall;
  final VoidCallback onMessage;
  final VoidCallback onSafety;
  final VoidCallback onAddStops;
  final VoidCallback? onChangeDestination;
  final VoidCallback? onCancel;
  final VoidCallback onConfirmDetails;

  @override
  Widget build(BuildContext context) {
    final waitNotice = trip.arrivedWaitNotice(context);
    return TripPanelBody(
      children: [
        TripDriverHeader(driver: trip.driver),
        TripVehicleCard(trip: trip),
        const TripPanelDivider(),
        if (trip.booking.hasLines) TripBookingLines(booking: trip.booking),
        RouteChangeUnseenLine(trip: trip, onCall: onCall),
        Text('Your driver is at the pickup', style: SangaTextStyles.cardTitle.copyWith(color: SangaColors.success)),
        TripActionTiles(
          unreadCount: unreadCount,
          onCall: onCall,
          onMessage: onMessage,
          onSafety: onSafety,
          onAddStops: trip.canEditStops ? onAddStops : null,
          onChangeDestination: trip.canChangeDestination ? onChangeDestination : null,
          onCancel: onCancel,
        ),
        if (waitNotice != null) SangaNotice(message: waitNotice, tone: SangaTone.neutral, icon: Icons.schedule_rounded),
        SangaButton.primary(label: 'Confirm details', onPressed: onConfirmDetails),
      ],
    );
  }
}
