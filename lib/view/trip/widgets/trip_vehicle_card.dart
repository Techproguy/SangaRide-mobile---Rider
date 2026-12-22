import 'package:flutter/widgets.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_image.dart';
import 'package:sanga_ride/view/trip/widgets/plate_card.dart';

class TripVehicleCard extends StatelessWidget {
  const TripVehicleCard({super.key, required this.trip, this.showsFeatures = false});

  final Trip trip;
  final bool showsFeatures;

  @override
  Widget build(BuildContext context) {
    final vehicle = trip.vehicle;
    return PlateCard(
      plate: vehicle.plateLabel,
      image: trip.rideType.image,
      lines: [
        [vehicle.colourLabel, vehicle.name].where((part) => part.isNotEmpty).join(' '),
        if (showsFeatures && vehicle.features.isNotEmpty) vehicle.features.join(', '),
      ],
    );
  }
}
