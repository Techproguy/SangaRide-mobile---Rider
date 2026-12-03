import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ReceiptVatRow {
  const ReceiptVatRow(this.label, this.value);

  final String label;
  final String value;
}

class ReceiptVat {
  const ReceiptVat({
    required this.net,
    required this.vat,
    required this.gross,
    required this.rateLabel,
    this.companyName,
    this.taxId,
    this.invoiceNumber,
  });

  // TODO(board #289): confirm the vat and business field names when the receipt VAT shape ships
  static ReceiptVat? tryFrom(JsonReader? receipt) {
    final vat = receipt?.objectOrNull('vat');
    if (receipt == null || vat == null || !vat.boolOr('enabled', true)) return null;
    final money = JsonReader({...vat.raw, 'currency': vat.raw['currency'] ?? receipt.raw['currency']});
    final net = money.moneyOrNull('net');
    final tax = money.moneyOrNull('vat') ?? money.moneyOrNull('amount');
    final gross = money.moneyOrNull('gross');
    if (net == null || tax == null || gross == null) return null;
    final business = receipt.objectOrNull('business');
    return ReceiptVat(
      net: net,
      vat: tax,
      gross: gross,
      rateLabel: _rateLabelOf(vat),
      companyName: business?.strOrNull('legalName') ?? vat.strOrNull('legalName'),
      taxId: business?.strOrNull('taxId') ?? vat.strOrNull('taxId'),
      invoiceNumber: business?.strOrNull('invoiceNumber') ?? vat.strOrNull('invoiceNumber'),
    );
  }

  static String _rateLabelOf(JsonReader vat) {
    final label = vat.strOrNull('label') ?? vat.strOrNull('rateLabel');
    if (label != null && label.isNotEmpty) return label;
    final rate = vat.strOrNull('rate');
    if (rate == null || rate.isEmpty) return 'VAT';
    return rate.endsWith('%') ? 'VAT $rate' : 'VAT ${_trimmed(rate)}%';
  }

  static String _trimmed(String rate) => rate.endsWith('.0') ? rate.substring(0, rate.length - 2) : rate;

  final Money net;
  final Money vat;
  final Money gross;
  final String rateLabel;
  final String? companyName;
  final String? taxId;
  final String? invoiceNumber;

  static const String grossLabel = 'Gross';

  List<ReceiptVatRow> get lines => [
    if (companyName != null) ReceiptVatRow('Company', companyName!),
    if (taxId != null) ReceiptVatRow('Tax ID', taxId!),
    if (invoiceNumber != null) ReceiptVatRow('Invoice number', invoiceNumber!),
    ReceiptVatRow('Net', net.format()),
    ReceiptVatRow(rateLabel, vat.format()),
  ];
}
