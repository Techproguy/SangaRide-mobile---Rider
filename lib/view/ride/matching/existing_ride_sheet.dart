import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<List<String>?> showExistingRideSheet(BuildContext context, MatchFailure reason) => showSangaSheet<List<String>>(
  isFrosted: true,
  context: context,
  builder: (_) => _ExistingRideContent(reason: reason),
);

class _ExistingRideContent extends StatefulWidget {
  const _ExistingRideContent({required this.reason});

  final MatchFailure reason;

  @override
  State<_ExistingRideContent> createState() => _ExistingRideContentState();
}

class _ExistingRideContentState extends State<_ExistingRideContent> {
  bool _isOpening = false;

  Future<void> _open() async {
    setState(() => _isOpening = true);
    final stack = await Get.find<SessionRestore>().retry();
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pop(stack ?? const [SangaRoutes.home]);
    } else {
      setState(() => _isOpening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SangaStatusContent(
      status: SangaStatus.caution,
      title: widget.reason.title,
      message: widget.reason.message,
      action: SangaButton.primary(label: 'Show me', isLoading: _isOpening, onPressed: _open),
    );
  }
}
