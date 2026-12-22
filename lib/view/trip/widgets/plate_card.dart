import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class PlateCard extends StatelessWidget {
  const PlateCard({super.key, required this.plate, required this.lines, this.image});

  final String plate;
  final List<String> lines;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final details = lines.where((line) => line.trim().isNotEmpty).toList();
    final hasPlate = plate.trim().isNotEmpty;
    return Semantics(
      button: hasPlate,
      label: [if (hasPlate) 'Plate number $plate. Show full screen', ...details].join(', '),
      excludeSemantics: true,
      onTap: hasPlate ? () => unawaited(_showPlate(context, plate, details)) : null,
      child: Material(
        color: SangaColors.cardMuted,
        borderRadius: SangaRadii.field,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: hasPlate ? () => unawaited(_showPlate(context, plate, details)) : null,
          child: Padding(
            padding: const EdgeInsets.all(SangaSpacing.sm),
            child: Row(
              spacing: SangaSpacing.sm,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: SangaSpacing.xxs,
                    children: [
                      if (hasPlate)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(plate, maxLines: 1, style: SangaTextStyles.statusTitle.copyWith(fontSize: 30)),
                        ),
                      for (final line in details) Text(line, style: SangaTextStyles.cardSubtitle),
                    ],
                  ),
                ),
                if (image case final image?) Image(image: image, width: 96, height: 56, fit: BoxFit.contain),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showPlate(BuildContext context, String plate, List<String> details) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : SangaMotion.quick,
    pageBuilder: (context, _, _) => _FullScreenPlate(plate: plate, details: details),
  );
}

class _FullScreenPlate extends StatelessWidget {
  const _FullScreenPlate({required this.plate, required this.details});

  final String plate;
  final List<String> details;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SangaColors.surface,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(SangaSpacing.gutter),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: SangaCircleButton.close(onPressed: () => Navigator.of(context).pop()),
                ),
                Expanded(
                  child: RotatedBox(
                    quarterTurns: MediaQuery.orientationOf(context) == Orientation.portrait ? 1 : 0,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: SangaSpacing.md,
                      children: [
                        Flexible(
                          child: FittedBox(
                            child: Text(plate, maxLines: 1, style: SangaTextStyles.statusTitle.copyWith(fontSize: 120)),
                          ),
                        ),
                        for (final line in details)
                          Text(line, textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
