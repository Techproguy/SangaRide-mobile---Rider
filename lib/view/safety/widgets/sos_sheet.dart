import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/safety/sos_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:sanga_ride/core/router/safety_routes.dart';
import 'package:sanga_ride/core/services/last_trip_store.dart';
import 'package:sanga_ride/core/services/session_storage.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/safety/widgets/dial_number.dart';
import 'package:sanga_ride/view/safety/widgets/sos_sheet_view.dart';
import 'package:sanga_ride/view/safety/widgets/text_numbers.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show navigatorKey;
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

abstract final class SosLauncher {
  static bool _isOpen = false;
  static Route<dynamic>? _sheet;

  static bool keeps(Route<dynamic> route) => route is! PopupRoute || route == _sheet;

  static Future<void> start(BuildContext context, {String? tripId}) async {
    final sos = Get.find<SosController>();
    if (!sos.isIdle) return present(context);
    sos.start(tripId: tripId);
    await present(context);
  }

  static Future<void> present(BuildContext context) async {
    if (_isOpen || !context.mounted) return;
    final sos = Get.find<SosController>();
    if (sos.isIdle) return;
    _isOpen = true;
    await showSangaSheet<void>(
      isFrosted: true,
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheet) => PopScope(
        canPop: false,
        child: _SosSheet(
          onEnd: () => unawaited(_confirmEnd(context)),
          onOpenContacts: () => unawaited(context.push(SafetyRoutes.contacts)),
        ),
      ),
    );
    _isOpen = false;
    _sheet = null;
    if (sos.isIdle || !SessionStorage.tokens.hasSession) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _presentOnRoot());
  }

  static void _presentOnRoot() {
    final root = navigatorKey.currentState?.overlay?.context;
    if (root != null) unawaited(present(root));
  }

  static Future<void> _confirmEnd(BuildContext context) async {
    final isConfirmed = await showSangaPromptSheet(
      isFrosted: true,
      context: context,
      icon: Icons.health_and_safety_rounded,
      title: 'End SOS?',
      message: 'Only stop if you’re safe. We’ll stop alerting and sharing your location.',
      actionLabel: 'End SOS',
      dismissLabel: 'Keep SOS on',
    );
    if (isConfirmed) await Get.find<SosController>().end();
  }
}

class _SosSheet extends StatefulWidget {
  const _SosSheet({required this.onEnd, required this.onOpenContacts});

  final VoidCallback onEnd;
  final VoidCallback onOpenContacts;

  @override
  State<_SosSheet> createState() => _SosSheetState();
}

class _SosSheetState extends State<_SosSheet> {
  final _sos = Get.find<SosController>();
  late final Worker _worker;
  late SosState _shown;

  @override
  void initState() {
    super.initState();
    _shown = _sos.state;
    _worker = ever(_sos.stateRx, _onState);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    SosLauncher._sheet = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _worker.dispose();
    super.dispose();
  }

  void _onState(SosState state) {
    if (state is! SosIdle || !mounted) return;
    final navigator = Navigator.of(context);
    final own = ModalRoute.of(context);
    if (own == null) return;
    navigator.popUntil((route) => route == own || route is! PopupRoute);
    own.isCurrent ? navigator.pop() : navigator.removeRoute(own);
  }

  Future<void> _text(SosTextMessage message) async {
    final here = await _sos.lastKnownPosition();
    final plate = Get.find<TripController>().trip?.vehicle.plateLabel ?? LastTripStore.read()?.plate ?? '';
    await textNumbers(message, message.bodyFor(latitude: here?.latitude, longitude: here?.longitude, plate: plate));
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _sos.state;
      if (state is! SosIdle) _shown = state;
      final numbers = _sos.emergencyNumbers;
      final message = state is SosFailed ? _sos.textMessage : null;
      return SosSheetView(
        textLabel: message?.label,
        onText: message == null ? null : () => unawaited(_text(message)),
        state: _shown,
        contactCount: _sos.contactCount,
        emergencyNumbers: numbers,
        onCancel: _sos.cancel,
        onRetry: () => unawaited(_sos.retry()),
        onCloseFailure: _sos.dismissFailure,
        onEnd: widget.onEnd,
        onCallEmergency: (entry) => unawaited(dialNumber(entry.number)),
        onOpenContacts: widget.onOpenContacts,
      );
    });
  }
}
