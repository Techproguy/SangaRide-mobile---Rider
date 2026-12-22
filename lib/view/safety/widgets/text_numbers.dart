import 'dart:developer';
import 'dart:io';

import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> textNumbers(SosTextMessage message, String body) async {
  final numbers = [for (final number in message.recipients) number.replaceAll(RegExp(r'[^0-9+]'), '')];
  final recipients = numbers.join(',');
  final text = Uri.encodeComponent(body);
  // iOS only opens several recipients through the sms:/open form.
  final uri = Uri.parse(
    Platform.isIOS && numbers.length > 1 ? 'sms:/open?addresses=$recipients&body=$text' : 'sms:$recipients?body=$text',
  );
  var isLaunched = false;
  try {
    isLaunched = await launchUrl(uri);
  } catch (e) {
    log('sms launch failed: $e');
  }
  if (!isLaunched) {
    SangaToast.show(
      'We couldn’t open your messages app. Text ${message.recipients.join(', ')}.',
      tone: SangaToastTone.error,
    );
  }
}
