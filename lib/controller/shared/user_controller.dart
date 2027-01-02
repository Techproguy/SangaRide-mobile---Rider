import 'dart:async';
import 'dart:developer';

import 'package:sanga_ride/core/services/region_memory.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/core/services/auth_config.dart';
import 'package:get_storage/get_storage.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/core/storage_keys.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show Epoch, JsonReader, ResponseData;
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_crash/sanga_ride_crash.dart';

class UserController extends GetxController {
  final _api = Get.find<ApiService>();
  final _storage = GetStorage();

  final Rx<UserModel?> _user = Rx<UserModel?>(null);

  final Epoch _session = Epoch();

  UserModel? get user => _user.value;

  @override
  void onInit() {
    super.onInit();
    final cached = _storage.read<Map<String, dynamic>>(SangaStorageKeys.user);
    if (cached == null) return;
    final user = UserModel.fromJson(cached);
    _user.value = user;
    RegionMemory.applyAccount(country: user.country, phone: user.phone);
    SessionStorage.drafts.userScope = user.id;
    SangaCrash.identify(user.id);
  }

  bool Function() holdSession() {
    final epoch = _session.current;
    final userId = _user.value?.id;
    return () => _session.isCurrent(epoch) && _user.value?.id == userId;
  }

  Future<void> fetchMe() async {
    final isSameSession = holdSession();
    try {
      final tripCount = fetchTripCount();
      final response = await _api.get(AppEndpoints.profile, suppressErrorToast: true);
      final rides = await tripCount;
      if (!isSameSession()) return;
      await apply({'restriction': null, ...response.dataMap, 'ridesCount': ?rides});
    } catch (e) {
      log('fetchMe failed: $e');
    }
  }

  Future<int?> fetchTripCount() async {
    try {
      final response = await _api.get(
        AppEndpoints.rideRequests,
        queryParameters: {'status': 'completed', 'limit': 1},
        suppressErrorToast: true,
      );
      return JsonReader.of(response.data).objectOrNull('meta')?.intOrNull('total');
    } catch (e) {
      log('trip count failed: $e');
      return null;
    }
  }

  Future<void> apply(Map<String, dynamic> json) async {
    final current = _user.value;
    final id = json['id'] as String? ?? current?.id;
    if (id == null) return;
    await _store(UserModel.fromJson(current != null && current.id == id ? current.mergedWith(json) : json));
  }

  Future<void> _store(UserModel user) async {
    final isSigningIn = _user.value == null;
    RegionMemory.applyAccount(country: user.country, phone: user.phone);
    if (isSigningIn) unawaited(AuthConfig.loadServerConfig(_api));
    _user.value = user;
    SessionStorage.drafts.userScope = user.id;
    SangaCrash.identify(user.id);
    await _storage.write(SangaStorageKeys.user, user.toJson());
  }

  Future<void> clear() async {
    _session.next();
    _user.value = null;
    SangaCrash.clearUser();
    await _storage.remove(SangaStorageKeys.user);
  }
}
