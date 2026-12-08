import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';
import 'package:sanga_ride/core/storage_keys.dart';

class SangaConstants {
  SangaConstants._();

  static const String appId = 'com.sangatechnologies.ride';
  static const String appName = 'Sanga Ride';
  static const String userType = 'rider';
  static const String googleServerClientId = '889203916709-9raiunpo9og0deo7p3r18a6ghhm812se.apps.googleusercontent.com';

  // TODO(board #17): move to the production API host when api.sangaride.com is live
  static const String baseUrl = 'https://api-staging.sangaride.com';

  static const String googleMapsApiKey = SangaMapsKeys.key;

  static ServerConfig? get _regionConfig => ServerConfig.forCountry(SangaRegion.current.isoCode);

  static String? get placesCountryCode => _regionConfig?.placesCountryCode;

  static LatLng? get defaultMapCenter {
    final config = _regionConfig;
    final latitude = config?.defaultMapLatitude;
    final longitude = config?.defaultMapLongitude;
    return latitude == null || longitude == null ? null : LatLng(latitude, longitude);
  }

  static const SangaFrameConfig frame = SangaFrameConfig();
}
