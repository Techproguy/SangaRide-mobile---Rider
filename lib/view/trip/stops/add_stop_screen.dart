import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/controller/rider/trip/add_stop_controller.dart';
import 'package:sanga_ride/controller/rider/trip/add_stop_copy.dart';
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/place_search_sheet.dart';
import 'package:sanga_ride/view/trip/destination/change_destination_view.dart';
import 'package:sanga_ride/view/trip/stops/stop_drafting_view.dart';
import 'package:sanga_ride/view/trip/stops/stop_location_confirm.dart';
import 'package:sanga_ride/view/trip/stops/stop_quote_view.dart';
import 'package:sanga_ride/view/trip/stops/widgets/stop_sheets.dart';
import 'package:sanga_ride/view/trip/widgets/trip_page_gate.dart';
import 'package:sanga_ride/view/safety/widgets/sos_sheet.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class AddStopScreen extends StatefulWidget {
  const AddStopScreen({super.key, required this.tripId, this.mode = RouteChangeMode.stops});

  final String tripId;
  final RouteChangeMode mode;

  @override
  State<AddStopScreen> createState() => _AddStopScreenState();
}

class _AddStopScreenState extends State<AddStopScreen> {
  final _route = Get.find<RouteChangeController>();
  final _trip = Get.find<TripController>();
  late final Worker _worker;
  RouteChangeState _previous = const RouteDrafting(StopsEdit([]));

  bool get _isDestination => widget.mode == RouteChangeMode.destination;

  String get _title => _isDestination ? 'Change destination' : 'Stops';

  @override
  void initState() {
    super.initState();
    _worker = ever(_route.stateRx, _onState);
    WidgetsBinding.instance.addPostFrameCallback((_) => _route.open(widget.tripId, widget.mode));
  }

  @override
  void dispose() {
    _worker.dispose();
    scheduleMicrotask(_route.reset);
    super.dispose();
  }

  void _onState(RouteChangeState next) {
    final previous = _previous;
    _previous = next;
    if (!mounted) return;
    switch (next) {
      case RouteQuoting() when previous is! RouteQuoting:
        unawaited(showStopUpdatingSheet(context));
      case RouteFailed():
        _closeSheet();
        unawaited(_showFailure(next));
      case RouteApplied():
        _closeSheet();
        context.pop();
      default:
        if (previous is RouteQuoting) _closeSheet();
    }
  }

  void _closeSheet() => Navigator.of(context).popUntil(SosLauncher.keeps);

  Future<void> _showFailure(RouteFailed failed) async {
    final isPrimary = await showRouteChangeFailureSheet(context, failed.reason, message: failed.message);
    if (!mounted) return;
    if (_route.resolveFailure(isPrimary: isPrimary)) context.pop();
  }

  Future<void> _choose() async {
    final trip = _trip.trip;
    if (trip == null) return;
    final place = await PlaceSearchSheet.show(
      context,
      kind: _isDestination ? SangaStopKind.dropoff : SangaStopKind.stop,
      hintText: _isDestination ? 'Where to instead?' : 'Where should we stop?',
      origin: trip.driverPosition?.position ?? trip.pickup.position,
      mapPurpose: _isDestination ? MapPickPurpose.dropoff : MapPickPurpose.stop,
      onPick: (place) => _route.validate(place, trip),
    );
    if (place == null || !mounted) return;
    _route.choose(place);
  }

  void _changePlace() {
    _route.cancelPlace();
    unawaited(_choose());
  }

  void _confirmPlace(Place place) {
    _route.confirmPlace();
    Get.find<RiderHomeController>().rememberPlace(place);
  }

  void _handleBack(RouteChangeState state) {
    switch (state) {
      case RoutePlacing():
        _route.cancelPlace();
      case RouteReviewing():
        _route.backToDrafting();
      default:
        context.pop();
    }
  }

  Widget _drafting(Trip trip) {
    if (_isDestination) return ChangeDestinationView(trip: trip, onChoose: () => unawaited(_choose()));
    final limit = _route.slotsLeft(trip) == null ? null : AddStopCopy.stopLimit(_rideLimit(trip));
    return StopDraftingView(
      trip: trip,
      stops: _route.draftStops,
      canAdd: _route.canAdd(trip),
      canRemove: (stop) => _route.canRemove(trip, stop),
      hasChanges: _route.hasChanges(trip),
      limitMessage: trip.canAddStop ? limit : null,
      onChoose: () => unawaited(_choose()),
      onRemove: _route.removeAt,
      onMoveUp: (index) => _route.move(index, index - 1),
      onDone: () => unawaited(_route.requestQuote()),
    );
  }

  int _rideLimit(Trip trip) => (_route.slotsLeft(trip) ?? 0) + _route.draftStops.length + _visited(trip);

  int _visited(Trip trip) => trip.stops.where((stop) => stop.isReached).length;

  Widget _quote(RouteReviewing state) {
    return StopQuoteView(
      quote: state.quote,
      notice: state.notice,
      isApplying: state.isApplying,
      onConfirm: () => unawaited(_route.confirm()),
      onKeep: context.pop,
      onBack: () => _handleBack(state),
      onExpired: _route.quoteRanOut,
    );
  }

  Widget _body(Trip trip, RouteChangeState state) {
    return switch (state) {
      RoutePlacing(:final place) => StopLocationConfirm(
        place: place,
        stopNumber: _visited(trip) + _route.draftStops.length + 1,
        onConfirm: () => _confirmPlace(place),
        onChange: _changePlace,
        onBack: () => _handleBack(state),
      ),
      RouteReviewing() => _quote(state),
      RouteFailed(:final quote?) => _quote(RouteReviewing(state.draft, quote)),
      _ => _drafting(trip),
    };
  }

  @override
  Widget build(BuildContext context) {
    return TripPageGate(
      tripId: widget.tripId,
      title: _title,
      child: Obx(() {
        final trip = _trip.trip;
        final state = _route.state;
        if (trip == null) {
          return SangaPageLayout(
            title: _title,
            children: const [
              SangaSkeleton.heights([160, 56]),
            ],
          );
        }
        return SangaBackScope(
          canPop: state is RouteDrafting,
          onBack: () => _handleBack(state),
          child: _body(trip, state),
        );
      }),
    );
  }
}
