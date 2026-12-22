import 'package:flutter/material.dart';
import 'package:sanga_ride/controller/rider/place_search.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class PlaceSearchResults extends StatelessWidget {
  const PlaceSearchResults({super.key, required this.search, required this.onPick});

  final PlaceSearch search;
  final ValueChanged<PlaceAutocomplete> onPick;

  static const double _staleOpacity = 0.5;

  static String subtitleOf(PlaceAutocomplete prediction) {
    final distance = prediction.distanceMeters;
    return [if (distance != null) SangaDistance.format(distance), ?prediction.secondaryText].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return switch (search.status) {
      PlaceSearchStatus.idle => const SizedBox.shrink(),
      PlaceSearchStatus.searching when search.results.isEmpty => const SangaSkeleton.list(count: 3, height: 56),
      PlaceSearchStatus.searching => Column(
        spacing: SangaSpacing.sm,
        children: [
          const Center(child: SangaActivityIndicator.content(size: 18, color: SangaColors.primary)),
          IgnorePointer(
            child: Opacity(opacity: _staleOpacity, child: _list()),
          ),
        ],
      ),
      PlaceSearchStatus.failed => SangaFailureMessage(
        title: 'Search hit a bump',
        message: search.problem.message,
        onRetry: search.retry,
      ),
      PlaceSearchStatus.empty => SangaEmptyMessage(
        title: 'No matches for “${search.query}”',
        message: 'Try a street, area or landmark nearby.',
      ),
      PlaceSearchStatus.results => _list(),
    };
  }

  Widget _list() {
    return SangaListGroup(
      children: [
        for (final prediction in search.results)
          SangaListRow.place(
            title: prediction.title,
            subtitle: subtitleOf(prediction),
            trailing: search.isOpening(prediction) ? SangaListRow.spinner : null,
            onTap: () => onPick(prediction),
          ),
      ],
    );
  }
}
