import 'package:flutter/material.dart';
import 'package:sanga_ride/core/services/legal.dart';
import 'package:sanga_ride/view/verification/verification_copy.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show DiditCheck, DiditCheckState, DiditStage, KycPurpose;
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class IdentityCheckView extends StatelessWidget {
  const IdentityCheckView({
    super.key,
    required this.check,
    required this.onPassed,
    required this.fallback,
    this.isPage = false,
  });

  final DiditCheck check;
  final VoidCallback onPassed;
  final Widget fallback;
  final bool isPage;

  SangaDiditStatus _statusOf(DiditStage stage) => switch (stage) {
    DiditStage.idle || DiditStage.fallback => SangaDiditStatus.ready,
    DiditStage.starting => SangaDiditStatus.starting,
    DiditStage.checking => SangaDiditStatus.checking,
    DiditStage.approved => SangaDiditStatus.approved,
    DiditStage.inReview => SangaDiditStatus.inReview,
    DiditStage.declined => SangaDiditStatus.declined,
    DiditStage.failed => SangaDiditStatus.failed,
  };

  Widget _check(BuildContext context, DiditCheckState state) {
    final content = SangaDiditCheck(
      title: VerificationCopy.verifyYourIdentity,
      subtitle: VerificationCopy.verifyIdentitySubtitle,
      status: _statusOf(state.stage),
      reason: state.reason,
      isOffline: state.isOffline,
      onStart: () => check.start(KycPurpose.riderIdentity),
      onContinue: onPassed,
      onOpenPrivacy: () => openSangaLegal(context, SangaLegal.privacy),
    );
    if (!isPage) return content;
    return Scaffold(backgroundColor: SangaColors.surface, appBar: const SangaAppBar(), body: content);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DiditCheckState>(
      valueListenable: check.state,
      builder: (context, state, _) => state.stage == DiditStage.fallback ? fallback : _check(context, state),
    );
  }
}
