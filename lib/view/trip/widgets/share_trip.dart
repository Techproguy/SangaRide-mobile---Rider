import 'package:get/get.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaToast, SangaToastTone;
import 'package:sanga_ride/controller/rider/trip/trip_controller.dart';
import 'package:share_plus/share_plus.dart';

bool _isSharing = false;

Future<void> shareTrip(String tripId, {bool isDelivery = false}) async {
  if (_isSharing) return;
  _isSharing = true;
  try {
    await _share(isDelivery: isDelivery);
  } finally {
    _isSharing = false;
  }
}

Future<void> _share({required bool isDelivery}) async {
  SangaToast.show('Getting your link…', tone: SangaToastTone.info);
  final link = await Get.find<TripController>().createShareLink();
  if (link == null) return;
  final noun = isDelivery ? 'delivery' : 'ride';
  await SharePlus.instance.share(ShareParams(text: 'Follow my Sanga $noun live: $link', subject: 'My Sanga $noun'));
}
