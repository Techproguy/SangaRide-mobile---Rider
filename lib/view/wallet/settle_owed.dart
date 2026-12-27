import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/top_up_controller.dart';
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

bool _isSettling = false;

Future<bool> settleOwed(BuildContext context) async {
  if (_isSettling) return false;
  _isSettling = true;
  try {
    return await _payOwed(context);
  } finally {
    _isSettling = false;
  }
}

Future<bool> _payOwed(BuildContext context) async {
  const scope = WalletScope.personal();
  final Money? amount;
  try {
    final response = await Get.find<ApiService>().get(WalletEndpoints.outstanding, suppressErrorToast: true);
    // TODO(board #632): show the amount that will be charged when GET /wallet/outstanding sends it, as debts under 100 are charged at 100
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
  final topUp = WalletControllers.topUp(scope);
  await WalletControllers.wallet(scope).open();
  final pending = await topUp.reviveSaved();
  if (!context.mounted) return false;
  final location = await _paymentLocation(topUp, amount, pending);
  if (location == null || !context.mounted) return false;
  await context.push<bool>(location);
  final paid = topUp.state is TopUpSucceeded;
  if (paid) await Get.find<SessionRestore>().refreshQuietly();
  return paid;
}

Future<String?> _paymentLocation(TopUpController topUp, Money amount, SavedTopUp? pending) async {
  if (pending == null || !pending.settlesOwed) {
    topUp.begin(amount: amount, settlesOwed: true);
    return WalletRoutes.topUpMethodOf();
  }
  final id = pending.topUpId;
  if (id == null) {
    SangaToast.show(WalletCopy.earlierUnchecked, tone: SangaToastTone.warning);
    return null;
  }
  topUp.begin(amount: pending.amount, settlesOwed: true);
  if (pending.method == TopUpMethod.transfer) return WalletRoutes.topUpTransferOf(resumeId: id);
  await topUp.resume(pending);
  return WalletRoutes.topUpCardOf();
}
