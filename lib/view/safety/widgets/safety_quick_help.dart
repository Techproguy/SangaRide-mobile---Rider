import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class SafetyQuickHelp extends StatelessWidget {
  const SafetyQuickHelp({
    super.key,
    required this.numbers,
    required this.onSos,
    required this.onCall,
    this.message = 'Hold SOS to alert the Sanga safety team',
  });

  final String message;

  final List<EmergencyNumber> numbers;
  final VoidCallback onSos;
  final ValueChanged<EmergencyNumber> onCall;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: SangaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SangaSpacing.sm,
        children: [
          SangaSosCard(title: 'In an emergency?', message: message, onSos: onSos, buttonSize: 89, minHeight: 141),
          for (final entry in numbers) SangaButton.outline(label: entry.callLabel, onPressed: () => onCall(entry)),
        ],
      ),
    );
  }
}
