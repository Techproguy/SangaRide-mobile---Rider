import 'package:flutter/material.dart';
import 'package:sanga_ride/model/wallet/wallet.dart';
import 'package:sanga_ride/view/wallet/wallet_copy.dart';
import 'package:sanga_ride/view/wallet/wallet_format.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

abstract final class TransactionFacts {
  static List<Widget> sections(WalletTransaction tx) => [?_notice(tx), _details(tx)];

  static Widget? _notice(WalletTransaction tx) {
    if (tx.isPendingTransfer) {
      return const SangaNotice(
        message: WalletCopy.stillWaitingForTransfer,
        tone: SangaTone.neutral,
        icon: Icons.schedule_rounded,
      );
    }
    final reason = tx.meta.failureReason;
    if (tx.status == TransactionStatus.failed && reason != null) {
      return SangaNotice(message: reason, icon: Icons.error_outline_rounded);
    }
    return null;
  }

  static Widget _details(WalletTransaction tx) {
    final meta = tx.meta;
    final route = meta.route;
    final note = meta.note;
    return SangaDetailList(
      title: WalletCopy.details,
      rows: [
        SangaDetailRow(icon: Icons.event_rounded, label: WalletCopy.date, value: WalletFormat.stamp(tx.createdAt)),
        SangaDetailRow(icon: Icons.tag_rounded, label: WalletCopy.reference, value: tx.reference),
        if (tx.kind == TransactionKind.ridePayment ||
            (tx.kind == TransactionKind.topUp && WalletCopy.paidWith(meta) != WalletCopy.ownWallet))
          SangaDetailRow(
            icon: Icons.account_balance_wallet_outlined,
            label: tx.kind == TransactionKind.topUp ? WalletCopy.addedWith : WalletCopy.paidWithLabel,
            value: WalletCopy.paidWith(meta),
          ),
        if (route != null) SangaDetailRow(icon: Icons.route_rounded, label: WalletCopy.trip, value: route),
        if (note != null) SangaDetailRow(icon: Icons.notes_rounded, label: WalletCopy.note, value: note),
      ],
    );
  }
}
