import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/account/notification_preferences_controller.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/notifications/notification_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  final _controller = Get.find<NotificationPreferencesController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.reload();
    });
  }

  Widget _list(NotificationPreferencesLoaded state) {
    final categories = state.preferences.categories;
    return SangaRefreshList.children(
      onRefresh: _controller.reload,
      children: [
        if (state.isStale) SangaStaleNotice(onRetry: _controller.reload),
        if (categories.isEmpty)
          const SangaEmptyMessage(
            isPageBody: true,
            icon: Icons.notifications_none_rounded,
            title: NotificationCopy.settingsEmpty,
            message: NotificationCopy.settingsEmptyMessage,
          )
        else ...[
          const Text(NotificationCopy.settingsIntro, style: SangaTextStyles.cardSubtitle),
          const SizedBox(height: SangaSpacing.md),
          SangaListGroup(
            children: [
              for (final category in categories)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md),
                  child: SangaToggleRow(
                    leading: SangaIconBadge(child: Icon(NotificationKind.fromType(category.key).icon)),
                    title: category.label,
                    value: category.isOn,
                    onChanged: state.isSaving ? null : (value) => _controller.toggle(category.key, value),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SangaSystemUi.onLight,
      child: Scaffold(
        appBar: const SangaAppBar(title: NotificationCopy.settingsTitle),
        body: Obx(() {
          final state = _controller.state;
          return switch (state) {
            NotificationPreferencesLoading() => const Padding(
              padding: EdgeInsets.all(SangaSpacing.gutter),
              child: SangaSkeleton.list(count: 4, height: 64),
            ),
            NotificationPreferencesFailed(:final problem) => Padding(
              padding: const EdgeInsets.all(SangaSpacing.gutter),
              child: SangaFailureMessage(
                title: NotificationCopy.settingsLoadFailed,
                message: problem.message,
                onRetry: _controller.retry,
              ),
            ),
            NotificationPreferencesLoaded() => _list(state),
          };
        }),
      ),
    );
  }
}
