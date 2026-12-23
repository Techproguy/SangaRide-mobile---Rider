import 'package:flutter/material.dart';
import 'package:sanga_ride/model/history/history_action.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class HistoryRatingCard extends StatelessWidget {
  const HistoryRatingCard({super.key, required this.stars, this.onRate, this.onAddTip});

  final int? stars;
  final VoidCallback? onRate;
  final VoidCallback? onAddTip;

  @override
  Widget build(BuildContext context) {
    return SangaSectionCard(
      title: stars == null ? 'After your trip' : 'Your rating',
      children: [
        if (stars case final stars?)
          Padding(
            padding: const EdgeInsets.all(SangaSpacing.md),
            child: Center(child: SangaStarRating(rating: stars.toDouble(), size: 26)),
          ),
        if (onRate != null)
          SangaListRow.action(
            icon: Icons.star_outline_rounded,
            title: 'Rate your driver',
            trailing: SangaListRow.chevron,
            onTap: onRate,
          ),
        if (onAddTip != null)
          SangaListRow.action(
            icon: HistoryAction.addTip.icon,
            title: HistoryAction.addTip.label,
            subtitle: HistoryAction.addTip.subtitle,
            trailing: SangaListRow.chevron,
            onTap: onAddTip,
          ),
      ],
    );
  }
}
