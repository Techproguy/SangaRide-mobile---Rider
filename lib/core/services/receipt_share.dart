import 'dart:io';

import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/app_endpoints.dart';
import 'package:sanga_ride/model/history/history_detail.dart';
import 'package:sanga_ride/model/ride/ride_match.dart';
import 'package:sanga_ride/model/trip/receipt_vat.dart';
import 'package:sanga_ride/model/trip/wrapup/receipt.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:share_plus/share_plus.dart';

abstract final class ReceiptShare {
  static Future<void> share(HistoryDetail detail) async {
    final link = await _linkFor(detail.id);
    await SharePlus.instance.share(ShareParams(text: _withLink(textOf(detail), link), subject: 'My Sanga receipt'));
  }

  static Future<void> shareTrip(String rideId, TripReceipt receipt) async {
    final link = await _linkFor(rideId);
    await SharePlus.instance.share(
      ShareParams(text: _withLink(textOfTrip(receipt), link), subject: 'My Sanga receipt'),
    );
  }

  static Future<void> sharePdf(String rideId, {String? fileName}) async {
    final bytes = await Get.find<ApiService>().client.download(AppEndpoints.receiptPdfOf(rideId));
    final directory = await Directory.systemTemp.createTemp('sanga_receipt_');
    final file = File('${directory.path}/${fileName ?? 'Sanga-receipt'}.pdf');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'My Sanga receipt',
      ),
    );
  }

  static Future<String> _linkFor(String rideId) async {
    try {
      final response = await Get.find<ApiService>().post(AppEndpoints.receiptShareOf(rideId), suppressErrorToast: true);
      return JsonReader.of(response.dataMapOrEmpty).str('url');
    } on Object {
      return '';
    }
  }

  static String _withLink(String text, String link) =>
      link.isEmpty ? text : '$text\n\nView or print your receipt: $link';

  static String textOfTrip(TripReceipt receipt) {
    final lines = [
      receipt.isDelivery ? 'Sanga delivery receipt' : 'Sanga ride receipt',
      DateFormat('d MMM yyyy, h:mm a').format(receipt.paidAt),
      '',
      'From: ${_describe(receipt.pickup.name, receipt.pickup.address)}',
      for (final (index, stop) in receipt.stops.indexed) 'Stop ${index + 1}: ${_describe(stop.name, stop.address)}',
      if (receipt.dropoff.address.isNotEmpty) 'To: ${_describe(receipt.dropoff.name, receipt.dropoff.address)}',
      if (receipt.distanceLabel case final distance?) 'Distance: $distance',
      if (receipt.durationLabel case final duration?) 'Time: $duration',
      '',
      for (final line in receipt.lines) '${line.label}: ${line.amount.format()}',
      'Total paid: ${receipt.total.format()}',
      ..._vatLines(receipt.vat),
      'Paid with: ${receipt.paidWith.label}',
      '',
      'Thanks for riding with Sanga.',
    ];
    return lines.join('\n');
  }

  static String textOf(HistoryDetail detail) {
    final isDelivery = detail.kind.isDelivery;
    final route = detail.route;
    final driver = detail.driver?.profile;
    final vehicle = detail.vehicle;
    final delivery = detail.delivery;
    final lines = [
      isDelivery ? 'Sanga delivery receipt' : 'Sanga ride receipt',
      'Reference: ${detail.reference}',
      DateFormat('d MMM yyyy, h:mm a').format(detail.occurredAt),
      '',
      'From: ${_describe(route.pickup.name, route.pickup.address)}',
      for (final (index, stop) in route.stops.indexed) 'Stop ${index + 1}: ${_describe(stop.name, stop.address)}',
      if (route.hasDropoff) 'To: ${_describe(route.dropoff.name, route.dropoff.address)}',
      if (detail.distanceLabel != null) 'Distance: ${detail.distanceLabel}',
      if (detail.durationLabel != null) 'Time: ${detail.durationLabel}',
      if (driver != null) ..._driverLines(driver, vehicle),
      if (delivery != null) ...['', 'Package: ${delivery.itemName}', 'Recipient: ${delivery.recipientName}'],
      '',
      for (final line in detail.lines) '${line.label}: ${line.amount.format()}',
      'Total paid: ${detail.fare.format()}',
      ..._vatLines(detail.vat),
      if (detail.paidWith != null) 'Paid with: ${detail.paidWith!.label}',
      '',
      'Thanks for riding with Sanga.',
    ];
    return lines.join('\n');
  }

  static List<String> _vatLines(ReceiptVat? vat) {
    if (vat == null) return const [];
    return [
      '',
      'Tax invoice',
      for (final line in vat.lines) '${line.label}: ${line.value}',
      '${ReceiptVat.grossLabel}: ${vat.gross.format()}',
      '',
    ];
  }

  static List<String> _driverLines(OfferDriver driver, DriverVehicle? vehicle) {
    return [
      '',
      'Driver: ${driver.name}',
      if (vehicle != null) 'Vehicle: ${vehicle.title}, ${vehicle.colourLabel}, ${vehicle.plateLabel}',
    ];
  }

  static String _describe(String name, String address) =>
      name == address || address.startsWith(name) ? address : '$name, $address';
}
