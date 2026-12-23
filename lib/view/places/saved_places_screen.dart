import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/saved_places_controller.dart';
import 'package:sanga_ride/core/router/places_routes.dart';
import 'package:sanga_ride/model/location/place.dart';
import 'package:sanga_ride/model/places/saved_place.dart';
import 'package:sanga_ride/view/places/widgets/saved_places_list.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride/view/wallet/widgets/wallet_page.dart';
import 'package:sanga_ride/view/widgets/feedback/refresh_feedback.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class SavedPlacesScreen extends StatefulWidget {
  const SavedPlacesScreen({super.key});

  @override
  State<SavedPlacesScreen> createState() => _SavedPlacesScreenState();
}

class _SavedPlacesScreenState extends State<SavedPlacesScreen> {
  final _places = Get.find<SavedPlacesController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _places.load());
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _places.state;
      return WalletPage(
        title: 'Saved places',
        body: SangaRefreshList.children(
          onRefresh: () => refreshWithFeedback(_places.refreshContent),
          children: [
            RideOptionAsyncState(
              isLoading: state is SavedPlacesLoading,
              hasFailed: state is SavedPlacesFailed,
              errorTitle: 'We couldn’t load your places',
              failureMessage: state is SavedPlacesFailed ? state.problem.message : null,
              onRetry: _places.load,
              skeletonCount: 3,
              skeletonHeight: 64,
              builder: (context) => switch (_places.state) {
                SavedPlacesLoaded(:final book, :final busy) => _body(context, book, busy),
                SavedPlacesLoading() || SavedPlacesFailed() => const SizedBox.shrink(),
              },
            ),
          ],
        ),
      );
    });
  }

  Widget _body(BuildContext context, SavedPlaceBook book, Set<String> busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.xl,
      children: [
        SavedPlacesList(
          book: book,
          busy: busy,
          onSet: (kind) => context.push<Place>(PlacesRoutes.editOf(kind)),
          onEdit: (saved) => context.push<Place>(PlacesRoutes.editOf(saved.kind, id: saved.id)),
          onAdd: () => context.push<Place>(PlacesRoutes.editOf(SavedPlaceKind.other)),
        ),
        if (!book.canAddOther) _limitNotice(book),
      ],
    );
  }

  Widget _limitNotice(SavedPlaceBook book) {
    return SangaNotice(
      message: 'That’s the limit of ${SangaPlural.count(book.maxOthers, 'place')}. Remove one to add another.',
      tone: SangaTone.neutral,
      icon: Icons.info_outline_rounded,
    );
  }
}
