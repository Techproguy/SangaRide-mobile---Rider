import 'dart:async';
import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/ride_history_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/history_endpoints.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/model/history/fare_review.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class FareReviewController extends GetxController {
  static const int maxNoteLength = 500;

  final _api = Get.find<ApiService>();

  final RxList<FareReviewReason> _reasons = <FareReviewReason>[].obs;
  final RxBool _isLoadingReasons = false.obs;
  final RxBool _reasonsFailed = false.obs;
  final Rxn<FareReviewReason> _reason = Rxn<FareReviewReason>();
  final Rx<RefundDestination> _destination = RefundDestination.wallet.obs;
  final Rx<FareReviewState> _state = Rx<FareReviewState>(const FareReviewEditing());
  String _note = '';
  String? _rideId;
  Mutation<FareReviewResult>? _mutation;
  String? _signature;

  List<FareReviewReason> get reasons => _reasons;

  bool get isLoadingReasons => _isLoadingReasons.value;

  bool get reasonsFailed => _reasonsFailed.value;

  FareReviewReason? get reason => _reason.value;

  RefundDestination get destination => _destination.value;

  FareReviewState get state => _state.value;

  bool get isSubmitting => state is FareReviewSubmitting;

  bool get canSubmit => reason != null && !isSubmitting;

  void open(String rideId) {
    if (_rideId != rideId) {
      _releaseMutation();
      _reason.value = null;
      _note = '';
      _destination.value = RefundDestination.wallet;
    }
    _rideId = rideId;
    _state.value = const FareReviewEditing();
    unawaited(loadReasons());
  }

  Future<void> loadReasons() async {
    if (_isLoadingReasons.value) return;
    _isLoadingReasons.value = true;
    _reasonsFailed.value = false;
    try {
      final response = await _api.get(
        HistoryEndpoints.fareReviewReasons,
        queryParameters: {'market': SangaRegion.current.isoCode},
        suppressErrorToast: true,
      );
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      final listed = data is Map ? data['items'] : data;
      final items = listed is List ? listed : const [];
      _reasons.assignAll([for (final item in items) ?FareReviewReason.tryFrom(JsonReader.of(item))]);
    } catch (e) {
      log('fare review reasons failed: $e');
      if (_reasons.isEmpty) _reasonsFailed.value = true;
    } finally {
      _isLoadingReasons.value = false;
    }
  }

  void selectReason(FareReviewReason value) {
    if (!isSubmitting) _reason.value = value;
  }

  void setNote(String value) => _note = value;

  void selectDestination(RefundDestination value) {
    if (!isSubmitting) _destination.value = value;
  }

  Future<void> submit({required bool choosesDestination}) async {
    final id = _rideId;
    final chosen = reason;
    if (id == null || chosen == null || isSubmitting) return;
    _state.value = const FareReviewSubmitting();
    final note = _note.trim();
    final sent = choosesDestination ? destination : null;
    final mutation = _mutationFor(id, chosen, note, sent);
    final result = await mutation.start();
    switch (result) {
      case MutationDone<FareReviewResult>(:final value):
        _releaseMutation();
        _state.value = FareReviewDone(value, askedForMoney: chosen.isDriverExtortion);
        unawaited(Get.find<RideHistoryController>().refreshDetail());
      case MutationRejected<FareReviewResult>(:final error):
        _releaseMutation();
        _state.value = FareReviewEditing(failure: FareReviewFailure.of(error), serverMessage: error.message);
      case MutationFailed<FareReviewResult>(:final error):
        _state.value = FareReviewEditing(failure: FareReviewFailure.of(error));
      default:
        _state.value = const FareReviewEditing(failure: FareReviewFailure.unknown);
    }
  }

  Mutation<FareReviewResult> _mutationFor(String id, FareReviewReason chosen, String note, RefundDestination? sent) {
    final signature = '$id|${chosen.code}|$note|${sent?.code}';
    final existing = _mutation;
    if (existing != null && _signature == signature) {
      existing.reset(keepKey: true);
      return existing;
    }
    existing?.dispose();
    _signature = signature;
    return _mutation = Mutation<FareReviewResult>(
      intent: IdempotencyIntent.fareReview,
      run: (key) async {
        final response = await _api.post(
          HistoryEndpoints.fareReviewOf(id),
          data: {'reason': chosen.code, if (note.isNotEmpty) 'note': note, 'destination': ?sent?.code},
          key: key,
          suppressErrorToast: true,
        );
        return FareReviewResult.fromJson(JsonReader.of(response.dataMapOrEmpty));
      },
    );
  }

  void _releaseMutation() {
    _mutation?.dispose();
    _mutation = null;
    _signature = null;
  }

  @override
  void onClose() {
    _releaseMutation();
    super.onClose();
  }
}
