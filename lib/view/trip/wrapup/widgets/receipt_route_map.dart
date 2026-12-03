import 'package:flutter/material.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptRouteMap extends StatelessWidget {
  const ReceiptRouteMap({super.key, required this.url});

  static const double _aspectRatio = 16 / 9;

  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: SangaRadii.field,
      child: AspectRatio(
        aspectRatio: _aspectRatio,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : const ColoredBox(color: SangaColors.cardMuted),
        ),
      ),
    );
  }
}
