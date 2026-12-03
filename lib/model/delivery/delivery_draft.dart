import 'package:flutter/material.dart' show IconData, Icons;
import 'package:sanga_ride/model/delivery/delivery_catalog.dart';
import 'package:sanga_ride/model/ride/ride_for.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum DeliveryVehicle {
  car('car', 'Car', 'Fits every package size', Icons.directions_car_outlined),
  bike('bike', 'Bike', 'For small packages', Icons.two_wheeler_rounded);

  const DeliveryVehicle(this.code, this.label, this.hint, this.icon);

  final String code;
  final String label;
  final String hint;
  final IconData icon;
}

class BookingRecipient {
  const BookingRecipient({required this.name, required this.phone, this.email, this.gender});

  final String name;
  final String phone;
  final String? email;
  final PassengerGender? gender;

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone, 'email': email, 'gender': gender?.code};
}

class BookingItem {
  const BookingItem({
    required this.name,
    required this.description,
    required this.sizeId,
    required this.packageTypeId,
    required this.photoId,
    required this.declaredValue,
  });

  final String name;
  final String description;
  final String sizeId;
  final String packageTypeId;
  final String? photoId;
  final Money? declaredValue;

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'size': sizeId,
    'packageType': packageTypeId,
    'photoId': photoId,
    'declaredValue': declaredValue?.toJson(),
  };
}

class DeliveryBooking {
  const DeliveryBooking({
    required this.quoteId,
    required this.tierId,
    required this.kindId,
    required this.fare,
    required this.item,
    required this.recipient,
    this.vehicle = DeliveryVehicle.car,
    this.addOnIds = const {},
  });

  final String quoteId;
  final String tierId;
  final String kindId;
  final Money fare;
  final BookingItem item;
  final BookingRecipient recipient;
  final DeliveryVehicle vehicle;
  final Set<String> addOnIds;

  Map<String, dynamic> toPackageJson() => {
    'vehicle': vehicle.code,
    if (addOnIds.isNotEmpty) 'addOns': addOnIds.toList(),
    'type': item.packageTypeId,
    'itemName': item.name,
    'description': item.description,
    'size': item.sizeId,
    'declaredValue': ?item.declaredValue?.major,
    'photoId': ?item.photoId,
    'tier': tierId,
    'recipient': {
      'name': recipient.name,
      'phone': recipient.phone,
      'email': ?recipient.email,
      'gender': ?recipient.gender?.code,
    },
  };

  Map<String, dynamic> toJson() => {
    'quoteId': quoteId,
    'tier': tierId,
    'kind': kindId,
    'item': item.toJson(),
    'recipient': recipient.toJson(),
  };
}

class DeliveryDraft {
  const DeliveryDraft({
    this.kindId,
    this.name = '',
    this.description = '',
    this.sizeId,
    this.packageTypeId,
    this.declaredValue,
    this.tierId,
    this.recipient,
    this.vehicle = DeliveryVehicle.car,
    this.addOnIds = const {},
  });

  final String? kindId;
  final String name;
  final String description;
  final String? sizeId;
  final String? packageTypeId;
  final Money? declaredValue;
  final String? tierId;
  final BookingRecipient? recipient;
  final DeliveryVehicle vehicle;
  final Set<String> addOnIds;

  DeliveryDraft copyWith({
    String? kindId,
    String? name,
    String? description,
    String? sizeId,
    String? packageTypeId,
    Money? Function()? declaredValue,
    String? tierId,
    BookingRecipient? recipient,
    DeliveryVehicle? vehicle,
    Set<String>? addOnIds,
  }) => DeliveryDraft(
    kindId: kindId ?? this.kindId,
    name: name ?? this.name,
    description: description ?? this.description,
    sizeId: sizeId ?? this.sizeId,
    packageTypeId: packageTypeId ?? this.packageTypeId,
    declaredValue: declaredValue == null ? this.declaredValue : declaredValue(),
    tierId: tierId ?? this.tierId,
    recipient: recipient ?? this.recipient,
    vehicle: vehicle ?? this.vehicle,
    addOnIds: addOnIds ?? this.addOnIds,
  );

  bool isItemComplete(DeliveryCatalog catalog) {
    if (kindId == null || name.trim().isEmpty || description.trim().isEmpty) return false;
    if (catalog.kindOf(kindId)?.isDocuments ?? false) return true;
    return catalog.sizeOf(sizeId) != null && (!catalog.hasPackageTypes || catalog.packageTypeOf(packageTypeId) != null);
  }

  String? effectiveSizeId(DeliveryCatalog catalog) {
    if (catalog.kindOf(kindId)?.isDocuments ?? false) return catalog.smallestSize?.id;
    return sizeId;
  }

  String? effectivePackageTypeId(DeliveryCatalog catalog) {
    if (catalog.kindOf(kindId)?.isDocuments ?? false) return catalog.defaultPackageType?.id;
    return packageTypeId;
  }
}
