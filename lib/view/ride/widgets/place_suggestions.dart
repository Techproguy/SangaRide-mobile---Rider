import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/controller/rider/saved_places_controller.dart';
import 'package:sanga_ride/core/extensions/lat_lng.dart';
import 'package:sanga_ride/core/router/places_routes.dart';
import 'package:sanga_ride/core/services/location_service.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/places/saved_place.dart';
import 'package:sanga_ride/view/places/widgets/saved_place_icon.dart';
import 'package:sanga_ride/view/ride/widgets/set_on_map_row.dart';
import 'package:sanga_ride/view/widgets/feedback/location_permission_prompt.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class PlaceSuggestions extends StatelessWidget {
  const PlaceSuggestions({
    super.key,
    required this.onPick,
    this.origin,
    this.showsCurrentLocation = false,
    this.mapArgs,
  });

  final ValueChanged<Place> onPick;
  final LatLng? origin;
  final bool showsCurrentLocation;
  final MapPickArgs? mapArgs;

  static const double _sameSpotMeters = 50;

  bool _isAtOrigin(Place place) {
    final from = origin;
    final to = place.coordinates;
    return !showsCurrentLocation && from != null && to != null && from.metersTo(to) < _sameSpotMeters;
  }

  bool _isSavedPlace(Place place, List<Place> saved) {
    final at = place.coordinates;
    return saved.any((other) {
      if (place.placeId.isNotEmpty && other.placeId == place.placeId) return true;
      final there = other.coordinates;
      return at != null && there != null && at.metersTo(there) < _sameSpotMeters;
    });
  }

  bool get _offersSaving => mapArgs != null && mapArgs!.purpose != MapPickPurpose.place;

  Future<void> _addSaved(BuildContext context, SavedPlaceKind kind) async {
    final place = await context.push<Place>(PlacesRoutes.editOf(kind));
    if (place != null && context.mounted) onPick(place);
  }

  String _subtitleOf(Place place) {
    final from = origin;
    final to = place.coordinates;
    return [
      if (from != null && to != null) SangaDistance.format(from.metersTo(to)),
      if (place.subtitle.isNotEmpty) place.subtitle,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final home = Get.find<RiderHomeController>();
    final places = Get.find<SavedPlacesController>();
    final company = Get.find<RideForController>();
    return Obx(() {
      final saved = [
        if (home.home != null) (SangaAssets.placeHome, 'Home', home.home!),
        if (home.work != null) (SangaAssets.placeWork, 'Work', home.work!),
        for (final other in places.others) (SangaAssets.placeSaved, other.label, other.place),
      ];
      final savedPlaces = [for (final (_, _, place) in saved) place];
      final unset = [
        if (_offersSaving && places.book != null) ...[
          if (home.home == null) SavedPlaceKind.home,
          if (home.work == null) SavedPlaceKind.work,
        ],
      ];
      final recent = [
        for (final place in home.recent)
          if (!_isAtOrigin(place) && !_isSavedPlace(place, savedPlaces)) place,
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SangaSpacing.xl,
        children: [
          if (showsCurrentLocation || mapArgs != null)
            SangaListGroup(
              children: [
                if (showsCurrentLocation) CurrentLocationRow(onPick: onPick),
                if (mapArgs case final args?) SetOnMapRow(args: args, onPick: onPick),
              ],
            ),
          if (recent.isNotEmpty)
            SangaListSection(
              title: 'Recent',
              dividerIndent: SangaListRow.textInset,
              children: [
                for (final place in recent)
                  Dismissible(
                    key: ObjectKey(place),
                    direction: DismissDirection.endToStart,
                    background: const _RemoveBackground(),
                    onDismissed: (_) => home.forgetPlace(place),
                    child: SangaListRow.recent(
                      title: place.title,
                      subtitle: _subtitleOf(place),
                      onTap: () => onPick(place),
                    ),
                  ),
              ],
            ),
          if (company.companyPlaces.isNotEmpty)
            SangaListSection(
              title: 'Company places',
              children: [
                for (final place in company.companyPlaces)
                  SangaListRow.saved(
                    icon: SangaAssets.placeWork,
                    title: place.title,
                    subtitle: _subtitleOf(place),
                    onTap: () => onPick(place),
                  ),
              ],
            ),
          if (saved.isNotEmpty || unset.isNotEmpty)
            SangaListSection(
              title: 'Saved',
              children: [
                for (final (icon, label, place) in saved)
                  SangaListRow.saved(
                    icon: icon,
                    title: label,
                    subtitle: _subtitleOf(place),
                    onTap: () => onPick(place),
                  ),
                for (final kind in unset)
                  SangaListRow.saved(
                    icon: kind.icon,
                    title: 'Add ${kind.label.toLowerCase()}',
                    onTap: () => _addSaved(context, kind),
                  ),
              ],
            ),
        ],
      );
    });
  }
}

class CurrentLocationRow extends StatefulWidget {
  const CurrentLocationRow({super.key, required this.onPick});

  final ValueChanged<Place> onPick;

  @override
  State<CurrentLocationRow> createState() => _CurrentLocationRowState();
}

class _CurrentLocationRowState extends State<CurrentLocationRow> {
  final _home = Get.find<RiderHomeController>();
  String get _subtitle {
    if (_home.isLocating) return 'Finding you…';
    return switch (_home.locationStatus) {
      LocationStatus.granted => _home.currentPlace?.address ?? 'Tap to use where you are',
      LocationStatus.serviceDisabled => 'Location is off. Tap to turn it on',
      LocationStatus.denied => 'Tap to share your location',
      LocationStatus.deniedForever => 'Location access is off. Tap to allow it',
      LocationStatus.error || null => 'Tap to use where you are',
    };
  }

  Future<void> _useCurrentLocation() async {
    final previous = _home.currentPlace;
    var status = await _home.locate();
    if (!mounted) return;
    if (status == LocationStatus.error && previous != null) return widget.onPick(previous);
    if (status != LocationStatus.granted) {
      final retry = await LocationPermissionPrompt.show(context, status);
      if (!retry || !mounted) return;
      status = await _home.locate(requestPermission: true);
    }
    final place = _home.currentPlace;
    if (status == LocationStatus.granted && place != null && mounted) widget.onPick(place);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => SangaListRow(
        leading: const Icon(Icons.near_me_rounded, size: 20, color: SangaColors.primary),
        title: 'Use my current location',
        subtitle: _subtitle,
        trailing: _home.isLocating ? SangaListRow.spinner : null,
        onTap: _home.isLocating ? null : _useCurrentLocation,
      ),
    );
  }
}

class _RemoveBackground extends StatelessWidget {
  const _RemoveBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: SangaColors.danger,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.lg),
      child: Text('Remove', style: SangaTextStyles.label.copyWith(color: SangaColors.onPrimary)),
    );
  }
}
