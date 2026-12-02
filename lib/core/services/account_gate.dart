import 'package:get/get.dart';
import 'package:sanga_ride/controller/shared/user_controller.dart';
import 'package:sanga_ride/core/router/routes.dart';

abstract final class AccountGate {
  static const List<String> _bookingPrefixes = ['/ride/', '/delivery/'];
  static const List<String> _openWhileRestricted = ['/ride/offers', '/ride/confirm-driver', '/ride/flight/'];

  static bool get isRestricted =>
      Get.isRegistered<UserController>() && Get.find<UserController>().user?.isRestricted == true;

  static String? redirectFor(String path) => isRestricted && _isBooking(path) ? SangaRoutes.home : null;

  static bool _isBooking(String path) =>
      _bookingPrefixes.any(path.startsWith) && !_openWhileRestricted.any(path.startsWith);
}
