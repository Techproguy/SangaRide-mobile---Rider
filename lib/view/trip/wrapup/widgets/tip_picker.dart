import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/trip/trip_tip_controller.dart';
import 'package:sanga_ride/controller/rider/wallet_controller.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/payment_method_list.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class TipPicker extends StatefulWidget {
  const TipPicker({super.key, required this.receipt});

  final TripReceipt receipt;

  static String? overLimit(TripTipController tips) {
    final amount = tips.amount;
    final limit = tips.config?.maxAmount;
    return amount != null && limit != null && amount > limit ? 'Tips can be up to ${limit.format()}' : null;
  }

  @override
  State<TipPicker> createState() => _TipPickerState();
}

class _TipPickerState extends State<TipPicker> {
  static const double _customFieldWidth = 108;

  final _tips = Get.find<TripTipController>();
  final _wallet = Get.find<WalletController>();
  final _custom = TextEditingController();
  var _isCustom = false;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _pick(Money? amount) {
    if (_tips.isLocked) return;
    setState(() => _isCustom = false);
    _custom.clear();
    _tips.selectAmount(amount);
  }

  void _pickCustom() {
    if (_tips.isLocked) return;
    setState(() => _isCustom = true);
    _tips.selectAmount(_customAmount(_custom.text));
  }

  Money? _customAmount(String text) {
    final value = SangaMoneyField.valueOf(text);
    final currency = _tips.config?.currency;
    return value == null || value == 0 ? null : Money.major(value, currency);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final config = _tips.config;
      if (config == null) return const SizedBox.shrink();
      final amount = _tips.amount;
      final state = _tips.state;
      final message = state is TipEditing ? state.message : null;
      return Column(
        spacing: SangaSpacing.md,
        children: [
          for (final choice in config.choicesFor(widget.receipt.total))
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
                errorText: _isCustom ? TipPicker.overLimit(_tips) : null,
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
    });
  }
}
