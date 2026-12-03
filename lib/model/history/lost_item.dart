import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

abstract final class LostItemRules {
  // TODO(board #418): read the reportable window from the trip when the server sends lostItemReportableUntil
  static const Duration window = Duration(days: 30);
  static const int minDescription = 3;
  static const int maxDescription = 1000;
  static final RegExp e164 = RegExp(r'^\+[1-9]\d{7,14}$');

  static bool isEligible(HistoryDetail detail, DateTime now) {
    if (!detail.isCompleted || detail.kind.isDelivery) return false;
    final age = now.difference(detail.occurredAt);
    return age.isNegative || age <= window;
  }

  static String normalizePhone(String value) => value.replaceAll(RegExp(r'[\s\-().]'), '');
}

enum LostItemFieldError {
  descriptionTooShort('Tell us a bit more about the item.'),
  descriptionTooLong('Keep it under 1,000 characters.'),
  phoneInvalid('Enter the number with the country code, like +234 801 234 5678.');

  const LostItemFieldError(this.message);

  final String message;
}

class LostItemDraft {
  const LostItemDraft({required this.description, this.contactPhone = ''});

  final String description;
  final String contactPhone;

  String get _description => description.trim();

  String? get _phone {
    final phone = LostItemRules.normalizePhone(contactPhone.trim());
    return phone.isEmpty ? null : phone;
  }

  LostItemFieldError? get descriptionError {
    final length = _description.length;
    if (length < LostItemRules.minDescription) return LostItemFieldError.descriptionTooShort;
    if (length > LostItemRules.maxDescription) return LostItemFieldError.descriptionTooLong;
    return null;
  }

  LostItemFieldError? get phoneError {
    final phone = _phone;
    return phone == null || LostItemRules.e164.hasMatch(phone) ? null : LostItemFieldError.phoneInvalid;
  }

  bool get isValid => descriptionError == null && phoneError == null;

  Map<String, dynamic> toBody() => {'description': _description, 'contactPhone': ?_phone};
}

class LostItemReport {
  const LostItemReport({required this.issueId, required this.reference});

  // TODO(board #418): read the one case id and reference field the server sends when the report response is confirmed
  factory LostItemReport.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return LostItemReport(
      issueId: reader.strOrNull('issueId') ?? reader.strOrNull('caseId') ?? reader.strOrNull('id'),
      reference: reader.strOrNull('reference') ?? reader.strOrNull('ref'),
    );
  }

  final String? issueId;
  final String? reference;
}

sealed class LostItemOutcome {
  const LostItemOutcome();
}

final class LostItemReported extends LostItemOutcome {
  const LostItemReported(this.report);

  final LostItemReport report;
}

final class LostItemAlreadyReported extends LostItemOutcome {
  const LostItemAlreadyReported({this.issueId});

  final String? issueId;
}

final class LostItemInvalid extends LostItemOutcome {
  const LostItemInvalid({this.description, this.contactPhone, this.other});

  final String? description;
  final String? contactPhone;
  final String? other;
}

final class LostItemOffline extends LostItemOutcome {
  const LostItemOffline();
}

final class LostItemFailed extends LostItemOutcome {
  const LostItemFailed(this.message);

  final String message;
}

abstract final class LostItemErrors {
  static List<Map<dynamic, dynamic>> _errors(ApiException error) {
    final errors = error.data['errors'];
    return errors is List
        ? [
            for (final entry in errors)
              if (entry is Map) entry,
          ]
        : const [];
  }

  static String? _fieldOf(Map<dynamic, dynamic> entry) {
    final field = entry['field'] ?? entry['path'];
    return field is String ? field.split('.').first : null;
  }

  static String? _messageOf(Map<dynamic, dynamic> entry) {
    final message = entry['message'];
    return message is String && message.trim().isNotEmpty ? message.trim() : null;
  }

  // TODO(board #418): read the existing case id from the 409 body when the server confirms where it sends it
  static LostItemOutcome? rejectionOf(ApiException error) {
    final errors = _errors(error);
    if (error.hasCode(ServerCode.lostItemAlreadyReported) || error.statusCode == 409) {
      final issueId = errors.map((entry) => entry['issueId']).whereType<String>().firstOrNull;
      return LostItemAlreadyReported(issueId: issueId);
    }
    if (error.kind != ApiFailureKind.rejected || (error.statusCode != 400 && error.statusCode != 422)) return null;
    String? description;
    String? contactPhone;
    String? other;
    for (final entry in errors) {
      final message = _messageOf(entry);
      switch (_fieldOf(entry)) {
        case 'description':
          description ??= message ?? LostItemFieldError.descriptionTooShort.message;
        case 'contactPhone':
          contactPhone ??= message ?? LostItemFieldError.phoneInvalid.message;
        default:
          other ??= message;
      }
    }
    return LostItemInvalid(description: description, contactPhone: contactPhone, other: other);
  }
}
