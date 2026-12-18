import 'package:flutter/material.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

/// Freezes a form while its request is in flight, so what is sent always matches what is shown.
class RideFormLock extends StatelessWidget {
  const RideFormLock({super.key, required this.isLocked, required this.child});

  static const double _lockedOpacity = 0.6;

  final bool isLocked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: isLocked,
      child: AnimatedOpacity(opacity: isLocked ? _lockedOpacity : 1, duration: SangaMotion.quick, child: child),
    );
  }
}
