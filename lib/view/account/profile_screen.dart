import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/account/account_controller.dart';
import 'package:sanga_ride/core/copy/common_copy.dart';
import 'package:sanga_ride/core/router/account_routes.dart';
import 'package:sanga_ride/core/services/permission_center.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/account/account_copy.dart';
import 'package:sanga_ride/view/account/widgets/account_image.dart';
import 'package:sanga_ride/view/account/widgets/profile_edit_sheet.dart';
import 'package:sanga_ride/view/delivery/send/widgets/photo_source_sheet.dart';
import 'package:sanga_ride/view/wallet/widgets/wallet_page.dart';
import 'package:sanga_ride/view/widgets/feedback/refresh_feedback.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _controller = Get.find<AccountController>();
  bool _isLoggingOut = false;
  bool? _pendingWaiver;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.load());
    });
  }

  Future<void> _changePhoto() async {
    final source = await showPhotoSourceSheet(context, title: SangaAccountCopy.changeYourPhoto);
    if (source == null || !mounted) return;
    if (source == PhotoSource.camera) {
      final access = await Get.find<PermissionCenter>().prime(PermissionKind.camera, context);
      if (!mounted) return;
      if (!access.isUsable) {
        if (access.needsSettings) _controller.denyPhoto(source);
        return;
      }
    }
    await _controller.changePhoto(source);
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;
    final isConfirmed = await showSangaPromptSheet(
      isFrosted: true,
      context: context,
      icon: Icons.logout_rounded,
      title: SangaAccountCopy.logOutTitle,
      message: SangaAccountCopy.logOutMessage,
      actionLabel: SangaAccountCopy.logOutAction,
      dismissLabel: SangaAccountCopy.stayLoggedIn,
    );
    if (!isConfirmed || !mounted) return;
    setState(() => _isLoggingOut = true);
    await _controller.logout();
    if (mounted) setState(() => _isLoggingOut = false);
  }

  Widget _header(AccountLoaded state) {
    final account = state.account;
    final rating = account.shownRating;
    return Column(
      spacing: SangaSpacing.xs,
      children: [
        SangaPhotoEditor(
          name: account.fullName,
          image: accountImageOf(account.photoUrl),
          isUploading: state.isUploadingPhoto,
          onEdit: _changePhoto,
        ),
        const SizedBox(height: SangaSpacing.xs),
        Text(account.fullName, textAlign: TextAlign.center, style: SangaTextStyles.title),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: SangaSpacing.sm,
          children: [
            if (rating != null) SangaStarRating(rating: rating, size: 15),
            Flexible(
              child: Text(
                [if (rating == null) 'New', AccountCopy.tripsLine(account)].join(' · '),
                style: SangaTextStyles.body,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _photoNotice(AccountLoaded state) {
    final problem = state.photoProblem;
    if (problem == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: SangaSpacing.md),
      child: Column(
        spacing: SangaSpacing.sm,
        children: [
          SangaNotice(message: problem.message),
          if (problem.opensSettings)
            SangaButton.outline(
              label: CommonCopy.openSettings,
              size: SangaButtonSize.compact,
              onPressed: Get.find<PermissionCenter>().openSettings,
            ),
          if (state.hasPendingPhoto)
            SangaButton.outline(
              label: SangaCommonCopy.tryAgain,
              size: SangaButtonSize.compact,
              onPressed: () => unawaited(_controller.retryPhoto()),
            ),
        ],
      ),
    );
  }

  Widget _fields(Account account) {
    final email = account.email;
    final birthday = account.dateOfBirth;
    return Column(
      spacing: SangaSpacing.sm,
      children: [
        SangaProfileFieldTile(
          label: SangaAccountCopy.fullName,
          value: account.fullName,
          onTap: () => showProfileEditSheet(context, field: ProfileField.name, account: account),
        ),
        SangaProfileFieldTile(
          label: SangaAccountCopy.phoneNumber,
          value: SangaPhoneNumber.international(account.phone),
          onTap: () => context.push(AccountRoutes.phone),
        ),
        SangaProfileFieldTile(
          label: AccountCopy.email,
          value: email ?? SangaAccountCopy.addEmail,
          isEmpty: email == null,
          onTap: () => showProfileEditSheet(context, field: ProfileField.email, account: account),
        ),
        SangaProfileFieldTile(
          label: SangaAccountCopy.dateOfBirth,
          value: birthday == null ? SangaAccountCopy.addBirthday : TimeFormat.longDate(birthday),
          isEmpty: birthday == null,
          icon: Icons.calendar_month_rounded,
          onTap: () => showProfileEditSheet(context, field: ProfileField.birthday, account: account),
        ),
      ],
    );
  }

  Future<void> _setWaiver(bool isOn) async {
    if (_pendingWaiver != null) return;
    setState(() => _pendingWaiver = isOn);
    final problem = await _controller.saveWaitFeeWaiver(isOn);
    if (!mounted) return;
    setState(() => _pendingWaiver = null);
    if (problem != null) SangaToast.show(problem.message, tone: SangaToastTone.error);
  }

  // TODO(board #328): add the animal rebook and wait fee waiver terms when the policy text ships and the owner brings it back
  Widget _accessibility(Account account) {
    return SangaListSection(
      title: AccountCopy.accessibilitySection,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: SangaSpacing.md),
          child: SangaToggleRow(
            leading: const SangaIconBadge(child: Icon(Icons.accessible_rounded)),
            title: AccountCopy.extraTimeTitle,
            subtitle: AccountCopy.extraTimeConsent,
            value: _pendingWaiver ?? account.waitFeeWaiver,
            onChanged: _pendingWaiver == null ? _setWaiver : null,
          ),
        ),
      ],
    );
  }

  Widget _accountActions() {
    return SangaListSection(
      title: SangaAccountCopy.accountSection,
      children: [
        SangaListRow.action(
          icon: Icons.logout_rounded,
          title: SangaAccountCopy.logOut,
          trailing: _isLoggingOut ? SangaListRow.spinner : null,
          onTap: _isLoggingOut ? null : _logout,
        ),
        SangaListRow.action(
          icon: Icons.delete_outline_rounded,
          title: SangaAccountCopy.deleteAccount,
          subtitle: AccountCopy.removedAfterGraceWindow,
          trailing: SangaListRow.chevron,
          isDestructive: true,
          onTap: () => context.push(AccountRoutes.delete),
        ),
      ],
    );
  }

  List<Widget> _loaded(AccountLoaded state) {
    final account = state.account;
    return [
      _header(state),
      _photoNotice(state),
      const SizedBox(height: SangaSpacing.xl),
      _fields(account),
      const SizedBox(height: SangaSpacing.lg),
      Text(AccountCopy.memberLine(account), textAlign: TextAlign.center, style: SangaTextStyles.caption),
      const SizedBox(height: SangaSpacing.xl),
      _accessibility(account),
      const SizedBox(height: SangaSpacing.xl),
      _accountActions(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _controller.state;
      return WalletPage(
        title: SangaAccountCopy.profile,
        body: SangaRefreshList.children(
          onRefresh: () => refreshWithFeedback(_controller.refreshContent),
          children: [
            switch (state) {
              AccountLoading() => const SangaSkeleton.heights([96, 24, 56, 56, 56, 56]),
              AccountFailed(:final problem) => SangaFailureMessage(
                message: problem.message,
                onRetry: _controller.retry,
              ),
              AccountLoaded() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _loaded(state)),
            },
          ],
        ),
      );
    });
  }
}
