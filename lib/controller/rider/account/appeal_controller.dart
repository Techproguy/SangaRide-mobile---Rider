import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:get/get.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/api/account_endpoints.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/api/upload_purposes.dart';
import 'package:sanga_ride/core/services/image_compression_service.dart';
import 'package:sanga_ride/core/services/package_photo_service.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/model/account/account_restriction.dart';
import 'package:sanga_ride/model/account/appeal.dart';
import 'package:sanga_ride/model/delivery/package_photo.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaCommonCopy;

class AppealController extends GetxController {
  static const int minMessageLength = 10;
  static const int maxMessageLength = 2000;

  final _api = Get.find<ApiService>();
  final Rx<AppealState> _state = Rx<AppealState>(const AppealLoading());
  final Rxn<AppealPhoto> _photo = Rxn<AppealPhoto>();
  final Epoch _loadEpoch = Epoch();
  final Epoch _photoEpoch = Epoch();
  IdempotencyKey _submitKey = IdempotencyKey.newFor(IdempotencyIntent.appeal);

  AppealState get state => _state.value;

  AppealPhoto? get photo => _photo.value;

  AccountRestriction? get restriction => Get.find<UserController>().user?.restriction;

  bool get isWindowClosed => restriction?.appealable == false;

  // TODO(board #290): confirm the appeal type a rider sends for suspended and banned accounts
  String get _type => restriction?.isBanned == true ? 'deactivation' : 'suspension';

  Future<void> load() async {
    final epoch = _loadEpoch.next();
    _state.value = const AppealLoading();
    try {
      final response = await _api.get(AccountEndpoints.appeals, suppressErrorToast: true);
      if (!_loadEpoch.isCurrent(epoch)) return;
      _state.value = AppealReady(latest: _latestOf(JsonReader.of(response.data).raw['data']));
    } catch (error) {
      log('appeals load failed: $error');
      if (!_loadEpoch.isCurrent(epoch)) return;
      _state.value = AppealFailed(_messageOf(error));
    }
  }

  Future<void> attach(PhotoSource source) async {
    if (photo?.isUploading ?? false) return;
    final epoch = _photoEpoch.next();
    try {
      final path = await PackagePhotoService.pick(source, onPicked: () {});
      if (!_photoEpoch.isCurrent(epoch) || path == null) return;
      await _upload(path, epoch);
    } on PhotoException {
      if (_photoEpoch.isCurrent(epoch)) _setProblem(RestrictionCopy.appealPhotoFailed);
    } catch (error) {
      log('appeal photo failed: $error');
      if (_photoEpoch.isCurrent(epoch)) _setProblem(RestrictionCopy.appealPhotoFailed);
    }
  }

  Future<void> removePhoto() async {
    _photoEpoch.next();
    final path = photo?.path;
    _photo.value = null;
    await ImageCompressionService.discard(path);
  }

  Future<bool> submit(String message) async {
    final current = _state.value;
    if (current is! AppealReady || current.isSubmitting || !current.canSubmit) return false;
    if (photo?.isUploading ?? false) return false;
    final text = message.trim();
    if (text.length < minMessageLength) {
      _state.value = current.copyWith(problem: RestrictionCopy.appealTooShort(minMessageLength));
      return false;
    }
    _state.value = current.copyWith(isSubmitting: true);
    try {
      await _api.post(
        AccountEndpoints.appeals,
        data: {
          'type': _type,
          'message': text,
          if (photo?.id case final id?) 'attachments': [id],
        },
        key: _submitKey,
        suppressErrorToast: true,
      );
      _submitKey = IdempotencyKey.newFor(IdempotencyIntent.appeal);
      await removePhoto();
      await load();
      unawaited(Get.find<SessionRestore>().refreshQuietly());
      return true;
    } catch (error) {
      log('appeal submit failed: $error');
      if (ProblemKind.of(error) case ProblemRejected(:final code) when code == 'appeal_already_open') {
        await load();
        return false;
      }
      _state.value = current.copyWith(isSubmitting: false, problem: _messageOf(error));
      return false;
    }
  }

  Future<void> _upload(String path, int epoch) async {
    _photo.value = AppealPhoto(path: path, isUploading: true);
    try {
      final ref = await _api.upload(
        AccountEndpoints.uploads,
        file: File(path),
        purpose: UploadPurposes.appealEvidence,
        suppressErrorToast: true,
      );
      if (_photoEpoch.isCurrent(epoch)) _photo.value = AppealPhoto(path: path, id: ref.id);
    } catch (error) {
      log('appeal upload failed: $error');
      if (_photoEpoch.isCurrent(epoch)) _photo.value = AppealPhoto(path: path, hasFailed: true);
    }
  }

  void _setProblem(String message) {
    final current = _state.value;
    if (current is AppealReady) _state.value = current.copyWith(problem: message);
  }

  Appeal? _latestOf(Object? data) {
    final items = switch (data) {
      final List<dynamic> list => list,
      final Map<dynamic, dynamic> map when map['items'] is List => map['items'] as List<dynamic>,
      _ => const <dynamic>[],
    };
    final appeals = [
      for (final item in items)
        if (item is Map) Appeal.fromJson(JsonReader.of(item)),
    ];
    if (appeals.isEmpty) return null;
    appeals.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return appeals.first;
  }

  String _messageOf(Object error) => switch (ProblemKind.of(error)) {
    ProblemOffline() => SangaCommonCopy.offlineTryAgain,
    ProblemRejected(code: 'appeal_not_applicable') => RestrictionCopy.appealNothingToAppeal,
    _ => SangaCommonCopy.serverTrouble,
  };
}
