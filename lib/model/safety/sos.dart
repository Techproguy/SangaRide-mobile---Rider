import 'package:sanga_ride/model/safety/emergency_number.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

enum SafetyTeamStatus {
  alerted('alerted'),
  monitoring('monitoring');

  const SafetyTeamStatus(this.code);

  final String code;

  static SafetyTeamStatus fromCode(String? code) => enumByCode(values, code, (status) => status.code, alerted);
}

enum SosStatus {
  active('active'),
  ended('ended');

  const SosStatus(this.code);

  final String code;

  static SosStatus fromCode(String? code) => enumByCode(values, code, (status) => status.code, active);
}

enum SosContactStatus {
  sent('sent'),
  delivered('delivered'),
  failed('failed');

  const SosContactStatus(this.code);

  final String code;

  static SosContactStatus fromCode(String? code) => enumByCode(values, code, (status) => status.code, sent);
}

class SosContact {
  const SosContact({required this.id, required this.name, required this.status, required this.channel});

  factory SosContact.fromJson(JsonReader json) => SosContact(
    id: json.str('id'),
    name: json.strOr('name', ''),
    status: SosContactStatus.fromCode(json.strOrNull('status')),
    channel: json.strOr('channel', 'sms'),
  );

  final String id;
  final String name;
  final SosContactStatus status;
  final String channel;

  bool get wasReached => status != SosContactStatus.failed;
}

class Sos {
  const Sos({
    required this.id,
    required this.status,
    required this.startedAt,
    required this.serverOffset,
    required this.liveLocation,
    required this.contactsNotified,
    required this.contacts,
    required this.safetyTeam,
    this.emergencyNumbers = const [],
  });

  factory Sos.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader.of(json);
    final sharing = reader.objectOrNull('locationSharing');
    final contacts = reader.objectOrNull('contactsNotified');
    final team = reader.objectOrNull('safetyTeam');
    final contactList = contacts?.listOf('contacts', SosContact.fromJson) ?? const <SosContact>[];
    return Sos(
      id: reader.str('id'),
      status: SosStatus.fromCode(reader.strOrNull('status')),
      startedAt: reader.timeOrNull('activatedAt') ?? reader.timeOrNull('startedAt') ?? reader.time('createdAt'),
      serverOffset: ServerClock.instance.now().difference(DateTime.now().toUtc()),
      liveLocation: sharing?.boolOr('active', false) ?? reader.boolOr('liveLocation', false),
      contactsNotified: contacts == null
          ? reader.intOr('contactsNotified', 0)
          : contactList.isEmpty
          ? contacts.intOr('count', 0)
          : contactList.where((contact) => contact.wasReached).length,
      contacts: contactList,
      safetyTeam: SafetyTeamStatus.fromCode(team?.strOrNull('status') ?? reader.strOrNull('safetyTeam')),
      emergencyNumbers: EmergencyNumber.listFrom(reader),
    );
  }

  final String id;
  final SosStatus status;
  final DateTime startedAt;
  final Duration serverOffset;
  final bool liveLocation;
  final int contactsNotified;
  final List<SosContact> contacts;
  final SafetyTeamStatus safetyTeam;
  final List<EmergencyNumber> emergencyNumbers;

  bool get isEnded => status == SosStatus.ended;

  bool get hasNotifiedContacts => contactsNotified > 0;
}

class SosTextMessage {
  const SosTextMessage({required this.recipients, required this.isToContacts});

  final List<String> recipients;
  final bool isToContacts;

  String get label => isToContacts ? 'Text my contacts' : 'Text ${recipients.first}';

  String bodyFor({double? latitude, double? longitude, String plate = ''}) => [
    'I need help. My Sanga SOS didn’t send.',
    if (plate.isNotEmpty) 'Car plate: $plate.',
    if (latitude != null && longitude != null)
      'My last known location: https://maps.google.com/?q=$latitude,$longitude',
  ].join(' ');
}
