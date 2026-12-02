import 'package:sanga_ride/model/account/load_problem.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class NotificationCategory {
  const NotificationCategory({required this.key, required this.label, required this.isOn});

  static NotificationCategory? tryParse(Object? entry, JsonReader optOuts) {
    final reader = JsonReader.of(entry);
    final key = entry is String ? entry : (reader.strOrNull('key') ?? reader.strOrNull('code'));
    if (key == null || key.isEmpty) return null;
    return NotificationCategory(key: key, label: reader.strOr('label', _titled(key)), isOn: optOuts.boolOr(key, true));
  }

  // TODO(board #62): drop the key-derived label when availableCategories sends a label per category
  static String _titled(String key) => '${key[0].toUpperCase()}${key.substring(1)}';

  final String key;
  final String label;
  final bool isOn;

  NotificationCategory withOn(bool value) => NotificationCategory(key: key, label: label, isOn: value);
}

class NotificationPreferences {
  const NotificationPreferences(this.categories);

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    final reader = JsonReader(json);
    final optOuts = reader.objectOrNull('categories') ?? const JsonReader({});
    final available = json['availableCategories'];
    return NotificationPreferences([
      if (available is List)
        for (final entry in available) ?NotificationCategory.tryParse(entry, optOuts),
    ]);
  }

  final List<NotificationCategory> categories;

  NotificationCategory? categoryOf(String key) => categories.where((category) => category.key == key).firstOrNull;

  NotificationPreferences withCategory(String key, bool isOn) => NotificationPreferences([
    for (final category in categories) category.key == key ? category.withOn(isOn) : category,
  ]);

  Map<String, dynamic> get categoriesBody => {for (final category in categories) category.key: category.isOn};
}

sealed class NotificationPreferencesState {
  const NotificationPreferencesState();
}

final class NotificationPreferencesLoading extends NotificationPreferencesState {
  const NotificationPreferencesLoading();
}

final class NotificationPreferencesFailed extends NotificationPreferencesState {
  const NotificationPreferencesFailed(this.problem);

  final LoadProblem problem;
}

final class NotificationPreferencesLoaded extends NotificationPreferencesState {
  const NotificationPreferencesLoaded(this.preferences, {this.isSaving = false, this.isStale = false});

  final NotificationPreferences preferences;
  final bool isSaving;
  final bool isStale;

  NotificationPreferencesLoaded copyWith({NotificationPreferences? preferences, bool? isSaving, bool? isStale}) =>
      NotificationPreferencesLoaded(
        preferences ?? this.preferences,
        isSaving: isSaving ?? this.isSaving,
        isStale: isStale ?? this.isStale,
      );
}
