import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class WalletGate extends StatelessWidget {
  const WalletGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => PaymentPolicy.current.walletEnabled
          ? child
          : const SangaPageLayout(
              title: 'Wallet',
              children: [SangaNotice(message: RestrictionCopy.walletUnavailable, tone: SangaTone.neutral)],
            ),
    );
  }
}
