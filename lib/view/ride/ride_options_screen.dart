import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/pricing_notice_controller.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/ride_load_problem.dart';
import 'package:sanga_ride/view/ride/assist_copy.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride/view/ride/widgets/pricing_notice_banner.dart';
import 'package:sanga_ride/view/ride/widgets/ride_not_serviceable.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_image.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RideOptionsScreen extends StatefulWidget {
  const RideOptionsScreen({super.key});

  @override
  State<RideOptionsScreen> createState() => _RideOptionsScreenState();
}

class _RideOptionsScreenState extends State<RideOptionsScreen> {
  static const _skeletonCount = 6;
  static const double _dimmedOpacity = 0.4;
  static const String _familyHintSeenKey = 'assist_family_hint_seen';

  final _ride = Get.find<RideRequestController>();
  final _notices = Get.find<PricingNoticeController>();
  bool? _showsFamilyHint;

  @override
  void initState() {
    super.initState();
    unawaited(_ride.loadOptions().then((_) => _ride.loadOptionFares()));
    unawaited(_notices.load(at: _ride.pickup?.coordinates));
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Choose a ride',
      footer: Obx(
        () => SangaButton.primary(
          label: 'Confirm',
          onPressed: _ride.notServiceableMessage != null || _ride.option == null || !_ride.fitsGroup(_ride.option!)
              ? null
              : () => context.push(BookingRoutes.afterOptions(_ride.tripType, isAssist: _ride.option!.isAssist)),
        ),
      ),
      children: [
        Obx(
          () => RideOptionAsyncState(
            isLoading: _ride.isLoadingOptions,
            hasFailed: _ride.optionsFailed,
            errorTitle: 'We couldn’t load rides',
            failureMessage: _ride.optionsProblem?.message,
            onRetry: _ride.loadOptions,
            skeletonCount: _skeletonCount,
            skeletonHeight: SangaVehicleCard.height,
            builder: _buildOptions,
          ),
        ),
      ],
    );
  }

  Widget _buildOptions(BuildContext context) {
    if (_ride.options.isEmpty) {
      return SangaEmptyMessage(
        icon: Icons.directions_car_outlined,
        title: 'No rides nearby right now',
        message: 'Drivers come and go fast. Give it a minute and try again.',
        actionLabel: 'Try again',
        onAction: _ride.loadOptions,
      );
    }
    if (_ride.notServiceableMessage case final message?) return RideNotServiceable(message: message);
    final booking = _ride.airportBooking;
    final hasTooSmall = booking != null && _ride.availableOptions.any((option) => !_ride.fitsGroup(option));
    return Column(
      spacing: SangaSpacing.md,
      children: [
        for (final notice in _notices.visible)
          PricingNoticeBanner(notice: notice, onDismiss: () => _notices.dismiss(notice.id)),
        if (_showsFamilyHint ??= _shouldHintFamily())
          const SangaNotice(message: AssistCopy.familyHint, tone: SangaTone.neutral, icon: Icons.info_outline_rounded),
        if (hasTooSmall)
          SangaNotice(
            message: 'Some rides are too small for ${booking.details.passengersLabel}.',
            tone: SangaTone.neutral,
            icon: Icons.info_outline_rounded,
          ),
        for (final option in _ride.options) _vehicleCard(option),
      ],
    );
  }

  Widget _vehicleCard(RideOption option) {
    final isSelectable = option.isAvailable && _ride.fitsGroup(option);
    return Opacity(
      opacity: isSelectable ? 1 : _dimmedOpacity,
      child: SangaVehicleCard(
        image: option.category.image,
        name: option.name,
        description: option.isAvailable ? option.description : RideClassCopy.unavailable,
        seats: option.seats,
        price: option.isAvailable ? _ride.priceLabel(option) : '',
        isPriceLoading: option.isAvailable && _ride.isPricing(option),
        isSelected: _ride.option?.id == option.id,
        onTap: isSelectable ? () => _ride.selectOption(option) : null,
      ),
    );
  }

  bool _shouldHintFamily() {
    final isForFamily = Get.find<RideForController>().rideFor.kind == RideForKind.family;
    final box = GetStorage();
    if (!isForFamily || !_ride.availableOptions.any((option) => option.isAssist)) return false;
    if (box.read<bool>(_familyHintSeenKey) ?? false) return false;
    unawaited(box.write(_familyHintSeenKey, true));
    return true;
  }
}
