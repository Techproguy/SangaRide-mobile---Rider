import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/stops/widgets/stops_route_card.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class StopDraftingView extends StatelessWidget {
  const StopDraftingView({
    super.key,
    required this.trip,
    required this.stops,
    required this.canAdd,
    required this.canRemove,
    required this.hasChanges,
    required this.limitMessage,
    required this.onChoose,
    required this.onRemove,
    required this.onMoveUp,
    required this.onDone,
  });

  final Trip trip;
  final List<EditableStop> stops;
  final bool canAdd;
  final bool Function(EditableStop stop) canRemove;
  final bool hasChanges;
  final String? limitMessage;
  final VoidCallback onChoose;
  final ValueChanged<int> onRemove;
  final ValueChanged<int> onMoveUp;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Stops',
      footer: hasChanges ? SangaButton.primary(label: 'Get new price', onPressed: onDone) : null,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SangaSpacing.md,
          children: [
            StopsRouteCard(
              entries: StopsRouteEntry.of(trip, stops, canRemove: canRemove, onRemove: onRemove, onMoveUp: onMoveUp),
            ),
            if (canAdd && stops.isEmpty)
              SangaRouteField.display(
                kind: SangaStopKind.stop,
                label: 'Search for where you’d like to stop',
                value: 'Choose a stop',
                isPlaceholder: true,
                onTap: onChoose,
              )
            else if (canAdd)
              SangaButton.outline(label: '+ Add another stop', onPressed: onChoose)
            else if (limitMessage != null)
              SangaNotice(message: limitMessage!, tone: SangaTone.neutral, icon: Icons.info_outline_rounded),
          ],
        ),
      ],
    );
  }
}
