import 'dart:async';
import 'dart:developer';

import 'package:get_storage/get_storage.dart';

import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/services/region_memory.dart';
import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/core/services/rider_config.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaRegion;

class AuthConfig {
  const AuthConfig({this.otpLength});

  factory AuthConfig.fromData(Object? data) {
    final length = JsonReader.of(data).objectOrNull('otp')?.intOrNull('length');
    return AuthConfig(otpLength: length != null && length > 0 ? length : null);
  }

  static const String _storageKey = 'auth_config';

  static AuthConfig current = const AuthConfig();

  final int? otpLength;

  static void restore() => current = AuthConfig.fromData(GetStorage().read<Object?>(_storageKey));

  static int requireOtpLength() => current.otpLength ?? (throw StateError('OTP length not loaded'));

  static Future<void> ensureOtpLength(ApiService api) async {
    try {
      if (current.otpLength == null) await _fetch(api);
    } on ApiException catch (error) {
      if (error.isConnectivity) rethrow;
      log('auth config failed: $error');
    }
    requireOtpLength();
  }

  static Future<void> load(ApiService api) async {
    try {
      await _fetch(api);
    } catch (e) {
      log('auth config failed: $e');
    }
  }

  static Future<void> _fetch(ApiService api) async {
    final response = await api.get(AppEndpoints.authConfig, suppressErrorToast: true);
    final received = AuthConfig.fromData(response.dataMap);
    if (received.otpLength != null) {
      current = received;
      unawaited(GetStorage().write(_storageKey, response.dataMap));
    }
    LegalLinks.apply(JsonReader.of(response.dataMap).objectOrNull('legal'));
    SangaRegion.offerOnly(JsonReader.of(response.dataMap).listOf('countries', (country) => country.str('code')));
  }

  static Future<void> loadServerConfig(ApiService api) async {
    try {
      final isSignedIn = SessionStorage.tokens.hasSession;
      final response = await api.get(
        AppEndpoints.config,
        queryParameters: isSignedIn ? null : {'country': SangaRegion.current.isoCode},
        suppressErrorToast: true,
      );
      LegalLinks.apply(JsonReader.of(response.dataMap).objectOrNull('legal'));
      ServerConfig.apply(response.dataMap);
      RegionMemory.applyServerConfig(isSignedIn: isSignedIn);
      RiderConfig.apply(response.dataMap);
    } catch (e) {
      log('server config failed: $e');
    }
  }
}
