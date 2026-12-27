import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/wallet_bindings.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/wallet_endpoints.dart';
import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/core/router/wallet_routes.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/model/account/load_problem.dart';
import 'package:sanga_ride/model/ride/ride_match.dart';
import 'package:sanga_ride/model/wallet/wallet.dart';
import 'package:sanga_ride/view/wallet/wallet_copy.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<bool> showOwedSheet(BuildContext context, [Map<String, dynamic> data = const {}]) async {
  final owed = JsonReader(data).moneyOrNull('outstandingBalance');
  final pays = await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: SangaStatus.caution,
    icon: Icons.receipt_long_rounded,
    title: MatchFailure.owed.title,
    message: owed == null ? MatchFailure.owed.message : '${owed.format()} from an earlier ride is still unpaid.',
    actionLabel: owed == null ? WalletCopy.payNow : WalletCopy.payAmount(owed),
    secondaryLabel: 'Not now',
  );
  if (!pays || !context.mounted) return false;
  return settleOwed(context);
}

Future<bool> settleOwed(BuildContext context) async {
  const scope = WalletScope.personal();
  final Money? amount;
  try {
    final response = await Get.find<ApiService>().get(WalletEndpoints.outstanding, suppressErrorToast: true);
    amount = JsonReader(response.dataMapOrEmpty).moneyOrNull('amount');
  } on Object catch (error) {
    SangaToast.show(LoadProblem.of(error).message, tone: SangaToastTone.error);
    return false;
  }
  if (amount == null) {
    SangaToast.show(LoadProblem.unknown.message, tone: SangaToastTone.error);
    return false;
  }
  if (!amount.isPositive) {
    SangaToast.show(WalletCopy.nothingDue, tone: SangaToastTone.info);
    await Get.find<SessionRestore>().refreshQuietly();
    return true;
  }
  WalletControllers.topUp(scope).begin(amount: amount, settlesOwed: true);
  await WalletControllers.wallet(scope).open();
  if (!context.mounted) return false;
  final paid = await context.push<bool>(WalletRoutes.topUpMethodOf()) ?? false;
  if (paid) await Get.find<SessionRestore>().refreshQuietly();
  return paid;
}
