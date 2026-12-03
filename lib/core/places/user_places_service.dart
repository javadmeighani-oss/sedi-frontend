import '../network/api_client.dart';

/// R-130: the user's places (home / work) over `/user/places`. The precise point lives only on the server (I6, consent-gated);
/// the app sends it ONCE when the user taps «set here» and afterwards only sees «set / not set» - never the coordinates.
class UserPlace {
  final String label; // 'home' | 'work'
  final String? setAt;
  final double? accuracyM;

  const UserPlace({required this.label, this.setAt, this.accuracyM});
}

enum PlaceSaveResult { saved, accuracyTooLow, consentRequired, failed }

/// The largest GPS error (metres) the server accepts; kept in step with the backend `MAX_ACCURACY_M`.
const double kPlaceMaxAccuracyM = 100.0;

List<UserPlace> parseUserPlaces(Object? dataJson) {
  if (dataJson is! Map) return const [];
  final raw = dataJson['places'];
  if (raw is! List) return const [];
  final out = <UserPlace>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final label = item['label'];
    if (label != 'home' && label != 'work') continue;
    final acc = item['accuracy_m'];
    out.add(UserPlace(
      label: label as String,
      setAt: item['set_at'] is String ? item['set_at'] as String : null,
      accuracyM: acc is num ? acc.toDouble() : null,
    ));
  }
  return out;
}

PlaceSaveResult placeResultForStatus(bool ok, int? status) {
  if (ok) return PlaceSaveResult.saved;
  if (status == 403) return PlaceSaveResult.consentRequired;
  if (status == 422) return PlaceSaveResult.accuracyTooLow;
  return PlaceSaveResult.failed;
}

class UserPlacesService {
  final ApiClient _api;

  UserPlacesService({ApiClient? apiClient})
      : _api = apiClient ?? ApiClient(timeout: const Duration(seconds: 20));

  /// null = the load FAILED (the caller keeps what it already shows); an empty list = the user really has no place.
  Future<List<UserPlace>?> list() async {
    final r = await _api.get<List<UserPlace>>('/user/places', parser: parseUserPlaces);
    return r.ok ? (r.data ?? const []) : null;
  }

  Future<PlaceSaveResult> save(String label, double lat, double lon, double? accuracyM) async {
    final r = await _api.put<Object?>(
      '/user/places/$label',
      body: {'lat': lat, 'lon': lon, if (accuracyM != null) 'accuracy_m': accuracyM},
      parser: (d) => d,
    );
    return placeResultForStatus(r.ok, r.statusCode);
  }

  Future<bool> remove(String label) async {
    final r = await _api.delete<Object?>('/user/places/$label', parser: (d) => d);
    return r.ok;
  }
}
