import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/rider_sign_up_controller.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/services/legal.dart';
import 'package:sanga_ride/view/auth/widgets/leave_sign_up.dart';
import 'package:sanga_ride/view/auth/widgets/sign_up_error_notice.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride/view/auth/sign_up_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class AboutYouStep extends StatefulWidget {
  const AboutYouStep({super.key, required this.onSaved});

  final VoidCallback onSaved;

  @override
  State<AboutYouStep> createState() => _AboutYouStepState();
}

class _AboutYouStepState extends State<AboutYouStep> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _signUp = Get.find<RiderSignUpController>();
  final _email = TextEditingController();
  final _referral = TextEditingController();
  late final _terms = TapGestureRecognizer()..onTap = () => openSangaLegal(context, SangaLegal.terms);
  late final _privacy = TapGestureRecognizer()..onTap = () => openSangaLegal(context, SangaLegal.privacy);
  DateTime? _birthday;
  String? _emailError;
  String? _birthdayError;
  var _hasAgreed = false;

  late final bool _isEmailProvided = _signUp.prefill?.email != null;

  var _isEmailRevealed = false;

  bool get _showEmail {
    final hasProblem =
        _emailError != null ||
        _signUp.emailError != null ||
        _signUp.fieldError(RiderSignUpController.emailField) != null;
    if (hasProblem) _isEmailRevealed = true;
    return !_isEmailProvided || _isEmailRevealed;
  }

  bool get _canContinue => _email.text.trim().isNotEmpty && _hasAgreed;

  @override
  void initState() {
    super.initState();
    final accountEmail = Get.find<UserController>().user?.email?.trim() ?? '';
    _email.text = accountEmail.isNotEmpty ? accountEmail : _signUp.prefill?.email ?? '';
    _email.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _email.dispose();
    _referral.dispose();
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_signUp.isSaving) return;
    if (!_emailPattern.hasMatch(_email.text.trim())) {
      return setState(() => _emailError = SangaAuthCopy.validEmail);
    }
    final birthday = _birthday;
    if (birthday == null) return setState(() => _birthdayError = SignUpCopy.addYourBirthday);
    final referral = _referral.text.trim();
    final saved = await _signUp.saveProfile(
      email: _email.text.trim(),
      birthday: birthday,
      referralCode: referral.isEmpty ? null : referral,
    );
    if (saved && mounted) widget.onSaved();
  }

  void _signInInstead() {
    final phone = _signUp.draft?.phone ?? Get.find<UserController>().user?.phone;
    unawaited(confirmLeaveSignUp(context, phone: phone));
  }

  @override
  Widget build(BuildContext context) {
    return SangaStepPage(
      title: SignUpCopy.aboutYou,
      subtitle: SignUpCopy.aboutYouSubtitle,
      children: [
        Obx(
          () => _showEmail
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Obx(
                      () => SangaTextField(
                        label: SangaAuthCopy.emailAddress,
                        isRequired: true,
                        hintText: SignUpCopy.emailHint,
                        controller: _email,
                        errorText:
                            _emailError ?? _signUp.emailError ?? _signUp.fieldError(RiderSignUpController.emailField),
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        onChanged: (_) {
                          _signUp.clearEmailError();
                          _signUp.clearFieldError(RiderSignUpController.emailField);
                          setState(() => _emailError = null);
                        },
                      ),
                    ),
                    Obx(
                      () => SangaReveal(
                        isVisible: _signUp.emailError != null,
                        child: SangaTextLink(label: SangaAuthCopy.signInInstead, onPressed: _signInInstead),
                      ),
                    ),
                    const SizedBox(height: SangaSpacing.xl),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        Obx(
          () => SangaBirthdayField(
            minimumAge: ServerConfig.current.minimumRiderAge,
            errorText: _birthdayError ?? _signUp.fieldError(RiderSignUpController.birthdayField),
            onPicked: (date) {
              _birthday = date;
              _signUp.clearFieldError(RiderSignUpController.birthdayField);
              setState(() => _birthdayError = null);
            },
          ),
        ),
        const SizedBox(height: SangaSpacing.xl),
        Obx(
          () => SangaTextField(
            label: SignUpCopy.referralCode,
            controller: _referral,
            errorText: _signUp.fieldError(RiderSignUpController.referralField),
            onChanged: (_) => _signUp.clearFieldError(RiderSignUpController.referralField),
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.characters,
          ),
        ),
        const SizedBox(height: SangaSpacing.xl),
        // TODO(board #418): add the unticked Send me offers and news line when marketing consent ships and the owner brings it back
        SangaCheckRow(
          isChecked: _hasAgreed,
          onChanged: (value) => setState(() => _hasAgreed = value),
          label: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: SignUpCopy.agreePrefix),
                TextSpan(text: SignUpCopy.termsOfService, style: SangaTextStyles.link, recognizer: _terms),
                const TextSpan(text: SignUpCopy.and),
                TextSpan(text: SignUpCopy.privacyPolicy, style: SangaTextStyles.link, recognizer: _privacy),
                const TextSpan(text: SignUpCopy.sentenceEnd),
              ],
            ),
            style: SangaTextStyles.fine,
          ),
        ),
        const SignUpErrorNotice(),
        Obx(
          () => SangaButton.primary(
            label: SangaAuthCopy.continueLabel,
            isLoading: _signUp.isSaving,
            onPressed: _canContinue ? _submit : null,
          ),
        ),
      ],
    );
  }
}
