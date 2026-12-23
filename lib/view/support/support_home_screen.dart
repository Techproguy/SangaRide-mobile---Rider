import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/support/support_help_controller.dart';
import 'package:sanga_ride/core/router/support_routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/support/support_copy.dart';
import 'package:sanga_ride/view/support/widgets/article_row.dart';
import 'package:sanga_ride/view/support/widgets/last_trip_card.dart';
import 'package:sanga_ride/view/wallet/widgets/wallet_page.dart';
import 'package:sanga_ride/view/widgets/feedback/refresh_feedback.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class SupportHomeScreen extends StatefulWidget {
  const SupportHomeScreen({super.key});

  @override
  State<SupportHomeScreen> createState() => _SupportHomeScreenState();
}

class _SupportHomeScreenState extends State<SupportHomeScreen> {
  final _controller = Get.find<SupportHelpController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.loadHome());
    });
  }

  Widget _contactGroup(SupportHome home) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.lg,
      children: [
        SangaListGroup(
          children: [
            SangaListRow(
              leading: const SangaIconBadge(size: 36, child: Icon(Icons.headset_mic_outlined)),
              title: SupportCopy.contactSupport,
              subtitle: SupportCopy.contactSubtitle,
              onTap: () => context.push(SupportRoutes.contact),
            ),
          ],
        ),
        SangaListGroup(
          children: [
            SangaListRow(
              leading: const SangaIconBadge(size: 36, child: Icon(Icons.assignment_outlined)),
              title: SupportCopy.myReports,
              subtitle: SupportCopy.followUp,
              onTap: () => context.push(SupportRoutes.tickets),
            ),
          ],
        ),
      ],
    );
  }

  Widget _loaded(SupportHome home) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.lg,
      children: [
        if (home.hasArticles)
          SangaSearchTrigger(
            hint: SupportCopy.searchArticles,
            onTap: () => context.push(SupportRoutes.articlesOf(focusSearch: true)),
          ),
        const LastTripCard(),
        if (home.topics.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SangaSpacing.sm,
            children: [
              const SangaSectionHeader(SupportCopy.commonTopics),
              SangaTopicGrid(
                columns: 2,
                items: [
                  for (final topic in home.topics)
                    SangaTopicItem(
                      label: topic.label,
                      icon: SupportCopy.topicIconOf(topic.icon),
                      onTap: () => context.push(SupportRoutes.articlesOf(topic: topic.id)),
                    ),
                ],
              ),
            ],
          ),
        if (home.popular.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SangaSpacing.sm,
            children: [
              const SangaSectionHeader(SupportCopy.popularArticles),
              SangaListGroup(
                children: [
                  for (final article in home.popular)
                    ArticleRow(article: article, onTap: () => context.push(SupportRoutes.articleOf(article.id))),
                ],
              ),
            ],
          ),
        _contactGroup(home),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _controller.home;
      return WalletPage(
        title: SupportCopy.support,
        body: SangaRefreshList.children(
          onRefresh: () => refreshWithFeedback(_controller.refreshHome),
          children: [
            switch (state) {
              SupportHomeLoading() => const SangaSkeleton.heights([48, 120, 56, 56]),
              SupportHomeFailed(:final problem) => SangaFailureMessage(
                message: problem.message,
                onRetry: _controller.loadHome,
              ),
              SupportHomeLoaded(:final home) => _loaded(home),
            },
          ],
        ),
      );
    });
  }
}
