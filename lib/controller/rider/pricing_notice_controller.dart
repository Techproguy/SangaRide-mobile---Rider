import 'dart:async';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/storage_keys.dart';
import 'package:sanga_ride/model/ride/pricing_notice.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class PricingNoticeController extends GetxController {
  final _api = Get.find<ApiService>();
  final _box = GetStorage();
  final Epoch _epoch = Epoch();

  final RxList<PricingNotice> _notices = <PricingNotice>[].obs;
  late final RxSet<String> _dismissed = <String>{..._storedDismissals()}.obs;

  List<PricingNotice> get visible => [
    for (final notice in _notices)
      if (!_dismissed.contains(notice.id)) notice,
  ];

  Iterable<String> _storedDismissals() {
    try {
      return (_box.read<List<dynamic>>(SangaStorageKeys.dismissedPricingNotices) ?? const []).whereType<String>();
    } catch (_) {
      return const [];
    }
  }

  Future<void> load({LatLng? at}) async {
    final request = _epoch.next();
    try {
      final zone = at == null ? null : await _zoneAt(at);
      final response = await _api.get(
        AppEndpoints.pricingNotices,
        queryParameters: {'zone': ?zone},
        suppressErrorToast: true,
      );
      if (!_epoch.isCurrent(request)) return;
      final body = response.data;
      final items = body is Map && body['data'] is List ? body['data'] as List : const [];
      _notices.assignAll([for (final item in items) ?PricingNotice.tryFromJson(JsonReader.of(item))]);
    } catch (e) {
      log('pricing notices failed: $e');
    }
  }

  Future<String?> _zoneAt(LatLng at) async {
    final response = await _api.get(
      AppEndpoints.publicRideClasses,
      queryParameters: {'lat': at.latitude, 'lng': at.longitude},
      suppressErrorToast: true,
    );
    return JsonReader.of(response.dataMapOrEmpty).objectOrNull('area')?.strOrNull('pricingZone');
  }

  void dismiss(String id) {
    _dismissed.add(id);
    unawaited(_box.write(SangaStorageKeys.dismissedPricingNotices, _dismissed.toList()));
  }
}
