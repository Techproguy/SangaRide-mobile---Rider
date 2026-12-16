import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/core/router/account_routes.dart';
import 'package:sanga_ride/core/router/support_routes.dart';
import 'package:sanga_ride/core/router/wallet_routes.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

abstract final class RestrictedActions {
  static void appeal(BuildContext context) => unawaited(context.push(AccountRoutes.appeal));

  static void support(BuildContext context) => unawaited(context.push(SupportRoutes.home));

  static Future<void> whatYouOwe(BuildContext context, Money owed) async {
    if (PaymentPolicy.current.walletEnabled) {
      await context.push(WalletRoutes.wallet);
      return;
    }
    // TODO(board #290): open a pay-what-you-owe flow when the server serves a card payment for the outstanding balance
    final wantsSupport = await showSangaStatusSheet(
      isFrosted: true,
      context: context,
      status: SangaStatus.caution,
      title: RestrictionCopy.owedTitle,
      message: RestrictionCopy.owedMessage(owed.format()),
      actionLabel: RestrictionCopy.owedAction,
      secondaryLabel: 'Not now',
    );
    if (wantsSupport && context.mounted) await context.push(SupportRoutes.contact);
  }
}
