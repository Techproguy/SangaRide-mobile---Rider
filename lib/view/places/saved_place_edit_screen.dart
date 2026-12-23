import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/saved_places_controller.dart';
import 'package:sanga_ride/model/location/place.dart';
import 'package:sanga_ride/model/places/saved_place.dart';
import 'package:sanga_ride/view/places/widgets/saved_place_actions.dart';
import 'package:sanga_ride/view/places/widgets/saved_place_form.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class SavedPlaceEditScreen extends StatefulWidget {
  const SavedPlaceEditScreen({super.key, required this.kind, this.placeId});

  final SavedPlaceKind kind;
  final String? placeId;

  @override
  State<SavedPlaceEditScreen> createState() => _SavedPlaceEditScreenState();
}

class _SavedPlaceEditScreenState extends State<SavedPlaceEditScreen> {
  final _places = Get.find<SavedPlacesController>();
  SavedPlace? _removing;

  bool get _isNew => !widget.kind.isSlot && widget.placeId == null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _places.ensureLoaded());
  }

  SavedPlace? _existing(SavedPlaceBook book) {
    if (widget.kind.isSlot) return book.of(widget.kind) ?? _removing;
    return book.others.where((saved) => saved.id == widget.placeId).firstOrNull ?? _removing;
  }

  String _title(SavedPlace? existing) {
    final name = widget.kind.label.toLowerCase();
    if (_isNew) return 'Add place';
    if (!widget.kind.isSlot) return 'Edit place';
    return existing == null ? 'Add $name' : 'Change $name';
  }

  Future<void> _save(SavedPlace? existing, String label, Place place) async {
    final problem = await _places.save(kind: widget.kind, label: label, place: place, id: existing?.id);
    if (!mounted) return;
    if (problem != null) return SangaToast.show(problem.message, tone: SangaToastTone.error);
    if (_isNew) SangaToast.show('$label is saved', tone: SangaToastTone.success);
    context.pop(place);
  }

  Future<void> _remove(SavedPlace saved) async {
    setState(() => _removing = saved);
    final isRemoved = await confirmRemoveSavedPlace(context, saved);
    if (!mounted) return;
    if (isRemoved) return context.pop();
    setState(() => _removing = null);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = _places.state;
      final book = _places.book;
      final existing = book == null ? null : _existing(book);
      return SangaPageLayout(
        title: _title(existing),
        children: [
          RideOptionAsyncState(
            isLoading: state is SavedPlacesLoading,
            hasFailed: state is SavedPlacesFailed,
            errorTitle: 'We couldn’t load your places',
            failureMessage: state is SavedPlacesFailed ? state.problem.message : null,
            onRetry: _places.load,
            skeletonCount: 2,
            skeletonHeight: 58,
            builder: (context) => switch (_places.state) {
              SavedPlacesLoaded(:final book, :final busy) => _form(context, book, busy),
              SavedPlacesLoading() || SavedPlacesFailed() => const SizedBox.shrink(),
            },
          ),
        ],
      );
    });
  }

  Widget _form(BuildContext context, SavedPlaceBook book, Set<String> busy) {
    final existing = _existing(book);
    if (!_isNew && !widget.kind.isSlot && existing == null) {
      return SangaEmptyMessage(
        title: 'We can’t find that place',
        message: 'It may already be gone.',
        actionLabel: 'Go back',
        onAction: context.pop,
      );
    }
    final name = widget.kind.label.toLowerCase();
    final isSlot = widget.kind.isSlot;
    final form = SavedPlaceForm(
      key: ValueKey(existing?.id),
      kind: widget.kind,
      book: book,
      editing: existing,
      isSaving: busy.contains(existing?.id ?? (isSlot ? widget.kind.code : SavedPlacesLoaded.newPlaceKey)),
      submitLabel: _isNew ? 'Add' : (isSlot ? 'Save location' : 'Save changes'),
      locationPlaceholder: isSlot ? 'Choose your $name location' : 'Choose location',
      locationHint: isSlot ? 'Search for an address or landmark' : null,
      onPickLocation: (current) => pickSavedPlaceLocation(
        context,
        hint: isSlot ? 'Search for your $name' : 'Search for this place',
        start: current?.coordinates,
      ),
      onSubmit: (label, place) => _save(existing, label, place),
    );
    if (existing == null) return form;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.xl,
      children: [
        form,
        SangaListGroup(
          children: [
            SangaListRow(
              leading: const SangaIconBadge(size: SangaListRow.badgeSize, child: Icon(Icons.delete_outline_rounded)),
              title: 'Remove this place',
              titleColor: SangaColors.danger,
              trailing: null,
              onTap: busy.contains(existing.id) ? null : () => _remove(existing),
            ),
          ],
        ),
      ],
    );
  }
}
