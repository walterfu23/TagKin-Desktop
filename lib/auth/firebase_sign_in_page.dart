import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:tagkin_desktop/auth/auth_bootstrap.dart';
import 'package:tagkin_desktop/auth/firebase_identity.dart';
import 'package:tagkin_desktop/auth/google_loopback.dart';
import 'package:tagkin_desktop/auth/login_hero.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shown when a stored session belonged to an account that was removed.
const String kAccountRemovedNotice =
    'That account was removed. Set it up again.';

/// Email/password Firebase sign-in, plus Google (macOS and Windows) when
/// bootstrap carries a public Google client id.
class FirebaseSignInPage extends StatefulWidget {
  const FirebaseSignInPage({
    super.key,
    required this.config,
    required this.apiUrl,
    required this.onSession,
    this.notice,
    this.initialEmail,
    this.onCancel,
    this.onAttempt,
    this.httpClient,
  });

  final FirebasePublicConfig config;
  final String apiUrl;
  final ValueChanged<FirebaseSession> onSession;

  /// One-shot line above the form, such as after a removed account.
  final String? notice;

  /// Prefills the email when putting an account back after the secure-store
  /// entry is gone.
  final String? initialEmail;

  /// Returns to the account list when this computer already has accounts.
  final VoidCallback? onCancel;

  /// A sign-in attempt started. The shell clears [notice].
  final VoidCallback? onAttempt;

  final http.Client? httpClient;

  @override
  State<FirebaseSignInPage> createState() => _FirebaseSignInPageState();
}

class _FirebaseSignInPageState extends State<FirebaseSignInPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  var _signUp = false;
  var _busy = false;
  String? _error;
  var _emailCode = false;
  String? _emailMasked;
  var _usePassword = false;
  GoogleLoopback? _loopback;
  var _googleCancelled = false;

  @override
  void initState() {
    super.initState();
    final email = widget.initialEmail;
    if (email != null && email.isNotEmpty) _email.text = email;
  }

  @override
  void dispose() {
    _loopback?.cancel();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    widget.onAttempt?.call();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await signInWithPassword(
        config: widget.config,
        email: _email.text,
        password: _password.text,
        signUp: _signUp,
        httpClient: widget.httpClient,
      );
      if (!mounted) return;
      widget.onSession(session);
    } on FirebaseAccountMissing catch (e) {
      if (!mounted) return;
      setState(() {
        _signUp = true;
        _error = e.message;
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Sign-in failed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _emailMe() async {
    widget.onAttempt?.call();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final start = await requestEmailSignInCode(
        apiUrl: widget.apiUrl,
        email: _email.text,
        httpClient: widget.httpClient,
      );
      if (!mounted) return;
      setState(() {
        _emailCode = true;
        _emailMasked = start.emailMasked;
        _code.clear();
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Sign-in failed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _googleWaiting => _loopback != null;

  Future<void> _google() async {
    final clientId = widget.config.googleClientId;
    if (clientId == null || _busy) return;
    widget.onAttempt?.call();
    setState(() {
      _busy = true;
      _error = null;
      _googleCancelled = false;
    });
    GoogleLoopback? loopback;
    try {
      final pkce = createPkcePair();
      loopback = await GoogleLoopback.start();
      if (!mounted) {
        await loopback.cancel();
        return;
      }
      setState(() => _loopback = loopback);
      final uri = googleAuthorizeUri(
        clientId: clientId,
        redirectUri: loopback.redirectUri,
        codeChallenge: pkce.challenge,
        state: loopback.state,
      );
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) {
        await loopback.cancel();
        throw GoogleLoopbackException(
          'Could not open the browser for Google sign-in.',
        );
      }
      final code = await loopback.code;
      final session = await signInWithGoogleCode(
        config: widget.config,
        apiUrl: widget.apiUrl,
        code: code,
        codeVerifier: pkce.verifier,
        redirectUri: loopback.redirectUri,
        httpClient: widget.httpClient,
      );
      if (!mounted) return;
      widget.onSession(session);
    } on GoogleLoopbackException catch (e) {
      if (!mounted) return;
      if (!_googleCancelled) setState(() => _error = e.message);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e, st) {
      if (!mounted) return;
      debugPrint('Google sign-in failed: $e\n$st');
      setState(() => _error = '$e');
    } finally {
      if (mounted) {
        setState(() {
          _loopback = null;
          _busy = false;
        });
      }
    }
  }

  Future<void> _submitCode() async {
    if (!_emailCode || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final oob = await verifyEmailSignInCode(
        apiUrl: widget.apiUrl,
        email: _email.text,
        code: _code.text,
        httpClient: widget.httpClient,
      );
      final session = await signInWithEmailLink(
        config: widget.config,
        email: _email.text,
        oobCode: oob,
        httpClient: widget.httpClient,
      );
      if (!mounted) return;
      widget.onSession(session);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Sign-in failed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendCode() async {
    if (!_emailCode || _busy) return;
    await _emailMe();
  }

  Future<void> _cancelGoogle() async {
    _googleCancelled = true;
    await _loopback?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.notice != null) ...[
            Text(widget.notice!, key: const Key('firebase-sign-in-notice')),
            const SizedBox(height: 12),
          ],
          Text(
            _emailCode
                ? 'Check your email'
                : (_signUp ? 'Create account' : 'Sign in'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          if (_emailCode) ...[
            Text(
              'Enter the code sent to ${_emailMasked ?? 'your email'}. This signs you in instead of a password.',
              key: const Key('firebase-email-code-hint'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('firebase-email-code'),
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Code'),
              onSubmitted: (_) => _busy ? null : _submitCode(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('firebase-auth-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('firebase-email-code-submit'),
              onPressed: _busy ? null : _submitCode,
              child: const Text('Continue'),
            ),
            TextButton(
              key: const Key('firebase-email-code-resend'),
              onPressed: _busy ? null : _resendCode,
              child: const Text('Resend code'),
            ),
            TextButton(
              key: const Key('firebase-email-code-back'),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _emailCode = false;
                      _emailMasked = null;
                      _error = null;
                      _code.clear();
                    }),
              child: const Text('Back'),
            ),
          ] else ...[
            if (!kIsWeb && widget.config.googleClientId != null) ...[
              if (_googleWaiting) ...[
                const Text(
                  'Finish signing in with Google in your browser.',
                  key: Key('firebase-google-waiting'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('firebase-google-cancel'),
                  onPressed: _cancelGoogle,
                  child: const Text('Cancel'),
                ),
              ] else
                OutlinedButton(
                  key: const Key('firebase-google'),
                  onPressed: _busy ? null : _google,
                  child: const Text('Continue with Google'),
                ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('or'),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 4),
            ],
            TextField(
              key: const Key('firebase-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            if (_signUp || _usePassword) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('firebase-password'),
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: const InputDecoration(labelText: 'Password'),
                onSubmitted: (_) => _busy ? null : _submit(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('firebase-auth-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            if (_signUp || _usePassword)
              OutlinedButton(
                key: const Key('firebase-submit'),
                onPressed: _busy ? null : _submit,
                child: Text(_signUp ? 'Create account' : 'Continue'),
              )
            else
              OutlinedButton(
                key: const Key('firebase-use-password'),
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _usePassword = true;
                        _error = null;
                      }),
                child: const Text('Use a password'),
              ),
            if (!_signUp) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('firebase-email-me'),
                onPressed: _busy ? null : _emailMe,
                child: const Text('Email me a code'),
              ),
            ],
            TextButton(
              key: const Key('firebase-toggle-mode'),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _signUp = !_signUp;
                      _usePassword = false;
                      _error = null;
                    }),
              child: Text(
                _signUp
                    ? 'Have an account? Use a password'
                    : 'New here? Create account',
              ),
            ),
            if (widget.onCancel != null) ...[
              const SizedBox(height: 8),
              TextButton(
                key: const Key('firebase-setup-cancel'),
                onPressed: _busy ? null : widget.onCancel,
                child: const Text('Back'),
              ),
            ],
          ],
        ],
      ),
    );

    return SignedOutFrame(
      scaffoldKey: const Key('firebase-sign-in'),
      child: form,
    );
  }
}
