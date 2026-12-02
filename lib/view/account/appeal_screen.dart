import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/account/appeal_controller.dart';
import 'package:sanga_ride/core/router/support_routes.dart';
import 'package:sanga_ride/model/account/appeal.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride/view/delivery/send/widgets/photo_source_sheet.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class AppealScreen extends StatefulWidget {
  const AppealScreen({super.key});

  @override
  State<AppealScreen> createState() => _AppealScreenState();
}

class _AppealScreenState extends State<AppealScreen> {
  final _controller = Get.find<AppealController>();
  final _message = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.load());
    });
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final isSent = await _controller.submit(_message.text);
    if (!isSent || !mounted) return;
    _message.clear();
    SangaToast.show(RestrictionCopy.appealSent, tone: SangaToastTone.success);
  }

  Future<void> _pickPhoto() async {
    final source = await showPhotoSourceSheet(context, title: RestrictionCopy.appealAddPhoto);
    if (source == null || !mounted) return;
    await _controller.attach(source);
  }

  Widget _status(Appeal appeal) {
    final when = appeal.createdAt;
    return SangaListGroup(
      children: [
        SangaListRow.badge(
          icon: Icons.gavel_rounded,
          title: appeal.status.label,
          subtitle: when == null ? appeal.status.message : '${appeal.status.message} ${TimeFormat.ago(when)}',
          trailing: null,
          onTap: null,
        ),
      ],
    );
  }

  Widget _photoRow(AppealPhoto? photo, bool isBusy) {
    final title = switch (photo) {
      null => RestrictionCopy.appealAddPhoto,
      AppealPhoto(isUploading: true) => 'Adding your photo',
      AppealPhoto(hasFailed: true) => RestrictionCopy.appealPhotoFailed,
      _ => 'Photo added',
    };
    final subtitle = photo == null || photo.isUploading ? null : RestrictionCopy.appealChangePhoto;
    return SangaListGroup(
      children: [
        SangaListRow.badge(
          icon: Icons.photo_camera_outlined,
          title: title,
          subtitle: subtitle,
          onTap: isBusy || (photo?.isUploading ?? false) ? null : _pickPhoto,
        ),
        if (photo != null && !photo.isUploading)
          SangaListRow.badge(
            icon: Icons.delete_outline_rounded,
            title: RestrictionCopy.appealRemovePhoto,
            onTap: () => unawaited(_controller.removePhoto()),
            trailing: null,
          ),
      ],
    );
  }

  Widget _form(AppealReady state, AppealPhoto? photo) {
    final restriction = _controller.restriction;
    final reason = restriction?.reason;
    final deadline = restriction?.appealDeadline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(RestrictionCopy.appealIntro, style: SangaTextStyles.cardSubtitle),
        if (deadline != null)
          Text(
            RestrictionCopy.appealUntil(TimeFormat.date(deadline)),
            style: SangaTextStyles.cardSubtitle.copyWith(color: SangaColors.textSecondary),
          ),
        if (reason != null) ...[
          const SizedBox(height: SangaSpacing.lg),
          const SangaFieldLabel(RestrictionCopy.appealReasonLabel),
          const SizedBox(height: SangaSpacing.xs),
          Text(reason, style: SangaTextStyles.cardSubtitle),
        ],
        const SizedBox(height: SangaSpacing.lg),
        SangaTextArea(
          label: RestrictionCopy.appealMessageLabel,
          controller: _message,
          maxLength: AppealController.maxMessageLength,
          isEnabled: !state.isSubmitting,
        ),
        const SizedBox(height: SangaSpacing.md),
        _photoRow(photo, state.isSubmitting),
        if (state.problem != null) ...[const SizedBox(height: SangaSpacing.md), SangaNotice(message: state.problem!)],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _controller.state;
      final photo = _controller.photo;
      return switch (state) {
        AppealLoading() => const SangaPageLayout(
          title: RestrictionCopy.appealTitle,
          children: [SangaSkeleton.list(count: 2, height: 72)],
        ),
        AppealFailed(:final message) => SangaPageLayout(
          title: RestrictionCopy.appealTitle,
          children: [
            SangaFailureMessage(title: RestrictionCopy.appealLoadFailed, message: message, onRetry: _controller.load),
          ],
        ),
        AppealReady(:final latest, :final isSubmitting) => SangaPageLayout(
          title: RestrictionCopy.appealTitle,
          footer: state.canSubmit && !_controller.isWindowClosed
              ? SangaButton.primary(label: RestrictionCopy.appealSend, isLoading: isSubmitting, onPressed: _submit)
              : SangaButton.outline(
                  label: RestrictionCopy.support,
                  onPressed: () => unawaited(context.push(SupportRoutes.contact)),
                ),
          children: [
            if (latest != null) ...[
              const SangaFieldLabel(RestrictionCopy.appealStatusTitle),
              const SizedBox(height: SangaSpacing.xs),
              _status(latest),
              const SizedBox(height: SangaSpacing.xl),
            ],
            if (state.canSubmit && _controller.isWindowClosed)
              const SangaNotice(message: RestrictionCopy.appealWindowClosed, tone: SangaTone.warning),
            if (state.canSubmit && !_controller.isWindowClosed) _form(state, photo),
          ],
        ),
      };
    });
  }
}
