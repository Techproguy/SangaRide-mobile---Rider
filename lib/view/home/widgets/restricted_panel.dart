import 'package:flutter/material.dart';
import 'package:sanga_ride/model/account/account_restriction.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RestrictedPanel extends StatelessWidget {
  const RestrictedPanel({
    super.key,
    required this.restriction,
    required this.owed,
    required this.onAppeal,
    required this.onSupport,
    required this.onOwed,
  });

  final AccountRestriction restriction;
  final Money? owed;
  final VoidCallback onAppeal;
  final VoidCallback onSupport;
  final VoidCallback onOwed;

  @override
  Widget build(BuildContext context) {
    final owedAmount = owed;
    return SangaMapPanel(
      children: [
        SangaNotice(
          message: restriction.isBanned ? RestrictionCopy.closed : RestrictionCopy.onHold,
          tone: restriction.isBanned ? SangaTone.danger : SangaTone.warning,
        ),
        const SizedBox(height: SangaSpacing.md),
        SangaListGroup(
          dividerIndent: SangaListRow.textInset,
          children: [
            SangaListRow.badge(icon: Icons.gavel_rounded, title: RestrictionCopy.appeal, onTap: onAppeal),
            SangaListRow.badge(icon: Icons.headset_mic_outlined, title: RestrictionCopy.support, onTap: onSupport),
            if (owedAmount != null && owedAmount.isPositive)
              SangaListRow.badge(
                icon: Icons.receipt_long_outlined,
                title: RestrictionCopy.whatYouOwe,
                subtitle: owedAmount.format(),
                onTap: onOwed,
              ),
          ],
        ),
      ],
    );
  }
}
