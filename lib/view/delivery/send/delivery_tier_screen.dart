import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/delivery/send_delivery_controller.dart';
import 'package:sanga_ride/core/router/delivery_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/delivery/send/widgets/delivery_icons.dart';
import 'package:sanga_ride/view/delivery/send/widgets/tier_card.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride/view/widgets/feedback/offline_notice.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class DeliveryTierScreen extends StatefulWidget {
  const DeliveryTierScreen({super.key, required this.isEditing});

  final bool isEditing;

  @override
  State<DeliveryTierScreen> createState() => _DeliveryTierScreenState();
}

class _DeliveryTierScreenState extends State<DeliveryTierScreen> {
  final _delivery = Get.find<SendDeliveryController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool force = false}) async {
    await _delivery.loadCatalog();
    await _delivery.ensureQuote(force: force);
  }

  Future<void> _requote(VoidCallback change) async {
    change();
    await _delivery.ensureQuote();
  }

  Widget _vehicles() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: SangaSpacing.sm,
      children: [
        const SangaSectionHeader('Bike or car'),
        for (final vehicle in DeliveryVehicle.values)
          SangaOptionCard(
            leading: SangaIconBadge(child: Icon(vehicle.icon)),
            title: vehicle.label,
            subtitle: vehicle.hint,
            isSelected: _delivery.vehicle == vehicle,
            onTap: () => _requote(() => _delivery.selectVehicle(vehicle)),
          ),
      ],
    );
  }

  Widget _fragileCare(DeliveryCatalog catalog) {
    // TODO(board #385): drop the built-in fragile care label when GET /deliveries/config sends addOns[]
    final title = catalog.fragileCare?.title ?? 'Fragile care';
    return SangaListGroup(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md),
          child: SangaToggleRow(
            leading: const SangaIconBadge(child: Icon(Icons.shield_outlined)),
            title: title,
            subtitle: 'Extra care for delicate items',
            value: _delivery.fragileCareOn,
            onChanged: (value) => _requote(() => _delivery.setFragileCare(value)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Delivery tier',
      subtitle: 'Pick how fast you need it there',
      footer: Obx(
        () => SangaButton.primary(
          label: widget.isEditing ? 'Save' : 'Continue',
          onPressed: _delivery.selectedTier == null
              ? null
              : () => DeliveryRoutes.advance(context, next: DeliveryRoutes.recipient, isEditing: widget.isEditing),
        ),
      ),
      children: [
        const OfflineNotice(padding: EdgeInsets.only(bottom: SangaSpacing.md)),
        Obx(() {
          final state = _delivery.quoteState;
          final hasFailed = state is QuoteFailed || _delivery.catalogState is DeliveryCatalogFailed;
          return RideOptionAsyncState(
            isLoading: !hasFailed && (state is QuoteIdle || state is QuoteLoading),
            hasFailed: hasFailed,
            errorTitle: 'We couldn’t get your prices',
            onRetry: () => _load(force: true),
            skeletonCount: 4,
            skeletonHeight: 92,
            builder: _tiers,
          );
        }),
      ],
    );
  }

  Widget _tiers(BuildContext context) {
    final quote = _delivery.quote;
    final catalog = _delivery.catalog;
    if (quote == null || catalog == null) return const SizedBox.shrink();
    final recommended = catalog.tierOf(quote.recommendedTier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        if (_delivery.canUseBike) _vehicles(),
        if (recommended != null)
          SangaNotice(
            tone: SangaTone.neutral,
            icon: Icons.info_outline_rounded,
            message: '${recommended.label} is the best fit for what you’re sending.',
          ),
        for (final tier in quote.tiers)
          if (catalog.tierOf(tier.id) case final info?)
            TierCard(
              icon: deliveryTierIcon(tier.id),
              label: info.label,
              blurb: info.blurb,
              eta: deliveryEtaLabel(tier.etaMinutes),
              fare: tier.fare,
              isSelected: _delivery.draft.tierId == tier.id,
              isRecommended: tier.isRecommended || quote.recommendedTier == tier.id,
              onTap: () => _delivery.selectTier(tier.id),
              accent: deliveryTierAccent(tier.id),
            ),
        _fragileCare(catalog),
      ],
    );
  }
}
