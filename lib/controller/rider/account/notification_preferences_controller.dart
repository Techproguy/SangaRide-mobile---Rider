import 'package:get/get.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart' show SangaToast, SangaToastTone;
import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/notification_endpoints.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class NotificationPreferencesController extends GetxController {
  final _api = Get.find<ApiService>();

  final Rx<NotificationPreferencesState> _state = Rx<NotificationPreferencesState>(
    const NotificationPreferencesLoading(),
  );
  final Epoch _epoch = Epoch();

  NotificationPreferencesState get state => _state.value;

  @override
  void onClose() {
    _epoch.next();
    super.onClose();
  }

  Future<void> reload() async {
    final before = _state.value;
    if (before is NotificationPreferencesLoaded && before.isSaving) return;
    final epoch = _epoch.next();
    try {
      final response = await _api.get(NotificationEndpoints.preferences, suppressErrorToast: true);
      if (!_epoch.isCurrent(epoch)) return;
      _state.value = NotificationPreferencesLoaded(NotificationPreferences.fromJson(response.dataMapOrEmpty));
    } on Object catch (error) {
      if (!_epoch.isCurrent(epoch)) return;
      final current = _state.value;
      _state.value = current is NotificationPreferencesLoaded
          ? current.copyWith(isStale: true)
          : NotificationPreferencesFailed(LoadProblem.of(error));
    }
  }

  Future<void> retry() async {
    _state.value = const NotificationPreferencesLoading();
    await reload();
  }

  Future<void> toggle(String key, bool isOn) async {
    final current = _state.value;
    if (current is! NotificationPreferencesLoaded || current.isSaving) return;
    final previous = current.preferences.categoryOf(key)?.isOn;
    if (previous == null || previous == isOn) return;
    _epoch.next();
    final optimistic = current.preferences.withCategory(key, isOn);
    _state.value = current.copyWith(preferences: optimistic, isSaving: true);
    try {
      await _api.patch(
        NotificationEndpoints.preferences,
        data: {'categories': optimistic.categoriesBody},
        suppressErrorToast: true,
      );
      _state.value = NotificationPreferencesLoaded(optimistic);
    } on Object catch (error) {
      _state.value = current.copyWith(isSaving: false);
      final reason = error is ApiException ? ApiFailureCopy.toastFor(error, isAuthPath: false) : null;
      SangaToast.show(reason ?? 'We couldn’t save that. Give it another go.', tone: SangaToastTone.error);
      await reload();
    }
  }
}
