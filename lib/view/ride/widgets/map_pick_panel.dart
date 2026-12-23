import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class MapPickPanel extends StatelessWidget {
  const MapPickPanel({
    super.key,
    required this.purpose,
    required this.place,
    required this.isFinding,
    required this.onConfirm,
  });

  final MapPickPurpose purpose;
  final Place? place;
  final bool isFinding;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final chosen = place;
    return SangaMapPanel(
      children: [
        const SizedBox(height: SangaSpacing.md),
        Text(purpose.title, style: SangaTextStyles.sheetTitle),
        const SizedBox(height: SangaSpacing.xxs),
        Text('Move the map under the pin.', style: SangaTextStyles.tileSubtitle),
        const SizedBox(height: SangaSpacing.md),
        SangaListGroup(
          children: [
            SangaListRow.place(
              title: chosen?.title ?? (isFinding ? 'Finding the address…' : 'No spot chosen yet'),
              subtitle: chosen == null || chosen.subtitle.isEmpty ? null : chosen.subtitle,
              trailing: chosen == null && isFinding ? SangaListRow.spinner : null,
              onTap: null,
            ),
          ],
        ),
        const SizedBox(height: SangaSpacing.lg),
        SangaButton.primary(label: purpose.confirmLabel, onPressed: onConfirm),
      ],
    );
  }
}
