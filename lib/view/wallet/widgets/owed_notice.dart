import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/view/wallet/settle_owed.dart';
import 'package:sanga_ride/view/wallet/wallet_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class OwedNotice extends StatefulWidget {
  const OwedNotice({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  @override
  State<OwedNotice> createState() => _OwedNoticeState();
}

class _OwedNoticeState extends State<OwedNotice> {
  final _session = Get.find<SessionRestore>();
  final _users = Get.find<UserController>();

  @override
  void initState() {
    super.initState();
    unawaited(_session.refreshQuietly());
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _session.meStateRx.value;
      if (state == null || !state.outstandingBlocksBooking) return const SizedBox.shrink();
      final owed = _users.user?.outstandingBalance;
      return Padding(
        padding: widget.padding,
        child: SangaNotice(
          title: WalletCopy.owedTitle,
          message: owed == null ? 'Pay it before you book.' : '${owed.format()} to pay before you book.',
          tone: SangaTone.warning,
          actionLabel: WalletCopy.payNow,
          onAction: () => settleOwed(context),
        ),
      );
    });
  }
}
