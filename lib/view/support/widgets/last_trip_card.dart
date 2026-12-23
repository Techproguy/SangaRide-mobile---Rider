import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/core/router/history_routes.dart';
import 'package:sanga_ride/model/history/history_item.dart';
import 'package:sanga_ride/view/history/widgets/history_card.dart';
import 'package:sanga_ride/view/history/widgets/history_format.dart';
import 'package:sanga_ride/view/support/support_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class LastTripCard extends StatefulWidget {
  const LastTripCard({super.key});

  @override
  State<LastTripCard> createState() => _LastTripCardState();
}

class _LastTripCardState extends State<LastTripCard> {
  final _history = Get.find<RideHistoryController>();

  HistoryItem? _trip;

  @override
  void initState() {
    super.initState();
    final feed = _history.feed(HistoryStatus.completed);
    _trip = feed is HistoryFeedLoaded ? feed.items.firstOrNull : null;
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final latest = await _history.fetchLatest(HistoryStatus.completed);
    if (mounted && latest != null) setState(() => _trip = latest);
  }

  @override
  Widget build(BuildContext context) {
    final trip = _trip;
    if (trip == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.sm,
      children: [
        const SangaSectionHeader(SupportCopy.lastTrip),
        HistoryCard(
          item: trip,
          whenLabel: formatHistoryWhen(context, trip.occurredAt),
          onTap: () => context.push(HistoryRoutes.detailOf(trip.id, kind: trip.kind)),
        ),
      ],
    );
  }
}
