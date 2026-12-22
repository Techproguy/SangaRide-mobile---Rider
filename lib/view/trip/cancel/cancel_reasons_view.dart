import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/cancel/widgets/cancel_copy.dart';
import 'package:sanga_ride/view/trip/cancel/widgets/cancel_fee_notice.dart';
import 'package:sanga_ride/view/trip/cancel/widgets/cancel_reason_row.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class CancelReasonsView extends StatefulWidget {
  const CancelReasonsView({
    super.key,
    required this.copy,
    required this.reasons,
    required this.reason,
    required this.note,
    required this.canContinue,
    required this.isLoading,
    required this.onSelect,
    required this.onNote,
    required this.onContinue,
    required this.onKeep,
    this.preview,
  });

  final CancelCopy copy;
  final List<CancelReason> reasons;
  final CancelReason? reason;
  final String note;
  final bool canContinue;
  final bool isLoading;
  final ValueChanged<CancelReason> onSelect;
  final ValueChanged<String> onNote;
  final VoidCallback onContinue;
  final VoidCallback onKeep;
  final CancellationReview? preview;

  @override
  State<CancelReasonsView> createState() => _CancelReasonsViewState();
}

class _CancelReasonsViewState extends State<CancelReasonsView> {
  late final _note = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reason = widget.reason;
    return SangaPageLayout(
      title: widget.copy.title,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: SangaSpacing.sm,
        children: [
          SangaButton.primary(
            label: SangaAuthCopy.continueLabel,
            isLoading: widget.isLoading,
            onPressed: widget.canContinue ? widget.onContinue : null,
          ),
          SangaButton.muted(label: widget.copy.keepLabel, onPressed: widget.isLoading ? null : widget.onKeep),
        ],
      ),
      children: [
        if (widget.preview case final preview?) ...[
          CancelFeeNotice(review: preview, isBeforeReason: true),
          const SizedBox(height: SangaSpacing.md),
        ],
        const SangaSectionHeader(CancelCopy.whyCancelling),
        const SizedBox(height: SangaSpacing.sm),
        SangaListGroup(
          children: [
            for (final option in widget.reasons)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md),
                child: CancelReasonRow(
                  reason: option,
                  isSelected: option == reason,
                  onTap: () => widget.onSelect(option),
                ),
              ),
          ],
        ),
        if (reason != null && reason.needsNote) ...[
          const SizedBox(height: SangaSpacing.md),
          SangaTextArea(
            label: CancelCopy.tellUsWhatHappened,
            controller: _note,
            hintText: CancelCopy.fewWordsIsPlenty,
            maxLength: CancelReason.maxNoteLength,
            onChanged: widget.onNote,
          ).sangaAnimate((animate) => animate.fadeIn(duration: SangaMotion.quick, curve: SangaMotion.fadeCurve)),
        ],
      ],
    );
  }
}
