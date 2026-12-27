import 'package:sanga_ride/core/api/server_codes.dart';
import 'package:sanga_ride/core/copy/restriction_copy.dart';
import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum TopUpMethod {
  transfer('transfer', 'bank_transfer', 'Transfer', 'Send from any bank app'),
  card('card', 'card', 'Card', 'Pay with a debit or credit card');

  const TopUpMethod(this.code, this.serverCode, this.label, this.subtitle);

  final String code;
  final String serverCode;
  final String label;
  final String subtitle;

  static TopUpMethod? tryFromCode(String? code) {
    for (final method in values) {
      if (method.code == code || method.serverCode == code) return method;
    }
    return null;
  }
}

enum TopUpStatus {
  pending('pending'),
  completed('completed'),
  failed('failed'),
  requiresAction('requires_action'),
  awaitingTransfer('awaiting_transfer'),
  expired('expired'),
  unknown('unknown');

  const TopUpStatus(this.code);

  final String code;

  bool get isOpen => this == pending || this == requiresAction || this == awaitingTransfer;

  static TopUpStatus fromCode(String? code) => enumByCode(values, code, (status) => status.code, TopUpStatus.unknown);
}

enum TopUpActionType {
  otp('otp'),
  threeDs('3ds');

  const TopUpActionType(this.code);

  final String code;

  static TopUpActionType? tryFromCode(String? code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

class TopUpAction {
  const TopUpAction({required this.type, required this.message, this.otpLength});

  final TopUpActionType? type;
  final String message;
  final int? otpLength;

  static TopUpAction? tryFromJson(JsonReader? reader) {
    if (reader == null) return null;
    return TopUpAction(
      type: TopUpActionType.tryFromCode(reader.strOrNull('type')),
      message: reader.strOr('message', ''),
      // TODO(board #632): read the server's real code length field when the backend names it
      otpLength: reader.intOrNull('otpLength'),
    );
  }
}

class TopUp {
  const TopUp({
    required this.id,
    required this.status,
    this.action,
    this.amount,
    this.method,
    this.expiresAt,
    this.createdAt,
    this.failureCode,
    this.balance,
    this.reference,
    this.instructions,
    this.authorizationUrl,
  });

  factory TopUp.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return TopUp(
      id: reader.str('id'),
      status: TopUpStatus.fromCode(reader.strOrNull('status')),
      action: TopUpAction.tryFromJson(reader.objectOrNull('action')),
      amount: reader.moneyOrNull('amount'),
      method: TopUpMethod.tryFromCode(reader.strOrNull('method')),
      expiresAt: reader.timeOrNull('expiresAt'),
      createdAt: reader.timeOrNull('createdAt'),
      failureCode: reader.strOrNull('failureCode'),
      balance: reader.moneyOrNull('balance'),
      reference: reader.strOrNull('reference'),
      instructions: reader.strOrNull('instructions'),
      authorizationUrl: reader.strOrNull('authorizationUrl'),
    );
  }

  final String id;
  final TopUpStatus status;
  final TopUpAction? action;
  final Money? amount;
  final TopUpMethod? method;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final String? failureCode;
  final Money? balance;
  final String? reference;
  final String? instructions;
  final String? authorizationUrl;
}

class TransferExpectation {
  const TransferExpectation({required this.id, required this.amount, required this.expiresAt, this.createdAt});

  final String id;
  final Money amount;
  final DateTime? expiresAt;
  final DateTime? createdAt;
}

enum TopUpFailure {
  cardDeclined(
    ServerCode.cardDeclined,
    'Card declined',
    'Your bank declined this card. Try another card or pay by transfer.',
  ),
  invalidCard(
    ServerCode.invalidCard,
    'Check your card details',
    'Something in your card details doesn’t look right. Check them and give it another go.',
  ),
  insufficientFunds(
    'insufficient_funds',
    'Not enough in that account',
    'That card doesn’t have enough money for this top up. Try a smaller amount or another card.',
  ),
  amountOutOfRange(
    'amount_out_of_range',
    'That amount doesn’t work',
    'Pick an amount inside the limits and give it another go.',
  ),
  checkNotSupported(
    'check_not_supported',
    'This card needs another check',
    'This card needs a check we can’t do in the app. Try another card or pay by transfer.',
  ),
  expired(
    'expired',
    'That top up timed out',
    'It wasn’t finished in time, so nothing was charged. Start again whenever you’re ready.',
  ),
  transferExpired(
    'transfer_expired',
    'That transfer window closed',
    'We didn’t get your transfer in time. If you already sent it, it will show up in your wallet as soon as it lands.',
  ),
  walletUnavailable(ServerCode.walletUnavailable, 'Wallet isn’t available', RestrictionCopy.walletUnavailable),
  connection(
    'connection',
    'You’re offline',
    'We couldn’t confirm this top up. Get back online, then look at your wallet before you try again.',
  ),
  unknown('unknown', 'Payment didn’t go through', 'Something went wrong on our side. Give it another go.');

  const TopUpFailure(this.code, this.title, this.message);

  final String code;
  final String title;
  final String message;

  static TopUpFailure fromCode(String? code) =>
      enumByCode(values, code, (failure) => failure.code, TopUpFailure.unknown);

  static TopUpFailure of(Object error) => switch (ProblemKind.of(error)) {
    ProblemOffline() => connection,
    ProblemRejected(:final code) => fromCode(code),
    _ => unknown,
  };
}

class SavedTopUp {
  const SavedTopUp({
    required this.intentKey,
    required this.method,
    required this.amount,
    this.topUpId,
    this.status,
    this.settlesOwed = false,
  });

  static SavedTopUp? tryFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final reader = JsonReader(json);
    final method = TopUpMethod.tryFromCode(reader.strOrNull('method'));
    final key = reader.strOrNull('intentKey');
    final amount = reader.moneyOrNull('amount');
    if (method == null || key == null || amount == null) return null;
    final status = reader.strOrNull('status');
    return SavedTopUp(
      intentKey: key,
      method: method,
      amount: amount,
      topUpId: reader.strOrNull('topUpId'),
      status: status == null ? null : TopUpStatus.fromCode(status),
      settlesOwed: reader.boolOr('settlesOwed', false),
    );
  }

  final String intentKey;
  final TopUpMethod method;
  final Money amount;
  final String? topUpId;
  final TopUpStatus? status;
  final bool settlesOwed;

  Map<String, dynamic> toJson() => {
    'intentKey': intentKey,
    'method': method.code,
    'amount': amount.toJson(),
    'topUpId': ?topUpId,
    'status': ?status?.code,
    if (settlesOwed) 'settlesOwed': true,
  };

  SavedTopUp copyWith({String? topUpId, TopUpStatus? status}) => SavedTopUp(
    intentKey: intentKey,
    method: method,
    amount: amount,
    topUpId: topUpId ?? this.topUpId,
    status: status ?? this.status,
    settlesOwed: settlesOwed,
  );
}
