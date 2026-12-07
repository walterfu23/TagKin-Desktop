import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/api/me_repository.dart';
import 'package:uuid/uuid.dart';

/// Typed in place of the email when the account has none (matches the API).
const String kDeleteAccountNoEmailWord = 'DELETE';

/// True when [typed] confirms deleting the account whose email is [email].
///
/// Mirrors the API check: email compared case-insensitively, or the word
/// `DELETE` when the account has no email.
bool deleteAccountConfirmationMatches(String? email, String typed) {
  final value = typed.trim();
  final known = email?.trim() ?? '';
  if (known.isNotEmpty) return value.toLowerCase() == known.toLowerCase();
  return value == kDeleteAccountNoEmailWord;
}

/// Deletes the signed-in account (`POST /me/delete`) and forgets this
/// account's catalog on this computer. Leaving the signed-in desk is the
/// caller's step, after the dialog and Settings are closed.
class DeleteAccountController {
  DeleteAccountController({
    required this.repository,
    required this.clearLocal,
    String Function()? newRequestId,
  }) : // One id per dialog, so a retry after a network failure is answered
       // from the server's record instead of deleting twice.
       _requestId = (newRequestId ?? () => const Uuid().v4())();

  final MeRepository repository;
  final Future<void> Function() clearLocal;
  final String _requestId;

  /// Throws [ApiException] (wrong confirmation, sign-in cleanup failed) or
  /// [UnauthorizedException]; nothing local is cleared on failure.
  Future<void> delete(String confirmEmail) async {
    await repository.deleteMyAccount(
      confirmEmail: confirmEmail.trim(),
      requestId: _requestId,
    );
    await clearLocal();
  }
}
