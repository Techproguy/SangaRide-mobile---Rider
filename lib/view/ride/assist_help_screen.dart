import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/core/services/auth_config.dart';
import 'package:sanga_ride/core/services/rider_config.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/assist_copy.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class AssistHelpScreen extends StatefulWidget {
  const AssistHelpScreen({super.key});

  @override
  State<AssistHelpScreen> createState() => _AssistHelpScreenState();
}

class _AssistHelpScreenState extends State<AssistHelpScreen> {
  static const int _noteLimit = 200;
  static const int _skeletonCount = 4;
  // TODO(board #328): drop the built in extra minutes when assistNeeds items send extraMinutes[]
  static const List<int> _builtInExtraMinutes = [5, 10, 15];

  final _ride = Get.find<RideRequestController>();
  late final _note = TextEditingController(text: _ride.assistance?.note ?? '');
  late final Set<String> _needs = {...?_ride.assistance?.needs};
  late int? _extraMinutes = _ride.assistance?.extraPickupMinutes;
  late bool _consent = _ride.assistance != null;
  late bool _remember = _ride.assistance?.remember ?? false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (RiderConfig.ridePreferences.value.assistNeeds.isEmpty) unawaited(_reload());
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _isLoading = true);
    await AuthConfig.loadServerConfig(Get.find<ApiService>());
    if (mounted) setState(() => _isLoading = false);
  }

  List<int> _minutesOf(AssistNeed need) => need.extraMinutes.isEmpty ? _builtInExtraMinutes : need.extraMinutes;

  void _toggle(AssistNeed need) {
    setState(() {
      if (!_needs.remove(need.code)) _needs.add(need.code);
      _extraMinutes = need.isExtraTime && _needs.contains(need.code) ? _minutesOf(need).first : _extraMinutes;
    });
  }

  void _continue(RidePreferenceOptions options) {
    final note = _note.text.trim();
    final extra = options.assistNeeds.where((need) => need.isExtraTime && _needs.contains(need.code)).firstOrNull;
    _ride.setAssistance(
      AssistRequest(
        needs: _needs.toList(),
        extraPickupMinutes: extra == null ? null : _extraMinutes,
        note: note.isEmpty ? null : note,
        remember: _remember,
      ),
    );
    context.push(SangaRoutes.ridePreferences);
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: AssistCopy.helpTitle,
      footer: Obx(() {
        final options = RiderConfig.ridePreferences.value;
        return SangaButton.primary(
          label: 'Continue',
          onPressed: options.assistNeeds.isEmpty || !_consent ? null : () => _continue(options),
        );
      }),
      children: [
        Obx(() {
          final options = RiderConfig.ridePreferences.value;
          return RideOptionAsyncState(
            isLoading: _isLoading,
            hasFailed: options.assistNeeds.isEmpty,
            errorTitle: AssistCopy.loadFailedTitle,
            failureMessage: SangaCommonCopy.serverTrouble,
            onRetry: _reload,
            skeletonCount: _skeletonCount,
            builder: (context) => _form(options),
          );
        }),
      ],
    );
  }

  Widget _form(RidePreferenceOptions options) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        for (final need in options.assistNeeds) ...[
          SangaOptionCard(
            leading: const SangaIconBadge(child: Icon(Icons.accessibility_new_rounded)),
            title: need.label,
            isSelected: _needs.contains(need.code),
            isMultiSelect: true,
            onTap: () => _toggle(need),
          ),
          if (need.isExtraTime && _needs.contains(need.code))
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: SangaSpacing.xs,
              children: [
                const Text(AssistCopy.extraTimeLabel, style: SangaTextStyles.caption),
                SangaChoiceChips<int>(
                  options: [
                    for (final minutes in _minutesOf(need))
                      SangaSelectOption(minutes, AssistCopy.extraMinutes(minutes)),
                  ],
                  value: _extraMinutes,
                  onChanged: (minutes) => setState(() => _extraMinutes = minutes),
                ),
              ],
            ),
        ],
        SangaTextArea(
          label: AssistCopy.noteLabel,
          hintText: AssistCopy.noteHint,
          controller: _note,
          maxLength: _noteLimit,
          minLines: 3,
        ),
        const SangaNotice(message: AssistCopy.scope, tone: SangaTone.neutral, icon: Icons.info_outline_rounded),
        SangaCheckRow.text(
          isChecked: _consent,
          onChanged: (value) => setState(() => _consent = value),
          text: AssistCopy.consent,
        ),
        SangaToggleRow(
          leading: const SangaIconBadge(child: Icon(Icons.bookmark_border_rounded)),
          title: AssistCopy.remember,
          value: _remember,
          onChanged: (value) => setState(() => _remember = value),
        ),
        const Text(AssistCopy.consentNote, style: SangaTextStyles.caption),
      ],
    );
  }
}
