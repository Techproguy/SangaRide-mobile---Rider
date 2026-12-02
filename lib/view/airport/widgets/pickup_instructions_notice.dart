import 'package:flutter/material.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class PickupInstructionsNotice extends StatelessWidget {
  const PickupInstructionsNotice({super.key, required this.instructions});

  final String instructions;

  @override
  Widget build(BuildContext context) {
    return SangaNotice(message: 'Pickup: $instructions', tone: SangaTone.neutral, icon: Icons.pin_drop_outlined);
  }
}
