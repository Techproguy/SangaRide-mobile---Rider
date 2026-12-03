import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/trip/trip_receipt_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_tip_controller.dart';
import 'package:sanga_ride/controller/rider/wallet_controller.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/payment_method_list.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/wrapup_async_body.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class TipScreen extends StatefulWidget {
  const TipScreen({super.key, required this.tripId});

  final String tripId;

  @override
  State<TipScreen> createState() => _TipScreenState();
}

class _TipScreenState extends State<TipScreen> {
  static const double _customFieldWidth = 108;

  final _tips = Get.find<TripTipController>();
  final _receipt = Get.find<TripReceiptController>();
  final _wallet = Get.find<WalletController>();
  final _custom = TextEditingController();
  var _isCustom = false;

  @override
  void initState() {
    super.initState();
    _tips.open(widget.tripId);
    unawaited(_receipt.open(widget.tripId));
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(SangaRoutes.home);
    }
  }

  void _pick(Money? amount) {
    setState(() => _isCustom = false);
    _custom.clear();
    _tips.selectAmount(amount);
  }

  void _pickCustom() {
    setState(() => _isCustom = true);
    _tips.selectAmount(_customAmount(_custom.text));
  }

  Money? _customAmount(String text) {
    final value = SangaMoneyField.valueOf(text);
    final currency = _tips.config?.currency;
    return value == null || value == 0 ? null : Money.major(value, currency);
  }

  Future<void> _send(String firstName) async {
    final isDone = await _tips.send();
    if (!mounted) return;
    if (isDone || _tips.state is TipSent) {
      SangaToast.show('Thanks. Your tip is on its way to $firstName.', tone: SangaToastTone.success);
      _leave();
    }
  }

  String? _overLimit(Money? amount) {
    final limit = _tips.config?.maxAmount;
    return amount != null && limit != null && amount > limit ? 'Tips can be up to ${limit.format()}' : null;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final receipt = _receipt.receipt;
      final config = _tips.config;
      final amount = _tips.amount;
      final state = _tips.state;
      final firstName = receipt?.driver.firstName ?? 'your driver';
      final overLimit = _overLimit(amount);
      final isReady = receipt != null && config != null;
      return SangaPageLayout(
        title: 'Add a tip',
        subtitle: '100% goes to $firstName',
        footer: Column(
          spacing: SangaSpacing.xs,
          children: [
            SangaButton.primary(
              label: amount == null ? 'No tip' : 'Send ${amount.format()} tip',
              isLoading: state is TipSending,
              onPressed: switch (amount) {
                null => _leave,
                _ when overLimit != null => null,
                _ => () => unawaited(_send(firstName)),
              },
            ),
            if (amount != null)
              SangaTextAction(label: 'No tip', onPressed: state is TipSending ? null : _leave, isMuted: true),
          ],
        ),
        children: [
          WrapUpAsyncBody(
            isLoading: !isReady && _receipt.state is ReceiptLoading,
            failure: isReady
                ? null
                : WrapUpFailure(
                    title: 'We couldn’t load tips',
                    message: 'You can skip this for now.',
                    onRetry: () {
                      unawaited(_tips.loadConfig(force: true));
                      unawaited(_receipt.reload());
                    },
                  ),
            skeletonHeights: const [64, 64, 64],
            builder: (context) => !isReady ? const SizedBox.shrink() : _body(receipt, config, amount, state, overLimit),
          ),
        ],
      );
    });
  }

  Widget _body(TripReceipt receipt, TipConfig config, Money? amount, TipState state, String? overLimit) {
    final choices = config.choicesFor(receipt.total);
    final message = state is TipEditing ? state.message : null;
    return Column(
      spacing: SangaSpacing.md,
      children: [
        for (final choice in choices)
          SangaOptionCard(
            leading: SangaIconBadge(
              child: Icon(choice.percent == null ? Icons.payments_outlined : Icons.percent_rounded),
            ),
            title: choice.label,
            value: choice.value,
            isSelected: !_isCustom && amount == choice.amount,
            onTap: () => _pick(choice.amount),
          ),
        SangaOptionCard(
          leading: const SangaIconBadge(child: Icon(Icons.edit_outlined)),
          title: 'Custom',
          trailing: SizedBox(
            width: _customFieldWidth,
            child: SangaMoneyField(
              controller: _custom,
              hintText: 'Amount',
              errorText: _isCustom ? overLimit : null,
              onChanged: (_) => _pickCustom(),
            ),
          ),
          isSelected: _isCustom,
          onTap: _pickCustom,
        ),
        SangaOptionCard(
          leading: const SangaIconBadge(child: Icon(Icons.block_rounded)),
          title: 'No tip',
          isSelected: !_isCustom && amount == null,
          onTap: () => _pick(null),
        ),
        if (amount != null)
          PaymentMethodList(
            methods: const [PaymentMethod.wallet, PaymentMethod.card],
            selected: _tips.method,
            lastMethod: null,
            group: null,
            walletBalance: _wallet.balance,
            onSelect: _tips.selectMethod,
          ),
        if (message != null) SangaNotice(message: message),
      ],
    );
  }
}
