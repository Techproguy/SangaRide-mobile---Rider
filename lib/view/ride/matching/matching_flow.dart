import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/controller/rider/ride_match_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/wallet_controller.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/core/services/push_binding.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/matching/approval_sheet.dart';
import 'package:sanga_ride/view/ride/matching/existing_ride_sheet.dart';
import 'package:sanga_ride/view/ride/matching/searching_sheet.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_schedule_format.dart';
import 'package:sanga_ride/view/ride/widgets/ride_payment_row.dart';
import 'package:sanga_ride/view/ride/widgets/scheduled_success.dart';
import 'package:sanga_ride/view/wallet/settle_owed.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<void> startMatching(BuildContext context, {bool replacingOffers = false}) async {
  final match = Get.find<RideMatchController>();
  if (replacingOffers) {
    await match.retry();
  } else {
    await match.requestRide();
  }
  if (!context.mounted) {
    match.abandon();
    return;
  }
  await _present(context, replacingOffers: replacingOffers);
}

Future<void> _present(BuildContext context, {required bool replacingOffers}) async {
  final match = Get.find<RideMatchController>();
  final trip = Get.find<RideRequestController>();
  if (match.state is MatchAwaitingApproval) {
    final approval = await showApprovalSheet(context);
    if (!context.mounted) {
      match.abandon();
      return;
    }
    if (approval == ApprovalOutcome.cancelled) return _announceCancelled(match);
  }
  switch (match.state) {
    case MatchFailed(:final reason) when reason.isAlreadyBooked:
      return _openExisting(context, reason);
    case final MatchBlocked blocked:
      return _showBlocked(context, blocked, replacingOffers: replacingOffers);
    case MatchFailed(:final reason, :final data) when reason == MatchFailure.owed:
      return _settleThenBook(context, data, replacingOffers: replacingOffers);
    case MatchFailed(:final code, :final reason)
        when code != null && !reason.isWalletShort && trip.tripType.handlesOwnRejections && !replacingOffers:
      return;
    case MatchFailed(:final reason) when reason == MatchFailure.quoteExpired:
      return _showQuoteChanged(context, trip);
    case MatchFailed(:final reason, :final serverMessage, :final data) when reason == MatchFailure.offerOutOfRange:
      return _showOfferOutOfRange(context, trip, serverMessage, data);
    case MatchFailed(:final reason):
      return _showFailure(context, reason, replacingOffers: replacingOffers);
    case MatchNoDriver():
      return _showFailure(context, MatchFailure.noDriverFound, replacingOffers: replacingOffers);
    case MatchScheduled(:final booking):
      return showScheduledSuccess(
        context,
        title: 'Airport pickup booked',
        message: 'We’ll track your flight. Your pick up is ${formatRideMoment(context, booking.scheduledAt)}.',
      );
    case MatchSearching() || MatchOffersReady():
      break;
    default:
      return;
  }
  await PushBinding.offerTripAlerts(context);
  if (!context.mounted) return;
  final outcome = await showSearchingSheet(context);
  if (!context.mounted) return;
  switch (outcome) {
    case SearchOutcome.seeDrivers:
      if (replacingOffers) {
        context.pushReplacement(SangaRoutes.rideOffers);
      } else {
        context.push(SangaRoutes.rideOffers);
      }
    case SearchOutcome.noDriver:
      await _showFailure(context, MatchFailure.noDriverFound, replacingOffers: replacingOffers);
    case SearchOutcome.failed:
      final state = match.state;
      if (state is MatchFailed) await _showFailure(context, state.reason, replacingOffers: replacingOffers);
    case SearchOutcome.cancelled:
      _announceCancelled(match);
    case null:
      break;
  }
}

Future<void> _settleThenBook(BuildContext context, Map<String, dynamic> data, {required bool replacingOffers}) async {
  final paid = await showOwedSheet(context, data);
  if (paid && context.mounted) await startMatching(context, replacingOffers: replacingOffers);
}

Future<void> _openExisting(BuildContext context, MatchFailure reason) async {
  final stack = await showExistingRideSheet(context, reason);
  if (stack == null || !context.mounted) return;
  await Get.find<SessionRestore>().open(stack);
}

void _announceCancelled(RideMatchController match) {
  final state = match.state;
  final isConfirmed = state is! MatchCancelled || state.isConfirmed;
  SangaToast.show(
    isConfirmed ? 'Request cancelled' : 'Cancelling. We’ll finish as soon as you’re back online.',
    tone: SangaToastTone.info,
  );
}

Future<void> _showBlocked(BuildContext context, MatchBlocked blocked, {required bool replacingOffers}) async {
  if (!blocked.block.offersPersonalRide) return _showCaution(context, blocked.block.title, blocked.message);
  final bookPersonally = await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: SangaStatus.caution,
    title: blocked.block.title,
    message: blocked.message,
    actionLabel: 'Book as a personal ride',
    secondaryLabel: SangaCommonCopy.backToHome,
  );
  if (!context.mounted) return;
  if (!bookPersonally) return context.go(SangaRoutes.home);
  Get.find<RideForController>().select(const RideForMe());
  await startMatching(context, replacingOffers: replacingOffers);
}

Future<void> _showCaution(BuildContext context, String title, String message) async {
  final stay = await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: SangaStatus.caution,
    title: title,
    message: message,
    actionLabel: 'Got it',
    secondaryLabel: SangaCommonCopy.backToHome,
  );
  if (context.mounted && !stay) context.go(SangaRoutes.home);
}

enum _ShortWalletChoice { topUp, payCash, leave }

Future<void> _showWalletTooLow(BuildContext context, {required bool replacingOffers}) async {
  final ride = Get.find<RideRequestController>();
  unawaited(Get.find<WalletController>().reloadFresh());
  final canPayCash = PaymentPolicy.current.offers(PaymentMethod.cash);
  final choice = await showSangaSheet<_ShortWalletChoice>(
    isFrosted: true,
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (sheet) {
      void pick(_ShortWalletChoice choice) => Navigator.of(sheet).pop(choice);
      return SingleChildScrollView(
        child: Obx(() {
          final short = ride.paymentFor(ride.payableFare).shortfall;
          return SangaStatusContent(
            status: SangaStatus.caution,
            icon: Icons.account_balance_wallet_outlined,
            title: MatchFailure.walletTooLow.title,
            message: short == null
                ? MatchFailure.walletTooLow.message
                : 'You’re ${short.format()} short for this ride.',
            action: SangaButton.primary(label: 'Top up', onPressed: () => pick(_ShortWalletChoice.topUp)),
            secondary: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: SangaSpacing.xs,
              children: [
                if (canPayCash)
                  SangaButton.outline(label: 'Pay with cash', onPressed: () => pick(_ShortWalletChoice.payCash)),
                SangaButton.muted(
                  label: replacingOffers ? SangaCommonCopy.backToHome : 'Not now',
                  onPressed: () => pick(_ShortWalletChoice.leave),
                ),
              ],
            ),
          );
        }),
      );
    },
  );
  if (!context.mounted) return;
  switch (choice) {
    case _ShortWalletChoice.topUp:
      await topUpForFare(context, ride.payableFare);
    case _ShortWalletChoice.payCash:
      ride.choosePayment(PaymentMethod.cash);
      await startMatching(context, replacingOffers: replacingOffers);
    case _ShortWalletChoice.leave:
      if (replacingOffers) context.go(SangaRoutes.home);
    case null:
      break;
  }
}

Future<void> _showQuoteChanged(BuildContext context, RideRequestController trip) async {
  if (!trip.priceChanged) await trip.refreshQuote();
  if (!context.mounted) return;
  await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: SangaStatus.caution,
    icon: Icons.sell_outlined,
    title: MatchFailure.quoteExpired.title,
    message: trip.price == null
        ? 'We couldn’t refresh it. Go back and pick your price again.'
        : 'It’s now ${trip.price!.format()}. Have a look, then go again.',
    actionLabel: 'Got it',
  );
}

Future<void> _showOfferOutOfRange(
  BuildContext context,
  RideRequestController trip,
  String? serverMessage,
  Map<String, dynamic> data,
) async {
  final json = JsonReader.of(data);
  final currency = trip.estimate?.total.currency;
  final minimum = Money.tryParse(json.raw['minimumOffer'], currency: currency);
  final maximum = Money.tryParse(json.raw['maximumOffer'], currency: currency);
  final range = minimum == null || maximum == null
      ? null
      : 'Offer between ${minimum.format()} and ${maximum.format()}.';
  await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: SangaStatus.caution,
    icon: Icons.sell_outlined,
    title: MatchFailure.offerOutOfRange.title,
    message: [serverMessage ?? MatchFailure.offerOutOfRange.message, ?range].join(' '),
    actionLabel: 'Got it',
  );
}

Future<void> _showFailure(BuildContext context, MatchFailure reason, {required bool replacingOffers}) async {
  final match = Get.find<RideMatchController>();
  final checksAgain = reason == MatchFailure.connectionLost || reason == MatchFailure.unconfirmed;
  if (reason == MatchFailure.tripLost) {
    await showSangaStatusSheet(
      isFrosted: true,
      context: context,
      status: SangaStatus.caution,
      title: reason.title,
      message: reason.message,
      actionLabel: SangaCommonCopy.backToHome,
    );
    if (context.mounted) context.go(SangaRoutes.home);
    return;
  }
  if (reason == MatchFailure.walletTooLow) return _showWalletTooLow(context, replacingOffers: replacingOffers);
  if (reason.isWalletShort || reason == MatchFailure.serviceUnavailable) {
    return _showCaution(context, reason.title, reason.message);
  }
  final shouldRetry = await showSangaStatusSheet(
    isFrosted: true,
    context: context,
    status: switch (reason) {
      MatchFailure.noDriverFound || MatchFailure.serverTrouble || MatchFailure.couldNotStart => SangaStatus.failure,
      _ => SangaStatus.caution,
    },
    icon: switch (reason) {
      MatchFailure.offline => Icons.wifi_off_rounded,
      MatchFailure.connectionLost || MatchFailure.unconfirmed => Icons.sync_problem_rounded,
      _ => null,
    },
    title: reason.title,
    message: reason.message,
    actionLabel: checksAgain ? 'Check again' : 'Try again',
    secondaryLabel: SangaCommonCopy.backToHome,
  );
  if (!context.mounted) return;
  if (!shouldRetry) return context.go(SangaRoutes.home);
  if (checksAgain) {
    await match.recheck();
    if (context.mounted) await _present(context, replacingOffers: replacingOffers);
  } else {
    await startMatching(context, replacingOffers: replacingOffers);
  }
}
