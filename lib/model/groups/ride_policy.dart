import 'package:sanga_ride/model/groups/group_failure.dart';
import 'package:sanga_ride/model/groups/group_kind.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class RidePolicy {
  const RidePolicy({required this.inPolicy, this.reasons = const [], this.action, this.startHour, this.endHour});

  factory RidePolicy.fromJson(JsonReader json) {
    final action = json.strOrNull('action');
    return RidePolicy(
      inPolicy: json.boolOr('inPolicy', true),
      reasons: json.strings('reasons'),
      action: action == null ? null : OverLimitAction.fromCode(action),
      startHour: json.strOrNull('startHour'),
      endHour: json.strOrNull('endHour'),
    );
  }

  final bool inPolicy;
  final List<String> reasons;
  final OverLimitAction? action;
  final String? startHour;
  final String? endHour;

  List<GroupRideBlock> get blocks => [for (final reason in reasons) ?GroupRideBlock.tryFromCode(reason)];

  bool get blocksBooking => !inPolicy && action == OverLimitAction.block;

  bool get asksApproval => !inPolicy && action == OverLimitAction.askApproval;

  bool get usesOwnWallet => !inPolicy && action == OverLimitAction.usePersonal;

  List<String> reasonTexts({required String group}) {
    final texts = [for (final block in blocks) block.messageFor(group: group, startHour: startHour, endHour: endHour)];
    return texts.isEmpty ? ['This trip isn’t within $group’s ride rules.'] : texts;
  }
}
