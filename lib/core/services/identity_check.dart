import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/idempotency_intents.dart';
import 'package:sanga_ride/core/api/verification_endpoints.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

// TODO(board #349): start the rider check only when /me says identity is required, once it sends that and the owner brings it back
DiditCheck buildIdentityCheck({required ApiService api, required Future<Verification> Function() read}) => DiditCheck(
  startSession: (purpose) async {
    final response = await api.post(
      VerificationEndpoints.kycSession,
      key: IdempotencyKey.newFor(IdempotencyIntent.kycSession),
      data: {'purpose': purpose.code},
      suppressErrorToast: true,
    );
    return response.dataMapOrEmpty;
  },
  readResult: () async => (await read()).identityResult,
);

Future<Verification> readVerification(ApiService api) async {
  final response = await api.get(VerificationEndpoints.status, suppressErrorToast: true);
  return Verification.fromJson(response.dataMapOrEmpty);
}
