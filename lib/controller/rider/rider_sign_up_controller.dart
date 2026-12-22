import 'dart:async';
import 'dart:developer';

import 'package:dio/dio.dart' show Response;
import 'package:get/get.dart' hide Response;
import 'package:sanga_ride/controller/shared/auth_controller.dart';
import 'package:sanga_ride/core/api/account_endpoints.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/api/places_endpoints.dart';
import 'package:sanga_ride/core/constants.dart';
import 'package:sanga_ride/core/services/identity_check.dart';
import 'package:sanga_ride/core/services/selfie_verifier.dart';
import 'package:sanga_ride/core/services/session_restore.dart';
import 'package:sanga_ride/core/copy/auth_problem_copy.dart';
import 'package:sanga_ride/model/auth/auth_problem.dart';
import 'package:sanga_ride/model/auth/social_outcome.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/places/saved_place.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show ConnectionMonitor, DiditCheck, OtpSession;
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaRegion, SangaSelfieOutcome;

typedef SignUpDraft = ({String firstName, String lastName, String phone});

class RiderSignUpController extends GetxController {
  static const String homeStepCode = 'home';
  static const Duration skipCap = Duration(seconds: 3);
  static const String emailField = 'email';
  static const String birthdayField = 'birthday';
  static const String referralField = 'referralCode';
  static const Set<String> _detailFields = {emailField, birthdayField, referralField};

  final _api = Get.find<ApiService>();
  final _selfie = SelfieVerifier();
  late final DiditCheck identity = buildIdentityCheck(api: _api, read: () => readVerification(_api));

  final RxBool _isSaving = false.obs;
  final RxnString _phoneError = RxnString();
  final RxnString _formError = RxnString();
  final RxnString _emailError = RxnString();
  final RxMap<String, String> _fieldErrors = <String, String>{}.obs;

  IdempotencyKey? _signUpKey;
  String? _signUpSignature;
  IdempotencyKey? _homeKey;
  String? _homeSignature;

  String? _unansweredPhone;
  bool sendsToSignIn = false;

  SignUpDraft? draft;
  SocialPrefill? prefill;

  bool get isSaving => _isSaving.value;

  String? get phoneError => _phoneError.value;

  String? get formError => _formError.value;

  String? get emailError => _emailError.value;

  void clearEmailError() => _emailError.value = null;

  String? fieldError(String field) => _fieldErrors[field];

  void clearFieldError(String field) => _fieldErrors.remove(field);

  void clearPhoneError() {
    if (_phoneError.value != null) _phoneError.value = null;
    if (_formError.value != null) _formError.value = null;
  }

  bool get _isOffline => ConnectionMonitor.current?.isOnline == false;

  Future<OtpSession?> start({required String firstName, required String lastName, required String phone}) async {
    if (_isSaving.value) return null;
    _phoneError.value = null;
    _formError.value = null;
    sendsToSignIn = false;
    if (_isOffline) {
      _formError.value = AuthProblem.offline.message;
      return null;
    }
    _isSaving.value = true;
    try {
      if (await Get.find<AuthController>().isRegistered(phone)) {
        if (phone == _unansweredPhone) {
          sendsToSignIn = true;
          return null;
        }
        _phoneError.value = AccountProblem.phoneTaken.message;
        return null;
      }
      final body = {
        'role': SangaConstants.userType,
        'firstName': firstName,
        'lastName': lastName,
        'country': (SangaRegion.ofPhone(phone) ?? SangaRegion.current).isoCode,
        'phone': phone,
        'signupToken': ?prefill?.signupToken,
      };
      final response = await _postSignUp(body, phone);
      _signUpKey = null;
      _unansweredPhone = null;
      draft = (firstName: firstName, lastName: lastName, phone: phone);
      return OtpSession.fromData((response.data as Map)['data']);
    } catch (e) {
      log('start sign up failed: $e');
      if (AccountProblem.of(e) == AccountProblem.phoneTaken) {
        _phoneError.value = AccountProblem.phoneTaken.message;
        return null;
      }
      _formError.value = _messageOf(e);
      return null;
    } finally {
      _isSaving.value = false;
    }
  }

  Future<Response<dynamic>> _postSignUp(Map<String, dynamic> body, String phone) async {
    try {
      return await _api.post(
        AppEndpoints.signUp,
        data: body,
        key: _keyFor(body, isHome: false),
        suppressErrorToast: true,
      );
    } on ApiException catch (e) {
      if (e.outcomeUnknown) _unansweredPhone = phone;
      rethrow;
    }
  }

  Future<bool> saveProfile({required String email, required DateTime birthday, String? referralCode}) {
    return _save(() async {
      final response = await _api.patch(
        AccountEndpoints.onboardingDetails,
        data: {
          'email': email,
          'birthday': birthday.toIso8601String().substring(0, 10),
          'referralCode': ?referralCode,
          'acceptTerms': true,
        },
        suppressErrorToast: true,
      );
      await Get.find<SessionRestore>().refreshQuietly();
      return response;
    });
  }

  @override
  void onClose() {
    identity.dispose();
    super.onClose();
  }

  Future<SangaSelfieOutcome> verifySelfie(String photoPath) => _selfie.verify(photoPath);

  Future<bool> saveHome(Place place, {required bool isFromGps}) {
    final body = SavedPlace.requestBody(kind: SavedPlaceKind.home, label: SavedPlaceKind.home.label, place: place);
    return _save(() async {
      await _api.put(
        AccountEndpoints.onboardingLocation,
        data: _locationOf(place, isFromGps: isFromGps),
        suppressErrorToast: true,
      );
      return _api.post(PlacesEndpoints.saved, data: body, key: _keyFor(body, isHome: true), suppressErrorToast: true);
    }, onDone: () => _homeKey = null);
  }

  static Map<String, dynamic> _locationOf(Place place, {required bool isFromGps}) => {
    'source': isFromGps ? 'current_location' : 'search',
    'placeId': place.placeId,
    'name': place.name,
    'address': place.address,
    'latitude': ?place.coordinates?.latitude,
    'longitude': ?place.coordinates?.longitude,
  };

  void skipHome() {
    if (_isOffline) return;
    unawaited(_sendSkip(homeStepCode));
  }

  Future<void> _sendSkip(String step) async {
    try {
      await _api
          .post(
            AccountEndpoints.onboardingSkip,
            data: {'step': step},
            key: IdempotencyKey.newFor(IdempotencyIntent.skipOnboardingStep(step)),
            suppressErrorToast: true,
          )
          .timeout(skipCap);
    } catch (e) {
      log('skip $step failed: $e');
    }
  }

  IdempotencyKey _keyFor(Map<String, dynamic> body, {required bool isHome}) {
    final signature = body.toString();
    if (isHome) {
      if (_homeKey == null || _homeSignature != signature) {
        _homeKey = IdempotencyKey.newFor(IdempotencyIntent.saveHome);
        _homeSignature = signature;
      }
      return _homeKey!;
    }
    if (_signUpKey == null || _signUpSignature != signature) {
      _signUpKey = IdempotencyKey.newFor(IdempotencyIntent.signUp);
      _signUpSignature = signature;
    }
    return _signUpKey!;
  }

  Future<bool> _save(Future<Object?> Function() request, {void Function()? onDone}) async {
    if (_isSaving.value) return false;
    _formError.value = null;
    _emailError.value = null;
    _fieldErrors.clear();
    if (_isOffline) {
      _formError.value = AuthProblem.offline.message;
      return false;
    }
    _isSaving.value = true;
    try {
      await request();
      onDone?.call();
      return true;
    } catch (e) {
      log('sign up step failed: $e');
      final problem = AccountProblem.of(e);
      if (problem == AccountProblem.emailTaken) {
        _emailError.value = problem.message;
        return false;
      }
      if (problem == AccountProblem.tooYoung) {
        _fieldErrors[birthdayField] = problem.message;
        return false;
      }
      if (_showFieldErrors(e)) return false;
      _formError.value = _messageOf(e);
      return false;
    } finally {
      _isSaving.value = false;
    }
  }

  bool _showFieldErrors(Object error) {
    if (error is! ApiException) return false;
    final errors = error.data['errors'];
    if (errors is! List) return false;
    var isShown = false;
    for (final item in errors) {
      if (item is! Map) continue;
      final field = item['field'];
      final message = item['message'];
      if (field is! String || !_detailFields.contains(field) || message is! String || message.isEmpty) continue;
      _fieldErrors.putIfAbsent(field, () => message);
      isShown = true;
    }
    return isShown;
  }

  String _messageOf(Object error) {
    if (error is ApiException && error.kind == ApiFailureKind.rejected) return ApiFailureCopy.rejectionMessage(error);
    return AuthProblem.of(error).message;
  }
}
