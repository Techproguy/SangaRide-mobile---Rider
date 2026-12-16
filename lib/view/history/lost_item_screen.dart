import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/controller/rider/trip/live_problem.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/router/support_routes.dart';
import 'package:sanga_ride/model/history/lost_item.dart';
import 'package:sanga_ride/view/history/lost_item_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class LostItemScreen extends StatefulWidget {
  const LostItemScreen({super.key, required this.rideId});

  final String rideId;

  @override
  State<LostItemScreen> createState() => _LostItemScreenState();
}

class _LostItemScreenState extends State<LostItemScreen> {
  final _history = Get.find<RideHistoryController>();
  final _description = TextEditingController();
  late final TextEditingController _phone = TextEditingController(text: _ownPhone());

  bool _isSubmitting = false;
  bool _hasTriedSubmit = false;
  String? _descriptionError;
  String? _phoneError;
  String? _formError;

  static String _ownPhone() {
    final phone = Get.isRegistered<UserController>() ? Get.find<UserController>().user?.phone : null;
    if (phone == null) return '';
    final normalized = LostItemRules.normalizePhone(phone);
    return LostItemRules.e164.hasMatch(normalized) ? normalized : '';
  }

  @override
  void dispose() {
    _description.dispose();
    _phone.dispose();
    super.dispose();
  }

  // TODO(board #418): add up to 3 photos to the report when the upload purpose for lost items is confirmed
  LostItemDraft get _draft => LostItemDraft(description: _description.text, contactPhone: _phone.text);

  void _validate() {
    final draft = _draft;
    setState(() {
      _descriptionError = draft.descriptionError?.message;
      _phoneError = draft.phoneError?.message;
      _formError = null;
    });
  }

  void _onChanged(String _) {
    if (_hasTriedSubmit) _validate();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    _hasTriedSubmit = true;
    _validate();
    final draft = _draft;
    if (!draft.isValid) return;
    setState(() => _isSubmitting = true);
    final outcome = await _history.reportLostItem(widget.rideId, draft);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    switch (outcome) {
      case LostItemReported(:final report):
        await _finish(
          status: SangaStatus.success,
          title: LostItemCopy.reportedTitle,
          message: LostItemCopy.reportedMessage(report.reference),
          issueId: report.issueId,
        );
      case LostItemAlreadyReported(:final issueId):
        await _finish(
          status: SangaStatus.caution,
          title: LostItemCopy.alreadyReportedTitle,
          message: LostItemCopy.alreadyReportedMessage,
          issueId: issueId,
        );
      case LostItemInvalid(:final description, :final contactPhone, :final other):
        setState(() {
          _descriptionError = description;
          _phoneError = contactPhone;
          _formError = description == null && contactPhone == null
              ? other ?? SangaCommonCopy.detailsDontLookRight
              : null;
        });
      case LostItemOffline():
        LiveProblem.toastOffline();
      case LostItemFailed(:final message):
        SangaToast.show(message, tone: SangaToastTone.error);
    }
  }

  Future<void> _finish({
    required SangaStatus status,
    required String title,
    required String message,
    required String? issueId,
  }) async {
    final wantsCase = await showSangaStatusSheet(
      isFrosted: true,
      context: context,
      status: status,
      title: title,
      message: message,
      actionLabel: issueId == null ? LostItemCopy.done : LostItemCopy.viewCase,
      secondaryLabel: issueId == null ? null : LostItemCopy.done,
    );
    if (!mounted) return;
    if (wantsCase && issueId != null) {
      context.pushReplacement(SupportRoutes.ticketOf(issueId));
    } else {
      context.pop();
    }
  }

  Widget _error(String message) => Text(message, style: SangaTextStyles.caption.copyWith(color: SangaColors.danger));

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: LostItemCopy.screenTitle,
      subtitle: LostItemCopy.screenSubtitle,
      footer: SangaButton.primary(label: LostItemCopy.submit, isLoading: _isSubmitting, onPressed: _submit),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SangaSpacing.sm,
          children: [
            SangaTextArea(
              label: LostItemCopy.descriptionLabel,
              hintText: LostItemCopy.descriptionHint,
              controller: _description,
              maxLength: LostItemRules.maxDescription,
              minLines: 4,
              isRequired: true,
              isEnabled: !_isSubmitting,
              onChanged: _onChanged,
            ),
            if (_descriptionError case final message?) _error(message),
            const SizedBox(height: SangaSpacing.md),
            SangaTextField(
              label: LostItemCopy.phoneLabel,
              hintText: LostItemCopy.phoneHint,
              controller: _phone,
              errorText: _phoneError,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              autofillHints: const [AutofillHints.telephoneNumber],
              onChanged: _onChanged,
            ),
            if (_formError case final message?) SangaNotice(message: message),
          ],
        ),
      ],
    );
  }
}
