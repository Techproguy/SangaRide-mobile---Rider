import 'package:sanga_ride_core/sanga_ride_core.dart';

enum VerificationItemKind {
  document('document'),
  selfie('selfie');

  const VerificationItemKind(this.code);

  final String code;

  static VerificationItemKind fromCode(Object? code) =>
      codedEnum(values, (kind) => kind.code, code, orElse: VerificationItemKind.document);
}

enum ItemStatus {
  missing('missing'),
  pending('pending'),
  verified('verified'),
  rejected('rejected'),
  expiring('expiring'),
  expired('expired');

  const ItemStatus(this.code);

  final String code;

  bool get needsAction => this == missing || this == rejected || this == expired;

  static ItemStatus fromCode(Object? code) =>
      codedEnum(values, (status) => status.code, code, orElse: ItemStatus.missing);
}

class ItemReason {
  const ItemReason({required this.code, required this.message});

  static ItemReason? tryFromReader(JsonReader reader) {
    final detail = reader.objectOrNull('reason');
    if (detail != null) return ItemReason(code: detail.strOr('code', ''), message: detail.strOr('message', ''));
    final message = reader.strOrNull('reason');
    return message == null ? null : ItemReason(code: '', message: message);
  }

  final String code;
  final String message;
}

class VerificationItem {
  const VerificationItem({
    required this.id,
    required this.kind,
    required this.label,
    required this.status,
    required this.reason,
    required this.expiresAt,
    this.documentTypes = const [],
    this.provider,
  });

  factory VerificationItem.fromReader(JsonReader reader) => VerificationItem(
    id: reader.str('id'),
    kind: VerificationItemKind.fromCode(reader.strOrNull('kind')),
    label: reader.strOr('label', ''),
    status: ItemStatus.fromCode(reader.strOrNull('status')),
    reason: ItemReason.tryFromReader(reader),
    expiresAt: reader.timeOrNull('expiresAt')?.toLocal(),
    documentTypes: reader.strings('documentTypes'),
    // TODO(board #348): drop the local provider read once the verification items payload ships provider per item
    provider: reader.strOrNull('provider'),
  );

  final String id;
  final VerificationItemKind kind;
  final String label;
  final ItemStatus status;
  final ItemReason? reason;
  final DateTime? expiresAt;
  final List<String> documentTypes;
  final String? provider;

  bool get isDidit => provider == 'didit';

  bool get isIdentity => isDidit || kind == VerificationItemKind.selfie;

  bool get needsAction => status.needsAction;

  VerificationItem withReason(ItemReason reason) => VerificationItem(
    id: id,
    kind: kind,
    label: label,
    status: status,
    reason: reason,
    expiresAt: expiresAt,
    documentTypes: documentTypes,
    provider: provider,
  );
}

class Verification {
  const Verification({
    required this.status,
    required this.submittedAt,
    required this.estimatedReviewHours,
    required this.items,
  });

  factory Verification.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    final submittedAt = reader.timeOrNull('submittedAt')?.toLocal();
    final rejection = reader.strOrNull('rejectionReason');
    final items = [
      for (final item in reader.listOf('items', VerificationItem.fromReader))
        if (rejection != null && item.status == ItemStatus.rejected && item.reason == null)
          item.withReason(ItemReason(code: '', message: rejection))
        else
          item,
    ];
    final reported = VerificationStatus.fromCode(reader.strOrNull('status'));
    final isUnsent =
        reported == VerificationStatus.pending && submittedAt == null && items.any((item) => item.needsAction);
    return Verification(
      status: isUnsent ? VerificationStatus.unverified : reported,
      submittedAt: submittedAt,
      estimatedReviewHours: reader.intOrNull('estimatedReviewHours'),
      items: items,
    );
  }

  final VerificationStatus status;
  final DateTime? submittedAt;
  final int? estimatedReviewHours;
  final List<VerificationItem> items;

  List<VerificationItem> get actionItems => [
    for (final item in items)
      if (item.needsAction) item,
  ];

  DiditResult get identityResult {
    final identity = [
      for (final item in items)
        if (item.isIdentity) item,
    ];
    final blocked = identity.where((item) => item.status == ItemStatus.rejected || item.status == ItemStatus.expired);
    if (blocked.isNotEmpty) return DiditResult(DiditResultKind.declined, reason: blocked.first.reason?.message);
    if (identity.isEmpty) return const DiditResult(DiditResultKind.waiting);
    if (identity.every((item) => item.status == ItemStatus.verified || item.status == ItemStatus.expiring)) {
      return const DiditResult(DiditResultKind.approved);
    }
    if (identity.any((item) => item.status == ItemStatus.pending)) return const DiditResult(DiditResultKind.inReview);
    return const DiditResult(DiditResultKind.waiting);
  }

  VerificationItem? get nextItem => actionItems.firstOrNull;

  VerificationItem? get documentItem {
    for (final item in items) {
      if (item.kind == VerificationItemKind.document) return item;
    }
    return null;
  }

  bool get isReadyToSubmit =>
      status != VerificationStatus.pending && status != VerificationStatus.verified && actionItems.isEmpty;
}
