import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sanga_ride/model/trip/ride_booking.dart';
import 'package:sanga_ride/view/trip/trip_booking_copy.dart';
import 'package:sanga_ride/view/trip/widgets/booking_line.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';
import 'package:share_plus/share_plus.dart';

class TripBookingLines extends StatelessWidget {
  const TripBookingLines({super.key, required this.booking});

  final RideBooking booking;

  Future<void> _share(String link) => SharePlus.instance.share(ShareParams(text: link));

  @override
  Widget build(BuildContext context) {
    final link = booking.shareableLink;
    final firstName = booking.passengerLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.sm,
      children: [
        ...BookingLine.of(booking),
        if (link != null && firstName != null)
          SangaButton.outline(
            label: TripBookingCopy.shareWith(firstName),
            size: SangaButtonSize.compact,
            onPressed: () => unawaited(_share(link)),
          ),
      ],
    );
  }
}
