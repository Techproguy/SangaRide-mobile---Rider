import 'package:flutter/material.dart';
import 'package:sanga_ride/controller/rider/groups/group_controller.dart';
import 'package:sanga_ride/core/format/number_formats.dart';
import 'package:sanga_ride/model/groups/group_models.dart';
import 'package:sanga_ride/view/groups/group_copy.dart';
import 'package:sanga_ride/view/groups/member/member_setting_page.dart';
import 'package:sanga_ride/view/groups/widgets/group_member_gate.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class MemberSpendingScreen extends StatelessWidget {
  const MemberSpendingScreen({super.key, required this.groupId, required this.memberId});

  final String groupId;
  final String memberId;

  @override
  Widget build(BuildContext context) {
    return GroupMemberGate(
      groupId: groupId,
      memberId: memberId,
      title: GroupCopy.spendingLimitTitle,
      builder: (context, group, detail, member) => _Form(group: group, member: member),
    );
  }
}

class _Form extends StatefulWidget {
  const _Form({required this.group, required this.member});

  final GroupController group;
  final GroupMember member;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final GroupMember _base;
  static const int maxDigits = 8;

  final _amount = TextEditingController();
  late bool _hasLimit = widget.member.limits.monthlySpend != null;
  late Money? _value = widget.member.limits.monthlySpend;
  late OverLimitAction _action = widget.member.limits.overLimit;
  bool _hasEdited = false;

  @override
  void initState() {
    super.initState();
    _base = widget.member;
    final current = _value;
    if (current != null) _amount.text = NumberFormats.groupedWhole(current);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String? get _error {
    final value = _value;
    if (!_hasLimit || !_hasEdited) return null;
    if (value == null || value < MemberLimits.minimumMonthlySpend) {
      return GroupCopy.setAtLeast(MemberLimits.minimumMonthlySpend);
    }
    return null;
  }

  bool get _canSave => !_hasLimit || ((_value ?? Money.zero()) >= MemberLimits.minimumMonthlySpend);

  void _save() {
    saveMemberPatch(
      context: context,
      group: widget.group,
      member: _base,
      patch: MemberPatch(
        limits: _base.limits.copyWith(monthlySpend: () => _hasLimit ? _value : null, overLimit: _action),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.member;
    final name = member.firstName;
    return MemberSettingPage(
      title: GroupCopy.spendingLimitTitle,
      group: widget.group,
      member: member,
      onSave: _save,
      canSave: _canSave,
      children: [
        SangaListGroup(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md),
              child: SangaToggleRow(
                leading: const SangaIconBadge(child: Icon(Icons.payments_outlined)),
                title: GroupCopy.setMonthlyLimit,
                subtitle: GroupCopy.spendComfort(name),
                value: _hasLimit,
                onChanged: (value) => setState(() => _hasLimit = value),
              ),
            ),
            if (_hasLimit)
              Padding(
                padding: const EdgeInsets.all(SangaSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: SangaSpacing.xs,
                  children: [
                    SangaMoneyField(
                      controller: _amount,
                      hintText: GroupCopy.enterAmount,
                      maxDigits: maxDigits,
                      errorText: _error,
                      onChanged: (value) => setState(() {
                        _value = NumberFormats.moneyOf(value);
                        _hasEdited = true;
                      }),
                    ),
                    Text(GroupCopy.spentThisMonth(member.monthSpent), style: SangaTextStyles.caption),
                  ],
                ),
              ),
          ],
        ),
        if (_hasLimit)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SangaSpacing.sm,
            children: [
              const SangaSectionHeader(GroupCopy.overLimitHeading),
              for (final action in OverLimitAction.values)
                SangaOptionCard(
                  leading: SangaIconBadge(child: Icon(GroupCopy.overLimitIcon(action))),
                  title: GroupCopy.overLimitTitle(action),
                  subtitle: GroupCopy.overLimitBody(action, name),
                  isSelected: action == _action,
                  onTap: () => setState(() => _action = action),
                ),
            ],
          ),
      ],
    );
  }
}
