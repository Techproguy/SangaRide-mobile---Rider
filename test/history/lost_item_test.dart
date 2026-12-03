import 'package:flutter_test/flutter_test.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/model/history/history_item.dart';
import 'package:sanga_ride/model/history/lost_item.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show Money;

const _place = Place(placeId: 'p', name: 'Ikeja', address: 'Ikeja');

HistoryDetail _detail({
  HistoryStatus status = HistoryStatus.completed,
  HistoryKind kind = HistoryKind.ride,
  required DateTime occurredAt,
}) => HistoryDetail(
  id: '27b3ca5c-2581-4aa6-98c8-1a123369f3f5',
  kind: kind,
  status: status,
  category: RideCategory.go,
  reference: 'SR-93372500',
  requestedAt: occurredAt,
  occurredAt: occurredAt,
  route: const HistoryRoute(pickup: _place, stops: [], dropoff: _place),
  fare: Money.zero('NGN'),
  lines: const [],
  events: const [],
);

ApiException _rejected(int status, Map<String, dynamic> body, {ApiFailureKind kind = ApiFailureKind.rejected}) =>
    ApiException(
      kind: kind,
      message: body['message'] as String? ?? '',
      statusCode: status,
      code: body['code'] as String?,
      data: body,
      isMutation: true,
    );

void main() {
  group('30-day eligibility', () {
    final now = DateTime(2026, 12, 3, 12);

    test('a ride completed today or exactly 30 days ago can be reported', () {
      expect(LostItemRules.isEligible(_detail(occurredAt: now.subtract(const Duration(hours: 2))), now), isTrue);
      expect(LostItemRules.isEligible(_detail(occurredAt: now.subtract(const Duration(days: 30))), now), isTrue);
    });

    test('a ride completed more than 30 days ago cannot', () {
      final old = _detail(occurredAt: now.subtract(const Duration(days: 30, minutes: 1)));
      expect(LostItemRules.isEligible(old, now), isFalse);
    });

    test('cancelled rides and deliveries cannot', () {
      final recent = now.subtract(const Duration(days: 1));
      expect(LostItemRules.isEligible(_detail(occurredAt: recent, status: HistoryStatus.cancelled), now), isFalse);
      expect(LostItemRules.isEligible(_detail(occurredAt: recent, kind: HistoryKind.delivery), now), isFalse);
    });

    test('a completion time slightly in the future (clock skew) still counts', () {
      expect(LostItemRules.isEligible(_detail(occurredAt: now.add(const Duration(minutes: 2))), now), isTrue);
    });
  });

  group('form validation', () {
    test('description must be 3 to 1,000 characters after trimming', () {
      expect(const LostItemDraft(description: '  ab  ').descriptionError, LostItemFieldError.descriptionTooShort);
      expect(const LostItemDraft(description: 'abc').descriptionError, isNull);
      expect(LostItemDraft(description: 'a' * 1000).descriptionError, isNull);
      expect(LostItemDraft(description: 'a' * 1001).descriptionError, LostItemFieldError.descriptionTooLong);
    });

    test('contact phone is optional but must be E.164 when given', () {
      expect(const LostItemDraft(description: 'Black bag').phoneError, isNull);
      expect(const LostItemDraft(description: 'Black bag', contactPhone: '   ').phoneError, isNull);
      expect(const LostItemDraft(description: 'Black bag', contactPhone: '+2348099000001').phoneError, isNull);
      expect(const LostItemDraft(description: 'Black bag', contactPhone: '+234 809 900-0001').phoneError, isNull);
      expect(
        const LostItemDraft(description: 'Black bag', contactPhone: '08099000001').phoneError,
        LostItemFieldError.phoneInvalid,
      );
      expect(
        const LostItemDraft(description: 'Black bag', contactPhone: '+0123456789').phoneError,
        LostItemFieldError.phoneInvalid,
      );
      expect(const LostItemDraft(description: 'Black bag', contactPhone: '+1234567').phoneError, isNotNull);
      expect(const LostItemDraft(description: 'Black bag', contactPhone: '+1234567890123456').phoneError, isNotNull);
    });

    test('isValid needs both fields to pass', () {
      expect(const LostItemDraft(description: 'Black bag', contactPhone: '+2348099000001').isValid, isTrue);
      expect(const LostItemDraft(description: 'ab', contactPhone: '+2348099000001').isValid, isFalse);
      expect(const LostItemDraft(description: 'Black bag', contactPhone: '0809').isValid, isFalse);
    });
  });

  group('request body', () {
    test('sends the trimmed description and the normalised phone', () {
      const draft = LostItemDraft(description: '  Black umbrella, back seat  ', contactPhone: ' +234 809 900 0001 ');
      expect(draft.toBody(), {'description': 'Black umbrella, back seat', 'contactPhone': '+2348099000001'});
    });

    test('leaves contactPhone out when empty and never sends photoUrls', () {
      const draft = LostItemDraft(description: 'Black umbrella');
      expect(draft.toBody(), {'description': 'Black umbrella'});
    });
  });

  group('responses (staging shapes)', () {
    test('201 reads issueId and reference', () {
      final report = LostItemReport.fromJson({
        'issueId': 'b6111768-7822-4254-a0df-a23c4975fe45',
        'reference': 'SR-77150513',
        'type': 'LOST_ITEM',
        'status': 'reported',
        'rideId': '27b3ca5c-2581-4aa6-98c8-1a123369f3f5',
        'createdAt': '2026-12-03T05:02:00.835Z',
      });
      expect(report.issueId, 'b6111768-7822-4254-a0df-a23c4975fe45');
      expect(report.reference, 'SR-77150513');
    });

    test('409 lost_item_already_reported carries the existing case id', () {
      final outcome = LostItemErrors.rejectionOf(
        _rejected(409, {
          'statusCode': 409,
          'message': 'You have already reported a lost item for this trip',
          'code': 'lost_item_already_reported',
          'errors': [
            {'code': 'LOST_ITEM_ALREADY_REPORTED', 'issueId': 'b6111768-7822-4254-a0df-a23c4975fe45'},
          ],
        }),
      );
      expect(outcome, isA<LostItemAlreadyReported>());
      expect((outcome! as LostItemAlreadyReported).issueId, 'b6111768-7822-4254-a0df-a23c4975fe45');
    });

    test('400 validation_failed maps field errors inline with the server copy', () {
      final outcome = LostItemErrors.rejectionOf(
        _rejected(400, {
          'message': 'Validation failed',
          'code': 'validation_failed',
          'errors': [
            {'path': 'description', 'message': 'Describe the item', 'code': 'too_small', 'field': 'description'},
            {
              'path': 'contactPhone',
              'message': 'Enter a valid phone number',
              'code': 'invalid_format',
              'field': 'contactPhone',
            },
          ],
        }),
      );
      expect(outcome, isA<LostItemInvalid>());
      final invalid = outcome! as LostItemInvalid;
      expect(invalid.description, 'Describe the item');
      expect(invalid.contactPhone, 'Enter a valid phone number');
      expect(invalid.other, isNull);
    });

    test('a 5xx is not treated as a form rejection', () {
      expect(LostItemErrors.rejectionOf(_rejected(500, const {}, kind: ApiFailureKind.server)), isNull);
    });
  });
}
