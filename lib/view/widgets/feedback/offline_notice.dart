import 'package:flutter/material.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show ConnectionMonitor;
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class OfflineNotice extends StatelessWidget {
  const OfflineNotice({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(SangaSpacing.gutter, SangaSpacing.sm, SangaSpacing.gutter, 0),
  });

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final monitor = ConnectionMonitor.current;
    if (monitor == null) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: monitor.status,
      builder: (context, _, _) => monitor.isOnline
          ? const SizedBox.shrink()
          : Padding(
              padding: padding,
              child: const SangaNotice(
                message: 'No connection. What you see may be out of date.',
                tone: SangaTone.warning,
                icon: Icons.wifi_off_rounded,
              ),
            ),
    );
  }
}
