import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/api/me_repository.dart';
import 'package:tagkin_desktop/app_shell.dart';
import 'package:tagkin_desktop/auth/firebase_desk.dart';
import 'package:tagkin_desktop/auth/firebase_identity.dart';
import 'package:tagkin_desktop/auth/login_hero.dart';
import 'package:tagkin_desktop/branding.g.dart';

/// tagkin-api answered 403 `email_not_verified` mid-session. The shell shows
/// [VerifyEmailPage] until Firebase reports the address verified.
final emailNotVerifiedProvider = StateProvider<bool>((ref) => false);

/// Firebase has not verified this sign-in's email. Firebase sends the mail and
/// records the click; the app only asks for the mail and re-checks.
class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key, required this.onVerified, this.onSignOut});

  /// Called after tagkin-api accepted the refreshed session.
  final Future<void> Function() onVerified;
  final Future<void> Function()? onSignOut;

  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  var _busy = false;
  var _sent = false;
  var _stillUnverified = false;
  String? _error;

  Future<void> _send() async {
    final desk = ref.read(firebaseDeskProvider);
    if (desk == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sendFirebaseVerificationEmail(
        config: desk.config,
        idToken: desk.session.idToken,
        httpClient: ref.read(authHttpClientProvider),
      );
      if (mounted) setState(() => _sent = true);
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    final desk = ref.read(firebaseDeskProvider);
    if (desk == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _stillUnverified = false;
    });
    try {
      final next = await refreshFirebaseSession(
        config: desk.config,
        refreshToken: desk.session.refreshToken,
        httpClient: ref.read(authHttpClientProvider),
      );
      desk.onSession(next);
      try {
        await MeRepository(ref.read(apiClientProvider)).getMe();
      } on ApiException catch (e) {
        if (e.statusCode == 403 && e.code == 'email_not_verified') {
          if (mounted) setState(() => _stillUnverified = true);
          return;
        }
        rethrow;
      }
      ref.read(emailNotVerifiedProvider.notifier).state = false;
      await widget.onVerified();
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final desk = ref.watch(firebaseDeskProvider);
    final email = desk?.session.email;
    final theme = Theme.of(context);
    return SignedOutFrame(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verify your email',
            key: const Key('verify-email-title'),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            email == null
                ? '$kAppName needs to confirm your email address before it '
                      'opens your library.'
                : '$kAppName needs to confirm that $email is yours before it '
                      'opens your library.',
          ),
          const SizedBox(height: 8),
          const Text(
            'Send the verification email, open the link in it, then come back '
            'here and choose I\u2019ve verified.',
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('verify-email-send'),
            onPressed: _busy || desk == null ? null : _send,
            child: const Text('Send verification email'),
          ),
          if (_sent) ...[
            const SizedBox(height: 8),
            Text(
              'Verification email sent to ${email ?? 'your address'}.',
              key: const Key('verify-email-sent'),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('verify-email-done'),
            onPressed: _busy || desk == null ? null : _check,
            child: const Text('I\u2019ve verified'),
          ),
          if (_stillUnverified) ...[
            const SizedBox(height: 8),
            const Text(
              'Not verified yet. Open the link in the email, then try again.',
              key: Key('verify-email-still'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              key: const Key('verify-email-error'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          if (widget.onSignOut != null) ...[
            const SizedBox(height: 8),
            TextButton(
              key: const Key('verify-email-sign-out'),
              onPressed: _busy ? null : () => widget.onSignOut!(),
              child: const Text('Sign out'),
            ),
          ],
        ],
      ),
    );
  }
}
