import '../../core/network/api_client.dart';
import '../../core/network/api_response.dart';
import '../../data/dto/plans/plans_dto.dart';

/// R-138: read-only transport for the plans catalog and the user's usage (`/plans`, `/plans/usage`).
/// Payment (`/plans/checkout`) is NOT called by the app yet: the gateway page is designed but switched off.
class PlansService {
  final ApiClient _api;

  PlansService({ApiClient? apiClient}) : _api = apiClient ?? ApiClient();

  Future<ApiResponse<PlansCatalog>> fetchCatalog(String language) {
    return _api.get<PlansCatalog>(
      '/plans',
      queryParams: {'language': language},
      parser: (data) => PlansCatalog.fromJson(data),
    );
  }

  Future<ApiResponse<UsageView>> fetchUsage(String language) {
    return _api.get<UsageView>(
      '/plans/usage',
      queryParams: {'language': language},
      parser: (data) => UsageView.fromJson(data),
    );
  }
}
