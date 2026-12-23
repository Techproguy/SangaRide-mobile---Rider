import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/controller/rider/saved_places_controller.dart';
import 'package:sanga_ride/model/location/map_pick.dart';
import 'package:sanga_ride/model/location/place.dart';
import 'package:sanga_ride/model/places/saved_place.dart';
import 'package:sanga_ride/view/ride/widgets/place_search_sheet.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<Place?> pickSavedPlaceLocation(BuildContext context, {required String hint, LatLng? start}) {
  return PlaceSearchSheet.show(
    context,
    kind: SangaStopKind.dropoff,
    hintText: hint,
    origin: Get.find<RiderHomeController>().currentPlace?.coordinates,
    onPick: (_) => null,
    mapPurpose: MapPickPurpose.place,
    mapStart: start,
  );
}

Future<bool> confirmRemoveSavedPlace(BuildContext context, SavedPlace saved) async {
  final isConfirmed = await showSangaPromptSheet(
    isFrosted: true,
    context: context,
    icon: Icons.delete_outline_rounded,
    title: 'Remove ${saved.label}?',
    message: saved.kind.isSlot
        ? 'Its shortcut on your home screen goes away. You can add it back anytime.'
        : 'It leaves your saved places. You can add it again anytime.',
    actionLabel: 'Remove',
    dismissLabel: 'Keep it',
  );
  if (!isConfirmed || !context.mounted) return false;
  final problem = await Get.find<SavedPlacesController>().remove(saved);
  if (problem != null) SangaToast.show(problem.message, tone: SangaToastTone.error);
  return problem == null;
}
