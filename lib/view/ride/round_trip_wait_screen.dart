import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_quote.dart';
import 'package:sanga_ride/view/ride/widgets/booking_note.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_schedule_format.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RoundTripWaitScreen extends StatefulWidget {
  const RoundTripWaitScreen({super.key});

  @override
  State<RoundTripWaitScreen> createState() => _RoundTripWaitScreenState();
}

class _RoundTripWaitScreenState extends State<RoundTripWaitScreen> {
  final _ride = Get.find<RideRequestController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ride.loadCatalog());
  }

  Future<void> _bookHourly() async {
    final wait = _ride.waitMinutes;
    final pricing = _ride.pricing;
    final offer = _ride.fairFareOffer;
    _ride.setTripType(TripType.hourly);
    await context.push(BookingRoutes.hourlyHours);
    if (!mounted) return;
    _ride.setTripType(TripType.roundTrip);
    if (wait != null) _ride.setWaitMinutes(wait);
    if (pricing != null) _ride.selectPricing(pricing);
    _ride.setFairFareOffer(offer);
    await _ride.loadQuote();
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'How long will you stay?',
      footer: Obx(
        () => SangaButton.primary(
          label: 'Confirm',
          onPressed: _ride.waitMinutes == null
              ? null
              : () {
                  unawaited(_ride.loadQuote());
                  unawaited(context.push(SangaRoutes.rideReview));
                },
        ),
      ),
      children: [
        Obx(() {
          final selected = _ride.waitMinutes;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SangaSpacing.md,
            children: [
              Text('Your driver waits for you at your destination, then brings you back.', style: SangaTextStyles.body),
              Wrap(
                spacing: SangaSpacing.sm,
                runSpacing: SangaSpacing.sm,
                children: [
                  for (final minutes in _ride.roundTripWait.options)
                    ChoiceChip(
                      label: Text(formatRideDuration(Duration(minutes: minutes))),
                      selected: selected == minutes,
                      onSelected: (_) {
                        _ride.setWaitMinutes(minutes);
                        unawaited(_ride.loadQuote());
                      },
                    ),
                ],
              ),
              SangaSafetyChannelRow(
                icon: Icons.more_time_rounded,
                title: 'Staying longer?',
                subtitle: 'Book Hourly and keep your driver for as long as you need',
                onTap: () {
                  unawaited(_bookHourly());
                },
              ),
              const BookingNote(
                message: 'Your price includes the wait you choose. Waiting longer than that is charged by the minute.',
              ),
            ],
          );
        }),
      ],
    );
  }
}
