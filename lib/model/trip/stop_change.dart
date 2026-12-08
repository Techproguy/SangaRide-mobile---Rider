import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/location/place.dart';
import 'package:sanga_ride/model/ride/server_deadline.dart';
import 'package:sanga_ride/model/trip/ride_snapshot.dart';
import 'package:sanga_ride/model/trip/trip.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class QuoteLine {
  const QuoteLine({required this.code, required this.label, required this.amount});

  factory QuoteLine.fromJson(Map<String, dynamic> json, {String? currency}) {
    final reader = withCurrency(JsonReader.of(json), currency);
    return QuoteLine(
      code: reader.strOrNull('code') ?? reader.strOr('key', ''),
      label: reader.str('label'),
      amount: reader.money('amount'),
    );
  }

  final String code;
  final String label;
  final Money amount;
}

// One quote for the whole route edit, from POST /rides/{id}/route-change/quote (board #388 §8).
class RouteQuote {
  const RouteQuote({
    required this.id,
    required this.expiresAt,
    required this.oldTotal,
    required this.newTotal,
    required this.lines,
    this.changeTypes = const [],
    this.summary,
    this.notes = const [],
    this.stopsCleared = const [],
    this.destinationName,
  });

  factory RouteQuote.fromJson(Map<String, dynamic> json) {
    final root = JsonReader.of(json);
    final reader = root.objectOrNull('newQuote') ?? root;
    final currency = reader.strOrNull('currency');
    final money = withCurrency(reader, currency);
    final destination = reader.objectOrNull('destination') ?? reader.objectOrNull('dropoff');
    return RouteQuote(
      id: reader.str('quoteId'),
      expiresAt: serverInstantOf(reader, 'expiresAt'),
      oldTotal: money.moneyOrNull('oldTotal') ?? money.money('currentTotal'),
      newTotal: money.money('newTotal'),
      lines: reader.listOf('lines', (line) => QuoteLine.fromJson(line.raw, currency: currency)),
      changeTypes: reader.strings('changeTypes'),
      summary: _text(reader.strOrNull('summary')),
      notes: [
        for (final note in reader.strings('notes'))
          if (note.trim().isNotEmpty) note.trim(),
      ],
      stopsCleared: _clearedNames(reader.raw['stopsCleared']),
      destinationName: destination == null
          ? null
          : _text(destination.strOrNull('name') ?? destination.strOrNull('address')),
    );
  }

  static String? _text(String? value) => value == null || value.trim().isEmpty ? null : value.trim();

  static List<String> _clearedNames(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is String && item.trim().isNotEmpty)
          item.trim()
        else if (item is Map)
          ?_text(JsonReader.of(item).strOrNull('name') ?? JsonReader.of(item).strOrNull('address')),
    ];
  }

  final String id;
  final DateTime expiresAt;
  final Money oldTotal;
  final Money newTotal;
  final List<QuoteLine> lines;
  final List<String> changeTypes;
  final String? summary;
  final List<String> notes;
  final List<String> stopsCleared;
  final String? destinationName;

  String get headline {
    final summary = this.summary;
    if (summary != null) return summary;
    return newTotal == oldTotal
        ? 'Your price stays at ${oldTotal.format()}.'
        : 'Your price goes from ${oldTotal.format()} to ${newTotal.format()}.';
  }

  String? get clearedWarning {
    if (stopsCleared.isEmpty) return null;
    final names = stopsCleared.length == 1
        ? stopsCleared.first
        : '${stopsCleared.sublist(0, stopsCleared.length - 1).join(', ')} and ${stopsCleared.last}';
    return 'Your ${stopsCleared.length == 1 ? 'stop' : 'stops'} at $names will be removed.';
  }

  bool get isExpired => hasServerPassed(expiresAt);
}

class EditableStop {
  const EditableStop({required this.place, this.id});

  factory EditableStop.ofTrip(TripPlace stop) => EditableStop(id: stop.id, place: stop.toPlace());

  final String? id;
  final Place place;

  bool get isNew => id == null;

  Map<String, dynamic> toJson() => {'id': ?id, ...place.toLocationJson()};
}

enum RouteChangeMode { stops, destination }

sealed class RouteDraft {
  const RouteDraft();

  Map<String, dynamic>? toJson();
}

final class StopsEdit extends RouteDraft {
  const StopsEdit(this.stops);

  final List<EditableStop> stops;

  @override
  Map<String, dynamic> toJson() => {
    'stops': [for (final stop in stops) stop.toJson()],
  };

  StopsEdit adding(Place place) => StopsEdit([...stops, EditableStop(place: place)]);

  StopsEdit removingAt(int index) => StopsEdit([...stops]..removeAt(index));

  StopsEdit moving(int from, int to) {
    final next = [...stops];
    final stop = next.removeAt(from);
    next.insert(to.clamp(0, next.length), stop);
    return StopsEdit(next);
  }

  bool differsFrom(List<TripPlace> pending) {
    if (pending.length != stops.length) return true;
    for (final (index, stop) in stops.indexed) {
      if (stop.isNew || stop.id != pending[index].id) return true;
    }
    return false;
  }
}

final class DestinationEdit extends RouteDraft {
  const DestinationEdit(this.place);

  final Place? place;

  @override
  Map<String, dynamic>? toJson() {
    final place = this.place;
    return place == null ? null : {'destination': place.toLocationJson()};
  }
}

enum RouteChangeResolution { requote, edit, leave, retry }

enum RouteChangeFailure {
  quoteExpired(
    'That price expired',
    'Prices are held for a short time. Get a new price to carry on. Your route hasn’t changed.',
    RouteChangeResolution.requote,
    'Get a new price',
    'Keep my route',
  ),
  superseded(
    'A newer price was quoted',
    'Your route hasn’t changed. Check your route and get a new price.',
    RouteChangeResolution.edit,
    'Back to my route',
    null,
  ),
  notAllowed(
    'You can’t change the route now',
    'Your trip has moved on, so the route can’t be changed. It stays as it is.',
    RouteChangeResolution.leave,
    'Back to my trip',
    null,
  ),
  rule(
    'We can’t use that route',
    'Change your route and try again. Your trip stays as it is.',
    RouteChangeResolution.edit,
    'Change my route',
    'Keep my route',
  ),
  connection(
    'Couldn’t reach Sanga',
    'Couldn’t reach Sanga. Try again. Nothing has changed yet.',
    RouteChangeResolution.retry,
    'Try again',
    'Not now',
  ),
  unknown(
    SangaCommonCopy.somethingWentWrong,
    '${SangaCommonCopy.serverTrouble} Your trip stays as it is.',
    RouteChangeResolution.retry,
    'Try again',
    'Not now',
  );

  const RouteChangeFailure(this.title, this.message, this.resolution, this.primaryLabel, this.secondaryLabel);

  final String title;
  final String message;
  final RouteChangeResolution resolution;
  final String primaryLabel;
  final String? secondaryLabel;

  static const Set<String> _notAllowed = {
    'action_not_allowed',
    'not_allowed_for_kind',
    'not_allowed_for_trip_type',
    'invalid_transition',
    'trip_not_changeable',
  };

  static const Set<String> _rules = {
    'not_serviceable',
    'airport_change_not_allowed',
    'destination_too_close',
    'stop_already_reached',
    'stop_reached',
    'stop_invalid',
    'too_many_stops',
    'destination_change_with_stops',
    'duplicate_stop',
    'validation_failed',
  };

  // Codes the controller answers by asking for a fresh quote instead of showing a failure.
  static const Set<String> requoteCodes = {'quote_stale', 'quote_invalid'};

  static RouteChangeFailure ofCode(String? code) {
    final normalised = code?.toLowerCase();
    if (normalised == 'quote_expired') return quoteExpired;
    if (normalised == 'quote_superseded') return superseded;
    if (_notAllowed.contains(normalised)) return notAllowed;
    if (_rules.contains(normalised)) return rule;
    return unknown;
  }

  static RouteChangeFailure of(Object error) {
    if (error is ApiException && error.kind == ApiFailureKind.rejected) return ofCode(error.code);
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => connection,
      _ => unknown,
    };
  }

  // The server's message is shown as-is, except for bare validation errors that would mean nothing to a rider.
  static String? serverMessageOf(Object error) {
    if (error is! ApiException || error.kind != ApiFailureKind.rejected) return null;
    if (error.code?.toLowerCase() == 'validation_failed') return null;
    final message = error.message.trim();
    return message.isEmpty ? null : message;
  }
}

enum RouteReviewNotice {
  tripChanged('Your trip changed, so here’s the updated price.');

  const RouteReviewNotice(this.message);

  final String message;
}

sealed class RouteChangeState {
  const RouteChangeState(this.draft);

  final RouteDraft draft;
}

final class RouteDrafting extends RouteChangeState {
  const RouteDrafting(super.draft);
}

final class RoutePlacing extends RouteChangeState {
  const RoutePlacing(super.draft, this.place);

  final Place place;
}

final class RouteQuoting extends RouteChangeState {
  const RouteQuoting(super.draft);
}

final class RouteReviewing extends RouteChangeState {
  const RouteReviewing(super.draft, this.quote, {this.notice, this.isApplying = false});

  final RouteQuote quote;
  final RouteReviewNotice? notice;
  final bool isApplying;

  RouteReviewing applying() => RouteReviewing(draft, quote, notice: notice, isApplying: true);
}

final class RouteFailed extends RouteChangeState {
  const RouteFailed(this.reason, super.draft, {this.quote, this.serverMessage});

  final RouteChangeFailure reason;
  final RouteQuote? quote;
  final String? serverMessage;

  String get message => serverMessage ?? reason.message;
}

final class RouteApplied extends RouteChangeState {
  const RouteApplied(super.draft, this.trip);

  final Trip trip;
}

enum TripNotice {
  fareUpdated('Your fare has been updated'),
  routeUpdated('Route updated. Your driver has been told.'),
  packagePickedUp('Package picked up. You can make your payment now');

  const TripNotice(this.message);

  final String message;
}
