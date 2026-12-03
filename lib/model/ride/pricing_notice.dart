import 'package:sanga_ride_core/sanga_ride_core.dart';

class PricingNotice {
  const PricingNotice({required this.id, required this.title, required this.body, this.effectiveFrom});

  static PricingNotice? tryFromJson(JsonReader json) {
    final id = json.strOrNull('id');
    final title = json.strOrNull('title');
    final body = json.strOrNull('body');
    if (id == null || title == null || body == null) return null;
    return PricingNotice(id: id, title: title, body: body, effectiveFrom: json.timeOrNull('effectiveFrom')?.toLocal());
  }

  final String id;
  final String title;
  final String body;
  final DateTime? effectiveFrom;
}
