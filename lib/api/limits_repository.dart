import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/contract/contract.dart';

/// Typed client for `GET /limits` (read-only server bounds).
///
/// No vendor or model ids (R8). Never sends an owner id (R10).
class LimitsRepository {
  LimitsRepository(this._client);

  final ApiClient _client;

  Future<ApiLimits> getLimits() async {
    final response = await _client.get('/limits');
    return ApiLimits.fromJson(_client.decodeMap(response, '/limits'));
  }
}
