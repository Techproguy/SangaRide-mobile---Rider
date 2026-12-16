import 'package:flutter/material.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RideNotServiceable extends StatelessWidget {
  const RideNotServiceable({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SangaEmptyMessage(title: 'Sanga isn’t available in your area yet', message: message),
    );
  }
}
