import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum FareReviewStatus {
  refunded('refunded'),
  noChange('no_change'),
  inReview('in_review');

  const FareReviewStatus(this.code);

  final String code;

  static FareReviewStatus fromCode(String? code) =>
      values.where((status) => status.code == code).firstOrNull ?? inReview;
}

enum RefundDestination {
  wallet('wallet', 'Sanga wallet', 'Instant'),
  originalMethod('original_method', 'Original card', '5 to 10 working days');

  const RefundDestination(this.code, this.label, this.timing);

  final String code;
  final String label;
  final String timing;
}

class FareReviewReason {
  const FareReviewReason({required this.code, required this.label});

  static const String driverAskedMoreMoney = 'driver_asked_more_money';

  static FareReviewReason? tryFrom(JsonReader json) {
    final code = json.strOrNull('code');
    final label = json.strOrNull('label');
    return code == null || label == null ? null : FareReviewReason(code: code, label: label);
  }

  final String code;
  final String label;

  bool get isDriverExtortion => code == driverAskedMoreMoney;
}

class FareReviewSummary {
  const FareReviewSummary({required this.id, required this.status, this.refund});

  static FareReviewSummary? tryFrom(JsonReader? json) {
    final id = json?.strOrNull('id');
    if (json == null || id == null) return null;
    return FareReviewSummary(
      id: id,
      status: FareReviewStatus.fromCode(json.strOrNull('status')),
      refund: json.moneyOrNull('refundAmount'),
    );
  }

  final String id;
  final FareReviewStatus status;
  final Money? refund;

  String get label => switch (status) {
    FareReviewStatus.inReview => 'In review',
    FareReviewStatus.refunded => refund == null ? 'Refunded' : 'Refunded ${refund!.format()}',
    FareReviewStatus.noChange => 'No change',
  };
}

class FareReviewRefund {
  const FareReviewRefund({required this.amount, this.destination, this.creditNoteNumber});

  final Money amount;
  final String? destination;
  final String? creditNoteNumber;

  String get destinationLabel => switch (destination) {
    'original_method' => 'your original card',
    _ => 'your wallet',
  };
}

class FareReviewResult {
  const FareReviewResult({required this.id, required this.status, this.refund, this.message, this.caseId});

  factory FareReviewResult.fromJson(JsonReader json) {
    final refund = json.objectOrNull('refund');
    final amount = refund?.moneyOrNull('amount');
    return FareReviewResult(
      id: json.strOr('id', ''),
      status: FareReviewStatus.fromCode(json.strOrNull('status')),
      refund: refund == null || amount == null
          ? null
          : FareReviewRefund(
              amount: amount,
              destination: refund.strOrNull('destination'),
              creditNoteNumber: refund.strOrNull('creditNoteNumber'),
            ),
      message: json.strOrNull('message'),
      caseId: json.strOrNull('caseId'),
    );
  }

  final String id;
  final FareReviewStatus status;
  final FareReviewRefund? refund;
  final String? message;
  final String? caseId;
}

enum FareReviewFailure {
  alreadyOpen(ServerCode.reviewExists, 'There’s already a review open for this trip.'),
  connection('connection', 'We couldn’t send your review. Check your connection and try again.'),
  rejected('rejected', 'We couldn’t send your review. Try again in a moment.'),
  unknown('unknown', SangaCommonCopy.serverTrouble);

  const FareReviewFailure(this.code, this.message);

  final String code;
  final String message;

  static FareReviewFailure of(ApiException error) {
    if (error.kind == ApiFailureKind.rejected) return error.code == ServerCode.reviewExists ? alreadyOpen : rejected;
    return switch (ProblemKind.of(error)) {
      ProblemOffline() => connection,
      _ => unknown,
    };
  }
}

sealed class FareReviewState {
  const FareReviewState();
}

final class FareReviewEditing extends FareReviewState {
  const FareReviewEditing({this.failure, this.serverMessage});

  final FareReviewFailure? failure;
  final String? serverMessage;

  String? get message => failure == FareReviewFailure.rejected ? serverMessage ?? failure!.message : failure?.message;
}

final class FareReviewSubmitting extends FareReviewState {
  const FareReviewSubmitting();
}

final class FareReviewDone extends FareReviewState {
  const FareReviewDone(this.result, {required this.askedForMoney});

  final FareReviewResult result;
  final bool askedForMoney;
}
