import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/trip_type_icon.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<TripType?> showTripTypeSheet(BuildContext context, TripType current) {
  return showSangaSheet<TripType>(
    isFrosted: true,
    scrolls: true,
    context: context,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        Text('What type of trip?', textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        for (final type in TripType.selectable)
          SangaOptionCard(
            leading: SangaIconBadge(child: Icon(type.icon)),
            title: type.label,
            subtitle: type.description,
            isSelected: current == type,
            onTap: () => Navigator.of(sheet).pop(type),
          ),
      ],
    ),
  );
}
