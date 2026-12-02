import 'package:flutter/material.dart';
import 'package:sanga_ride/model/groups/group_kind.dart';
import 'package:sanga_ride/view/groups/group_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class BusinessPaidByRow extends StatelessWidget {
  const BusinessPaidByRow({super.key, required this.companyName});

  final String companyName;

  @override
  Widget build(BuildContext context) {
    return PaidByRow(
      kind: GroupKind.business,
      title: 'Paid by $companyName',
      subtitle: 'This ride is billed to your company.',
    );
  }
}

class FamilyPaidByRow extends StatelessWidget {
  const FamilyPaidByRow({super.key, required this.familyName});

  final String familyName;

  @override
  Widget build(BuildContext context) {
    return PaidByRow(
      kind: GroupKind.family,
      title: 'Paid by $familyName wallet',
      subtitle: 'This ride is paid from your family wallet.',
    );
  }
}

class PaidByRow extends StatelessWidget {
  const PaidByRow({super.key, required this.kind, required this.title, required this.subtitle});

  final GroupKind kind;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: SangaColors.primaryWash, borderRadius: SangaRadii.field),
      child: Padding(
        padding: const EdgeInsets.all(SangaSpacing.md),
        child: Row(
          spacing: SangaSpacing.md,
          children: [
            SangaIconBadge(child: Icon(GroupCopy.icon(kind))),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: SangaSpacing.xxs,
                children: [
                  Text(title, style: SangaTextStyles.cardTitle),
                  Text(subtitle, style: SangaTextStyles.cardSubtitle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
