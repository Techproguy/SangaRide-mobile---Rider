import 'dart:async';

import 'package:sanga_ride/core/services/app_signature.dart';
import 'package:sanga_ride/core/services/region_memory.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'package:sanga_ride/controller/rider/account/account_bindings.dart';
import 'package:sanga_ride/controller/rider/airport_controller.dart';
import 'package:sanga_ride/controller/rider/delivery/send_delivery_controller.dart';
import 'package:sanga_ride/controller/rider/fare_review_controller.dart';
import 'package:sanga_ride/controller/rider/flight_tracking_controller.dart';
import 'package:sanga_ride/controller/rider/groups/group_bindings.dart';
import 'package:sanga_ride/controller/rider/pricing_notice_controller.dart';
import 'package:sanga_ride/controller/rider/ride_match_controller.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/controller/rider/saved_places_controller.dart';
import 'package:sanga_ride/controller/rider/scheduled_rides_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/controller/rider/rider_sign_up_controller.dart';
import 'package:sanga_ride/controller/rider/safety/safety_bindings.dart';
import 'package:sanga_ride/controller/rider/trip/trip_bindings.dart';
import 'package:sanga_ride/controller/rider/trip/trip_wrapup_bindings.dart';
import 'package:sanga_ride/controller/rider/wallet_bindings.dart';
import 'package:sanga_ride/controller/shared/auth_controller.dart';
import 'package:sanga_ride/controller/shared/map_controller.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/assets.dart';
import 'package:sanga_ride/core/constants.dart';
import 'package:sanga_ride/core/services/auth_config.dart';
import 'package:sanga_ride/core/services/rider_config.dart';
import 'package:sanga_ride/core/services/card_tokenizer.dart';
import 'package:sanga_ride/core/services/connectivity_service.dart';
import 'package:sanga_ride/core/services/permission_center.dart';
import 'package:sanga_ride/core/services/push_binding.dart';
import 'package:sanga_ride/core/services/realtime.dart';
import 'package:sanga_ride/core/services/session_lifecycle.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/view/widgets/map/sanga_marker_icons.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride/view/boot/app_splash.dart';
import 'package:sanga_ride_maps/sanga_ride_maps.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

const Duration _preloadCap = Duration(seconds: 3);

Future<void> _withinCap(Future<void> task) => Future.any([task, Future<void>.delayed(_preloadCap)]);

Future<void> initializeSanga() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GetStorage.init();
  RegionMemory.restore();
  LegalLinks.restore();
  ServerConfig.restore();
  RegionMemory.applyServerConfig(isSignedIn: false);
  RiderConfig.restore();
  AuthConfig.restore();
  SangaCountdown.serverClock = ServerClock.instance.now;
  SangaRouteService.configure(
    SangaRouteConfig(
      apiKey: SangaConstants.googleMapsApiKey,
      useDirections: true,
      iosBundleId: SangaConstants.appId,
      androidPackage: SangaConstants.appId,
      androidCertSha1: await AppSignature.androidCertSha1(),
    ),
  );
  SocialSignIn.configure(googleServerClientId: SangaConstants.googleServerClientId);
  await SessionStorage.tokens.hydrate();
  unawaited(SangaMarkerIcons.preload());
  await _withinCap(SangaFrame.preload(SangaConstants.frame));
  await _withinCap(
    Future.wait([
      SangaPhotoBackdrop.precache([for (final image in AppAssets.firstScreenPhotos) AssetImage(image)]),
      SangaSplashSequence.precache(AppSplash.scene),
    ]),
  );

  final api = Get.put(ApiService(), permanent: true);
  unawaited(AuthConfig.load(api));
  unawaited(AuthConfig.loadServerConfig(api));
  SangaRegion.changes.addListener(() => unawaited(AuthConfig.loadServerConfig(api)));
  final monitor = _startRuntime(api);
  Get.put(ConnectivityService(monitor), permanent: true);
  Get.put(SessionRestore(api), permanent: true);
  Get.put(PermissionCenter(), permanent: true);
  Get.put<CardTokenizer>(_createCardTokenizer(), permanent: true);

  Get.put(AuthController(), permanent: true);
  Get.lazyPut(() => RiderSignUpController(), fenix: true);
  Get.lazyPut(() => RideRequestController(), fenix: true);
  Get.lazyPut(() => RideMatchController(), fenix: true);
  Get.lazyPut(() => PricingNoticeController(), fenix: true);
  Get.lazyPut(() => FareReviewController(), fenix: true);
  Get.lazyPut(() => RideForController(), fenix: true);
  Get.lazyPut(() => ScheduledRidesController(), fenix: true);
  Get.lazyPut(() => SavedPlacesController(), fenix: true);
  Get.lazyPut(() => RideHistoryController(), fenix: true);
  Get.lazyPut(() => AirportController(), fenix: true);
  Get.lazyPut(() => SendDeliveryController(), fenix: true);
  Get.lazyPut(() => FlightTrackingController(), fenix: true);
  Get.lazyPut(() => RiderHomeController(), fenix: true);
  Get.put(UserController(), permanent: true);

  Get.lazyPut(() => MapController(), fenix: true);
  registerTripControllers();
  registerTripWrapUpControllers();
  registerWalletControllers();
  registerGroupControllers();
  registerSafetyControllers();
  registerAccountControllers();

  SessionLifecycle.register();
  Realtime.start();
  await PushBinding.start();
}

ConnectionMonitor _startRuntime(ApiService api) {
  AppLifecycle.instance.start();
  final monitor = ConnectionMonitor(probe: api.client.probeHealth);
  api.client.outcomes.listen(monitor.report);
  ConnectionMonitor.current = monitor;
  monitor.start();
  return monitor;
}

// TODO(board #324): bind a live card tokenizer or hosted checkout, trip card payment fails without one, when the server serves card payment and the owner brings it back
CardTokenizer _createCardTokenizer() => UnboundCardTokenizer();
