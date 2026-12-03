import 'package:flutter/material.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class HomePlaceTile extends StatelessWidget {
  const HomePlaceTile({
    super.key,
    required this.icon,
    required this.iconSize,
    required this.label,
    required this.onTap,
    this.caption,
  });

  static const double height = 88;
  static const double _iconBox = 38;
  static const double _captionHeight = 15;
  static const BorderRadius _radius = SangaRadii.field;

  final String icon;
  final double iconSize;
  final String label;
  final String? caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(borderRadius: _radius, boxShadow: SangaShadows.soft),
      child: Material(
        color: SangaColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: _radius,
          side: BorderSide(color: SangaColors.tileBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.xs),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: _iconBox,
                    height: _iconBox,
                    decoration: const BoxDecoration(color: SangaColors.primaryWashSolid, shape: BoxShape.circle),
                    child: Center(child: SangaIcon(icon, size: iconSize * 0.72)),
                  ),
                  const SizedBox(height: SangaSpacing.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: SangaTextStyles.tileLabel.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  SizedBox(
                    height: _captionHeight,
                    child: caption == null
                        ? null
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              caption!,
                              style: SangaTextStyles.caption.copyWith(color: SangaColors.textFaint),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
