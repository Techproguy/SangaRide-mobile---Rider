import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/location/place.dart';
import 'package:sanga_ride/model/account/load_problem.dart';
import 'package:sanga_ride/model/ride/ride_request.dart';
import 'package:sanga_ride/model/trip/ride_booking.dart';
import 'package:sanga_ride/model/trip/trip.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum HistoryKind {
  ride('ride'),
  delivery('delivery'),
  unknown('unknown');

  const HistoryKind(this.code);

  final String code;

  bool get isDelivery => this == delivery;

  static HistoryKind fromCode(String? code) => enumByCode(values, code, (kind) => kind.code, HistoryKind.unknown);
}

enum HistoryStatus {
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled'),
  unknown('unknown', 'Updating');

  const HistoryStatus(this.code, this.label);

  final String code;
  final String label;

  // TODO(board #270): drop the fixed tabs and the no_driver_found and returned mapping when history rows send tab
  static const List<HistoryStatus> tabs = [completed, cancelled];

  static const Set<String> _endedWithoutTrip = {'no_driver_found', 'returned'};

  static HistoryStatus fromCode(String? code) => _endedWithoutTrip.contains(code)
      ? cancelled
      : enumByCode(values, code, (status) => status.code, HistoryStatus.unknown);
}

class HistoryRoute {
  const HistoryRoute({required this.pickup, required this.stops, required this.dropoff});

  factory HistoryRoute.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return HistoryRoute(
      pickup: Place.fromJson(reader.objectOrNull('pickup')?.raw ?? const {}),
      stops: reader.listOf('stops', (stop) => Place.fromJson(stop.raw)),
      dropoff: Place.fromJson(reader.objectOrNull('dropoff')?.raw ?? const {}),
    );
  }

  factory HistoryRoute.fromRide(JsonReader json) => HistoryRoute(
    pickup: _placeOf(json.objectOrNull('pickup')),
    stops: json.listOf('stops', (stop) => TripPlace.fromJson(stop.raw).toPlace()),
    dropoff: _placeOf(json.objectOrNull('dropoff')),
  );

  static Place _placeOf(JsonReader? place) =>
      place == null ? Place.fromJson(const {}) : TripPlace.fromJson(place.raw).toPlace();

  final Place pickup;
  final List<Place> stops;
  final Place dropoff;

  bool get hasDropoff => dropoff.title.isNotEmpty;
}

class HistoryItem {
  const HistoryItem({
    required this.id,
    required this.kind,
    required this.status,
    required this.category,
    required this.occurredAt,
    required this.route,
    required this.fare,
    this.isReturned = false,
    this.itemName,
    this.memberName,
    this.purpose,
    this.packagePhotoUrl,
    this.booking = const RideBooking(),
  });

  factory HistoryItem.fromRide(JsonReader ride) {
    final item = ride.objectOrNull('delivery')?.objectOrNull('item');
    return HistoryItem(
      id: ride.str('id'),
      kind: HistoryKind.fromCode(ride.strOrNull('kind')),
      status: isReturnedRide(ride) ? HistoryStatus.cancelled : HistoryStatus.fromCode(ride.strOrNull('status')),
      category: RideCategory.values.asNameMap()[ride.objectOrNull('rideClass')?.strOrNull('code')] ?? RideCategory.go,
      occurredAt: (JsonReader.of(ride.raw['timestamps']).timeOrNull('completedAt') ?? ride.time('createdAt')).toLocal(),
      route: HistoryRoute.fromRide(ride),
      fare: TripFare.fromJson(ride).total,
      isReturned: isReturnedRide(ride),
      itemName: item?.strOrNull('name'),
      packagePhotoUrl: item?.strOrNull('photoUrl'),
      booking: RideBooking.fromJson(ride),
    );
  }

  static const String _returnedCode = 'returned';

  static bool isReturnedRide(JsonReader ride) =>
      ride.strOrNull('status') == _returnedCode ||
      ride.objectOrNull('package')?.strOrNull('status') == _returnedCode ||
      ride.objectOrNull('delivery')?.strOrNull('stage') == _returnedCode;

  factory HistoryItem.fromGroupRide(JsonReader ride) => HistoryItem(
    memberName: ride.strOrNull('memberName') ?? ride.objectOrNull('member')?.strOrNull('name'),
    purpose: _readable(ride.strOrNull('purpose') ?? ride.objectOrNull('business')?.strOrNull('purpose')),
    id: ride.str('id'),
    kind: HistoryKind.fromCode(ride.strOrNull('kind')),
    status: HistoryStatus.fromCode(ride.strOrNull('status')),
    category: RideCategory.go,
    occurredAt: (ride.timeOrNull('completedAt') ?? ride.timeOrNull('scheduledFor') ?? ride.time('createdAt')).toLocal(),
    route: HistoryRoute(
      pickup: Place(placeId: '', name: '', address: ride.strOr('pickupAddress', '')),
      stops: const [],
      dropoff: Place(placeId: '', name: '', address: ride.strOr('dropoffAddress', '')),
    ),
    fare: ride.money('fare'),
    booking: RideBooking.fromJson(ride),
  );

  final String id;
  final HistoryKind kind;
  final HistoryStatus status;
  final RideCategory category;
  final DateTime occurredAt;
  final HistoryRoute route;
  static String? _readable(String? purpose) {
    if (purpose == null || !RegExp(r'^[a-z]+(_[a-z]+)+$').hasMatch(purpose)) return purpose;
    final spaced = purpose.replaceAll('_', ' ');
    return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
  }

  final Money fare;
  final bool isReturned;
  final String? itemName;
  final String? memberName;
  final String? purpose;
  final String? packagePhotoUrl;
  final RideBooking booking;

  bool get canRebook => kind == HistoryKind.ride;
}

class HistoryPage {
  const HistoryPage({required this.items, required this.page, required this.hasMore});

  factory HistoryPage.fromRides(Map<String, dynamic> data, {required int page, required int limit}) {
    final items = JsonReader(data).listOf('rides', HistoryItem.fromRide);
    return HistoryPage(items: items, page: page, hasMore: items.length >= limit);
  }

  factory HistoryPage.fromGroupRides(Object? body) {
    final envelope = JsonReader.of(body);
    final meta = envelope.objectOrNull('meta');
    return HistoryPage(
      items: JsonReader.of(envelope.raw['data']).listOf('rides', HistoryItem.fromGroupRide),
      page: meta?.intOr('page', 1) ?? 1,
      hasMore: meta?.boolOr('hasMore', false) ?? false,
    );
  }

  final List<HistoryItem> items;
  final int page;
  final bool hasMore;
}

sealed class HistoryFeedState {
  const HistoryFeedState();
}

final class HistoryFeedLoading extends HistoryFeedState {
  const HistoryFeedLoading();
}

final class HistoryFeedFailed extends HistoryFeedState {
  const HistoryFeedFailed(this.problem);

  final LoadProblem problem;
}

enum HistoryMore { idle, loading, failed }

final class HistoryFeedLoaded extends HistoryFeedState {
  const HistoryFeedLoaded({
    required this.items,
    required this.page,
    required this.hasMore,
    this.more = HistoryMore.idle,
    this.isStale = false,
  });

  final List<HistoryItem> items;
  final int page;
  final bool hasMore;
  final HistoryMore more;
  final bool isStale;

  HistoryFeedLoaded copyWith({List<HistoryItem>? items, int? page, bool? hasMore, HistoryMore? more, bool? isStale}) =>
      HistoryFeedLoaded(
        items: items ?? this.items,
        page: page ?? this.page,
        hasMore: hasMore ?? this.hasMore,
        more: more ?? this.more,
        isStale: isStale ?? this.isStale,
      );
}
