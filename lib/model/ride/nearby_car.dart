import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class NearbyCar {
  const NearbyCar({required this.id, required this.position, required this.heading});

  // TODO(board #414): read the exact position fields once the nearby response shape is confirmed in the API docs
  static NearbyCar? tryFromJson(JsonReader json) {
    final id = json.strOrNull('markerId');
    final position = json.objectOrNull('position') ?? json;
    final lat = position.doubleOrNull('lat') ?? position.doubleOrNull('latitude');
    final lng = position.doubleOrNull('lng') ?? position.doubleOrNull('longitude');
    if (id == null || lat == null || lng == null) return null;
    return NearbyCar(id: id, position: LatLng(lat, lng), heading: json.doubleOr('heading', 0));
  }

  final String id;
  final LatLng position;
  final double heading;
}
