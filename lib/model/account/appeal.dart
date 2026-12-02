import 'package:sanga_ride_core/sanga_ride_core.dart';

enum AppealStatus {
  submitted('Sent', 'Our team has your appeal and will look at it soon.'),
  inReview('Under review', 'Our team is looking at your appeal.'),
  moreInfo('We need more from you', 'Contact Support to share what our team asked for.'),
  approved('Decided, approved', 'Your appeal was approved.'),
  rejected('Decided, not approved', 'Your appeal was reviewed and not approved.');

  const AppealStatus(this.label, this.message);

  final String label;
  final String message;

  bool get isOpen => this == submitted || this == inReview || this == moreInfo;

  static AppealStatus fromCode(String? code) => switch (code) {
    'in_review' || 'under_review' => inReview,
    'more_info' => moreInfo,
    'approved' => approved,
    'rejected' || 'denied' => rejected,
    _ => submitted,
  };
}

class Appeal {
  const Appeal({required this.id, required this.status, this.createdAt});

  // TODO(board #290): confirm the rider appeal list keys on staging, the driver list is untyped in /api-json
  factory Appeal.fromJson(JsonReader json) => Appeal(
    id: json.str('id'),
    status: AppealStatus.fromCode(json.strOrNull('status')),
    createdAt: json.timeOrNull('createdAt')?.toLocal(),
  );

  final String id;
  final AppealStatus status;
  final DateTime? createdAt;
}

class AppealPhoto {
  const AppealPhoto({required this.path, this.id, this.isUploading = false, this.hasFailed = false});

  final String path;
  final String? id;
  final bool isUploading;
  final bool hasFailed;
}

sealed class AppealState {
  const AppealState();
}

final class AppealLoading extends AppealState {
  const AppealLoading();
}

final class AppealFailed extends AppealState {
  const AppealFailed(this.message);

  final String message;
}

final class AppealReady extends AppealState {
  const AppealReady({required this.latest, this.isSubmitting = false, this.problem});

  final Appeal? latest;
  final bool isSubmitting;
  final String? problem;

  bool get canSubmit => latest == null || !latest!.status.isOpen;

  AppealReady copyWith({bool? isSubmitting, String? problem}) =>
      AppealReady(latest: latest, isSubmitting: isSubmitting ?? this.isSubmitting, problem: problem);
}
