import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;

enum MapPickPurpose {
  pickup('Set your pickup', 'Confirm pickup'),
  stop('Set your stop', 'Confirm stop'),
  dropoff('Set your drop-off', 'Confirm drop-off'),
  place('Set the spot', 'Use this spot');

  const MapPickPurpose(this.title, this.confirmLabel);

  final String title;
  final String confirmLabel;
}

class MapPickArgs {
  const MapPickArgs({required this.purpose, this.origin});

  final MapPickPurpose purpose;
  final LatLng? origin;
}
