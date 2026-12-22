import 'package:flutter/material.dart';
import 'package:sanga_ride/model/groups/group_models.dart';
import 'package:sanga_ride/view/groups/group_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ApprovalCard extends StatefulWidget {
  const ApprovalCard({
    super.key,
    required this.approval,
    required this.isDeciding,
    required this.isLocked,
    required this.onApprove,
    required this.onDecline,
    required this.onExpired,
  });

  final GroupApproval approval;
  final bool isDeciding;
  final bool isLocked;
  final VoidCallback onApprove;
  final VoidCallback onDecline;
  final VoidCallback onExpired;

  @override
  State<ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends State<ApprovalCard> {
  bool _isDeclining = false;

  void _decide({required bool approve}) {
    setState(() => _isDeclining = !approve);
    approve ? widget.onApprove() : widget.onDecline();
  }

  @override
  Widget build(BuildContext context) {
    final approval = widget.approval;
    final isDeciding = widget.isDeciding;
    final isLocked = widget.isLocked;
    final onExpired = widget.onExpired;
    final purpose = approval.purpose;
    return SangaListGroup(
      children: [
        Padding(
          padding: const EdgeInsets.all(SangaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SangaSpacing.md,
            children: [
              Text(GroupCopy.approvalLine(approval), style: SangaTextStyles.cardTitle),
              SangaRouteSummary(pickup: approval.pickup, dropoff: approval.dropoff),
              if (purpose != null) Text(GroupCopy.forPurpose(purpose), style: SangaTextStyles.cardSubtitle),
              Text(GroupCopy.fare(approval.fare), style: SangaTextStyles.cardValue),
              if (approval.expiresAt case final expiresAt?) _ExpiryLine(expiresAt: expiresAt, onExpired: onExpired),
              Row(
                spacing: SangaSpacing.sm,
                children: [
                  Expanded(
                    child: SangaButton.outline(
                      label: GroupCopy.decline,
                      size: SangaButtonSize.compact,
                      isLoading: isDeciding && _isDeclining,
                      onPressed: isLocked ? null : () => _decide(approve: false),
                    ),
                  ),
                  Expanded(
                    child: SangaButton.primary(
                      label: GroupCopy.approve,
                      size: SangaButtonSize.compact,
                      isLoading: isDeciding && !_isDeclining,
                      onPressed: isLocked ? null : () => _decide(approve: true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExpiryLine extends StatelessWidget {
  const _ExpiryLine({required this.expiresAt, required this.onExpired});

  final DateTime expiresAt;
  final VoidCallback onExpired;

  @override
  Widget build(BuildContext context) {
    return SangaCountdown.server(
      endsAt: expiresAt,
      onFinished: onExpired,
      builder: (context, remaining) => Text(
        remaining == Duration.zero ? GroupCopy.requestClosed : GroupCopy.approvalExpiry(remaining),
        style: SangaTextStyles.caption,
      ),
    );
  }
}
