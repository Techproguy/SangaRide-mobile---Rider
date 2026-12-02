import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/account/verification_controller.dart';
import 'package:sanga_ride/core/services/permission_center.dart';
import 'package:sanga_ride/view/verification/verification_copy.dart';
import 'package:sanga_ride/view/verification/widgets/identity_check_view.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class VerificationSelfieScreen extends StatelessWidget {
  const VerificationSelfieScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return IdentityCheckView(
      check: Get.find<VerificationController>().identity,
      isPage: true,
      onPassed: () => context.pop(true),
      fallback: const _LegacySelfieScreen(),
    );
  }
}

class _LegacySelfieScreen extends StatefulWidget {
  const _LegacySelfieScreen();

  @override
  State<_LegacySelfieScreen> createState() => _LegacySelfieScreenState();
}

class _LegacySelfieScreenState extends State<_LegacySelfieScreen> {
  final _controller = Get.find<VerificationController>();
  final _permissions = Get.find<PermissionCenter>();
  bool _isPrimed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prime());
  }

  Future<void> _prime() async {
    if (!mounted) return;
    await _permissions.prime(PermissionKind.camera, context);
    if (mounted) setState(() => _isPrimed = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isPrimed) return const Scaffold(backgroundColor: SangaColors.surface);
    return SangaSelfieCheck(
      title: VerificationCopy.selfieTitle,
      subtitle: VerificationCopy.selfieSubtitle,
      header: SangaSelfieHeader.page,
      verify: _controller.verifySelfie,
      onOpenSettings: _permissions.openSettings,
      passedMessage: VerificationCopy.selfiePassed,
      onPassed: () => context.pop(true),
    );
  }
}
