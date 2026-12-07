import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/contract/contract.dart';

/// Fetches the authenticated [Account] via `GET /me`.
///
/// Owner is derived server-side from the bearer token — this client never
/// sends `ownerUserId` (R10).
class MeRepository {
  MeRepository(this._client);

  final ApiClient _client;

  /// Resolves the current account. Throws [UnauthorizedException] on 401.
  Future<Account> getMe() async {
    final response = await _client.get('/me');
    return Account.fromJson(_client.decodeMap(response, '/me'));
  }

  /// Deletes the signed-in account now via `POST /me/delete` (R10).
  ///
  /// [confirmEmail] is the account email, or `DELETE` when the account has
  /// none. [requestId] makes a retry safe. The server also removes analysis
  /// objects and the sign-in user, which can take a while.
  Future<DeleteMyAccountResult> deleteMyAccount({
    required String confirmEmail,
    required String requestId,
  }) async {
    final response = await _client.post(
      '/me/delete',
      body: DeleteMyAccount(
        confirmEmail: confirmEmail,
        requestId: requestId,
      ).toJson(),
      timeout: const Duration(minutes: 3),
    );
    return DeleteMyAccountResult.fromJson(
      _client.decodeMap(response, '/me/delete'),
    );
  }
}
