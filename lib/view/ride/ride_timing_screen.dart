import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/booking.dart';
import 'package:sanga_ride/view/ride/widgets/booking_picker_field.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_schedule_format.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RideTimingScreen extends StatefulWidget {
  const RideTimingScreen({super.key});

  @override
  State<RideTimingScreen> createState() => _RideTimingScreenState();
}

class _RideTimingScreenState extends State<RideTimingScreen> {
  final _ride = Get.find<RideRequestController>();
  DateTime? _schedule;

  static IconData _iconFor(RideTiming timing) => switch (timing) {
    RideTiming.now => Icons.schedule_rounded,
    RideTiming.later => Icons.event_rounded,
    RideTiming.repeat => Icons.repeat_rounded,
  };

  @override
  void initState() {
    super.initState();
    final scheduledAt = _ride.scheduledAt;
    if (_ride.timing == RideTiming.later && scheduledAt != null) _schedule = scheduledAt;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ride.loadCatalog());
  }

  @override
  void dispose() {
    if (!_canConfirm) scheduleMicrotask(() => _ride.setTiming(RideTiming.now));
    super.dispose();
  }

  List<RideTiming> get _timings => [
    for (final timing in RideTiming.values)
      if (timing != RideTiming.repeat || _ride.tripType.allowsRepeat) timing,
  ];

  DateTime? get _earliest {
    final lead = _ride.rules?.scheduleLeadTime;
    return lead == null ? null : BookingClock.now().add(lead);
  }

  bool get _isTooSoon {
    final earliest = _earliest;
    return earliest != null && (_schedule?.isBefore(earliest) ?? false);
  }

  bool get _canConfirm => switch (_ride.timing) {
    RideTiming.now => true,
    RideTiming.later => _earliest != null && _schedule != null && !_isTooSoon,
    RideTiming.repeat => _ride.repeatRule != null,
  };

  void _syncLater() => _ride.setTiming(RideTiming.later, scheduledAt: _isTooSoon ? null : _schedule);

  void _select(RideTiming timing) {
    switch (timing) {
      case RideTiming.now || RideTiming.repeat:
        _ride.setTiming(timing);
      case RideTiming.later:
        _syncLater();
    }
  }

  Future<void> _pickSchedule() async {
    final rules = await _ride.ensureRules();
    if (rules == null || !mounted) return;
    final earliest = BookingClock.now().add(rules.scheduleLeadTime);
    final picked = await showSangaDateTimeSheet(
      isFrosted: true,
      context: context,
      title: 'Pick up date and time',
      minimumDate: earliest,
      maximumDate: earliest.add(rules.bookingWindow),
      initialDateTime: _isTooSoon ? null : _schedule,
    );
    if (picked == null || !mounted) return;
    setState(() => _schedule = picked);
    _syncLater();
  }

  void _confirm() {
    if (_ride.timing == RideTiming.later && _isTooSoon) {
      setState(_syncLater);
      return;
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'When do you want to ride?',
      footer: Obx(() => SangaButton.primary(label: 'Confirm', onPressed: _canConfirm ? _confirm : null)),
      children: [
        Obx(
          () => Column(
            spacing: SangaSpacing.md,
            children: [
              for (final timing in _timings)
                SangaOptionCard(
                  leading: SangaIconBadge(child: Icon(_iconFor(timing))),
                  title: timing.label,
                  subtitle: timing.description,
                  isSelected: _ride.timing == timing,
                  onTap: () => _select(timing),
                ),
              AnimatedSize(
                duration: SangaMotion.morph,
                curve: SangaMotion.springBlock,
                alignment: Alignment.topCenter,
                clipBehavior: Clip.hardEdge,
                child: switch (_ride.timing) {
                  RideTiming.now => const SizedBox(width: double.infinity),
                  RideTiming.later => _awaitRules(_buildSchedule),
                  RideTiming.repeat => _awaitRules(_buildRepeat),
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _awaitRules(Widget Function() builder) {
    return RideOptionAsyncState(
      isLoading: _ride.catalog is CatalogLoading,
      hasFailed: _ride.catalog is CatalogFailed,
      errorTitle: 'We couldn’t load booking times',
      failureMessage: switch (_ride.catalog) {
        CatalogFailed(:final problem) => problem.message,
        _ => null,
      },
      onRetry: _ride.loadCatalog,
      skeletonCount: 1,
      builder: (_) => builder(),
    );
  }

  Widget _buildSchedule() {
    final schedule = _schedule;
    return BookingPickerField(
      label: 'Pick up date and time',
      icon: Icons.event_rounded,
      value: schedule == null ? null : formatRideSchedule(context, schedule),
      onTap: _pickSchedule,
      errorText: _isTooSoon ? 'That time has passed. Pick a new one.' : null,
    );
  }

  Widget _buildRepeat() {
    final rule = _ride.repeatRule;
    return BookingPickerField(
      label: 'Repeat schedule',
      icon: Icons.repeat_rounded,
      value: rule == null ? null : formatRepeatRule(context, rule),
      onTap: () => context.push(BookingRoutes.repeatSetup),
    );
  }
}
