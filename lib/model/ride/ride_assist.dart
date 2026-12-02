import 'package:sanga_ride_core/sanga_ride_core.dart';

class RideChoice {
  const RideChoice({required this.code, required this.label});

  static RideChoice? tryFrom(Object? entry) {
    if (entry is String) return entry.isEmpty ? null : RideChoice(code: entry, label: entry);
    final json = JsonReader.of(entry);
    final code = json.strOrNull('code') ?? json.strOrNull('label') ?? json.strOrNull('name');
    if (code == null) return null;
    return RideChoice(code: code, label: json.strOrNull('label') ?? json.strOrNull('name') ?? code);
  }

  static List<RideChoice> listFrom(Object? value) => [
    if (value is List)
      for (final entry in value) ?tryFrom(entry),
  ];

  final String code;
  final String label;
}

class AssistNeed {
  const AssistNeed({required this.code, required this.label, required this.driverLabel, required this.extraMinutes});

  static const String extraTimeCode = 'extra_pickup_time';

  static AssistNeed fromReader(JsonReader json) {
    final label = json.str('label');
    return AssistNeed(
      code: json.str('code'),
      label: label,
      driverLabel: json.strOr('driverLabel', label),
      extraMinutes: [
        if (json.raw['extraMinutes'] case final List<dynamic> minutes)
          for (final minute in minutes)
            if (minute is num && minute > 0) minute.round(),
      ],
    );
  }

  final String code;
  final String label;
  final String driverLabel;
  final List<int> extraMinutes;

  bool get isExtraTime => code == extraTimeCode;
}

class RidePreferenceOptions {
  const RidePreferenceOptions({this.music = const [], this.driverLanguages = const [], this.assistNeeds = const []});

  static RidePreferenceOptions tryFromReader(JsonReader? json) {
    if (json == null) return const RidePreferenceOptions();
    return RidePreferenceOptions(
      music: RideChoice.listFrom(json.raw['music']),
      driverLanguages: RideChoice.listFrom(json.raw['driverLanguages']),
      assistNeeds: json.listOf('assistNeeds', AssistNeed.fromReader),
    );
  }

  final List<RideChoice> music;
  final List<RideChoice> driverLanguages;
  final List<AssistNeed> assistNeeds;

  String languageLabel(String code) =>
      driverLanguages.where((choice) => choice.code == code).firstOrNull?.label ?? code;

  String musicLabel(String code) => music.where((choice) => choice.code == code).firstOrNull?.label ?? code;

  AssistNeed? needOf(String code) => assistNeeds.where((need) => need.code == code).firstOrNull;
}

class AssistRequest {
  const AssistRequest({required this.needs, this.extraPickupMinutes, this.note, this.remember = false});

  final List<String> needs;
  final int? extraPickupMinutes;
  final String? note;
  final bool remember;

  Map<String, dynamic> toJson() => {'needs': needs, 'extraPickupMinutes': ?extraPickupMinutes, 'note': ?note};
}
