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
      label: [if (hasPlate) 'Plate number $plate', ...details].join(', '),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: const BoxDecoration(color: SangaColors.cardMuted, borderRadius: SangaRadii.field),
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
    );
  }
}
