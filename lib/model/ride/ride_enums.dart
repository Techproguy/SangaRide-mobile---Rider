// Ride enum values from GET /config/ride-enums (board #388 §2.1). The server sends lowercase snake_case and, for one
// release, may still send the old uppercase forms, so every code here is matched without regard to case.

bool sameCode(String? a, String? b) => a != null && b != null && a.trim().toLowerCase() == b.trim().toLowerCase();

E enumByCodeIgnoringCase<E>(Iterable<E> values, String? code, String Function(E value) codeOf, E fallback) {
  for (final value in values) {
    if (sameCode(codeOf(value), code)) return value;
  }
  return fallback;
}

E? tryEnumByCodeIgnoringCase<E>(Iterable<E> values, String? code, String Function(E value) codeOf) {
  for (final value in values) {
    if (sameCode(codeOf(value), code)) return value;
  }
  return null;
}

enum RideAction {
  cancel('cancel'),
  addStop('add_stop'),
  removeStop('remove_stop'),
  changeDestination('change_destination'),
  endHere('end_here'),
  endHourly('end_hourly'),
  extend('extend'),
  unknown('unknown');

  const RideAction(this.code);

  final String code;

  static RideAction fromCode(String? code) => enumByCodeIgnoringCase(values, code, (action) => action.code, unknown);
}

enum StopStatus {
  pending('pending'),
  reached('reached'),
  departed('departed'),
  removed('removed'),
  unknown('unknown');

  const StopStatus(this.code);

  final String code;

  bool get isVisited => this == reached || this == departed;

  static StopStatus fromCode(String? code) => enumByCodeIgnoringCase(values, code, (status) => status.code, unknown);
}

enum RoundTripPhase {
  outbound('outbound'),
  waitingAtDestination('waiting_at_destination'),
  returning('return'),
  ended('ended'),
  unknown('unknown');

  const RoundTripPhase(this.code);

  final String code;

  static RoundTripPhase fromCode(String? code) =>
      enumByCodeIgnoringCase(values, code, (phase) => phase.code, unknown);
}

enum HourlyPhase {
  notStarted('not_started'),
  block('block'),
  overtime('overtime'),
  ended('ended'),
  unknown('unknown');

  const HourlyPhase(this.code);

  final String code;

  static HourlyPhase fromCode(String? code) => enumByCodeIgnoringCase(values, code, (phase) => phase.code, unknown);
}

// TODO(board #389): read every scheduleState from GET /config/ride-enums when the server lists them; staging sends booked
enum ScheduleState {
  booked('booked'),
  driverConfirmed('driver_confirmed'),
  confirmed('confirmed'),
  checkedIn('checked_in'),
  dispatching('dispatching'),
  driverReleased('driver_released'),
  driverLate('driver_late'),
  noDriverFound('no_driver_found'),
  unknown('unknown');

  const ScheduleState(this.code);

  final String code;

  bool get hasConfirmedDriver => this == driverConfirmed || this == confirmed || this == checkedIn;

  static ScheduleState? tryFromCode(String? code) =>
      code == null ? null : enumByCodeIgnoringCase<ScheduleState>(values, code, (state) => state.code, unknown);
}

enum ExtensionStatus {
  pending('pending'),
  accepted('accepted'),
  declined('declined'),
  expired('expired'),
  unknown('unknown');

  const ExtensionStatus(this.code);

  final String code;

  static ExtensionStatus fromCode(String? code) =>
      enumByCodeIgnoringCase(values, code, (status) => status.code, unknown);
}
