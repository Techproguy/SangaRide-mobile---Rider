import 'package:sanga_ride_core/sanga_ride_core.dart';

class EmergencyNumber {
  const EmergencyNumber({required this.number, this.label, this.isPrimary = false});

  factory EmergencyNumber.fromJson(JsonReader json) => EmergencyNumber(
    number: json.str('number'),
    label: json.strOrNull('label'),
    isPrimary: json.boolOr('primary', false),
  );

  static List<EmergencyNumber> listFrom(JsonReader json) {
    final listed = json.listOf('emergencyNumbers', EmergencyNumber.fromJson);
    return [...listed.where((entry) => entry.isPrimary), ...listed.where((entry) => !entry.isPrimary)];
  }

  Map<String, dynamic> toJson() => {'number': number, 'label': label, 'primary': isPrimary};

  final String number;
  final String? label;
  final bool isPrimary;

  String get callLabel => label == null ? 'Call $number' : 'Call $number ($label)';
}
