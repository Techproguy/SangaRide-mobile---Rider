import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class WalletGate extends StatelessWidget {
  const WalletGate({super.key, required this.child, this.isAllowed});

  final Widget child;
  final bool Function()? isAllowed;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => PaymentPolicy.current.walletEnabled || (isAllowed?.call() ?? false)
          ? child
          : const SangaPageLayout(
              title: 'Wallet',
              children: [SangaNotice(message: RestrictionCopy.walletUnavailable, tone: SangaTone.neutral)],
            ),
    );
  }
}
