import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/airport_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/airport/widgets/flight_summary_card.dart';
import 'package:sanga_ride/view/airport/widgets/pickup_instructions_notice.dart';
import 'package:sanga_ride/view/ride/widgets/place_search_sheet.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ArrivalDetailsScreen extends StatefulWidget {
  const ArrivalDetailsScreen({super.key});

  @override
  State<ArrivalDetailsScreen> createState() => _ArrivalDetailsScreenState();
}

class _ArrivalDetailsScreenState extends State<ArrivalDetailsScreen> {
  final _airport = Get.find<AirportController>();
  final _ride = Get.find<RideRequestController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _airport.commitPickup());
  }

  Future<void> _pickDropoff() async {
    final place = await PlaceSearchSheet.show(
      context,
      kind: SangaStopKind.dropoff,
      hintText: 'Where are you going?',
      origin: _ride.pickup?.coordinates,
      mapPurpose: MapPickPurpose.dropoff,
      mapStart: _ride.dropoff?.coordinates,
      onPick: (place) => _ride.applyRouteEdit(const RouteEdit.dropoff(), place),
    );
    if (place != null) Get.find<RiderHomeController>().rememberPlace(place);
  }

  void _confirm() {
    _airport.setPassengers(_airport.draft.details.passengers);
    final booking = _airport.booking;
    if (booking == null) return;
    _ride.setAirportBooking(booking);
    context.push(BookingRoutes.afterArrivalDetails);
  }

  @override
  Widget build(BuildContext context) {
    final airport = _airport;
    return SangaPageLayout(
      title: 'Arrival details',
      footer: Obx(() {
        final booking = airport.booking;
        return SangaButton.primary(
          label: 'Confirm',
          onPressed: booking == null || _ride.dropoff == null ? null : _confirm,
        );
      }),
      children: [
        Obx(() {
          final flight = airport.flight;
          final details = airport.draft.details;
          final limit = airport.passengerLimit;
          final passengers = math.min(details.passengers, limit);
          final instructions = airport.pickupInstructions;
          final dropoff = _ride.dropoff;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SangaSpacing.lg,
            children: [
              if (flight != null && !airport.draft.isManualEntry)
                FlightSummaryCard(flight: flight, airportName: airport.draft.airport?.name),
              if (instructions != null) PickupInstructionsNotice(instructions: instructions),
              SangaSelectField<int>(
                label: 'Luggage',
                icon: Icons.luggage_rounded,
                value: details.luggageCount,
                options: [
                  for (var count = 0; count <= AirportRules.maxLuggage; count++)
                    SangaSelectOption(count, ArrivalDetails.bagsLabel(count)),
                ],
                onChanged: airport.setLuggageCount,
              ),
              if (details.luggageCount > 0)
                SangaSelectField<LuggageSize>(
                  label: 'Bag size',
                  icon: Icons.work_rounded,
                  value: details.luggageSize,
                  options: [for (final size in LuggageSize.values) SangaSelectOption(size, size.label)],
                  onChanged: airport.setLuggageSize,
                ),
              SangaSelectField<int>(
                label: 'Passengers',
                icon: Icons.person_rounded,
                value: passengers,
                options: [
                  for (var count = 1; count <= limit; count++)
                    SangaSelectOption(count, ArrivalDetails.passengersLabelOf(count)),
                ],
                onChanged: airport.setPassengers,
              ),
              SangaSelectField<Assistance>(
                label: 'Special assistance',
                icon: Icons.accessible_rounded,
                value: details.assistance,
                options: [for (final assistance in Assistance.values) SangaSelectOption(assistance, assistance.label)],
                onChanged: airport.setAssistance,
              ),
              const SangaSectionHeader('Where to?'),
              SangaLocationRow(
                kind: SangaStopKind.dropoff,
                title: dropoff?.name ?? 'Drop off location',
                subtitle: dropoff?.address ?? 'Choose your drop off point',
                isPlaceholder: dropoff == null,
                onTap: _pickDropoff,
              ),
            ],
          );
        }),
      ],
    );
  }
}
