import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/top_up_controller.dart';
import 'package:sanga_ride/core/services/checkout_page.dart';
import 'package:sanga_ride/model/wallet/wallet.dart';
import 'package:sanga_ride/view/wallet/wallet_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<bool?> showTopUpProcessingSheet({required BuildContext context, required TopUpController controller}) {
  return showSangaSheet<bool>(
    isFrosted: true,
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (sheetContext) => PopScope(
      canPop: false,
      child: Obx(() {
        final state = controller.state;
        final isChecking = state is TopUpChecking;
        final url = state is TopUpConfirming ? state.topUp.authorizationUrl : null;
        return SangaStatusContent(
          status: SangaStatus.pending,
          title: isChecking ? WalletCopy.checkingTitle : WalletCopy.processingTitle,
          message: isChecking ? WalletCopy.checkingMessage : WalletCopy.processingMessage,
          secondary: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (url != null) _ReopenCheckout(url),
              SangaBusyEscape(
                message: WalletCopy.stillWorkingMessage,
                onClose: () => Navigator.of(sheetContext).pop(true),
              ),
            ],
          ),
        );
      }),
    ),
  );
}

Future<bool?> showTopUpStillProcessingSheet({required BuildContext context, String? checkoutUrl}) {
  return showSangaSheet<bool>(
    isFrosted: true,
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (sheetContext) => PopScope(
      canPop: false,
      child: SangaStatusContent(
        status: SangaStatus.pending,
        icon: Icons.hourglass_top_rounded,
        title: WalletCopy.stillProcessingTitle,
        message: checkoutUrl == null ? WalletCopy.stillProcessingMessage : WalletCopy.unfinishedPaymentMessage,
        action: SangaButton.primary(
          label: WalletCopy.checkMyWallet,
          onPressed: () => Navigator.of(sheetContext).pop(true),
        ),
        secondary: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (checkoutUrl != null) _ReopenCheckout(checkoutUrl),
            SangaTextAction(label: WalletCopy.checkAgain, onPressed: () => Navigator.of(sheetContext).pop(false)),
          ],
        ),
      ),
    ),
  );
}

Future<bool?> showTopUpUnknownSheet({required BuildContext context}) {
  return showSangaSheet<bool>(
    isFrosted: true,
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (sheetContext) => PopScope(
      canPop: false,
      child: SangaStatusContent(
        status: SangaStatus.caution,
        icon: Icons.hourglass_top_rounded,
        title: WalletCopy.unknownTitle,
        message: WalletCopy.unknownMessage,
        action: SangaButton.primary(
          label: WalletCopy.checkMyWallet,
          onPressed: () => Navigator.of(sheetContext).pop(true),
        ),
        secondary: SangaTextAction(
          label: WalletCopy.checkAgain,
          onPressed: () => Navigator.of(sheetContext).pop(false),
        ),
      ),
    ),
  );
}

class _ReopenCheckout extends StatefulWidget {
  const _ReopenCheckout(this.url);

  final String url;

  @override
  State<_ReopenCheckout> createState() => _ReopenCheckoutState();
}

class _ReopenCheckoutState extends State<_ReopenCheckout> {
  bool _isOpening = false;

  Future<void> _open() async {
    setState(() => _isOpening = true);
    final isOpen = await openCheckoutPage(widget.url);
    if (!mounted) return;
    setState(() => _isOpening = false);
    if (!isOpen) SangaToast.show(WalletCopy.reopenFailed, tone: SangaToastTone.error);
  }

  @override
  Widget build(BuildContext context) => SangaTextAction(
    label: _isOpening ? WalletCopy.reopening : WalletCopy.reopenPayment,
    onPressed: _isOpening ? null : () => unawaited(_open()),
  );
}
