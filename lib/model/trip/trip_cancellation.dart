import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/trip/fee_payer.dart';
import 'package:sanga_ride/model/trip/trip.dart';
import 'package:sanga_ride/model/trip/wrapup/payment.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

// TODO(board #270): drop the built-in cancel reasons, driver-late rule and note rule when GET /trips/{id}/cancellation returns reasons[{code,label,needsNote,maxNoteLength}]
// TODO(board #391): add the pay outside the app reason when GET /rides/cancellation-reasons lists it and the owner brings it back
enum CancelReason {
  driverLate('driver_late', 'Driver is taking too long', 'Driver taking too long'),
  driverAsked('driver_asked', 'Driver asked me to cancel', 'Driver asked me to cancel'),
  mismatch('vehicle_mismatch', 'Driver or vehicle doesn’t match', 'Driver or vehicle doesn’t match'),
  noLongerNeeded('no_longer_needed', 'I no longer need this ride', 'No longer needed'),
  safety('safety_concern', 'Safety concern', 'Safety concern'),
  other('other', 'Other', 'Other');

  const CancelReason(this.code, this.label, this.summary);

  static const int maxNoteLength = 200;

  final String code;
  final String label;
  final String summary;

  static List<CancelReason> availableFor(TripStatus status) => [
    for (final reason in values)
      if (reason != driverLate || status == TripStatus.driverEnRoute) reason,
  ];

  bool get needsNote => this == other;

  bool get isSafety => this == safety;

  bool isValidWith(String note) => !needsNote || note.trim().isNotEmpty;
}

class CancellationRefund {
  const CancellationRefund({required this.amount, required this.method});

  final Money amount;
  final PaymentMethod? method;

  String get destination => method == null ? 'original payment method' : method!.label.toLowerCase();
}

class CancellationReview {
  const CancellationReview({
    required this.fee,
    required this.refund,
    required this.paymentMethod,
    this.payer = FeePayer.unknown,
    this.message,
    this.owed,
    this.isFree = false,
    this.freeUntil,
  });

  factory CancellationReview.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    final feeObject = reader.objectOrNull('fee');
    final feeAmount = feeObject == null ? reader.money('fee') : feeObject.money('amount');
    final refund = reader.objectOrNull('refund');
    final paymentMethod = PaymentMethod.tryFromCode(JsonReader.of(reader.raw['paymentMethod']).strOrNull('type'));
    return CancellationReview(
      fee: feeAmount,
      isFree: reader.boolOr('free', !feeAmount.isPositive),
      freeUntil: reader.timeOrNull('freeUntil')?.toLocal(),
      refund: refund != null && refund.boolOr('applicable', false)
          ? CancellationRefund(amount: refund.money('amount'), method: paymentMethod)
          : null,
      paymentMethod: paymentMethod,
      payer: FeePayer.fromJson(reader.raw),
      message: feeObject?.strOrNull('notice'),
      owed: reader.moneyOrNull('outstandingBalance') ?? feeObject?.moneyOrNull('outstandingBalance'),
    );
  }

  final Money fee;
  final CancellationRefund? refund;
  final PaymentMethod? paymentMethod;
  final FeePayer payer;
  final String? message;
  final Money? owed;
  final bool isFree;
  final DateTime? freeUntil;

  bool get hasFee => !isFree && fee.isPositive;

  bool get leavesBalanceOwed => owed?.isPositive ?? false;
}

class CancelOutcome {
  const CancelOutcome({required this.tripId, required this.feeCharged, required this.message});

  factory CancelOutcome.fromJson(Map<String, dynamic> json, {FeePayer payer = FeePayer.unknown}) {
    final reader = JsonReader.of(json);
    final fee = reader.money('cancellationFee');
    final feeNote = fee.isPositive ? payer.feeTakenNote(fee.format()) : 'No fee was charged.';
    return CancelOutcome(tripId: reader.str('id'), feeCharged: fee, message: reader.strOr('message', feeNote));
  }

  final String tripId;
  final Money feeCharged;
  final String message;
}

enum CancelFailure {
  reviewUnavailable(
    'review_unavailable',
    'We couldn’t check the fee',
    '${SangaCommonCopy.connectionAnotherGo} Your ride is still on.',
    primaryLabel: 'Try again',
    secondaryLabel: 'Not now',
  ),
  connection(
    'connection',
    'We couldn’t cancel your ride',
    '${SangaCommonCopy.connectionAnotherGo} Your ride is still on.',
    primaryLabel: 'Try again',
    secondaryLabel: 'Not now',
  ),
  unknown(
    'unknown',
    SangaCommonCopy.somethingWentWrong,
    '${SangaCommonCopy.serverTrouble} Your ride is still on.',
    primaryLabel: 'Try again',
    secondaryLabel: 'Not now',
  ),
  outcomeUnknown(
    'outcome_unknown',
    'We’re still checking',
    'We haven’t confirmed whether your ride was cancelled yet. Check again in a moment.',
    primaryLabel: 'Check again',
    secondaryLabel: 'Back to my trip',
  ),
  feeChanged(
    'fee_changed',
    'The fee changed',
    'Your driver’s progress changed the cancellation fee. Check the new fee before you cancel.',
    primaryLabel: 'Review the fee',
  ),
  tripNotCancellable(
    'trip_not_cancellable',
    'This ride can’t be cancelled now',
    'Your ride has already moved on, so there’s nothing to cancel.',
    primaryLabel: 'Back to my trip',
  ),
  alreadyCancelled(
    'already_cancelled',
    'This ride is already cancelled',
    'It was cancelled before your request went through.',
    primaryLabel: 'Back to my trip',
  );

  const CancelFailure(this.code, this.title, this.message, {required this.primaryLabel, this.secondaryLabel});

  final String code;
  final String title;
  final String message;
  final String primaryLabel;
  final String? secondaryLabel;

  bool get canRetry => secondaryLabel != null;

  bool get isStale => this == tripNotCancellable || this == alreadyCancelled;

  bool get isFeeChange => this == feeChanged;

  static CancelFailure fromCode(String? code) => enumByCode(values, code, (failure) => failure.code, unknown);

  static CancelFailure of(Object error, {required CancelFailure fallback}) {
    if (error is! ApiException) return unknown;
    if (error.kind == ApiFailureKind.rejected) return fromCode(error.code);
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => fallback,
      _ => unknown,
    };
  }
}

sealed class CancelState {
  const CancelState();
}

final class CancelChoosing extends CancelState {
  const CancelChoosing({this.reason, this.note = ''});

  final CancelReason? reason;
  final String note;

  bool get canContinue => reason?.isValidWith(note) ?? false;

  CancelChoosing withReason(CancelReason value) => CancelChoosing(reason: value, note: note);

  CancelChoosing withNote(String value) => CancelChoosing(reason: reason, note: value);
}

final class CancelLoadingReview extends CancelState {
  const CancelLoadingReview(this.reason, this.note);

  final CancelReason reason;
  final String note;
}

final class CancelReviewing extends CancelState {
  const CancelReviewing(this.reason, this.note, this.review, {this.isSubmitting = false, this.feeWas});

  final CancelReason reason;
  final String note;
  final CancellationReview review;
  final bool isSubmitting;
  final Money? feeWas;

  CancelReviewing submitting() => CancelReviewing(reason, note, review, isSubmitting: true);
}

final class CancelFailed extends CancelState {
  const CancelFailed(this.failure, this.previous);

  final CancelFailure failure;
  final CancelState previous;
}

final class CancelSettled extends CancelState {
  const CancelSettled(this.failure, {this.message});

  final CancelFailure failure;
  final String? message;

  bool get isCancelled => failure == CancelFailure.alreadyCancelled;
}

final class CancelDone extends CancelState {
  const CancelDone(this.outcome);

  final CancelOutcome outcome;
}
