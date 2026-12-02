import 'dart:developer';

import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/groups/group_bindings.dart';
import 'package:sanga_ride/controller/rider/groups/groups_controller.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/group_endpoints.dart';
import 'package:sanga_ride/core/services/auth_config.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/api/who_for_endpoints.dart';
import 'package:sanga_ride/model/groups/group_models.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/model/ride/ride_load_problem.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show ConnectionMonitor, OtpSession, ResponseData;

class RideForController extends GetxController {
  final _api = Get.find<ApiService>();

  final Rx<RideFor> _rideFor = Rx<RideFor>(const RideForMe());
  final Rx<PassengerFlowState> _passenger = Rx<PassengerFlowState>(const PassengerIdle());
  final Rx<RideForListState<FamilyMember>> _family = Rx<RideForListState<FamilyMember>>(const RideForListLoading());
  final Rx<RideForListState<BusinessProfile>> _business = Rx<RideForListState<BusinessProfile>>(
    const RideForListLoading(),
  );
  final Rxn<FamilyMember> _pickedMember = Rxn<FamilyMember>();
  final Rxn<BusinessProfile> _pickedProfile = Rxn<BusinessProfile>();
  final RxList<Place> companyPlaces = <Place>[].obs;

  RideFor get rideFor => _rideFor.value;

  Rx<RideFor> get rideForRx => _rideFor;

  PassengerFlowState get passengerState => _passenger.value;

  RideForListState<FamilyMember> get family => _family.value;

  final RxBool _isInFamily = false.obs;

  bool get isInFamily => _isInFamily.value;

  RideForListState<BusinessProfile> get business => _business.value;

  FamilyMember? get pickedMember => _pickedMember.value;

  BusinessProfile? get pickedProfile => _pickedProfile.value;

  void select(RideFor value) => _rideFor.value = value;

  void reset() {
    _rideFor.value = const RideForMe();
    _passenger.value = const PassengerIdle();
    _pickedMember.value = null;
    _pickedProfile.value = null;
  }

  void pickMember(FamilyMember member) => _pickedMember.value = member;

  void pickProfile(BusinessProfile profile) => _pickedProfile.value = profile;

  void confirmMember() {
    final member = pickedMember;
    if (member != null) select(RideForFamily(member: member));
  }

  void confirmBusiness({required String purpose, String? note}) {
    final profile = pickedProfile;
    if (profile == null) return;
    select(RideForBusiness(profile: profile, purpose: purpose, note: note));
  }

  void confirmPassenger() {
    final state = passengerState;
    if (state is PassengerVerified) select(state.rideFor);
  }

  void clearPassengerFlow() => _passenger.value = const PassengerIdle();

  void clearPassengerSendFailure() {
    if (passengerState is PassengerSendFailed) _passenger.value = const PassengerIdle();
  }

  void clearPassengerCodeFailure() {
    final state = passengerState;
    if (state is! PassengerCodePending || state.failure == null || state.needsNewCode) return;
    _passenger.value = PassengerCodePending(info: state.info, verification: state.verification);
  }

  Future<({GroupDetail detail, GroupMember? me})?> _groupOf(GroupKind kind) async {
    final groups = Get.find<GroupsController>();
    await groups.open();
    if (groups.state is GroupsFailed) throw const FormatException('groups unavailable');
    final summary = groups.groupOf(kind);
    if (summary == null) return null;
    final group = GroupControllers.group(summary.id);
    await group.open();
    final detail = group.detail;
    if (detail == null) throw const FormatException('group unavailable');
    return (detail: detail, me: group.me);
  }

  Future<void> loadFamily() async {
    if (family is! RideForListLoaded) _family.value = const RideForListLoading();
    try {
      final found = await _groupOf(GroupKind.family);
      _isInFamily.value = found != null;
      final members = found == null
          ? <FamilyMember>[]
          : [
              for (final member in found.detail.members)
                if (!member.isInvited && member.id != found.me?.id)
                  FamilyMember(
                    id: member.id,
                    groupId: found.detail.id,
                    groupName: found.detail.name,
                    name: member.name,
                    relationship: member.relation,
                    phone: member.phone,
                    isYou: member.id == found.me?.id,
                  ),
            ];
      _family.value = RideForListLoaded(members);
      _pickedMember.value = members.firstWhereOrNull((member) => member.id == pickedMember?.id);
      final current = rideFor;
      if (current is RideForFamily) _pickedMember.value ??= members.firstWhereOrNull((m) => m.id == current.member.id);
    } catch (e) {
      log('loadFamily failed: $e');
      if (family is! RideForListLoaded) _family.value = RideForListFailed(problem: RideLoadProblem.of(e));
    }
  }

  Future<void> loadBusinesses() async {
    if (business is! RideForListLoaded) _business.value = const RideForListLoading();
    try {
      final found = await _groupOf(GroupKind.business);
      final profiles = found == null
          ? <BusinessProfile>[]
          : [
              BusinessProfile(
                id: found.detail.id,
                companyName: found.detail.name,
                role: found.me?.relation ?? 'Team member',
                purposes: found.detail.recentPurposes,
              ),
            ];
      _business.value = RideForListLoaded(profiles);
      _pickedProfile.value = profiles.firstWhereOrNull((profile) => profile.id == pickedProfile?.id);
      final current = rideFor;
      if (current is RideForBusiness) {
        _pickedProfile.value ??= profiles.firstWhereOrNull((p) => p.id == current.profile.id);
      }
      if (profiles.length == 1) _pickedProfile.value ??= profiles.first;
    } catch (e) {
      log('loadBusinesses failed: $e');
      if (business is! RideForListLoaded) _business.value = RideForListFailed(problem: RideLoadProblem.of(e));
    }
  }

  Future<void> loadCompanyPlaces() async {
    final current = rideFor;
    if (current is! RideForBusiness) return companyPlaces.clear();
    try {
      final response = await _api.get(GroupEndpoints.placesOf(current.profile.id), suppressErrorToast: true);
      if (rideFor == current) companyPlaces.assignAll(_placesIn(response.data));
    } catch (e) {
      log('loadCompanyPlaces failed: $e');
      companyPlaces.clear();
    }
  }

  List<Place> _placesIn(Object? body) {
    final data = body is Map ? body['data'] : null;
    final rows = data is Map ? data['places'] ?? data['items'] : data;
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map) Place.fromJson(Map<String, dynamic>.from(row)),
    ].where((place) => place.coordinates != null).toList();
  }

  IdempotencyKey? _codeKey;
  String? _codeSignature;

  bool get _isOffline => ConnectionMonitor.current?.isOnline == false;

  IdempotencyKey _keyFor(PassengerInfo info, {required bool isResend}) {
    final signature = '${info.toJson()}${isResend ? 'resend' : ''}';
    if (_codeKey == null || _codeSignature != signature) {
      _codeKey = IdempotencyKey.newFor(IdempotencyIntent.passengerCode);
      _codeSignature = signature;
    }
    return _codeKey!;
  }

  Future<bool> sendPassengerCode(PassengerInfo info) async {
    if (passengerState is PassengerSending) return false;
    if (_isOffline) {
      _passenger.value = const PassengerSendFailed(PassengerFailure.connection);
      return false;
    }
    _passenger.value = const PassengerSending();
    try {
      final verification = await _requestCode(info, isResend: false);
      _passenger.value = PassengerCodePending(info: info, verification: verification);
      _codeKey = null;
      return true;
    } catch (e) {
      log('sendPassengerCode failed: $e');
      _passenger.value = PassengerSendFailed(PassengerFailure.of(e));
      return false;
    }
  }

  Future<bool> resendPassengerCode() async {
    final state = passengerState;
    if (state is! PassengerCodePending || state.isResending) return false;
    if (_isOffline) {
      _passenger.value = PassengerCodePending(
        info: state.info,
        verification: state.verification,
        failure: PassengerFailure.connection,
      );
      return false;
    }
    _passenger.value = PassengerCodePending(info: state.info, verification: state.verification, isResending: true);
    try {
      final verification = await _requestCode(state.info, isResend: true, passengerId: state.verification.id);
      _passenger.value = PassengerCodePending(info: state.info, verification: verification);
      _codeKey = null;
      return true;
    } catch (e) {
      log('resendPassengerCode failed: $e');
      final delay = e is ApiException ? OtpSession.resendDelayOf(e) : null;
      _passenger.value = PassengerCodePending(
        info: state.info,
        verification: delay == null ? state.verification : state.verification.restartedAfter(delay),
        failure: PassengerFailure.of(e),
      );
      return false;
    }
  }

  Future<bool> verifyPassengerCode(String code) async {
    final state = passengerState;
    if (state is! PassengerCodePending || state.isResending) return false;
    if (_isOffline) {
      _passenger.value = PassengerCodePending(
        info: state.info,
        verification: state.verification,
        failure: PassengerFailure.connection,
      );
      return false;
    }
    _passenger.value = PassengerChecking(info: state.info, verification: state.verification);
    try {
      await _api.post(
        WhoForEndpoints.passengerVerifyOf(state.verification.id),
        data: {'code': code},
        suppressErrorToast: true,
      );
      _passenger.value = PassengerVerified(
        rideFor: RideForSomeone(passenger: state.info, passengerId: state.verification.id, verifiedAt: DateTime.now()),
        verification: state.verification,
      );
      return true;
    } catch (e) {
      log('verifyPassengerCode failed: $e');
      _passenger.value = PassengerCodePending(
        info: state.info,
        verification: state.verification,
        failure: PassengerFailure.of(e),
        attemptsLeft: e is ApiException ? (e.data['attemptsLeft'] as num?)?.toInt() : null,
      );
      return false;
    }
  }

  Future<PassengerVerification> _requestCode(PassengerInfo info, {required bool isResend, String? passengerId}) async {
    await AuthConfig.ensureOtpLength(_api);
    final response = await _api.post(
      passengerId == null ? WhoForEndpoints.passengerOtp : WhoForEndpoints.passengerResendOf(passengerId),
      data: passengerId == null ? info.toJson() : null,
      key: _keyFor(info, isResend: isResend),
      suppressErrorToast: true,
    );
    return PassengerVerification.fromJson(response.dataMap, id: passengerId);
  }
}
