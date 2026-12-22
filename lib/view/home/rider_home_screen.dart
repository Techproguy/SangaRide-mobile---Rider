import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride/controller/rider/account/notifications_controller.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/nearby_cars.dart';
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/controller/rider/saved_places_controller.dart';
import 'package:sanga_ride/controller/shared/map_controller.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/router/menu_routes.dart';
import 'package:sanga_ride/core/router/places_routes.dart';
import 'package:sanga_ride/core/router/router.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/core/router/who_for_routes.dart';
import 'package:sanga_ride/core/services/location_service.dart';
import 'package:sanga_ride/core/services/permission_center.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/places/saved_place.dart';
import 'package:sanga_ride/view/airport/airport_entry.dart';
import 'package:sanga_ride/view/delivery/send/delivery_entry.dart';
import 'package:sanga_ride/view/home/widgets/home_panel.dart';
import 'package:sanga_ride/view/home/restricted_actions.dart';
import 'package:sanga_ride/view/home/widgets/map_top_bar.dart';
import 'package:sanga_ride/view/home/widgets/restricted_panel.dart';
import 'package:sanga_ride/view/notifications/widgets/notification_bell.dart';
import 'package:sanga_ride/view/widgets/map/place_marker.dart';
import 'package:sanga_ride/view/widgets/widgets.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RiderHomeScreen extends StatefulWidget {
  const RiderHomeScreen({super.key});

  @override
  State<RiderHomeScreen> createState() => _RiderHomeScreenState();
}

class _RiderHomeScreenState extends State<RiderHomeScreen> {
  final _home = Get.find<RiderHomeController>();
  final _ride = Get.find<RideRequestController>();
  final _rideFor = Get.find<RideForController>();
  final _saved = Get.find<SavedPlacesController>();
  final _map = Get.find<MapController>();
  final _notifications = Get.find<NotificationsController>();
  final _restore = Get.find<SessionRestore>();
  final _users = Get.find<UserController>();
  late final _cars = NearbyCars(pickupAt: () => _isOnTop ? _home.currentPlace?.coordinates : null);
  Set<Marker> _markers = const {};
  Worker? _placeWorker;

  @override
  void initState() {
    super.initState();
    _placeWorker = ever(_home.currentPlaceObs, (_) => _showCurrentPlace());
    _showCurrentPlace();
    _cars.start();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_notifications.reload()));
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_askForLocation()));
  }

  @override
  void dispose() {
    _placeWorker?.dispose();
    _cars.dispose();
    SangaRouter.router.routerDelegate.removeListener(_askOnceOnTop);
    super.dispose();
  }

  void _onSheetHeight(double height) {
    if (_isOnTop) _map.camera.setInsets(EdgeInsets.only(top: 120, bottom: height));
  }

  Future<void> _showCurrentPlace() async {
    final place = _home.currentPlace;
    final position = place?.coordinates;
    if (place == null || position == null) return;
    final marker = await PlaceMarker.marker(
      id: 'current',
      kind: PlaceMarkerKind.current,
      position: position,
      title: place.name,
      subtitle: 'current location',
    );
    if (!mounted) return;
    setState(() => _markers = {marker});
    if (_isOnTop) await _map.camera.moveTo(position, zoom: 15);
  }

  bool get _isOnTop => ModalRoute.of(context)?.isCurrent ?? true;

  Future<void> _askForLocation() async {
    if (!mounted) return;
    if (!_isOnTop) return SangaRouter.router.routerDelegate.addListener(_askOnceOnTop);
    await _home.askForLocation(context);
  }

  void _askOnceOnTop() {
    if (!mounted || !_isOnTop) return;
    SangaRouter.router.routerDelegate.removeListener(_askOnceOnTop);
    unawaited(_home.askForLocation(context));
  }

  Future<void> _retryRestore() async {
    final stack = await _restore.retry();
    if (stack != null) await _restore.open(stack);
  }

  Future<void> _fixLocation() async {
    switch (_home.locationAccess) {
      case PermissionAccess.denied:
        await _home.askForLocation(context);
      case PermissionAccess.serviceOff:
        await LocationService().openLocationSettings();
      case PermissionAccess.permanentlyDenied || PermissionAccess.restricted:
        await _home.openLocationSettings();
      case PermissionAccess.granted || PermissionAccess.grantedWhileInUse:
        await _home.locate();
    }
  }

  List<Widget> _notices() {
    final access = _home.locationAccess;
    final status = _home.locationStatus;
    final needsLocation =
        status == LocationStatus.denied ||
        status == LocationStatus.deniedForever ||
        status == LocationStatus.serviceDisabled;
    return [
      if (_restore.restoreFailed)
        SangaStaleNotice(message: 'We couldn’t check for an active trip.', retryLabel: 'Retry', onRetry: _retryRestore),
      if (needsLocation)
        SangaStaleNotice(
          message: access == PermissionAccess.serviceOff
              ? 'Location is off. Turn it on so drivers can find you.'
              : 'Share your location so we can start pickups where you are.',
          retryLabel: access == PermissionAccess.denied ? 'Allow' : 'Settings',
          onRetry: _fixLocation,
        ),
      if (status == LocationStatus.error)
        SangaStaleNotice(
          message: 'We couldn’t find your location. Check your signal, then try again.',
          retryLabel: 'Try again',
          onRetry: _home.locate,
        ),
      if (_home.hasRefreshProblem) SangaStaleNotice(onRetry: _home.refreshHome),
    ];
  }

  Future<void> _openMenu() async {
    await context.push(MenuRoutes.menu);
    if (mounted) unawaited(_notifications.reload());
  }

  void _search({RideCategory? category}) {
    _rideFor.reset();
    _openSearch(category: category);
  }

  void _openSearch({RideCategory? category}) {
    _ride.start(pickup: _home.currentPlace, category: category);
    context.push(SangaRoutes.rideSearch);
  }

  Future<void> _bookForSomeone() async {
    final chosen = await WhoForRoutes.open(context);
    if (chosen && mounted) _openSearch();
  }

  bool _isOpeningPlace = false;

  Future<void> _setUpPlace(SavedPlaceKind kind) async {
    if (_isOpeningPlace) return;
    _isOpeningPlace = true;
    try {
      await _openPlace(kind);
    } finally {
      _isOpeningPlace = false;
    }
  }

  Future<void> _openPlace(SavedPlaceKind kind) async {
    if (!await _saved.ensureLoaded()) {
      return SangaToast.show('We couldn’t load your saved places. Give it another go.', tone: SangaToastTone.error);
    }
    if (!mounted) return;
    final existing = _saved.book?.of(kind)?.place;
    if (existing != null) return _rideTo(existing);
    final saved = await context.push<Place>(PlacesRoutes.editOf(kind));
    if (saved != null && mounted) _rideTo(saved);
  }

  void _rideTo(Place destination) {
    _rideFor.reset();
    _ride.start(pickup: _home.currentPlace, dropoff: destination);
    context.push(SangaRoutes.rideRoute);
  }

  @override
  Widget build(BuildContext context) {
    final user = _users.user;
    return AnnotatedRegion(
      value: SangaSystemUi.onLight,
      child: Scaffold(
        body: SizedBox.expand(
          child: Stack(
            children: [
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: _cars,
                  builder: (context, _) => SangaMap(extraMarkers: {..._markers, ..._cars.markers}),
                ),
              ),
              SafeArea(
                child: Obx(
                  () => MapTopBar(
                    leading: SangaMapButton.menu(onPressed: _openMenu),
                    weather: _home.weather,
                    userName: user?.displayName ?? '',
                    bell: const NotificationBell(),
                    notices: _notices(),
                    changedCity: _home.changedCity,
                    onConfirmCity: _home.confirmCity,
                    onDeclineCity: _home.dismissCity,
                  ),
                ),
              ),
              Positioned.fill(
                child: SangaMapSheet(
                  onVisibleHeightChanged: _onSheetHeight,
                  child: Obx(() {
                    final restriction = _users.user?.restriction;
                    if (restriction != null) {
                      return RestrictedPanel(
                        restriction: restriction,
                        owed: _users.user?.outstandingBalance,
                        onAppeal: () => RestrictedActions.appeal(context),
                        onSupport: () => RestrictedActions.support(context),
                        onOwed: () =>
                            unawaited(RestrictedActions.whatYouOwe(context, _users.user!.outstandingBalance!)),
                      );
                    }
                    return HomePanel(
                      isLocked: _restore.isRestoring,
                      home: _home.home,
                      work: _home.work,
                      onSearch: _search,
                      onRideTo: _rideTo,
                      onSavedPlaces: () => context.push(PlacesRoutes.saved),
                      onAddPlace: _setUpPlace,
                      onDelivery: () => openDelivery(context, pickup: _home.currentPlace),
                      onBookForSomeone: _bookForSomeone,
                      onAirport: () => openAirportRides(context),
                      onPromo: () => _search(category: RideCategory.lux),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
