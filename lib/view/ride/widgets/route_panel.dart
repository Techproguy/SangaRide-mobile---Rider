import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/trip_type_icon.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RoutePanel extends StatelessWidget {
  const RoutePanel({
    super.key,
    required this.pickup,
    required this.stops,
    required this.dropoff,
    required this.canAddStop,
    required this.onEdit,
    required this.onRemoveStop,
    required this.onConfirm,
    this.tripType,
    this.onPickTripType,
  });

  final Place? pickup;
  final List<Place> stops;
  final Place? dropoff;
  final bool canAddStop;
  final ValueChanged<RouteEdit> onEdit;
  final ValueChanged<int> onRemoveStop;
  final VoidCallback? onConfirm;
  final TripType? tripType;
  final VoidCallback? onPickTripType;

  @override
  Widget build(BuildContext context) {
    return SangaMapPanel(
      children: [
        if (tripType case final type?) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: _TripTypeChip(type: type, onTap: onPickTripType!),
          ),
          const SizedBox(height: SangaSpacing.sm),
        ],
        SangaLocationRow(
          kind: SangaStopKind.pickup,
          title: pickup?.title ?? 'Pickup location',
          subtitle: pickup?.subtitle ?? 'Choose your pick up point',
          isPlaceholder: pickup == null,
          onTap: () => onEdit(const RouteEdit.pickup()),
        ),
        for (final (index, stop) in stops.indexed) ...[
          const SizedBox(height: SangaSpacing.sm),
          SangaLocationRow(
            kind: SangaStopKind.stop,
            title: stop.title,
            subtitle: stop.subtitle.isEmpty ? 'Stop ${index + 1}' : 'Stop ${index + 1} · ${stop.subtitle}',
            onTap: () => onEdit(RouteEdit.stop(index)),
            trailing: IconButton(
              tooltip: 'Remove stop',
              visualDensity: VisualDensity.compact,
              onPressed: () => onRemoveStop(index),
              icon: const SangaIcon(SangaAssets.close, size: 14),
            ),
          ),
        ],
        const SizedBox(height: SangaSpacing.sm),
        SangaLocationRow(
          kind: SangaStopKind.dropoff,
          title: dropoff?.title ?? 'Drop off location',
          subtitle: dropoff?.subtitle ?? 'Choose your drop off point',
          isPlaceholder: dropoff == null,
          onTap: () => onEdit(const RouteEdit.dropoff()),
        ),
        if (canAddStop) SangaTextLink(label: '+ Add a stop', onPressed: () => onEdit(const RouteEdit.stop())),
        const SizedBox(height: SangaSpacing.lg),
        SangaButton.primary(label: 'Confirm', onPressed: onConfirm),
      ],
    );
  }
}

class _TripTypeChip extends StatelessWidget {
  const _TripTypeChip({required this.type, required this.onTap});

  final TripType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Trip type, ${type.label}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: SangaColors.fill,
        shape: const RoundedRectangleBorder(borderRadius: SangaRadii.pill),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md, vertical: SangaSpacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: SangaSpacing.xs,
              children: [
                Icon(type.icon, size: 16, color: SangaColors.textPrimary),
                Text(type.label, style: SangaTextStyles.chip),
                const SangaIcon(SangaAssets.chevronDown, size: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
