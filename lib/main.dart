import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/core/constants.dart';
import 'package:sanga_ride/core/router/router.dart';
import 'package:sanga_ride/initialize.dart';
import 'package:sanga_ride/view/boot/app_overlays.dart';
import 'package:sanga_ride/view/boot/session_end_notice.dart';
import 'package:sanga_ride/view/boot/startup_error_app.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show SessionEndReason, SessionHub, navigatorKey;
import 'package:sanga_ride_crash/sanga_ride_crash.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';
import 'package:sanga_app_check/sanga_app_check.dart';

void main() {
  unawaited(SangaCrash.guard(_start));
}

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SangaCrash.install();
  await activateAppCheck();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await _launch();
}

bool _isLaunching = false;

Future<void> _launch() async {
  if (_isLaunching) return;
  _isLaunching = true;
  try {
    await initializeSanga();
    runApp(const SangaRide());
  } catch (error, stack) {
    SangaCrash.recordStartupFailure(error, stack);
    Get.reset();
    runApp(StartupErrorApp(onRetry: () => unawaited(_launch())));
  } finally {
    _isLaunching = false;
  }
}

class SangaRide extends StatefulWidget {
  const SangaRide({super.key});

  @override
  State<SangaRide> createState() => _SangaRideState();
}

class _SangaRideState extends State<SangaRide> {
  StreamSubscription<SessionEndReason>? _sessionEnded;

  @override
  void initState() {
    super.initState();
    SangaToast.install(navigatorKey);
    _sessionEnded = SessionHub.instance.ended.listen((reason) => unawaited(SessionEndPresenter.present(reason)));
  }

  @override
  void dispose() {
    _sessionEnded?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: SangaConstants.appName,
      routerConfig: SangaRouter.router,
      theme: SangaTheme.light,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => SangaFrame(
        config: SangaConstants.frame,
        child: SangaFrostedBars(
          child: SangaKeyboardDoneBar(child: AppOverlays(child: child!)),
        ),
      ),
    );
  }
}
