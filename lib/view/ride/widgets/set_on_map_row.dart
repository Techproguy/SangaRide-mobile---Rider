import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class SetOnMapRow extends StatelessWidget {
  const SetOnMapRow({super.key, required this.args, required this.onPick});

  final MapPickArgs args;
  final ValueChanged<Place> onPick;

  Future<void> _open(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final place = await context.push<Place>(BookingRoutes.mapPick, extra: args);
    if (place != null && context.mounted) onPick(place);
  }

  @override
  Widget build(BuildContext context) {
    return SangaListRow(
      leading: const SangaIconBadge(size: SangaListRow.badgeSize, child: Icon(Icons.map_outlined)),
      title: 'Set location on map',
      onTap: () => _open(context),
    );
  }
}
