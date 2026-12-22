import 'dart:io';

import 'package:flutter/services.dart';
import 'package:sanga_ride/core/constants.dart';
import 'package:sanga_ride/core/storage_keys.dart';

class MapsApiKey {
  MapsApiKey._();

  static const _channel = MethodChannel('${SangaConstants.appId}/app_signature');
  static String _value = Platform.isAndroid ? '' : SangaMapsKeys.ios;

  static String get value => _value;

  static Future<void> load() async {
    if (!Platform.isAndroid) return;
    try {
      _value = await _channel.invokeMethod<String>('getMapsApiKey') ?? '';
    } on MissingPluginException {
      _value = '';
    }
  }
}
