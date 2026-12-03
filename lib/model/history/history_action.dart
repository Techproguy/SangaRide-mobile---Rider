import 'package:flutter/material.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/model/trip/wrapup/tip.dart';

enum HistoryAction {
  shareReceipt('Share receipt', 'Send a copy of the receipt', Icons.ios_share_rounded),
  addTip('Add a tip', '100% goes to your driver', Icons.volunteer_activism_outlined),
  reviewFare('Review fare or fees', 'Ask us to take another look', Icons.rate_review_outlined),
  blockDriver('Block driver', 'You won’t be matched again', Icons.block_rounded, isDestructive: true),
  unblockDriver('Unblock driver', 'Allow matches with this driver again', Icons.lock_open_rounded);

  const HistoryAction(this.label, this.subtitle, this.icon, {this.isDestructive = false});

  final String label;
  final String subtitle;
  final IconData icon;
  final bool isDestructive;

  static List<HistoryAction> availableFor(HistoryDetail detail, {TipConfig? tips}) {
    final driver = detail.driver;
    return [
      if (detail.hasReceipt) shareReceipt,
      if (detail.canAddTip(tips)) addTip,
      if (detail.canReviewFare || detail.fareReview != null) reviewFare,
      if (driver != null) driver.isBlocked ? unblockDriver : blockDriver,
    ];
  }

  String subtitleFor(HistoryDetail detail) => switch (this) {
    reviewFare => detail.fareReview?.label ?? subtitle,
    _ => subtitle,
  };
}
