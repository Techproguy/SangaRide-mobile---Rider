import 'package:get_storage/get_storage.dart';
import 'package:sanga_ride/core/storage_keys.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart' show ServerConfig;
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

abstract final class RegionMemory {
  static final GetStorage _storage = GetStorage();

  static void restore() => SangaRegion.current =
      SangaRegion.ofIsoCode(_storage.read<String>(SangaStorageKeys.region)) ?? SangaRegion.fallback;

  static void apply(SangaRegion region) {
    SangaRegion.current = region;
    _storage.write(SangaStorageKeys.region, region.isoCode);
  }

  static void applyCountry(String? country) {
    final region = SangaRegion.ofIsoCode(country);
    if (region != null) apply(region);
  }

  // TODO(board #270): drop the phone prefix guess when /me always sends country
  static void applyAccount({String? country, String? phone}) {
    final region = SangaRegion.ofIsoCode(country) ?? SangaRegion.ofPhone(phone);
    if (region != null) apply(region);
  }

  static void applyServerConfig({required bool isSignedIn}) {
    final config = ServerConfig.current;
    SangaMoney.useAccountCurrency(code: config.currencyCode, symbol: config.currencySymbol);
    if (isSignedIn) applyCountry(config.country);
  }
}
