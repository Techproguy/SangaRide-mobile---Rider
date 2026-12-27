import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptIssuer {
  const ReceiptIssuer({
    required this.legalName,
    this.address,
    this.rcNumber,
    this.tin,
    this.registrationNumber,
    this.email,
  });

  static ReceiptIssuer? tryFrom(JsonReader? json) {
    final legalName = json?.strOrNull('legalName');
    if (json == null || legalName == null) return null;
    return ReceiptIssuer(
      legalName: legalName,
      address: json.strOrNull('address'),
      rcNumber: json.strOrNull('rcNumber'),
      tin: json.strOrNull('tin'),
      registrationNumber: json.strOrNull('registrationNumber'),
      email: json.strOrNull('email'),
    );
  }

  final String legalName;
  final String? address;
  final String? rcNumber;
  final String? tin;
  final String? registrationNumber;
  final String? email;

  List<String> get lines => [legalName, ?address, if (rcNumber != null) 'RC $rcNumber', if (tin != null) 'TIN $tin'];
}

class ReceiptCreditNote {
  const ReceiptCreditNote({required this.number, required this.amount, this.reason, this.destination, this.issuedAt});

  static ReceiptCreditNote? tryFrom(JsonReader json) {
    final number = json.strOrNull('creditNoteNumber') ?? json.strOrNull('number');
    final amount = json.moneyOrNull('amount');
    if (number == null || amount == null) return null;
    return ReceiptCreditNote(
      number: number,
      amount: amount,
      reason: json.strOrNull('reason'),
      destination: json.strOrNull('destination'),
      issuedAt: json.timeOrNull('issuedAt')?.toLocal(),
    );
  }

  final String number;
  final Money amount;
  final String? reason;
  final String? destination;
  final DateTime? issuedAt;

  String? get destinationLabel => switch (destination) {
    'wallet' => 'Sanga wallet',
    'original_method' => 'Original payment method',
    final other? when other.isNotEmpty => other,
    _ => null,
  };
}
