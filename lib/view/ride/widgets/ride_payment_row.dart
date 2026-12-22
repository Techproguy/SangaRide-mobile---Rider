import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/wallet_controller.dart';
import 'package:sanga_ride/core/router/wallet_routes.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/ride_payment.dart';
import 'package:sanga_ride/model/wallet/amount_check.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RidePaymentRow extends StatefulWidget {
  const RidePaymentRow({super.key, required this.fare, this.isEnabled = true});

  final Money? Function() fare;
  final bool isEnabled;

  @override
  State<RidePaymentRow> createState() => _RidePaymentRowState();
}

class _RidePaymentRowState extends State<RidePaymentRow> {
  final _ride = Get.find<RideRequestController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && PaymentPolicy.current.walletEnabled) Get.find<WalletController>().open();
    });
  }

  Future<void> _change() async {
    final wallet = Get.find<WalletController>();
    if (_ride.paymentFor(widget.fare()).isBalanceUnknown) await wallet.reloadQuietly();
    if (!mounted) return;
    final payment = _ride.paymentFor(widget.fare());
    final picked = await showSangaOptionSheet<PaymentMethod>(
      isFrosted: true,
      context: context,
      title: 'Pay with',
      showsChevron: false,
      options: [
        for (final method in payment.choices)
          SangaSheetOption(
            value: method,
            icon: _iconOf(method),
            title: method.label,
            subtitle: _optionDetail(method, payment),
            isSelected: method == payment.method,
          ),
      ],
    );
    if (picked == null || !mounted) return;
    if (picked == PaymentMethod.wallet && payment.shortfall != null) {
      await topUpForFare(context, widget.fare());
      return;
    }
    _ride.choosePayment(picked);
  }

  String _optionDetail(PaymentMethod method, RidePayment payment) {
    if (method != PaymentMethod.wallet) return method.subtitle;
    if (payment.shortfall case final short?) return '${short.format()} short. Top up to use it';
    final balance = payment.balance;
    return balance == null ? method.subtitle : 'Balance ${balance.format()}';
  }

  IconData _iconOf(PaymentMethod method) => switch (method) {
    PaymentMethod.wallet => Icons.account_balance_wallet_outlined,
    PaymentMethod.cash => Icons.payments_outlined,
    PaymentMethod.card => Icons.credit_card_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final payment = _ride.paymentFor(widget.fare());
      final canChange = widget.isEnabled && payment.canChange;
      return SangaListGroup(
        children: [
          SangaListRow(
            leading: SangaIconBadge(size: SangaListRow.badgeSize, child: Icon(_iconOf(payment.method))),
            title: payment.label,
            subtitle: payment.detail,
            trailing: canChange ? SangaListRow.chevron : null,
            onTap: canChange ? _change : null,
          ),
        ],
      );
    });
  }
}

Future<void> topUpForFare(BuildContext context, Money? fare) async {
  final wallet = Get.find<WalletController>();
  final ride = Get.find<RideRequestController>();
  final shortBy = ride.paymentFor(fare).shortfall ?? fare;
  final suggestion = shortBy == null ? null : wallet.overview?.limits.suggestionFor(shortBy);
  final isDone = await context.push<bool>(WalletRoutes.topUpOf(amount: suggestion?.wholeMajor));
  await wallet.reloadQuietly();
  if (isDone == true) ride.choosePayment(PaymentMethod.wallet);
}
