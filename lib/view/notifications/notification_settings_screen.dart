import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/account/notification_preferences_controller.dart';
import 'package:sanga_ride/controller/rider/account/receipt_email_controller.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/router/account_routes.dart';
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
  final _receipts = Get.find<ReceiptEmailController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.reload();
      _receipts.load();
    });
  }

  Widget _list(NotificationPreferencesLoaded state) {
    final categories = state.preferences.categories;
    return SangaRefreshList.children(
      onRefresh: _controller.reload,
      children: [
        if (state.isStale) SangaStaleNotice(onRetry: _controller.reload),
        _receiptEmails(),
        const SizedBox(height: SangaSpacing.md),
        if (categories.isEmpty)
          const SangaEmptyMessage(
            isPageBody: true,
            isCentered: true,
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

  // TODO(board #418): add the Offers and news switches per channel when the server sends the marketing category and the owner brings it back
  Widget _receiptEmails() {
    return Obx(() {
      final email = Get.find<UserController>().user?.email;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: SangaSpacing.sm,
        children: [
          const SangaSectionHeader(NotificationCopy.receiptsHeader),
          SangaListGroup(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md),
                child: SangaToggleRow(
                  leading: const SangaIconBadge(child: Icon(Icons.receipt_long_outlined)),
                  title: NotificationCopy.emailReceipts,
                  subtitle: email,
                  value: _receipts.isOn ?? false,
                  onChanged: _receipts.isOn == null || _receipts.isSaving ? null : _receipts.set,
                ),
              ),
            ],
          ),
          if (_receipts.hasFailed) SangaTextAction(label: SangaCommonCopy.tryAgain, onPressed: _receipts.load),
          if (email == null)
            SangaTextAction(
              label: NotificationCopy.addEmailForReceipts,
              onPressed: () {
                unawaited(context.push(AccountRoutes.profile));
              },
            ),
        ],
      );
    });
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
