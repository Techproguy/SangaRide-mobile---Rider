import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_for_controller.dart';
import 'package:sanga_ride/model/groups/group_kind.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/groups/group_copy.dart';
import 'package:sanga_ride/view/ride/who_for/widgets/ride_for_list_body.dart';
import 'package:sanga_ride/view/ride/who_for/widgets/who_for_avatar.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class FamilyMemberScreen extends StatefulWidget {
  const FamilyMemberScreen({super.key});

  @override
  State<FamilyMemberScreen> createState() => _FamilyMemberScreenState();
}

class _FamilyMemberScreenState extends State<FamilyMemberScreen> {
  final _flow = Get.find<RideForController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _flow.loadFamily());
  }

  void _confirm() {
    _flow.confirmMember();
    context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Who’s riding?',
      footer: Obx(() => SangaButton.primary(label: 'Confirm', onPressed: _flow.pickedMember == null ? null : _confirm)),
      children: [
        Obx(
          () => RideForListBody<FamilyMember>(
            state: _flow.family,
            emptyIcon: GroupCopy.icon(GroupKind.family),
            emptyTitle: _flow.isInFamily ? 'No one else here yet' : 'No family members yet',
            emptyMessage: _flow.isInFamily
                ? 'Invite someone to your family group, or ask your admin to let you book rides for them.'
                : 'Create or join a family group from the menu, then book rides for everyone in it here.',
            failedTitle: 'We couldn’t load your family',
            onRetry: _flow.loadFamily,
            builder: (context, members) => Column(
              spacing: SangaSpacing.md,
              children: [
                for (final member in members)
                  SangaOptionCard(
                    leading: WhoForAvatar(name: member.name),
                    title: member.name,
                    subtitle: member.relationLabel,
                    isSelected: _flow.pickedMember?.id == member.id,
                    onTap: () => _flow.pickMember(member),
                  ),
                if (_flow.pickedMember case final member?)
                  SangaCallout.info(
                    lines: [
                      SangaCalloutLine(
                        icon: SangaAssets.shield,
                        text:
                            'This ride can be paid from ${member.groupName}’s wallet, as long as ${member.firstName}’s limits allow it.',
                      ),
                    ],
                  ).sangaAnimate(
                    (animate) => animate.fadeIn(duration: SangaMotion.quick, curve: SangaMotion.fadeCurve),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
