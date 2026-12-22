import 'package:flutter/material.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum _SosPhase { activating, sending, active, failed }

class SosSheetView extends StatelessWidget {
  const SosSheetView({
    super.key,
    required this.state,
    required this.contactCount,
    required this.emergencyNumbers,
    required this.onCancel,
    required this.onRetry,
    required this.onCloseFailure,
    required this.onEnd,
    required this.onCallEmergency,
    required this.onOpenContacts,
    this.textLabel,
    this.onText,
  });

  final SosState state;
  final int contactCount;
  final List<EmergencyNumber> emergencyNumbers;
  final VoidCallback onCancel;
  final VoidCallback onRetry;
  final VoidCallback onCloseFailure;
  final VoidCallback onEnd;
  final ValueChanged<EmergencyNumber> onCallEmergency;
  final VoidCallback onOpenContacts;
  final String? textLabel;
  final VoidCallback? onText;

  _SosPhase get _phase => switch (state) {
    SosIdle() || SosActivating() => _SosPhase.activating,
    SosSending() => _SosPhase.sending,
    SosActive() || SosEnding() => _SosPhase.active,
    SosFailed() => _SosPhase.failed,
  };

  @override
  Widget build(BuildContext context) {
    return SangaMorph(value: _phase, alignment: Alignment.bottomCenter, child: _content());
  }

  Widget _content() => switch (state) {
    SosIdle() => const SizedBox.shrink(),
    SosActivating(:final startedAt, :final grace) => _activating(startedAt, grace),
    SosSending() => _sending(),
    SosActive(:final sos, :final hasPolled) => _active(sos, hasPolled: hasPolled, isEnding: false),
    SosEnding(:final sos, :final hasPolled) => _active(sos, hasPolled: hasPolled, isEnding: true),
    SosFailed(:final problem) => _failed(problem),
  };

  Widget _activating(DateTime startedAt, Duration grace) {
    return SangaSosSheetContent(
      title: 'Activating SOS',
      message: contactCount > 0
          ? 'We’re alerting your emergency contacts and the Sanga safety team'
          : 'We’re alerting the Sanga safety team',
      body: SangaSosProgress(startedAt: startedAt, duration: grace, semanticLabel: 'Activating SOS'),
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SangaSpacing.xs,
        children: [
          ..._callButtons(isEnabled: true),
          SangaButton.muted(label: 'Cancel SOS', onPressed: onCancel),
        ],
      ),
    );
  }

  Widget _sending() {
    return SangaSosSheetContent(
      title: 'Sending your SOS',
      message: 'Hang tight. We’re getting your alert out.',
      status: const SangaActivityIndicator(size: 32),
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SangaSpacing.xs,
        children: _callButtons(isEnabled: true),
      ),
    );
  }

  Widget _active(Sos sos, {required bool hasPolled, required bool isEnding}) {
    return SangaSosSheetContent(
      title: 'SOS active',
      message: sos.hasNotifiedContacts
          ? 'Your emergency contacts and the Sanga safety team have been notified'
          : 'The Sanga safety team has been notified',
      status: SangaElapsedTimer(since: sos.startedAt, serverOffset: sos.serverOffset),
      body: _channels(sos, hasPolled: hasPolled),
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SangaSpacing.xs,
        children: [
          ..._callButtons(isEnabled: !isEnding),
          SangaButton.muted(label: 'End SOS', isLoading: isEnding, onPressed: onEnd),
        ],
      ),
    );
  }

  List<Widget> _callButtons({required bool isEnabled, bool isUrgent = false}) => [
    for (final (index, entry) in emergencyNumbers.indexed)
      (isUrgent && index == 0 ? SangaButton.danger : SangaButton.outline)(
        label: entry.callLabel,
        onPressed: isEnabled ? () => onCallEmergency(entry) : null,
      ),
  ];

  String _locationSubtitle(Sos sos, {required bool hasPolled}) {
    if (sos.liveLocation) return 'Sharing in real time';
    return hasPolled ? 'We couldn’t get your location' : 'Starting…';
  }

  String _contactsSubtitle(Sos sos, {required bool hasPolled}) {
    if (sos.hasNotifiedContacts) return '${SangaPlural.count(sos.contactsNotified, 'contact')} notified';
    return !hasPolled && contactCount > 0 ? 'Notifying your contacts…' : 'No contacts to notify yet';
  }

  Widget _channels(Sos sos, {required bool hasPolled}) {
    return Column(
      spacing: SangaSpacing.sm,
      children: [
        SangaSafetyChannelRow(
          icon: Icons.share_location_rounded,
          title: 'Live location sharing',
          subtitle: _locationSubtitle(sos, hasPolled: hasPolled),
          tone: sos.liveLocation ? SangaSafetyTone.success : SangaSafetyTone.primary,
        ),
        SangaSafetyChannelRow(
          icon: Icons.person_rounded,
          title: 'Emergency contacts',
          subtitle: _contactsSubtitle(sos, hasPolled: hasPolled),
          onTap: onOpenContacts,
        ),
        SangaSafetyChannelRow(
          icon: Icons.shield_rounded,
          title: 'Sanga safety team',
          subtitle: switch (sos.safetyTeam) {
            SafetyTeamStatus.alerted => 'Alerted',
            SafetyTeamStatus.monitoring => 'Alerted and monitoring',
          },
        ),
      ],
    );
  }

  Widget _failed(SafetyProblem problem) {
    return SangaSosSheetContent(
      title: 'We couldn’t send your SOS',
      message: problem.message,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SangaSpacing.xs,
        children: [
          ..._callButtons(isEnabled: true, isUrgent: true),
          if (textLabel case final label?) SangaButton.outline(label: label, onPressed: onText),
          SangaButton.outline(label: 'Send SOS again', onPressed: onRetry),
          SangaButton.muted(label: 'Close', onPressed: onCloseFailure),
        ],
      ),
    );
  }
}
