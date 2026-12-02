import 'package:flutter/material.dart';
import 'package:sanga_ride/model/trip/ride_booking.dart';
import 'package:sanga_ride/view/trip/trip_booking_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class BookingLine extends StatelessWidget {
  const BookingLine({super.key, required this.text}) : icon = Icons.person_outline_rounded;

  const BookingLine.bookedBy({super.key, required this.text}) : icon = Icons.account_balance_wallet_outlined;

  final String text;
  final IconData icon;

  static List<Widget> of(RideBooking booking) => [
    if (booking.forLine case final line?) BookingLine(text: line),
    if (booking.bookedByLine case final line?) BookingLine.bookedBy(text: line),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: SangaSpacing.xxs,
      children: [
        Icon(icon, size: 18, color: SangaColors.primary),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SangaTextStyles.chipText.copyWith(color: SangaColors.primaryStrong),
          ),
        ),
      ],
    );
  }
}
