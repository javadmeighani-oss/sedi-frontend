import '../../core/network/api_client.dart';
import '../../core/network/api_response.dart';
import '../../data/dto/lifestyle/energy_account_dto.dart';
import '../../data/dto/lifestyle/programme_dto.dart';

/// R-133 / FE-L1: transport for the daily energy account the nutrition and exercise pages share.
/// Everything here is the SAME ledger the chat and the notifications read (I7/I8/I10 owners) - no second store.
class LifestyleEnergyService {
  final ApiClient _api;

  LifestyleEnergyService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  /// `GET /lifestyle/today` - the one «امروز» read model; the page reads the energy account from it.
  Future<ApiResponse<EnergyAccount>> fetchToday() {
    return _api.get<EnergyAccount>('/lifestyle/today', parser: (d) => EnergyAccount.fromJson(d));
  }

  /// `GET /lifestyle/meals` - what was eaten today + the user's own most-eaten foods.
  Future<ApiResponse<MealsView>> fetchMeals() {
    return _api.get<MealsView>('/lifestyle/meals', parser: (d) => MealsView.fromJson(d));
  }

  /// `GET /lifestyle/eat-options` - real foods for the open kcal; [slot] = breakfast | lunch | dinner | snack | drink.
  Future<ApiResponse<EatOptions>> fetchEatOptions({String? slot}) {
    return _api.get<EatOptions>(
      '/lifestyle/eat-options',
      queryParams: {if (slot != null) 'slot': slot},
      parser: (d) => EatOptions.fromJson(d),
    );
  }

  /// `POST /lifestyle/meal` - one meal from chosen foods or a free sentence. 422 `NOT_RECOGNISED` = go on in chat.
  Future<ApiResponse<Object>> addMeal({String? text, List<FoodRow> items = const [], String? slot}) {
    return _api.post<Object>(
      '/lifestyle/meal',
      body: {
        if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
        if (items.isNotEmpty) 'items': [for (final i in items) {'food': i.food, 'qty': i.qty}],
        if (slot != null) 'slot': slot,
      },
      parser: (d) => d ?? true,
    );
  }

  /// The weekly weight: the profile owner keeps it and writes the lifelong ledger (R-133 am.6), exactly as the chat does.
  Future<ApiResponse<Object>> saveWeight(double kg) {
    return _api.patch<Object>('/auth/me', body: {'weight_kg': kg}, parser: (d) => d ?? true);
  }

  /// `GET /lifestyle/progress` - the change chart (7 / 30 / 90 days).
  Future<ApiResponse<ProgressView>> fetchProgress(int days) {
    return _api.get<ProgressView>('/lifestyle/progress', queryParams: {'days': '$days'}, parser: (d) => ProgressView.fromJson(d));
  }

  /// `POST /lifestyle/report` - what the user did (activity + minutes) and/or the energy before / after (1-5), report-first.
  Future<ApiResponse<Object>> report({String? activity, int? minutes, int? energyBefore, int? energyAfter}) {
    return _api.post<Object>(
      '/lifestyle/report',
      body: {
        'channel': 'schedule',
        if (activity != null && activity.isNotEmpty) 'activity': activity,
        if (minutes != null) 'minutes': minutes,
        if (energyBefore != null) 'energy_before': energyBefore,
        if (energyAfter != null) 'energy_after': energyAfter,
      },
      parser: (d) => d ?? true,
    );
  }

  /// `GET /lifestyle/programmes` - the programme cards Sedi prepared with the user; [domain] = nutrition | exercise.
  Future<ApiResponse<ProgrammeList>> fetchProgrammes({String? domain}) {
    return _api.get<ProgrammeList>(
      '/lifestyle/programmes',
      queryParams: {if (domain != null) 'domain': domain},
      parser: (d) => ProgrammeList.fromJson(d),
    );
  }

  /// `GET /lifestyle/programmes/{id}/progress` - the chart OF ONE programme.
  Future<ApiResponse<ProgrammeProgress>> fetchProgrammeProgress(String id, {int days = 30}) {
    return _api.get<ProgrammeProgress>('/lifestyle/programmes/$id/progress', queryParams: {'days': '$days'}, parser: (d) => ProgrammeProgress.fromJson(d));
  }

  /// `POST /lifestyle/programmes/{id}/feedback` - how the programme was (easy | ok | hard | unsuitable | pain); Sedi keeps it in memory.
  Future<ApiResponse<Object>> sendProgrammeFeedback(String id, String rating) {
    return _api.post<Object>('/lifestyle/programmes/$id/feedback', body: {'rating': rating, 'channel': 'schedule'}, parser: (d) => d ?? true);
  }

  /// `POST /lifestyle/programmes/{id}/skip` - «not done today» with a bounded reason (no_time | tired | pain | too_hard | other).
  Future<ApiResponse<Object>> skipProgramme(String id, String item, String reason) {
    return _api.post<Object>('/lifestyle/programmes/$id/skip', body: {'item': item, 'reason': reason, 'channel': 'schedule'}, parser: (d) => d ?? true);
  }

  /// `GET /lifestyle/programmes/{id}/nutrition` - the foods that go with this exercise programme (before / after the session).
  Future<ApiResponse<ProgrammeNutrition>> fetchProgrammeNutrition(String id) {
    return _api.get<ProgrammeNutrition>('/lifestyle/programmes/$id/nutrition', parser: (d) => ProgrammeNutrition.fromJson(d));
  }

  /// `POST /lifestyle/programmes/{id}/rename` - R-168: give the programme a new name (id, steps and history stay).
  Future<ApiResponse<Object>> renameProgramme(String id, String title) {
    return _api.post<Object>('/lifestyle/programmes/$id/rename', body: {'title': title}, parser: (d) => d ?? true);
  }

  /// `DELETE /lifestyle/programmes/{id}` - R-168: delete the programme (soft: its history stays in Sedi's memory and she can bring it back).
  Future<ApiResponse<Object>> deleteProgramme(String id) {
    return _api.delete<Object>('/lifestyle/programmes/$id', parser: (d) => d ?? true);
  }

  /// `POST /lifestyle/programmes/{id}/done` - the user did one step of the programme (same ledger as a free report).
  Future<ApiResponse<Object>> markProgrammeDone(String id, String item) {
    return _api.post<Object>('/lifestyle/programmes/$id/done', body: {'item': item, 'channel': 'schedule'}, parser: (d) => d ?? true);
  }
}
