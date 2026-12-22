import 'package:sanga_ride/model/ride/ride_for.dart';
import 'package:sanga_ride/model/trip/wrapup/payment.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class RidePayment {
  const RidePayment({
    required this.method,
    this.choices = const [],
    this.group,
    this.groupName,
    this.balance,
    this.shortfall,
    this.isChecking = false,
    this.isBalanceUnknown = false,
  });

  final PaymentMethod method;
  final List<PaymentMethod> choices;
  final RideForKind? group;
  final String? groupName;
  final Money? balance;
  final Money? shortfall;
  final bool isChecking;
  final bool isBalanceUnknown;

  String get label {
    if (isChecking) return 'Checking your wallet';
    return switch (group) {
      RideForKind.business => 'Company wallet',
      RideForKind.family => 'Family wallet',
      _ => method.label,
    };
  }

  String? get detail {
    if (isChecking) return null;
    if (group != null) return (groupName ?? '').isEmpty ? null : groupName;
    final short = shortfall;
    if (method == PaymentMethod.wallet) {
      if (short != null) return '${short.format()} short of this fare';
      final held = balance;
      return held == null ? null : 'Balance ${held.format()}';
    }
    if (short != null) return 'Your wallet is ${short.format()} short';
    return isBalanceUnknown ? 'Couldn’t check your wallet' : null;
  }

  bool get canChange => !isChecking && group == null && (choices.length > 1 || shortfall != null || isBalanceUnknown);
}
