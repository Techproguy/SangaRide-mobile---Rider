import 'package:sanga_ride/core/format/money_json.dart';
import 'package:sanga_ride/model/account/load_problem.dart';
import 'package:sanga_ride/model/wallet/wallet_transaction.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class WalletLimits {
  const WalletLimits({required this.minTopUp, required this.maxTopUp});

  factory WalletLimits.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return WalletLimits(
      minTopUp: reader.moneyOr('minTopUp', standard.minTopUp),
      maxTopUp: reader.moneyOr('maxTopUp', standard.maxTopUp),
    );
  }

  // TODO(board #270): drop the regional top up limits when GET /wallet sends limits.minTopUp and maxTopUp
  static WalletLimits get standard => SangaRegion.ofCurrency(SangaMoney.currency) == SangaRegion.us
      ? WalletLimits(minTopUp: Money.major(5), maxTopUp: Money.major(500))
      : WalletLimits(minTopUp: Money.major(500), maxTopUp: Money.major(500000));

  final Money minTopUp;
  final Money maxTopUp;

  bool contains(Money amount) => amount >= minTopUp && amount <= maxTopUp;
}

class VirtualAccount {
  const VirtualAccount({required this.bankName, required this.accountNumber, required this.accountName});

  static VirtualAccount? tryFromJson(JsonReader? reader) {
    if (reader == null) return null;
    final number = reader.strOrNull('accountNumber');
    if (number == null || number.isEmpty) return null;
    return VirtualAccount(
      bankName: reader.strOr('bankName', 'Your bank'),
      accountNumber: number,
      accountName: reader.strOr('accountName', ''),
    );
  }

  final String bankName;
  final String accountNumber;
  final String accountName;
}

enum CardBrand {
  visa('visa', 'Visa'),
  mastercard('mastercard', 'Mastercard'),
  verve('verve', 'Verve'),
  other('other', 'Card');

  const CardBrand(this.code, this.label);

  final String code;
  final String label;

  static CardBrand fromCode(String? code) => enumByCode(values, code, (brand) => brand.code, CardBrand.other);
}

class SavedCard {
  const SavedCard({required this.id, required this.brand, required this.last4, required this.expiry});

  factory SavedCard.fromReader(JsonReader reader) => SavedCard(
    id: reader.str('id'),
    brand: CardBrand.fromCode(reader.strOrNull('brand')),
    last4: reader.str('last4'),
    expiry: reader.strOr('expiry', ''),
  );

  final String id;
  final CardBrand brand;
  final String last4;
  final String expiry;

  String get title => '${brand.label} •••• $last4';
}

class WalletOverview {
  const WalletOverview({
    required this.balance,
    required this.limits,
    required this.virtualAccount,
    required this.savedCards,
    required this.outstanding,
    this.standingFields = const {},
  });

  factory WalletOverview.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    return WalletOverview(
      balance: reader.money('balance'),
      limits: WalletLimits.fromJson(reader.objectOrNull('limits')?.raw ?? const {}),
      virtualAccount: VirtualAccount.tryFromJson(reader.objectOrNull('virtualAccount')),
      savedCards: reader.listOf('savedCards', SavedCard.fromReader),
      outstanding: reader.moneyOrNull('outstandingBalance') ?? Money.zero(),
      standingFields: {if (json.containsKey('outstandingBalance')) 'outstandingBalance': json['outstandingBalance']},
    );
  }

  final Money balance;
  final WalletLimits limits;
  final VirtualAccount? virtualAccount;
  final List<SavedCard> savedCards;
  final Money outstanding;
  final Map<String, dynamic> standingFields;

  bool get owes => outstanding.isPositive;

  bool get canPayByTransfer => virtualAccount != null;
}

sealed class RecentTransactions {
  const RecentTransactions();
}

final class RecentLoading extends RecentTransactions {
  const RecentLoading();
}

final class RecentFailed extends RecentTransactions {
  const RecentFailed(this.problem);

  final LoadProblem problem;
}

final class RecentLoaded extends RecentTransactions {
  const RecentLoaded(this.entries);

  final List<WalletTransaction> entries;

  WalletTransaction? get pendingTransfer => entries.where((entry) => entry.isPendingTransfer).firstOrNull;
}

sealed class WalletState {
  const WalletState();
}

final class WalletLoading extends WalletState {
  const WalletLoading();
}

final class WalletFailed extends WalletState {
  const WalletFailed(this.problem);

  final LoadProblem problem;
}

final class WalletLoaded extends WalletState {
  const WalletLoaded(this.overview, this.recent, {this.isStale = false});

  final WalletOverview overview;
  final RecentTransactions recent;
  final bool isStale;

  WalletLoaded markStale() => WalletLoaded(overview, recent, isStale: true);
}
