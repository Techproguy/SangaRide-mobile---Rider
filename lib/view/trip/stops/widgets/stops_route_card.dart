import 'package:flutter/material.dart';
import 'package:sanga_ride/controller/rider/trip/add_stop_copy.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class StopsRouteEntry {
  const StopsRouteEntry({
    required this.kind,
    required this.label,
    required this.value,
    this.onRemove,
    this.onMoveUp,
    this.isLocked = false,
  });

  factory StopsRouteEntry.start(Trip trip) => trip.status == TripStatus.inProgress
      ? const StopsRouteEntry(kind: SangaStopKind.pickup, label: 'Current location', value: 'Where your driver is now')
      : StopsRouteEntry(kind: SangaStopKind.pickup, label: 'Pickup location', value: trip.pickup.title);

  static List<StopsRouteEntry> of(
    Trip trip,
    List<EditableStop> pending, {
    required bool Function(EditableStop stop) canRemove,
    required ValueChanged<int> onRemove,
    required ValueChanged<int> onMoveUp,
  }) {
    final visited = [
      for (final stop in trip.stops)
        if (stop.isReached) stop,
    ];
    return [
      StopsRouteEntry.start(trip),
      for (final (index, stop) in visited.indexed)
        StopsRouteEntry(
          kind: SangaStopKind.stop,
          label: 'Stop ${index + 1} · ${AddStopCopy.visited}',
          value: stop.title,
          isLocked: true,
        ),
      for (final (index, stop) in pending.indexed)
        StopsRouteEntry(
          kind: SangaStopKind.stop,
          label: stop.isNew ? 'Stop ${visited.length + index + 1} · New' : 'Stop ${visited.length + index + 1}',
          value: stop.place.title,
          onRemove: canRemove(stop) ? () => onRemove(index) : null,
          onMoveUp: index > 0 ? () => onMoveUp(index) : null,
        ),
      if (trip.dropoff case final dropoff?)
        StopsRouteEntry(kind: SangaStopKind.dropoff, label: 'Drop off location', value: dropoff.title),
    ];
  }

  final SangaStopKind kind;
  final String label;
  final String value;
  final VoidCallback? onRemove;
  final VoidCallback? onMoveUp;
  final bool isLocked;
}

class StopsRouteCard extends StatelessWidget {
  const StopsRouteCard({super.key, required this.entries});

  final List<StopsRouteEntry> entries;

  @override
  Widget build(BuildContext context) {
    return SangaListGroup(
      children: [
        Padding(
          padding: const EdgeInsets.all(SangaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, entry) in entries.indexed)
                _StopsRouteRow(entry: entry, isLast: index == entries.length - 1),
            ],
          ),
        ),
      ],
    );
  }
}

class _StopsRouteRow extends StatelessWidget {
  const _StopsRouteRow({required this.entry, required this.isLast});

  static const double _lockedOpacity = 0.5;

  final StopsRouteEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final row = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: SangaSpacing.sm,
        children: [
          Column(
            children: [
              SangaStopPin(entry.kind, size: 20),
              if (!isLast)
                const Expanded(
                  child: SizedBox(width: 1, child: ColoredBox(color: SangaColors.divider)),
                ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : SangaSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: SangaSpacing.xxs,
                children: [
                  Text(entry.label, style: SangaTextStyles.cardSubtitle),
                  Text(entry.value, style: SangaTextStyles.cardTitle),
                ],
              ),
            ),
          ),
          if (entry.onMoveUp != null)
            IconButton(
              tooltip: 'Move stop up',
              visualDensity: VisualDensity.compact,
              onPressed: entry.onMoveUp,
              icon: const Icon(Icons.arrow_upward_rounded, size: 18),
            ),
          if (entry.onRemove != null)
            IconButton(
              tooltip: 'Remove stop',
              visualDensity: VisualDensity.compact,
              onPressed: entry.onRemove,
              icon: const SangaIcon(SangaAssets.close, size: 14),
            ),
        ],
      ),
    );
    return entry.isLocked ? Opacity(opacity: _lockedOpacity, child: row) : row;
  }
}
