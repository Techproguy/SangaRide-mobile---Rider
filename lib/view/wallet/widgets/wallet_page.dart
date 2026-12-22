import 'package:flutter/material.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show ConnectionMonitor;
import 'package:sanga_ride/view/widgets/feedback/offline_notice.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key, required this.title, required this.body, this.tabs, this.trailing, this.footer});

  final String title;
  final Widget body;
  final Widget? tabs;
  final Widget? trailing;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final monitor = ConnectionMonitor.current;
    if (monitor == null) return _page(context, isOffline: false);
    return ValueListenableBuilder(
      valueListenable: monitor.status,
      builder: (context, _, _) => _page(context, isOffline: !monitor.isOnline),
    );
  }

  Widget _page(BuildContext context, {required bool isOffline}) {
    final footer = this.footer;
    final extendsBehindBar = !isOffline && tabs == null && SangaFrostedBars.isEnabledOf(context);
    return AnnotatedRegion(
      value: SangaSystemUi.onLight,
      child: SangaScrollEdgeListener(
        builder: (context, edges) => Scaffold(
          extendBodyBehindAppBar: extendsBehindBar,
          appBar: SangaAppBar(
            title: title,
            trailing: trailing,
            hasDivider: edges.isScrolledUnderTop,
            isFrostVisible: !extendsBehindBar || edges.isScrolledUnderTop,
          ),
          body: Column(
            children: [
              ?tabs,
              const OfflineNotice(),
              Expanded(child: body),
              if (footer != null) SangaPinnedFooter(showDivider: edges.isScrollable, child: footer),
            ],
          ),
        ),
      ),
    );
  }
}
