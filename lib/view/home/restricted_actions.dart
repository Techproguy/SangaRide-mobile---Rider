import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/core/router/account_routes.dart';
import 'package:sanga_ride/core/router/support_routes.dart';
import 'package:sanga_ride/view/wallet/settle_owed.dart';

abstract final class RestrictedActions {
  static void appeal(BuildContext context) => unawaited(context.push(AccountRoutes.appeal));

  static void support(BuildContext context) => unawaited(context.push(SupportRoutes.home));

  static Future<void> whatYouOwe(BuildContext context) => settleOwed(context);
}
