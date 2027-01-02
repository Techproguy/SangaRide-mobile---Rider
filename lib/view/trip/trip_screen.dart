import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/safety/safety_centre_controller.dart';
import 'package:sanga_ride/controller/rider/safety/sos_controller.dart';
import 'package:sanga_ride/controller/rider/ride_match_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_products_controller.dart';
import 'package:sanga_ride/model/ride/server_deadline.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/core/router/delivery_live_routes.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/core/router/safety_routes.dart';
import 'package:sanga_ride/core/router/trip_routes.dart';
import 'package:sanga_ride/core/router/trip_wrapup_routes.dart';
import 'package:sanga_ride/core/services/last_trip_store.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/delivery/live/widgets/delivery_refused_content.dart';
import 'package:sanga_ride/view/ride/matching/matching_flow.dart';
import 'package:sanga_ride/view/safety/widgets/dial_number.dart';
import 'package:sanga_ride/view/safety/widgets/sos_sheet.dart';
import 'package:sanga_ride/view/trip/widgets/call_copy.dart';
import 'package:sanga_ride/view/trip/widgets/last_trip_panel.dart';
import 'package:sanga_ride/view/trip/products/end_here_sheet.dart';
import 'package:sanga_ride/view/trip/products/hourly_sheets.dart';
import 'package:sanga_ride/view/trip/trip_booking_copy.dart';
import 'package:sanga_ride/view/trip/widgets/active_ride_panel.dart';
import 'package:sanga_ride/view/trip/widgets/arrived_panel.dart';
import 'package:sanga_ride/view/trip/widgets/authenticated_panel.dart';
import 'package:sanga_ride/view/trip/widgets/call_driver.dart';
import 'package:sanga_ride/view/trip/widgets/delivery_trip_panel.dart';
import 'package:sanga_ride/view/trip/widgets/details_check_sheet.dart';
import 'package:sanga_ride/view/trip/widgets/en_route_panel.dart';
import 'package:sanga_ride/view/trip/widgets/pin_sheet.dart';
import 'package:sanga_ride/view/trip/widgets/report_sheet.dart';
import 'package:sanga_ride/view/trip/widgets/share_trip.dart';
import 'package:sanga_ride/view/trip/widgets/trip_eta_line.dart';
import 'package:sanga_ride/view/trip/widgets/trip_flight_line.dart';
import 'package:sanga_ride/view/trip/widgets/trip_map.dart';
import 'package:sanga_ride/view/trip/widgets/trip_payment_wait.dart';
import 'package:sanga_ride/view/trip/widgets/trip_state_panel.dart';
import 'package:sanga_ride/view/trip/widgets/verifying_panel.dart';
import 'package:sanga_ride_maps/sanga_ride_maps.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

part 'trip_breakdown.dart';
part 'trip_panels.dart';
part 'trip_sheets.dart';

class TripScreen extends StatefulWidget {
  const TripScreen({super.key, required this.tripId});

  final String tripId;

  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  static const double _topInset = 120;

  final _trip = Get.find<TripController>();

  final _ride = Get.find<RideRequestController>();

  final _products = Get.find<TripProductsController>();

  DateTime? _promptedEndRequest;

  final _camera = MapCameraDirector(samePlaceMeters: 200);

  late final Worker _worker;

  late final Worker _sosWorker;

  bool _heldSheet = false;

  bool _wasAlerting = false;

  Route<dynamic>? _pinRoute;

  TripState _previous = const TripLoading();

  DeliveryPhase? _phase;

  bool _isLeaving = false;

  bool _isHandlingBreakdown = false;

  bool _hasCheckedIn = false;

  bool _isPaying = false;

  final GlobalKey<SangaMapSheetState> _sheet = GlobalKey();

  Timer? _settleTimer;

  bool _sheetTouched = false;

  static const FitStyle _fit = FitStyle(minZoom: 13, maxZoom: 17);

  static const Duration _settleDelay = Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    _worker = ever(_trip.stateRx, _onState);
    _wasAlerting = !Get.find<SosController>().isIdle;
    _sosWorker = ever(Get.find<SosController>().stateRx, _onSos);
    unawaited(_trip.open(widget.tripId));
    unawaited(Get.find<SafetyCentreController>().refreshContacts());
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    _camera.dispose();
    _worker.dispose();
    _sosWorker.dispose();
    _trip.close(onlyTripId: widget.tripId);
    super.dispose();
  }

  bool _isLive(TripState state) => switch (state) {
    TripUpdating() ||
    TripRematching() ||
    TripEnRoute() ||
    TripArrived() ||
    TripVerifying() ||
    TripAuthenticated() ||
    TripInProgress() ||
    TripAtDropoff() => true,
    _ => false,
  };

  void _onState(TripState next) {
    final previous = _previous;
    final previousPhase = _phase;
    _previous = next;
    _phase = next is TripLoaded ? next.trip.deliveryPhase : null;
    if (!mounted || _isLeaving) return;
    if (next.runtimeType != previous.runtimeType) {
      _camera.resume();
      _settleSheetFor(next);
    }
    if (next is TripLoaded && _hasRouteChanged(previous, next)) {
      _scheduleReframe();
    } else if (next is TripLoaded && _hasDriverMoved(previous, next)) {
      unawaited(_camera.reframe(tripFramePoints(next.trip), style: _fit));
    }
    final isAlerting = !Get.find<SosController>().isIdle;
    if (isAlerting && (next.runtimeType != previous.runtimeType || _phase != previousPhase)) _heldSheet = true;
    if (_isHandlingBreakdown || (next is TripLoaded && _handleBreakdown(next))) return;
    switch (next) {
      case TripVerifying(:final trip) when previous is! TripVerifying && !isAlerting:
        unawaited(_showPin(trip));
      case TripAuthenticated(:final trip) when previous is! TripAuthenticated && !isAlerting:
        trip.isDelivery ? unawaited(_startPickupConfirmation(trip)) : _showAuthenticated();
      case TripInProgress() when previous is! TripInProgress:
        _closeSheet();
      case TripAtDropoff() when previous is! TripAtDropoff:
        _closeSheet();
      case TripRefused(:final refusal) when previous is! TripRefused:
        _popPagesAbove();
        if (!isAlerting) unawaited(_showRefused(refusal));
      case TripReturned() when previous is! TripReturned:
        _popPagesAbove();
      case TripCancelled(:final reason, :final trip)
          when previous is! TripCancelled && reason != TripCancelReason.riderCancelled:
        if (trip.isDelivery) _popPagesAbove();
        if (!isAlerting) unawaited(_showCancelled(trip, reason));
      case TripRematching(:final trip)
          when previous is! TripRematching &&
              (trip.breakdown?.continuesRideId == null || (previous is! TripLoading && previous is! TripUpdating)):
        SangaToast.show('Your driver cancelled. We’re finding you another one.', tone: SangaToastTone.info);
        unawaited(_resumeMatching());
      case TripCompleted(:final trip):
        _leaveForCompletion(trip.id);
      default:
        break;
    }
    if (isAlerting) return;
    if (_phase == DeliveryPhase.payment && previousPhase != DeliveryPhase.payment) unawaited(_showPickedUp());
    if (next is TripInProgress) _promptEndRequest(next.trip);
  }

  void _onSos(SosState sos) {
    final isStarting = sos is! SosIdle && !_wasAlerting;
    _wasAlerting = sos is! SosIdle;
    if (isStarting) _closePin();
    if (sos is! SosIdle || !_heldSheet) return;
    _heldSheet = false;
    WidgetsBinding.instance.addPostFrameCallback((_) => _showHeldSheet());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _closePin() {
    final route = _pinRoute;
    _pinRoute = null;
    if (route == null || !route.isActive) return;
    route.navigator?.removeRoute(route);
    _heldSheet = true;
  }

  void _showHeldSheet() {
    if (!mounted || _isLeaving) return;
    switch (_trip.state) {
      case TripVerifying(:final trip):
        unawaited(_showPin(trip));
      case TripAuthenticated(:final trip):
        trip.isDelivery ? unawaited(_startPickupConfirmation(trip)) : _showAuthenticated();
      case TripRefused(:final refusal):
        unawaited(_showRefused(refusal));
      case TripCancelled(:final reason, :final trip) when reason != TripCancelReason.riderCancelled:
        unawaited(_showCancelled(trip, reason));
      case TripInProgress(:final trip):
        if (_phase == DeliveryPhase.payment) unawaited(_showPickedUp());
        _promptEndRequest(trip);
      default:
        if (_phase == DeliveryPhase.payment) unawaited(_showPickedUp());
    }
  }

  void _promptEndRequest(Trip trip) {
    final expiresAt = trip.hourly?.endRequestExpiresAt;
    if (expiresAt == null || expiresAt == _promptedEndRequest || hasServerPassed(expiresAt)) return;
    _promptedEndRequest = expiresAt;
    unawaited(_answerEndRequest(expiresAt));
  }

  Future<void> _answerEndRequest(DateTime expiresAt) async {
    final endNow = await showHourlyEndRequestSheet(context, expiresAt);
    if (endNow && mounted) await _products.endHourly(widget.tripId);
  }

  Future<void> _openEndHere() async {
    final ended = await showEndHereSheet(context, widget.tripId);
    if (ended && mounted) unawaited(_trip.pollNow());
  }

  Future<void> _endHourly() async {
    final confirmed = await showEndHourlySheet(context, _trip.trip?.hourly);
    if (confirmed && mounted) await _products.endHourly(widget.tripId);
  }

  void _settleSheetFor(TripState state) {
    _settleTimer?.cancel();
    _sheetTouched = false;
    final isRiding = state is TripEnRoute || state is TripInProgress;
    if (!isRiding) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sheet.currentState?.expand());
      return;
    }
    _settleTimer = Timer(_settleDelay, () {
      if (mounted && !_sheetTouched) _sheet.currentState?.collapse();
    });
  }

  void _onSheetTouched() {
    _sheetTouched = true;
    _settleTimer?.cancel();
  }

  bool _hasRouteChanged(TripState previous, TripLoaded next) {
    if (previous is! TripLoaded) return true;
    return previous.trip.status != next.trip.status || previous.trip.stops.length != next.trip.stops.length;
  }

  bool _hasDriverMoved(TripState previous, TripLoaded next) {
    if (previous is! TripLoaded) return false;
    return previous.trip.driverPosition?.position != next.trip.driverPosition?.position;
  }

  void _onSheetHeight(double height) {
    _camera.setInsets(
      EdgeInsets.only(top: _topInset, bottom: height),
      onSettled: _reframe,
    );
  }

  void _scheduleReframe() => _camera.whenSettled(_reframe);

  void _recenter() {
    final trip = _trip.trip;
    if (trip == null) return;
    _camera.resume();
    unawaited(_camera.reframe(tripFramePoints(trip), style: _fit, force: true));
  }

  void _reframe() {
    final trip = _trip.trip;
    if (!mounted || trip == null) return;
    unawaited(_camera.reframe(tripFramePoints(trip), style: _fit, force: true));
  }

  void _closeSheet() {
    if (!mounted) return;
    Navigator.of(context).popUntil(SosLauncher.keeps);
  }

  void _popPagesAbove() {
    if (!mounted) return;
    final own = ModalRoute.of(context);
    Navigator.of(context)
        .popUntil((route) => route == own || route.isFirst || (route is PopupRoute && SosLauncher.keeps(route)));
  }

  Future<void> _makePayment() async {
    _closeSheet();
    _isPaying = true;
    await context.push<bool>(TripWrapUpRoutes.payOf(widget.tripId));
    _isPaying = false;
    if (!mounted) return;
    await _trip.pollNow();
    if (mounted && _trip.trip?.breakdown?.continuationRideId != null) _onState(_trip.state);
  }

  void _leaveForCompletion(String tripId) {
    _isLeaving = true;
    _closeSheet();
    context.go(TripWrapUpRoutes.completeOf(tripId));
  }

  Future<void> _resumeMatching() async {
    _isLeaving = true;
    final restore = Get.find<SessionRestore>();
    final stack = await restore.retry();
    if (!mounted) return;
    await restore.open(stack ?? const [SangaRoutes.home]);
  }

  void _goHome() {
    _isLeaving = true;
    context.go(SangaRoutes.home);
  }

  void _openChat() => unawaited(context.push(TripRoutes.chatOf(widget.tripId)));

  void _openAddStops() => unawaited(context.push(TripRoutes.stopsOf(widget.tripId)));

  void _openChangeDestination() => unawaited(context.push(TripRoutes.destinationOf(widget.tripId)));

  void _openExtend() => unawaited(context.push(TripRoutes.extendOf(widget.tripId)));

  void _openCancel() => unawaited(context.push(TripRoutes.cancelOf(widget.tripId)));

  void _openSafety() => unawaited(context.push(SafetyRoutes.centreOf(tripId: widget.tripId)));

  void _openDetails() => unawaited(context.push(TripRoutes.detailsOf(widget.tripId)));

  void _openConfirmPickup() => unawaited(context.push(DeliveryLiveRoutes.confirmPickupOf(widget.tripId)));

  void _openDeliveryIssue() => unawaited(context.push(DeliveryLiveRoutes.issueOf(widget.tripId)));

  void _openProof() => unawaited(context.push(DeliveryLiveRoutes.proofOf(widget.tripId)));

  void _call(Trip trip) => unawaited(callDriver(context, firstName: trip.driver.firstName, onMessage: _openChat));

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _trip.state;
      return PopScope(
        canPop: !_isLive(state),
        child: AnnotatedRegion(
          value: SangaSystemUi.onLight,
          child: Scaffold(
            body: SizedBox.expand(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: TripMap(trip: _trip.trip, camera: _camera, onMapCreated: _scheduleReframe),
                  ),
                  _overlays(state),
                  Positioned.fill(
                    child: Listener(
                      onPointerDown: (_) => _onSheetTouched(),
                      child: SangaMapSheet(
                        key: _sheet,
                        onVisibleHeightChanged: _onSheetHeight,
                        peek: _peek(state),
                        above: _mapControls(state),
                        child: SangaMapPanel(children: [_flightLine(state), _panel(state)]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}
