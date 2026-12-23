import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/controller/shared/map_controller.dart';
import 'package:sanga_ride/core/constants.dart';
import 'package:sanga_ride/core/extensions/lat_lng.dart';
import 'package:sanga_ride/core/services/places_service.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/map_pick_panel.dart';
import 'package:sanga_ride/view/widgets/map/sanga_map.dart';
import 'package:sanga_ride_maps/sanga_ride_maps.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class MapPickScreen extends StatefulWidget {
  const MapPickScreen({super.key, required this.args});

  final MapPickArgs args;

  @override
  State<MapPickScreen> createState() => _MapPickScreenState();
}

class _MapPickScreenState extends State<MapPickScreen> {
  static const double _zoom = 17;
  static const double _cityZoom = 12;
  static const double _pinSize = 44;

  final _home = Get.find<RiderHomeController>();
  final _places = PlacesService();
  final _camera = MapCameraDirector();
  late final LatLng? _known =
      widget.args.start ?? _home.currentPlace?.coordinates ?? Get.find<MapController>().currentLocation;
  late final LatLng? _start = _known ?? SangaConstants.defaultMapCenter;
  late LatLng? _target = _known;
  LatLng? _asked;
  Place? _place;
  int _request = 0;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _onMove(CameraPosition position) {
    if (_target == null && position.target.metersTo(_start ?? const LatLng(0, 0)) < 1) return;
    final isFirst = _target == null;
    _target = position.target;
    _request++;
    _asked = null;
    if (_place != null || isFirst) setState(() => _place = null);
  }

  Future<void> _resolve() async {
    final target = _target;
    if (target == null || target == _asked) return;
    _asked = target;
    final request = ++_request;
    final place = await _places.pinnedPlaceAt(target);
    if (mounted && request == _request) setState(() => _place = place);
  }

  void _recentre(LatLng here) {
    _camera.takeOver();
    unawaited(_camera.moveTo(here, zoom: _zoom));
  }

  Widget _pin() {
    return IgnorePointer(
      child: Center(
        child: FractionalTranslation(
          translation: const Offset(0, -0.42),
          child: Icon(
            Icons.location_on_rounded,
            size: _pinSize,
            color: widget.args.purpose == MapPickPurpose.dropoff ? SangaColors.pinDropoff : SangaColors.primary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SangaSystemUi.onLight,
      child: Scaffold(
        backgroundColor: SangaColors.surface,
        body: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SangaMap(
                      camera: _camera,
                      followsUser: false,
                      myLocationEnabled: _home.currentPlace != null,
                      initialCameraPosition: _start == null
                          ? null
                          : CameraPosition(target: _start, zoom: _known == null ? _cityZoom : _zoom),
                      onMapCreated: _resolve,
                      onCameraMove: _onMove,
                      onCameraIdle: _resolve,
                    ),
                  ),
                  _pin(),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(SangaSpacing.gutter, SangaSpacing.sm, SangaSpacing.gutter, 0),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: SangaMapButton.back(onPressed: context.pop),
                      ),
                    ),
                  ),
                  Obx(() {
                    final here = _home.currentPlace?.coordinates;
                    if (here == null) return const SizedBox.shrink();
                    return Positioned(
                      right: SangaSpacing.gutter,
                      bottom: SangaSpacing.md,
                      child: SangaMapButton(
                        icon: const Icon(Icons.near_me_rounded, color: SangaColors.textPrimary, size: 22),
                        tooltip: 'My location',
                        onPressed: () => _recentre(here),
                      ),
                    );
                  }),
                ],
              ),
            ),
            MapPickPanel(
              purpose: widget.args.purpose,
              place: _place,
              isFinding: _target != null,
              onConfirm: _place == null ? null : () => context.pop(_place),
            ),
          ],
        ),
      ),
    );
  }
}
