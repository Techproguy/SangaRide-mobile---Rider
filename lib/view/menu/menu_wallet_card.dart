import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/wallet_controller.dart';
import 'package:sanga_ride/view/wallet/wallet_format.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class MenuWalletCard extends StatefulWidget {
  const MenuWalletCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<MenuWalletCard> createState() => _MenuWalletCardState();
}

class _MenuWalletCardState extends State<MenuWalletCard> {
  final _wallet = Get.find<WalletController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_wallet.open()));
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Wallet',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: const BoxDecoration(borderRadius: SangaRadii.card, boxShadow: SangaShadows.primaryButton),
        child: Material(
          borderRadius: SangaRadii.card,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [SangaColors.primary, SangaColors.primaryStrong],
              ),
            ),
            child: InkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.all(SangaSpacing.lg),
                child: Row(
                  spacing: SangaSpacing.md,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(color: SangaColors.onPrimaryFaint, shape: BoxShape.circle),
                      child: const Icon(Icons.account_balance_wallet_outlined, size: 22, color: SangaColors.onPrimary),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: SangaSpacing.xxs,
                        children: [
                          Text(
                            'Wallet',
                            style: SangaTextStyles.cardSubtitle.copyWith(color: SangaColors.onPrimaryMuted),
                          ),
                          Obx(() {
                            final balance = _wallet.balance;
                            return Text(
                              balance == null ? 'Open your wallet' : WalletFormat.money(balance),
                              style: SangaTextStyles.title.copyWith(color: SangaColors.onPrimary),
                            );
                          }),
                        ],
                      ),
                    ),
                    const RotatedBox(
                      quarterTurns: 3,
                      child: SangaIcon(SangaAssets.chevronDown, size: 12, color: SangaColors.onPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
