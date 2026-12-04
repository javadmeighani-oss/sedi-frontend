import '../../core/network/api_client.dart';
import '../../core/network/api_response.dart';
import '../../data/dto/lifestyle/energy_account_dto.dart';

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
}
