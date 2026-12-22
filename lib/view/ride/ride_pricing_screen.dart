import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/ride_not_serviceable.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_quote.dart';
import 'package:sanga_ride/view/widgets/feedback/offline_notice.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RidePricingScreen extends StatefulWidget {
  const RidePricingScreen({super.key, this.isEditing = false});

  final bool isEditing;

  @override
  State<RidePricingScreen> createState() => _RidePricingScreenState();
}

class _RidePricingScreenState extends State<RidePricingScreen> {
  static const double _offerFieldWidth = 108;
  static const int _skeletonCount = 3;

  final _ride = Get.find<RideRequestController>();
  // TODO(board #385): accept the server fair fare step instead of whole units when the estimate sends one and the owner brings it back
  late final _offer = TextEditingController(text: _ride.fairFareOffer?.wholeMajor.toString() ?? '');

  static IconData _iconFor(PricingOption option) => switch (option) {
    PricingOption.standard => Icons.balance_rounded,
    PricingOption.fairFare => Icons.handshake_outlined,
    PricingOption.boost => Icons.trending_up_rounded,
    PricingOption.priority => Icons.bolt_rounded,
  };

  static Color _accentFor(PricingOption option) => switch (option) {
    PricingOption.standard => SangaColors.tierStandard,
    PricingOption.fairFare => SangaColors.tierFairFare,
    PricingOption.boost => SangaColors.warning,
    PricingOption.priority => SangaColors.primary,
  };

  @override
  void initState() {
    super.initState();
    _ride.loadQuote();
  }

  @override
  void dispose() {
    _offer.dispose();
    super.dispose();
  }

  void _onOfferChanged(int? amount) {
    _ride.selectPricing(PricingOption.fairFare);
    _ride.setFairFareOffer(amount == null || amount == 0 ? null : Money.major(amount));
  }

  void _continue() {
    if (widget.isEditing) return context.pop();
    context.push(BookingRoutes.afterFare(_ride.tripType));
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Choose a pricing option',
      subtitle: 'These are estimates for your trip.',
      footer: Obx(
        () => SangaButton.primary(
          label: 'Continue',
          onPressed: _ride.price == null || _ride.estimate == null ? null : _continue,
        ),
      ),
      children: [
        const OfflineNotice(padding: EdgeInsets.only(bottom: SangaSpacing.md)),
        Obx(() {
          final unavailable = _ride.notServiceableMessage;
          if (unavailable != null) return RideNotServiceable(message: unavailable);
          return RideOptionAsyncState(
            isLoading: _ride.isEstimating,
            hasFailed: _ride.estimate == null,
            errorTitle: 'We couldn’t work out your prices',
            failureMessage: _ride.estimateProblem?.message,
            onRetry: _ride.loadQuote,
            skeletonCount: _skeletonCount,
            builder: _buildOptions,
          );
        }),
      ],
    );
  }

  Widget _buildOptions(BuildContext context) {
    final estimate = _ride.estimate;
    if (estimate == null) return const SizedBox.shrink();
    return Column(
      spacing: SangaSpacing.md,
      children: [
        for (final card in estimate.options)
          if (card.option.isNegotiated)
            ?_fairFareCard(estimate, card)
          else
            SangaOptionCard(
              leading: SangaIconBadge(accent: _accentFor(card.option), child: Icon(_iconFor(card.option))),
              title: card.title,
              subtitle: card.subtitle,
              value: card.price.format(),
              isSelected: _ride.pricing == card.option,
              onTap: () => _ride.selectPricing(card.option),
            ),
      ],
    );
  }

  Widget? _fairFareCard(FareEstimate estimate, PricingCard card) {
    final range = estimate.fairFare;
    if (range == null) return null;
    final problem = _ride.pricing == PricingOption.fairFare ? _ride.fairFareProblem : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: SangaSpacing.xs,
      children: [
        SangaOptionCard(
          leading: SangaIconBadge(
            accent: _accentFor(PricingOption.fairFare),
            child: Icon(_iconFor(PricingOption.fairFare)),
          ),
          title: card.title,
          subtitle: card.subtitle,
          trailing: SizedBox(
            width: _offerFieldWidth,
            child: SangaMoneyField(controller: _offer, hintText: 'Amount', onChanged: _onOfferChanged),
          ),
          isSelected: _ride.pricing == PricingOption.fairFare,
          onTap: () => _ride.selectPricing(PricingOption.fairFare),
        ),
        if (problem != null)
          Text(problem.messageFor(range), style: SangaTextStyles.chipText.copyWith(color: SangaColors.dangerInk)),
      ],
    );
  }
}
