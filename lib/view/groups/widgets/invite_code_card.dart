import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sanga_ride/model/groups/group_models.dart';
import 'package:sanga_ride/view/groups/group_copy.dart';
import 'package:sanga_ride/view/groups/widgets/invite_code_format.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class InviteCodeCard extends StatefulWidget {
  const InviteCodeCard({
    super.key,
    required this.kind,
    required this.groupName,
    required this.code,
    required this.onCopied,
    required this.onRetry,
  });

  final GroupKind kind;
  final String groupName;
  final String code;
  final VoidCallback onCopied;
  final Future<GroupFailure?> Function() onRetry;

  @override
  State<InviteCodeCard> createState() => _InviteCodeCardState();
}

class _InviteCodeCardState extends State<InviteCodeCard> {
  bool _isGettingCode = false;

  Future<void> _getCode() async {
    setState(() => _isGettingCode = true);
    final failure = await widget.onRetry();
    if (!mounted) return;
    setState(() => _isGettingCode = false);
    if (failure != null) SangaToast.show(GroupCopy.failureText(failure), tone: SangaToastTone.error);
  }

  @override
  Widget build(BuildContext context) {
    final InviteCodeCard(:kind, :groupName, :code, :onCopied) = widget;
    final shareText = GroupCopy.shareText(kind: kind, groupName: groupName, formattedCode: InviteCode.display(code));
    return SangaSectionCard(
      title: GroupCopy.shareYourCode,
      subtitle: GroupCopy.anyoneCanAsk(groupName),
      children: [
        Padding(
          padding: const EdgeInsets.all(SangaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SangaSpacing.md,
            children: code.isEmpty
                ? [SangaButton.outline(label: GroupCopy.getCode, isLoading: _isGettingCode, onPressed: _getCode)]
                : [
                    Text(
                      InviteCode.display(code),
                      textAlign: TextAlign.center,
                      style: SangaTextStyles.display.copyWith(color: SangaColors.primary, letterSpacing: 4),
                    ),
                    Row(
                      spacing: SangaSpacing.sm,
                      children: [
                        Expanded(
                          child: SangaButton.outline(
                            label: GroupCopy.copy,
                            size: SangaButtonSize.compact,
                            onPressed: onCopied,
                          ),
                        ),
                        Expanded(
                          child: SangaButton.outline(
                            label: GroupCopy.share,
                            size: SangaButtonSize.compact,
                            onPressed: () => SharePlus.instance.share(ShareParams(text: shareText)),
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
