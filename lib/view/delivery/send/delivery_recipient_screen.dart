import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/delivery/send_delivery_controller.dart';
import 'package:sanga_ride/core/router/delivery_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/who_for/widgets/passenger_gender_picker.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum _Field { name, email, phone }

class DeliveryRecipientScreen extends StatefulWidget {
  const DeliveryRecipientScreen({super.key, required this.isEditing});

  final bool isEditing;

  @override
  State<DeliveryRecipientScreen> createState() => _DeliveryRecipientScreenState();
}

class _DeliveryRecipientScreenState extends State<DeliveryRecipientScreen> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _delivery = Get.find<SendDeliveryController>();
  late final _kept = widget.isEditing ? null : _delivery.recipientInput;
  late final _name = TextEditingController(text: _kept?.name ?? _delivery.draft.recipient?.name);
  late final _email = TextEditingController(text: _kept?.email ?? _delivery.draft.recipient?.email);
  late final _phone = _phoneController();
  late PassengerGender? _gender = _kept == null ? _delivery.draft.recipient?.gender : _kept.gender;
  late final StreamSubscription<BookingRecipient?> _changes;
  var _errors = <_Field, String>{};

  @override
  void initState() {
    super.initState();
    for (final controller in [_name, _email, _phone]) {
      controller.addListener(_keepInput);
    }
    _changes = _delivery.recipientChanges.listen(_showSaved);
  }

  void _showSaved(BookingRecipient? saved) {
    if (saved == null || widget.isEditing) return;
    _name.text = saved.name;
    _email.text = saved.email ?? '';
    _phone.setE164(saved.phone);
    setState(() => _gender = saved.gender);
    _delivery.recipientInput = null;
  }

  void _pickGender(PassengerGender? gender) {
    setState(() => _gender = gender);
    _keepInput();
  }

  SangaPhoneController _phoneController() {
    final kept = _kept;
    if (kept == null) return SangaPhoneController.fromE164(_delivery.draft.recipient?.phone);
    return SangaPhoneController(region: kept.region)..text = kept.phone;
  }

  void _keepInput() {
    if (widget.isEditing) return;
    _delivery.recipientInput = (
      name: _name.text,
      email: _email.text,
      phone: _phone.text,
      region: _phone.region,
      gender: _gender,
    );
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    for (final controller in [_name, _email, _phone]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _clearError(_Field field) {
    if (field == _Field.phone) _delivery.clearRecipientFailure();
    if (_errors.containsKey(field)) setState(() => _errors = {..._errors}..remove(field));
  }

  Map<_Field, String> _validate() {
    final email = _email.text.trim();
    return {
      if (_name.text.trim().isEmpty) _Field.name: 'Add the recipient’s name',
      if (email.isNotEmpty && !_emailPattern.hasMatch(email)) _Field.email: 'Enter a valid email or leave it blank',
      if (!_phone.isValid) _Field.phone: SangaAuthCopy.invalidPhone,
    };
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final errors = _validate();
    if (errors.isNotEmpty) return setState(() => _errors = errors);
    final email = _email.text.trim();
    _delivery.setRecipient(
      BookingRecipient(
        name: _name.text.trim(),
        phone: _phone.e164,
        email: email.isEmpty ? null : email,
        gender: _gender,
      ),
    );
    DeliveryRoutes.advance(context, next: DeliveryRoutes.review, isEditing: widget.isEditing);
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Recipient info',
      footer: SangaButton.primary(label: widget.isEditing ? 'Save' : 'Continue', onPressed: _submit),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SangaSpacing.lg,
          children: [
            SangaTextField(
              label: 'Name',
              isRequired: true,
              hintText: 'Full name',
              controller: _name,
              errorText: _errors[_Field.name],
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              inputFormatters: [LengthLimitingTextInputFormatter(DeliveryRules.recipientNameMaxLength)],
              onChanged: (_) => _clearError(_Field.name),
            ),
            SangaTextField(
              label: 'Recipient’s email (optional)',
              hintText: 'name@example.com',
              controller: _email,
              errorText: _errors[_Field.email],
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => _clearError(_Field.email),
            ),
            PassengerGenderPicker(selected: _gender, onChanged: _pickGender),
            Obx(
              () => SangaPhoneField(
                controller: _phone,
                errorText: _errors[_Field.phone] ?? _delivery.recipientFailure?.message,
                onChanged: (_) => _clearError(_Field.phone),
                onSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
