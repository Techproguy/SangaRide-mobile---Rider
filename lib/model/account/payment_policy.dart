import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:sanga_ride/model/trip/wrapup/payment.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class PaymentPolicy {
  const PaymentPolicy({this.methods, this.walletEnabled = true});

  factory PaymentPolicy.fromData(Object? data) {
    final reader = JsonReader.of(data);
    final raw = reader.raw['paymentMethods'];
    return PaymentPolicy(
      methods: raw is List ? [for (final entry in raw) ?_codeOf(entry)] : null,
      walletEnabled: reader.objectOrNull('wallet')?.boolOr('enabled', true) ?? true,
    );
  }

  static const String _storageKey = 'payment_policy';

  static final Rx<PaymentPolicy> _current = const PaymentPolicy().obs;

  static PaymentPolicy get current => _current.value;

  static void restore() => _current.value = PaymentPolicy.fromData(GetStorage().read<Object?>(_storageKey));

  static void apply(Object? data) {
    final received = PaymentPolicy.fromData(data);
    _current.value = received;
    GetStorage().write(_storageKey, received.toJson());
  }

  final List<String>? methods;
  final bool walletEnabled;

  bool offers(PaymentMethod method) {
    if (method == PaymentMethod.wallet && !walletEnabled) return false;
    return methods == null || methods!.contains(method.code);
  }

  List<PaymentMethod> only(List<PaymentMethod> candidates) => [
    for (final method in candidates)
      if (offers(method)) method,
  ];

  PaymentMethod resolve(PaymentMethod preferred) {
    if (offers(preferred)) return preferred;
    final offered = PaymentMethod.values.where(offers);
    return offered.contains(PaymentMethod.card) ? PaymentMethod.card : offered.firstOrNull ?? preferred;
  }

  Map<String, dynamic> toJson() => {
    if (methods != null) 'paymentMethods': methods,
    'wallet': {'enabled': walletEnabled},
  };

  static String? _codeOf(Object? entry) => switch (entry) {
    final String code => code,
    final Map<dynamic, dynamic> map => [map['code'], map['method'], map['id']].whereType<String>().firstOrNull,
    _ => null,
  };
}
