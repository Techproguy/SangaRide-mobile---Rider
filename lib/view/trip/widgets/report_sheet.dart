import 'package:flutter/material.dart';
import 'package:sanga_ride/core/copy/common_copy.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReportSheet extends StatefulWidget {
  const ReportSheet({
    super.key,
    required this.isReporting,
    required this.onReport,
    required this.onDismiss,
    required this.onSafety,
  });

  final bool isReporting;
  final ValueChanged<Set<TripIssue>> onReport;
  final VoidCallback onDismiss;
  final VoidCallback onSafety;

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  static final List<TripIssue> _issues = [
    TripIssue.unsafe,
    ...TripIssue.values.where((issue) => issue != TripIssue.unsafe),
  ];

  final Set<TripIssue> _selected = {};

  void _toggle(TripIssue issue, bool isChecked) {
    setState(() => isChecked ? _selected.add(issue) : _selected.remove(issue));
  }

  @override
  Widget build(BuildContext context) {
    return SangaSheetScroll(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(CommonCopy.reportIssue, style: SangaTextStyles.statusTitle)),
              SangaCircleButton.close(onPressed: widget.onDismiss),
            ],
          ),
          const SizedBox(height: SangaSpacing.md),
          for (final issue in _issues)
            SangaCheckRow.text(
              isChecked: _selected.contains(issue),
              onChanged: (isChecked) => _toggle(issue, isChecked),
              text: issue.label,
            ),
          const SizedBox(height: SangaSpacing.md),
          SangaSafetyChannelRow(
            icon: Icons.shield_outlined,
            title: 'Safety',
            subtitle: 'Get emergency help now',
            tone: SangaSafetyTone.danger,
            onTap: widget.onSafety,
          ),
          const SizedBox(height: SangaSpacing.lg),
          SangaButton.danger(
            label: 'Report and cancel',
            isLoading: widget.isReporting,
            onPressed: _selected.isEmpty ? null : () => widget.onReport({..._selected}),
          ),
          const SizedBox(height: SangaSpacing.sm),
          SangaButton.muted(label: 'I’ll check again', onPressed: widget.isReporting ? null : widget.onDismiss),
        ],
      ),
    );
  }
}
