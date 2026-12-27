import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/top_up_controller.dart';
import 'package:sanga_ride/controller/rider/wallet_bindings.dart';
import 'package:sanga_ride/core/router/wallet_routes.dart';
import 'package:sanga_ride/model/wallet/wallet.dart';
import 'package:sanga_ride/view/wallet/wallet_copy.dart';
import 'package:sanga_ride/view/widgets/layout/amount_tile.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class TopUpMethodScreen extends StatelessWidget {
  const TopUpMethodScreen({super.key, this.scope = const WalletScope.personal()});

  final WalletScope scope;

  IconData _iconOf(TopUpMethod method) => switch (method) {
    TopUpMethod.transfer => Icons.account_balance_rounded,
    TopUpMethod.card => Icons.credit_card_rounded,
  };

  Future<void> _continue(BuildContext context, TopUpController topUp, TopUpMethod method) async {
    final route = switch (method) {
      TopUpMethod.transfer => WalletRoutes.topUpTransferStartOf(groupId: scope.groupId),
      TopUpMethod.card => WalletRoutes.topUpCardOf(groupId: scope.groupId),
    };
    final done = await context.push<bool>(route);
    if (done == true && context.mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final topUp = WalletControllers.topUp(scope);
    final wallet = WalletControllers.wallet(scope);
    return Obx(() {
      final draft = topUp.draft;
      final amount = draft.amount;
      // TODO(board #270): read the funding methods from the wallet when GET /rider/wallet sends methods[]
      final methods = [if (wallet.overview?.canPayByTransfer ?? false) TopUpMethod.transfer, TopUpMethod.card];
      final selected = methods.contains(draft.method) ? draft.method : TopUpMethod.card;
      return SangaPageLayout(
        title: draft.settlesOwed ? WalletCopy.settleTitle : WalletCopy.addMoney,
        footer: SangaButton.primary(
          label: selected == TopUpMethod.card ? WalletCopy.payByCard : WalletCopy.payByTransfer,
          onPressed: () {
            unawaited(_continue(context, topUp, selected));
          },
        ),
        children: [
          Column(
            spacing: SangaSpacing.lg,
            children: [
              if (amount != null)
                AmountTile(
                  label: draft.settlesOwed ? WalletCopy.amountDue : WalletCopy.addingTo(scope),
                  amount: amount,
                ),
              Column(
                spacing: SangaSpacing.sm,
                children: [
                  for (final method in methods)
                    SangaOptionCard(
                      leading: SangaIconBadge(child: Icon(_iconOf(method))),
                      title: method.label,
                      subtitle: method.subtitle,
                      isSelected: method == selected,
                      onTap: () => topUp.chooseMethod(method),
                    ),
                ],
              ),
            ],
          ),
        ],
      );
    });
  }
}
