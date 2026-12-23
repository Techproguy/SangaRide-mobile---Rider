import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride/core/extensions/lat_lng.dart';

class Place {
  final String placeId;
  final String name;
  final String address;
  final LatLng? coordinates;

  const Place({required this.placeId, required this.name, required this.address, this.coordinates});

  factory Place.fromJson(Map<String, dynamic> json) {
    LatLng? coords;
    final loc = json['location'] ?? json['coordinates'] ?? json;
    if (loc is Map) {
      final lat = loc['latitude'] ?? loc['lat'];
      final lng = loc['longitude'] ?? loc['lng'];
      if (lat is num && lng is num) coords = LatLng(lat.toDouble(), lng.toDouble());
    }

    final displayName = json['displayName'];
    return Place(
      placeId: json['id'] ?? json['place_id'] ?? '',
      name: (displayName is Map ? displayName['text'] : displayName) ?? json['name'] ?? '',
      address: json['formattedAddress'] ?? json['address'] ?? '',
      coordinates: coords,
    );
  }

  Map<String, dynamic> toLocationJson() => {
    'latitude': ?coordinates?.latitude,
    'longitude': ?coordinates?.longitude,
    'address': address,
    'name': name,
    if (placeId.isNotEmpty) 'placeId': placeId,
  };

  static const double _sameSpotMeters = 50;

  bool get _isNamedByAddress => name.trim().isEmpty || name.trim() == address.trim();

  List<String> get _addressParts => [
    for (final part in address.split(','))
      if (part.trim().isNotEmpty) part.trim(),
  ];

  String get title => _isNamedByAddress ? (_addressParts.firstOrNull ?? address) : name;

  String get subtitle => _isNamedByAddress ? _addressParts.skip(1).join(', ') : address;

  bool isSameAs(Place other) {
    if (placeId.isNotEmpty && placeId == other.placeId) return true;
    final here = coordinates;
    final there = other.coordinates;
    return here != null && there != null && here.metersTo(there) < _sameSpotMeters;
  }

  Map<String, dynamic> toJson() => {
    if (placeId.isNotEmpty) 'place_id': placeId,
    'name': name,
    'address': address,
    'coordinates': coordinates == null ? null : {'lat': coordinates!.latitude, 'lng': coordinates!.longitude},
  };
}

class PlaceAutocomplete {
  final String placeId;
  final String description;
  final String? mainText;
  final String? secondaryText;
  final int? distanceMeters;

  const PlaceAutocomplete({
    required this.placeId,
    required this.description,
    this.mainText,
    this.secondaryText,
    this.distanceMeters,
  });

  String get title => mainText ?? description;

  factory PlaceAutocomplete.fromJson(Map<String, dynamic> json) {
    final structured = json['structuredFormat'] as Map?;
    final text = json['text'];
    return PlaceAutocomplete(
      placeId: json['placeId'] ?? json['place_id'] ?? '',
      description: (text is Map ? text['text'] : text) ?? json['description'] ?? '',
      mainText: (structured?['mainText'] as Map?)?['text'],
      secondaryText: (structured?['secondaryText'] as Map?)?['text'],
      distanceMeters: (json['distanceMeters'] as num?)?.toInt(),
    );
  }
}
