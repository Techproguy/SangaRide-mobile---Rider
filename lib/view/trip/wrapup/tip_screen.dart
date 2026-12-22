import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/trip/trip_receipt_controller.dart';
import 'package:sanga_ride/controller/rider/trip/trip_tip_controller.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/model/trip/wrapup/wrapup.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/tip_picker.dart';
import 'package:sanga_ride/view/trip/wrapup/widgets/wrapup_async_body.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class TipScreen extends StatefulWidget {
  const TipScreen({super.key, required this.tripId});

  final String tripId;

  @override
  State<TipScreen> createState() => _TipScreenState();
}

class _TipScreenState extends State<TipScreen> {
  final _tips = Get.find<TripTipController>();
  final _receipt = Get.find<TripReceiptController>();

  @override
  void initState() {
    super.initState();
    _tips.open(widget.tripId);
    unawaited(_receipt.open(widget.tripId));
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(SangaRoutes.home);
    }
  }

  Future<void> _send(String firstName) async {
    final isDone = await _tips.send();
    if (!mounted) return;
    if (isDone || _tips.state is TipSent) {
      SangaToast.show('Thanks. Your tip is on its way to $firstName.', tone: SangaToastTone.success);
      _leave();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final receipt = _receipt.receipt;
      final config = _tips.config;
      final amount = _tips.amount;
      final state = _tips.state;
      final firstName = receipt?.driver.firstName ?? 'your driver';
      final overLimit = TipPicker.overLimit(_tips);
      final isReady = receipt != null && config != null;
      return SangaPageLayout(
        title: 'Add a tip',
        subtitle: '100% goes to $firstName',
        footer: Column(
          spacing: SangaSpacing.xs,
          children: [
            SangaButton.primary(
              label: switch (amount) {
                null => 'No tip',
                _ when _tips.isLocked && state is! TipSending => 'Send ${amount.format()} tip again',
                _ => 'Send ${amount.format()} tip',
              },
              isLoading: state is TipSending,
              onPressed: switch (amount) {
                null => _leave,
                _ when overLimit != null => null,
                _ => () => unawaited(_send(firstName)),
              },
            ),
            if (amount != null)
              SangaTextAction(label: 'No tip', onPressed: state is TipSending ? null : _leave, isMuted: true),
          ],
        ),
        children: [
          WrapUpAsyncBody(
            isLoading: !isReady && _receipt.state is ReceiptLoading,
            failure: isReady
                ? null
                : WrapUpFailure(
                    title: 'We couldn’t load tips',
                    message: 'You can skip this for now.',
                    onRetry: () {
                      unawaited(_tips.loadConfig(force: true));
                      unawaited(_receipt.reload());
                    },
                  ),
            skeletonHeights: const [64, 64, 64],
            builder: (context) => !isReady ? const SizedBox.shrink() : TipPicker(receipt: receipt),
          ),
        ],
      );
    });
  }
}
