import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/booking_endpoints.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/widgets/map/car_marker.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class NearbyCars extends ChangeNotifier with WidgetsBindingObserver {
  NearbyCars({required this.pickupAt});

  static const Duration _pollEvery = Duration(seconds: 5);
  static const Duration _keepLastFor = Duration(seconds: 15);
  static const Duration _glide = Duration(seconds: 1);
  static const Duration _frame = Duration(milliseconds: 50);

  final LatLng? Function() pickupAt;
  final _api = Get.find<ApiService>();
  final Epoch _epoch = Epoch();

  Timer? _poller;
  Timer? _animator;
  DateTime? _lastGoodAt;
  Map<String, NearbyCar> _shown = {};
  Set<Marker> _markers = const {};
  bool _running = false;

  Set<Marker> get markers => _markers;

  void start() {
    if (_running) return;
    _running = true;
    WidgetsBinding.instance.addObserver(this);
    unawaited(CarMarker.ensureIcon().then((_) => _poll()));
    _poller = Timer.periodic(_pollEvery, (_) => _poll());
  }

  void stop() {
    _running = false;
    WidgetsBinding.instance.removeObserver(this);
    _poller?.cancel();
    _animator?.cancel();
    _epoch.next();
    _shown = {};
    _setMarkers(const {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_running && !(_poller?.isActive ?? false)) {
        _poller = Timer.periodic(_pollEvery, (_) => _poll());
        unawaited(_poll());
      }
      return;
    }
    _poller?.cancel();
    _animator?.cancel();
    _epoch.next();
    _shown = {};
    _setMarkers(const {});
  }

  Future<void> _poll() async {
    final at = pickupAt();
    if (at == null || !CarMarker.isReady) return;
    final request = _epoch.next();
    try {
      final response = await _api.get(
        BookingEndpoints.nearbyDrivers,
        queryParameters: {'lat': at.latitude, 'lng': at.longitude},
        suppressErrorToast: true,
      );
      if (!_epoch.isCurrent(request) || !_running) return;
      _lastGoodAt = DateTime.now();
      _glideTo(_parse(response.data));
    } catch (_) {
      if (!_epoch.isCurrent(request) || !_running) return;
      final last = _lastGoodAt;
      if (last != null && DateTime.now().difference(last) > _keepLastFor) _glideTo(const []);
    }
  }

  List<NearbyCar> _parse(Object? body) {
    final data = body is Map ? body['data'] : null;
    final list = data is List ? data : (data is Map ? data['markers'] : null);
    if (list is! List) return const [];
    return [for (final item in list.take(20)) ?NearbyCar.tryFromJson(JsonReader.of(item))];
  }

  void _glideTo(List<NearbyCar> next) {
    final from = _shown;
    final to = {for (final car in next) car.id: car};
    if (from.isEmpty && to.isEmpty) return;
    _animator?.cancel();
    final startedAt = DateTime.now();
    _animator = Timer.periodic(_frame, (timer) {
      final t = (DateTime.now().difference(startedAt).inMilliseconds / _glide.inMilliseconds).clamp(0.0, 1.0);
      _setMarkers(_frameAt(from, to, t));
      if (t >= 1) {
        timer.cancel();
        _shown = to;
      }
    });
  }

  Set<Marker> _frameAt(Map<String, NearbyCar> from, Map<String, NearbyCar> to, double t) {
    final markers = <Marker>{};
    for (final id in {...from.keys, ...to.keys}) {
      final before = from[id];
      final after = to[id];
      final car = after ?? before!;
      final position = before != null && after != null
          ? LatLng(
              before.position.latitude + (after.position.latitude - before.position.latitude) * t,
              before.position.longitude + (after.position.longitude - before.position.longitude) * t,
            )
          : car.position;
      final alpha = before == null ? t : (after == null ? 1 - t : 1.0);
      markers.add(CarMarker.build(position: position, heading: car.heading, id: 'nearby_$id', alpha: alpha, zIndex: 1));
    }
    return markers;
  }

  void _setMarkers(Set<Marker> markers) {
    _markers = markers;
    notifyListeners();
  }

  @override
  void dispose() {
    _running = false;
    WidgetsBinding.instance.removeObserver(this);
    _poller?.cancel();
    _animator?.cancel();
    _epoch.next();
    super.dispose();
  }
}
