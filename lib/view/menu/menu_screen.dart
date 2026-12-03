import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/router/account_routes.dart';
import 'package:sanga_ride/core/services/legal.dart';
import 'package:sanga_ride/model/account/payment_policy.dart';
import 'package:sanga_ride/core/router/wallet_routes.dart';
import 'package:sanga_ride/view/menu/menu_entries.dart';
import 'package:sanga_ride/view/menu/menu_profile.dart';
import 'package:sanga_ride/view/menu/menu_wallet_card.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  Widget _section(BuildContext context, MenuSection section) {
    final isVisible = section.isVisible;
    final list = SangaListSection(
      title: section.title,
      dividerIndent: SangaListRow.textInset,
      children: [for (final entry in section.entries) _row(context, entry)],
    );
    if (isVisible == null) return list;
    return Obx(() => isVisible() ? list : const SizedBox.shrink());
  }

  Widget _row(BuildContext context, MenuEntry entry) {
    final subtitle = entry.subtitle;
    SangaListRow build(String? text) => SangaListRow.badge(
      icon: entry.icon,
      title: entry.label,
      subtitle: text,
      accessory: entry.trailing,
      onTap: () {
        final route = entry.route;
        if (route != null) unawaited(context.push(route));
        entry.action?.call();
      },
    );
    return subtitle == null ? build(null) : Obx(() => build(subtitle()));
  }

  @override
  Widget build(BuildContext context) {
    final users = Get.find<UserController>();
    return SangaPageLayout(
      title: 'Menu',
      backgroundColor: SangaColors.canvas,
      children: [
        Obx(() => MenuProfile(user: users.user, onTap: () => context.push(AccountRoutes.profile))),
        const SizedBox(height: SangaSpacing.lg),
        Obx(
          () => PaymentPolicy.current.walletEnabled
              ? Padding(
                  padding: const EdgeInsets.only(bottom: SangaSpacing.lg),
                  child: MenuWalletCard(onTap: () => context.push(WalletRoutes.wallet)),
                )
              : const SizedBox.shrink(),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: SangaSpacing.lg,
          children: [
            for (final section in MenuEntries.sections) _section(context, section),
            buildSangaLegalSection(context),
          ],
        ),
      ],
    );
  }
}
