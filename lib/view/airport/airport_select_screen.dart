import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/airport_controller.dart';
import 'package:sanga_ride/controller/rider/ride_request_controller.dart';
import 'package:sanga_ride/controller/rider/rider_home_controller.dart';
import 'package:sanga_ride/core/router/booking_routes.dart';
import 'package:sanga_ride/core/router/routes.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/ride/widgets/ride_option_async_state.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum AirportSelectMode { pickUp, dropOff }

class AirportSelectScreen extends StatefulWidget {
  const AirportSelectScreen({super.key, required this.mode});

  final AirportSelectMode mode;

  @override
  State<AirportSelectScreen> createState() => _AirportSelectScreenState();
}

class _AirportSelectScreenState extends State<AirportSelectScreen> {
  static const double _unavailableOpacity = 0.45;

  final _airport = Get.find<AirportController>();
  final _query = TextEditingController();
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _airport.loadCatalog());
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool get _isPickUp => widget.mode == AirportSelectMode.pickUp;

  AirportTerminal? get _dropoffTerminal {
    final airport = _airport.draft.airport;
    if (airport == null) return null;
    return _airport.draft.dropoffTerminal ?? (airport.terminals.length == 1 ? airport.terminals.first : null);
  }

  bool get _canConfirm {
    final airport = _airport.draft.airport;
    if (airport == null || !airport.serviceable) return false;
    if (_isPickUp) return airport.pickupAllowed;
    return airport.dropoffAllowed && (airport.terminals.isEmpty || _dropoffTerminal != null);
  }

  void _confirm() {
    final airport = _airport.draft.airport;
    if (airport == null) return;
    if (_isPickUp) {
      context.push(BookingRoutes.afterAirportSelect);
      return;
    }
    Get.find<RideRequestController>().start(
      pickup: Get.find<RiderHomeController>().currentPlace,
      dropoff: airport.dropoffPlace(terminal: _dropoffTerminal),
    );
    context.pushReplacement(SangaRoutes.rideRoute);
  }

  @override
  Widget build(BuildContext context) {
    return SangaPageLayout(
      title: 'Select airport',
      footer: Obx(() => SangaButton.primary(label: 'Confirm', onPressed: _canConfirm ? _confirm : null)),
      children: [
        SangaSearchField(
          controller: _query,
          hintText: 'Search airports',
          onChanged: (value) => setState(() => _search = value),
          onCleared: () => setState(() => _search = ''),
        ),
        const SizedBox(height: SangaSpacing.lg),
        Obx(_buildSelectionNotes),
        Obx(
          () => RideOptionAsyncState(
            isLoading: _airport.catalog is AirportCatalogLoading,
            hasFailed: _airport.catalog is AirportCatalogFailed,
            errorTitle: 'We couldn’t load airports',
            failureMessage: switch (_airport.catalog) {
              AirportCatalogFailed(:final problem) => problem.message,
              _ => null,
            },
            onRetry: _airport.loadCatalog,
            skeletonCount: 4,
            skeletonHeight: 64,
            builder: _buildLists,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectionNotes() {
    final airport = _airport.draft.airport;
    if (airport == null || !airport.serviceable) return const SizedBox.shrink();
    final blockedMessage = switch (widget.mode) {
      AirportSelectMode.pickUp when !airport.pickupAllowed =>
        'Airport pickups aren’t available at ${airport.name} yet.',
      AirportSelectMode.dropOff when !airport.dropoffAllowed =>
        'Airport drop offs aren’t available at ${airport.name} yet.',
      _ => null,
    };
    final terminal = _dropoffTerminal;
    final instructions = terminal?.dropoffPoint?.instructions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        if (blockedMessage != null)
          SangaNotice(message: blockedMessage, tone: SangaTone.warning, icon: Icons.info_outline_rounded),
        if (!_isPickUp && airport.dropoffAllowed && airport.terminals.isNotEmpty)
          SangaSelectField<AirportTerminal>(
            label: 'Terminal',
            icon: Icons.meeting_room_outlined,
            value: terminal,
            options: [for (final item in airport.terminals) SangaSelectOption(item, item.name)],
            onChanged: _airport.setDropoffTerminal,
          ),
        if (instructions != null)
          SangaNotice(message: 'Drop off: $instructions', tone: SangaTone.neutral, icon: Icons.pin_drop_outlined),
        const SizedBox(height: SangaSpacing.xs),
      ],
    );
  }

  Widget _buildLists(BuildContext context) {
    final catalog = _airport.readyCatalog;
    if (catalog == null) return const SizedBox.shrink();
    final selectedId = _airport.draft.airport?.id;
    if (_search.trim().isNotEmpty) {
      final results = catalog.search(_search);
      if (results.isEmpty) {
        return const SangaEmptyMessage(
          icon: Icons.search_off_rounded,
          title: 'No airports found',
          message: 'Try another name or city.',
        );
      }
      return _section('Results', results, selectedId);
    }
    final popular = catalog.popular;
    final others = [
      for (final airport in catalog.airports)
        if (!popular.any((candidate) => candidate.id == airport.id)) airport,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.lg,
      children: [
        if (popular.isNotEmpty) _section('Popular airports', popular, selectedId),
        if (others.isNotEmpty) _section('More airports', others, selectedId),
      ],
    );
  }

  Widget _airportRow(Airport airport, String? selectedId) {
    final row = SangaAirportRow(
      name: airport.name,
      location: airport.serviceable ? airport.location : 'Not available yet',
      code: airport.iata,
      isSelected: airport.serviceable && airport.id == selectedId,
      onTap: () {
        FocusScope.of(context).unfocus();
        _airport.selectAirport(airport);
      },
    );
    if (airport.serviceable) return row;
    return Opacity(
      opacity: _unavailableOpacity,
      child: IgnorePointer(child: row),
    );
  }

  Widget _section(String title, List<Airport> airports, String? selectedId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.sm,
      children: [
        SangaSectionHeader(title),
        SangaListGroup(children: [for (final airport in airports) _airportRow(airport, selectedId)]),
      ],
    );
  }
}
