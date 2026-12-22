import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/top_up_controller.dart';
import 'package:sanga_ride/model/wallet/wallet.dart';
import 'package:sanga_ride/view/wallet/wallet_copy.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<void> showTopUpOtpSheet({required BuildContext context, required TopUpController controller}) {
  return showSangaSheet<void>(
    isFrosted: true,
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (context) => PopScope(
      canPop: false,
      child: Obx(() {
        final state = controller.state;
        if (state is! TopUpOtp) return const SizedBox.shrink();
        return TopUpOtpContent(
          message: state.action.message,
          codeLength: state.action.otpLength,
          stage: state.stage,
          failureMessage: state.failure?.message,
          onSubmit: controller.submitOtp,
          onEdit: controller.editOtp,
          onCancel: controller.cancelOtp,
        );
      }),
    ),
  );
}

class TopUpOtpContent extends StatefulWidget {
  const TopUpOtpContent({
    super.key,
    required this.message,
    this.codeLength,
    required this.stage,
    required this.onSubmit,
    this.failureMessage,
    required this.onEdit,
    required this.onCancel,
  });

  final int? codeLength;

  final String message;
  final OtpStage stage;
  final String? failureMessage;
  final ValueChanged<String> onSubmit;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  @override
  State<TopUpOtpContent> createState() => _TopUpOtpContentState();
}

class _TopUpOtpContentState extends State<TopUpOtpContent> {
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _code.addListener(_refresh);
  }

  @override
  void didUpdateWidget(TopUpOtpContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stage == OtpStage.mismatch && oldWidget.stage != OtpStage.mismatch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _code.clear();
      });
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _changed(String value) {
    if (widget.stage != OtpStage.ready && widget.stage != OtpStage.verifying && value.isNotEmpty) widget.onEdit();
  }

  bool get _isComplete => widget.codeLength == null ? _code.text.isNotEmpty : _code.text.length == widget.codeLength;

  void _submit() {
    if (_isComplete) widget.onSubmit(_code.text);
  }

  Widget _codeField() {
    final errorText = widget.stage == OtpStage.mismatch ? WalletCopy.otpMismatch : null;
    final length = widget.codeLength;
    if (length == null) {
      return SangaTextField(
        label: 'Code from your bank',
        controller: _code,
        errorText: errorText,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: _changed,
        onSubmitted: (_) => _submit(),
      );
    }
    return Center(
      child: SangaOtpField(
        length: length,
        controller: _code,
        alignment: CrossAxisAlignment.center,
        errorText: errorText,
        onChanged: _changed,
        onCompleted: (_) => _submit(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVerifying = widget.stage == OtpStage.verifying;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(WalletCopy.confirmWithBank, textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        const SizedBox(height: SangaSpacing.xs),
        Text(widget.message, textAlign: TextAlign.center, style: SangaTextStyles.statusMessage),
        const SizedBox(height: SangaSpacing.lg),
        _codeField(),
        if (widget.stage == OtpStage.failed && widget.failureMessage != null) ...[
          const SizedBox(height: SangaSpacing.md),
          SangaNotice(message: widget.failureMessage!, tone: SangaTone.warning),
        ],
        const SizedBox(height: SangaSpacing.xl),
        SangaButton.primary(label: WalletCopy.confirm, isLoading: isVerifying, onPressed: _isComplete ? _submit : null),
        const SizedBox(height: SangaSpacing.xs),
        SangaTextAction(label: WalletCopy.cancel, onPressed: isVerifying ? null : widget.onCancel),
      ],
    );
  }
}
