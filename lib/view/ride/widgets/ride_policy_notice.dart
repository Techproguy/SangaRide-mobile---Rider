import 'package:flutter/material.dart';
import 'package:sanga_ride/model/groups/group_models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RidePolicyNotice extends StatelessWidget {
  const RidePolicyNotice({super.key, required this.policy, required this.group});

  final RidePolicy policy;
  final String group;

  String? get _consequence => switch (policy.action) {
    OverLimitAction.block => 'Change who’s riding to book this one as a personal ride.',
    OverLimitAction.askApproval => 'An admin will be asked to approve this ride.',
    OverLimitAction.usePersonal => 'This ride will be paid from your own wallet',
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    return SangaCallout.info(
      lines: [
        for (final text in [...policy.reasonTexts(group: group), ?_consequence])
          SangaCalloutLine(icon: SangaAssets.shield, text: text),
      ],
    );
  }
}
