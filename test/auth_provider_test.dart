import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/app_shell.dart';
import 'package:tagkin_desktop/auth/account_roster.dart';
import 'package:tagkin_desktop/auth/auth_bootstrap.dart';
import 'package:tagkin_desktop/auth/firebase_identity.dart';
import 'package:tagkin_desktop/auth/firebase_sign_in_page.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs.dart';
import 'package:tagkin_desktop/auth/provider_session.dart';
import 'package:tagkin_desktop/auth/secure_persistor.dart';
import 'package:tagkin_desktop/config/app_config.dart';
import 'package:tagkin_desktop/persons/collections_controller.dart';
import 'package:tagkin_desktop/persons/collections_store.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_controller.dart';

import 'fake_comments_repository.dart';
import 'fake_items_repository.dart';
import 'fake_jobs_repository.dart';
import 'fake_persons_repository.dart';
import 'fake_usage_repository.dart';

void main() {
  test('bootstrap parse keeps only public firebase config', () {
    final parsed = AuthBootstrap.tryParse({
      'providerId': 'firebase',
      'firebase': {
        'apiKey': 'public-key',
        'authDomain': 'app.firebaseapp.com',
        'projectId': 'app',
        'googleClientId': 'client.apps.googleusercontent.com',
      },
    });
    expect(parsed?.isFirebase, isTrue);
    expect(parsed?.firebase?.projectId, 'app');
    expect(parsed?.clerkPublishableKey, isNull);
  });

  test('password sign-in reads the identity toolkit session', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/v1/accounts:signInWithPassword');
      expect(request.url.queryParameters['key'], 'public-key');
      return http.Response(
        jsonEncode({
          'idToken': 'id-1',
          'refreshToken': 'refresh-1',
          'expiresIn': '3600',
          'localId': 'uid-1',
          'email': 'a@example.com',
        }),
        200,
      );
    });
    final session = await signInWithPassword(
      config: const FirebasePublicConfig(
        apiKey: 'public-key',
        authDomain: 'app.firebaseapp.com',
        projectId: 'app',
      ),
      email: 'a@example.com',
      password: 'secret',
      signUp: false,
      httpClient: client,
    );
    expect(session.localId, 'uid-1');
    expect(session.idToken, 'id-1');
  });

  test(
    'changing the global provider clears the previous local session',
    () async {
      final store = MemorySecureKeyValueStore();
      await store.write(key: kActiveAuthProviderKey, value: 'clerk');
      await store.write(key: kFirebaseSessionKey, value: 'old');
      await store.write(key: kFirebaseGateKey, value: kFirebaseGateNew);
      var clearedClerk = false;
      final changed = await reconcileStoredProvider(
        store: store,
        nextProviderId: 'firebase',
        clearClerk: () async => clearedClerk = true,
      );
      expect(changed, isTrue);
      expect(clearedClerk, isTrue);
      expect(await store.read(key: kFirebaseSessionKey), isNull);
      expect(await store.read(key: kFirebaseGateKey), isNull);
      expect(await store.read(key: kActiveAuthProviderKey), 'firebase');
    },
  );

  testWidgets('firebase bootstrap shows the firebase sign-in form', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(apiUrl: 'http://localhost:8787'),
          ),
          authBootstrapProvider.overrideWithValue(
            Future<AuthBootstrap?>.value(
              const AuthBootstrap(
                providerId: 'firebase',
                firebase: FirebasePublicConfig(
                  apiKey: 'public-key',
                  authDomain: 'app.firebaseapp.com',
                  projectId: 'app',
                ),
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: AuthShell(signedInHome: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('firebase-sign-in')), findsOneWidget);
    expect(find.byKey(const Key('firebase-email')), findsOneWidget);
    expect(find.byKey(const Key('missing-clerk-config')), findsNothing);
    // No Google client id in bootstrap: no Google button.
    expect(find.byKey(const Key('firebase-google')), findsNothing);
  });

  testWidgets(
    'firebase sign-in shows Continue with Google when bootstrap has a client id',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FirebaseSignInPage(
            config: const FirebasePublicConfig(
              apiKey: 'public-key',
              authDomain: 'app.firebaseapp.com',
              projectId: 'app',
              googleClientId: 'client.apps.googleusercontent.com',
            ),
            apiUrl: 'http://localhost:8787',
            onSession: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('firebase-google')), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.byKey(const Key('firebase-email')), findsOneWidget);
    },
  );

  testWidgets(
    'firebase password sign-in opens a session without an email code',
    (tester) async {
      var sessions = 0;
      final client = MockClient((request) async {
        if (request.url.path.contains('signInWithPassword')) {
          return http.Response(
            jsonEncode({
              'idToken': 'id-1',
              'refreshToken': 'refresh-1',
              'expiresIn': '3600',
              'localId': 'uid-1',
              'email': 'a@example.com',
            }),
            200,
          );
        }
        return http.Response('missing', 404);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: FirebaseSignInPage(
            config: const FirebasePublicConfig(
              apiKey: 'public-key',
              authDomain: 'app.firebaseapp.com',
              projectId: 'app',
            ),
            apiUrl: 'http://localhost:8787',
            httpClient: client,
            onSession: (_) => sessions += 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('firebase-email')),
        'a@example.com',
      );
      expect(find.byKey(const Key('firebase-password')), findsNothing);
      expect(find.byKey(const Key('firebase-use-password')), findsOneWidget);
      expect(find.byKey(const Key('firebase-email-me')), findsOneWidget);
      await tester.tap(find.byKey(const Key('firebase-use-password')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('firebase-password')),
        'secret',
      );
      await tester.tap(find.byKey(const Key('firebase-submit')));
      await tester.pumpAndSettle();
      expect(sessions, 1);
      expect(find.byKey(const Key('firebase-email-code')), findsNothing);
    },
  );

  testWidgets('firebase email code is a password alternative', (tester) async {
    var sessions = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/auth/email-code') {
        return http.Response(
          jsonEncode({'emailMasked': 'a...@example.com'}),
          200,
        );
      }
      if (request.url.path == '/auth/email-code/verify') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['code'] != '123456') {
          return http.Response(
            jsonEncode({
              'code': 'email_code_invalid',
              'message': 'That code is wrong.',
            }),
            401,
          );
        }
        return http.Response(jsonEncode({'oobCode': 'oob-1'}), 200);
      }
      if (request.url.path.contains('signInWithEmailLink')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['oobCode'] != 'oob-1') return http.Response('no', 400);
        return http.Response(
          jsonEncode({
            'idToken': 'id-1',
            'refreshToken': 'refresh-1',
            'expiresIn': '3600',
            'localId': 'uid-1',
            'email': 'a@example.com',
            'isNewUser': false,
          }),
          200,
        );
      }
      return http.Response('missing', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: FirebaseSignInPage(
          config: const FirebasePublicConfig(
            apiKey: 'public-key',
            authDomain: 'app.firebaseapp.com',
            projectId: 'app',
          ),
          apiUrl: 'http://localhost:8787',
          httpClient: client,
          onSession: (_) => sessions += 1,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('firebase-email')),
      'a@example.com',
    );
    await tester.tap(find.byKey(const Key('firebase-email-me')));
    await tester.pumpAndSettle();
    expect(sessions, 0);
    expect(find.byKey(const Key('firebase-email-code')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('firebase-email-code')),
      '000000',
    );
    await tester.tap(find.byKey(const Key('firebase-email-code-submit')));
    await tester.pumpAndSettle();
    expect(sessions, 0);
    expect(find.text('That code is wrong.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('firebase-email-code')),
      '123456',
    );
    await tester.tap(find.byKey(const Key('firebase-email-code-submit')));
    await tester.pumpAndSettle();
    expect(sessions, 1);
  });

  test('password sign-up is a new account even without isNewUser', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/v1/accounts:signUp');
      return http.Response(jsonEncode(_identityBody()), 200);
    });
    final session = await signInWithPassword(
      config: _publicConfig,
      email: 'a@example.com',
      password: 'secret',
      signUp: true,
      httpClient: client,
    );
    expect(session.isNewUser, isTrue);
  });

  test('google sign-in keeps isNewUser from Firebase', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/auth/google/token') {
        return http.Response(jsonEncode({'idToken': 'google-id'}), 200);
      }
      expect(request.url.path, '/v1/accounts:signInWithIdp');
      return http.Response(jsonEncode(_identityBody(isNewUser: true)), 200);
    });
    final session = await signInWithGoogleCode(
      config: _publicConfig,
      apiUrl: 'http://localhost:8787',
      code: 'code-1',
      codeVerifier: 'verifier',
      redirectUri: 'http://127.0.0.1:9/callback',
      httpClient: client,
    );
    expect(session.isNewUser, isTrue);
  });

  test('an emailed code for a new user is a sign-up', () async {
    final client = MockClient((request) async {
      return http.Response(jsonEncode(_identityBody(isNewUser: true)), 200);
    });
    final session = await signInWithEmailLink(
      config: _publicConfig,
      email: 'a@example.com',
      oobCode: 'oob-1',
      httpClient: client,
    );
    expect(session.isNewUser, isTrue);
  });

  test('password sign-in EMAIL_NOT_FOUND is a missing account', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'error': {'message': 'EMAIL_NOT_FOUND'},
        }),
        400,
      );
    });
    await expectLater(
      signInWithPassword(
        config: _publicConfig,
        email: 'a@example.com',
        password: 'secret',
        signUp: false,
        httpClient: client,
      ),
      throwsA(isA<FirebaseAccountMissing>()),
    );
  });

  test(
    'refresh maps a deleted user to revoked and a 500 to a plain failure',
    () async {
      Future<void> expectRevoked(String code) async {
        final client = MockClient((request) async {
          return http.Response(
            jsonEncode({
              'error': {'message': code},
            }),
            400,
          );
        });
        await expectLater(
          refreshFirebaseSession(
            config: _publicConfig,
            refreshToken: 'refresh-1',
            httpClient: client,
          ),
          throwsA(isA<FirebaseSessionRevoked>()),
        );
      }

      await expectRevoked('USER_NOT_FOUND');
      await expectRevoked('TOKEN_EXPIRED');

      final server = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'error': {'message': 'USER_NOT_FOUND'},
          }),
          500,
        );
      });
      await expectLater(
        refreshFirebaseSession(
          config: _publicConfig,
          refreshToken: 'refresh-1',
          httpClient: server,
        ),
        throwsA(
          isA<FirebaseAuthException>().having(
            (error) => error is FirebaseSessionRevoked,
            'revoked',
            isFalse,
          ),
        ),
      );

      final offline = MockClient((request) async {
        throw http.ClientException('offline');
      });
      await expectLater(
        refreshFirebaseSession(
          config: _publicConfig,
          refreshToken: 'refresh-1',
          httpClient: offline,
        ),
        throwsA(
          isA<FirebaseAuthException>().having(
            (error) => error is FirebaseSessionRevoked,
            'revoked',
            isFalse,
          ),
        ),
      );
    },
  );

  testWidgets('password EMAIL_NOT_FOUND switches to Create account', (
    tester,
  ) async {
    var sessions = 0;
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'error': {'message': 'EMAIL_NOT_FOUND'},
        }),
        400,
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: FirebaseSignInPage(
          config: _publicConfig,
          apiUrl: 'http://localhost:8787',
          httpClient: client,
          onSession: (_) => sessions += 1,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('firebase-email')),
      'a@example.com',
    );
    await tester.tap(find.byKey(const Key('firebase-use-password')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('firebase-password')),
      'secret',
    );
    await tester.tap(find.byKey(const Key('firebase-submit')));
    await tester.pumpAndSettle();
    expect(sessions, 0);
    expect(find.text('Create account'), findsWidgets);
    expect(
      find.text('No account for that email. Create one below.'),
      findsOneWidget,
    );
  });

  testWidgets('creating an account makes it the active account', (
    tester,
  ) async {
    final store = await _pumpShell(
      tester,
      library: true,
      client: _shellClient(
        onIdentity: (request) async {
          if (request.url.path.contains('accounts:signUp')) {
            return http.Response(jsonEncode(_identityBody()), 200);
          }
          return http.Response('missing', 404);
        },
      ),
    );
    await _createAccount(tester);
    expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
    expect(find.text('Create your account'), findsNothing);
    final roster = FirebaseAccountRoster(
      secure: store,
      directory: MemoryAccountDirectory(),
    );
    final active = await roster.activeSession();
    expect(active?.localId, 'uid-1');
    expect(active?.email, 'a@example.com');
  });

  testWidgets('an emailed code for a new user opens the library', (
    tester,
  ) async {
    await _pumpShell(
      tester,
      library: true,
      client: _shellClient(
        onIdentity: (request) async {
          if (request.url.path == '/auth/email-code') {
            return http.Response(
              jsonEncode({'emailMasked': 'a...@example.com'}),
              200,
            );
          }
          if (request.url.path == '/auth/email-code/verify') {
            return http.Response(jsonEncode({'oobCode': 'oob-1'}), 200);
          }
          if (request.url.path.contains('signInWithEmailLink')) {
            return http.Response(
              jsonEncode(_identityBody(isNewUser: true)),
              200,
            );
          }
          return http.Response('missing', 404);
        },
      ),
    );
    await tester.enterText(
      find.byKey(const Key('firebase-email')),
      'a@example.com',
    );
    await tester.tap(find.byKey(const Key('firebase-email-me')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('firebase-email-code')),
      '123456',
    );
    await tester.tap(find.byKey(const Key('firebase-email-code-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
    expect(find.text('Create your account'), findsNothing);
    expect(find.byKey(const Key('firebase-auth-error')), findsNothing);
  });

  testWidgets('a password sets up the account and opens the library', (
    tester,
  ) async {
    await _pumpShell(
      tester,
      library: true,
      client: _shellClient(
        onIdentity: (request) async {
          if (request.url.path.contains('signInWithPassword')) {
            return http.Response(jsonEncode(_identityBody()), 200);
          }
          return http.Response('missing', 404);
        },
      ),
    );
    await tester.enterText(
      find.byKey(const Key('firebase-email')),
      'a@example.com',
    );
    await tester.tap(find.byKey(const Key('firebase-use-password')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('firebase-password')),
      'secret',
    );
    await tester.tap(find.byKey(const Key('firebase-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
    expect(find.byKey(const Key('switch-account')), findsNothing);
    expect(find.byKey(const Key('sign-out')), findsNothing);
  });

  testWidgets('Switch account keeps every saved sign-in', (tester) async {
    final directory = MemoryAccountDirectory();
    final store = MemorySecureKeyValueStore();
    await _writeStoredSession(store, directory: directory);
    await _writeStoredSession(
      store,
      directory: directory,
      localId: 'uid-2',
      email: 'b@example.com',
      idToken: 'id-2',
      refreshToken: 'refresh-2',
    );
    await _pumpShell(
      tester,
      store: store,
      directory: directory,
      library: true,
      prefs: const DesktopPrefs(allowAddAccount: true),
      client: _shellClient(onIdentity: _unusedIdentity),
    );
    expect(find.byKey(const Key('account-chooser-title')), findsOneWidget);
    expect(find.byKey(const Key('account-add')), findsOneWidget);
    expect(find.byKey(const Key('signed-in-home')), findsNothing);
    await tester.tap(find.byKey(const Key('account-open-uid-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
    expect(find.byKey(const Key('switch-account')), findsOneWidget);
    expect(find.byKey(const Key('sign-out')), findsNothing);
    await tester.tap(find.byKey(const Key('switch-account')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-chooser-title')), findsOneWidget);
    expect(find.text('b@example.com'), findsOneWidget);
    final roster = FirebaseAccountRoster(secure: store, directory: directory);
    expect((await roster.accounts()).where((a) => a.hasSession).length, 2);
  });

  testWidgets('Add account shows only after the setting is saved', (
    tester,
  ) async {
    final directory = MemoryAccountDirectory();
    final store = MemorySecureKeyValueStore();
    await _writeStoredSession(store, directory: directory);
    await _pumpShell(
      tester,
      store: store,
      directory: directory,
      library: true,
      prefs: const DesktopPrefs(allowAddAccount: true),
      client: _shellClient(onIdentity: _unusedIdentity),
    );
    expect(find.byKey(const Key('switch-account')), findsOneWidget);
    expect(find.byKey(const Key('sign-out')), findsNothing);
    await tester.tap(find.byKey(const Key('switch-account')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-add')), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('firebase-sign-in')), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    final roster = FirebaseAccountRoster(secure: store, directory: directory);
    expect(await roster.activeSession(), isNotNull);
  });

  testWidgets('Remove from this computer keeps the account to sign in again', (
    tester,
  ) async {
    final directory = MemoryAccountDirectory();
    final store = MemorySecureKeyValueStore();
    await _writeStoredSession(store, directory: directory);
    await _pumpShell(
      tester,
      store: store,
      directory: directory,
      library: true,
      prefs: const DesktopPrefs(allowAddAccount: true),
      client: _shellClient(onIdentity: _unusedIdentity),
    );
    await tester.tap(find.byKey(const Key('switch-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-remove-uid-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-remove-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-remove-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-chooser-title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-remove-uid-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-remove-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('firebase-sign-in')), findsOneWidget);
    final email = tester.widget<TextField>(
      find.byKey(const Key('firebase-email')),
    );
    expect(email.controller?.text, 'a@example.com');
    final roster = FirebaseAccountRoster(secure: store, directory: directory);
    expect(await roster.sessionFor('uid-1'), isNull);
    final saved = await directory.read();
    expect(saved.single.email, 'a@example.com');
  });

  testWidgets('a saved session opens the library', (tester) async {
    final store = MemorySecureKeyValueStore();
    await _writeStoredSession(store);
    await _pumpShell(
      tester,
      store: store,
      library: true,
      client: _shellClient(onIdentity: _unusedIdentity),
    );
    expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
    expect(find.text('Create your account'), findsNothing);
  });

  testWidgets('a removed account asks to set it up again', (tester) async {
    final store = MemorySecureKeyValueStore();
    await _writeStoredSession(store);
    await _pumpShell(
      tester,
      store: store,
      client: _shellClient(
        tokenStatus: 400,
        tokenCode: 'USER_NOT_FOUND',
        onIdentity: _unusedIdentity,
      ),
    );
    expect(find.text(kAccountRemovedNotice), findsOneWidget);
    final roster = FirebaseAccountRoster(
      secure: store,
      directory: MemoryAccountDirectory(),
    );
    expect(await roster.activeSession(), isNull);
  });

  testWidgets(
    'a failed startup refresh keeps the session and opens the library',
    (tester) async {
      final store = MemorySecureKeyValueStore();
      await _writeStoredSession(store);
      await _pumpShell(
        tester,
        store: store,
        library: true,
        client: _shellClient(tokenStatus: 500, onIdentity: _unusedIdentity),
      );
      expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
      expect(find.byKey(const Key('firebase-sign-in-notice')), findsNothing);
      final roster = FirebaseAccountRoster(
        secure: store,
        directory: MemoryAccountDirectory(),
      );
      expect(await roster.activeSession(), isNotNull);
    },
  );

  testWidgets('a revoked refresh while open shows the sign-in form', (
    tester,
  ) async {
    final directory = MemoryAccountDirectory();
    final store = MemorySecureKeyValueStore();
    await _writeStoredSession(store, directory: directory);
    await _pumpShell(
      tester,
      store: store,
      directory: directory,
      library: true,
      client: _shellClient(
        tokenExpiresIn: '1',
        revokeOnSecondToken: true,
        onIdentity: _unusedIdentity,
      ),
    );
    expect(find.byKey(const Key('firebase-sign-in')), findsOneWidget);
    expect(find.byKey(const Key('account-chooser-title')), findsNothing);
    expect(find.byKey(const Key('auth-unauthorized')), findsNothing);
    expect(find.text(kAccountRemovedNotice), findsOneWidget);
    final email = tester.widget<TextField>(
      find.byKey(const Key('firebase-email')),
    );
    expect(email.controller?.text, 'a@example.com');
  });

  testWidgets('a missing saved account prefills the sign-in form', (
    tester,
  ) async {
    final directory = MemoryAccountDirectory();
    await directory.upsert(
      const SavedAccount(localId: 'uid-1', email: 'a@example.com'),
    );
    await _pumpShell(
      tester,
      directory: directory,
      client: _shellClient(onIdentity: _unusedIdentity),
    );
    expect(find.byKey(const Key('account-chooser-title')), findsNothing);
    expect(find.byKey(const Key('firebase-sign-in')), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    final email = tester.widget<TextField>(
      find.byKey(const Key('firebase-email')),
    );
    expect(email.controller?.text, 'a@example.com');
  });

  testWidgets('a legacy saved account opens the library', (tester) async {
    final directory = MemoryAccountDirectory();
    await directory.upsert(
      const SavedAccount(localId: 'uid-1', email: 'a@example.com'),
    );
    final store = MemorySecureKeyValueStore();
    final session = FirebaseSession(
      idToken: 'id-1',
      refreshToken: 'refresh-1',
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      localId: 'uid-1',
      email: 'a@example.com',
    );
    await store.write(
      key: kFirebaseSessionKey,
      value: jsonEncode(session.toJson()),
    );
    await _pumpShell(
      tester,
      store: store,
      directory: directory,
      library: true,
      client: _shellClient(onIdentity: _unusedIdentity),
    );
    expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
    expect(find.byKey(const Key('firebase-sign-in')), findsNothing);
    expect(find.byKey(const Key('account-chooser-title')), findsNothing);
  });

  group('Verify your email', () {
    testWidgets('a 403 email_not_verified from /me shows Verify your email, not the library', (
      tester,
    ) async {
      final store = MemorySecureKeyValueStore();
      await _writeStoredSession(store);
      final mail = _VerifyMail();
      await _pumpShell(
        tester,
        store: store,
        library: true,
        client: mail.client(),
      );
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.byKey(const Key('verify-email-send')), findsOneWidget);
      expect(find.textContaining('a@example.com'), findsWidgets);
      expect(find.byKey(const Key('signed-in-home')), findsNothing);
    });

    testWidgets('Send verification email posts VERIFY_EMAIL with the session token and says it was sent', (
      tester,
    ) async {
      final store = MemorySecureKeyValueStore();
      await _writeStoredSession(store);
      final mail = _VerifyMail();
      await _pumpShell(
        tester,
        store: store,
        library: true,
        client: mail.client(),
      );
      await tester.tap(find.byKey(const Key('verify-email-send')));
      await tester.pumpAndSettle();
      expect(mail.sent, hasLength(1));
      expect(mail.sent.single['requestType'], 'VERIFY_EMAIL');
      // The stored session had expired, so this is the token Firebase refreshed.
      expect(mail.sent.single['idToken'], 'id-unverified');
      expect(find.byKey(const Key('verify-email-sent')), findsOneWidget);
      expect(
        find.textContaining('Verification email sent to a@example.com'),
        findsOneWidget,
      );
    });

    testWidgets("I've verified refreshes the session and opens the library, and stays while Firebase still says no", (
      tester,
    ) async {
      final store = MemorySecureKeyValueStore();
      await _writeStoredSession(store);
      final mail = _VerifyMail();
      await _pumpShell(
        tester,
        store: store,
        library: true,
        client: mail.client(),
      );
      await tester.tap(find.byKey(const Key('verify-email-done')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('verify-email-still')), findsOneWidget);
      expect(find.byKey(const Key('signed-in-home')), findsNothing);

      mail.linkClicked = true;
      await tester.tap(find.byKey(const Key('verify-email-done')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signed-in-home')), findsOneWidget);
      expect(find.text('Verify your email'), findsNothing);
    });

    testWidgets('a 403 email_not_verified in the middle of a session shows the page again', (
      tester,
    ) async {
      final store = MemorySecureKeyValueStore();
      await _writeStoredSession(store);
      final mail = _VerifyMail()..meVerified = true;
      await _pumpShell(
        tester,
        store: store,
        library: true,
        client: mail.client(),
        signedInHome: Consumer(
          builder: (context, ref, _) => TextButton(
            key: const Key('signed-in-home'),
            onPressed: () async {
              try {
                await ref.read(apiClientProvider).get('/items');
              } on ApiException {
                // The shell reacts to the 403.
              }
            },
            child: const Text('library'),
          ),
        ),
      );
      expect(find.byKey(const Key('signed-in-home')), findsOneWidget);

      mail.meVerified = false;
      await tester.tap(find.byKey(const Key('signed-in-home')));
      await tester.pumpAndSettle();
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.byKey(const Key('signed-in-home')), findsNothing);
    });
  });
}

/// Firebase and tagkin-api as the Verify your email page sees them. `/me` and
/// `/items` answer 403 until a token Firebase issued after the link was
/// clicked reaches them.
class _VerifyMail {
  bool linkClicked = false;
  bool meVerified = false;
  final List<Map<String, Object?>> sent = [];

  http.Client client() {
    return MockClient((request) async {
      final path = request.url.path;
      if (path.contains('accounts:sendOobCode')) {
        sent.add(jsonDecode(request.body) as Map<String, Object?>);
        return http.Response(jsonEncode({'email': 'a@example.com'}), 200);
      }
      if (request.url.host.contains('securetoken')) {
        return http.Response(
          jsonEncode({
            'id_token': linkClicked ? 'id-verified' : 'id-unverified',
            'refresh_token': 'refresh-2',
            'expires_in': '3600',
            'user_id': 'uid-1',
          }),
          200,
        );
      }
      if (path == '/me' || path == '/items') {
        final ok = meVerified ||
            request.headers['Authorization'] == 'Bearer id-verified';
        if (!ok) {
          return http.Response(
            jsonEncode({
              'code': 'email_not_verified',
              'message': 'Verify your email address to continue',
            }),
            403,
          );
        }
        return http.Response(
          jsonEncode({
            'id': 'acc_1',
            'email': 'a@example.com',
            'createdAt': '2026-07-18T00:00:00.000Z',
          }),
          200,
        );
      }
      return http.Response('missing', 404);
    });
  }
}

const _publicConfig = FirebasePublicConfig(
  apiKey: 'public-key',
  authDomain: 'app.firebaseapp.com',
  projectId: 'app',
);

Map<String, Object?> _identityBody({
  bool isNewUser = false,
  String idToken = 'id-1',
  String expiresIn = '3600',
}) {
  return {
    'idToken': idToken,
    'refreshToken': 'refresh-1',
    'expiresIn': expiresIn,
    'localId': 'uid-1',
    'email': 'a@example.com',
    'isNewUser': isNewUser,
  };
}

Future<http.Response> _unusedIdentity(http.Request request) async {
  return http.Response(
    jsonEncode({
      'error': {'message': 'UNUSED'},
    }),
    404,
  );
}

http.Client _shellClient({
  required Future<http.Response> Function(http.Request request) onIdentity,
  int tokenStatus = 200,
  String? tokenCode,
  String tokenExpiresIn = '3600',
  bool revokeOnSecondToken = false,
}) {
  var tokenCalls = 0;
  return MockClient((request) async {
    final path = request.url.path;
    if (path.contains('accounts:lookup')) {
      return http.Response(jsonEncode({'users': <Object>[]}), 200);
    }
    if (request.url.host.contains('securetoken')) {
      tokenCalls += 1;
      if (revokeOnSecondToken && tokenCalls > 1) {
        return http.Response(
          jsonEncode({
            'error': {'message': 'USER_NOT_FOUND'},
          }),
          400,
        );
      }
      if (tokenStatus != 200) {
        return http.Response(
          jsonEncode({
            'error': {'message': tokenCode ?? 'BACKEND'},
          }),
          tokenStatus,
        );
      }
      return http.Response(
        jsonEncode({
          'id_token': 'id-2',
          'refresh_token': 'refresh-2',
          'expires_in': tokenExpiresIn,
          'user_id': 'uid-1',
        }),
        200,
      );
    }
    if (path == '/me') {
      return http.Response(
        jsonEncode({
          'id': 'acc_1',
          'email': 'a@example.com',
          'createdAt': '2026-07-18T00:00:00.000Z',
        }),
        200,
      );
    }
    return onIdentity(request);
  });
}

Future<SecureKeyValueStore> _pumpShell(
  WidgetTester tester, {
  required http.Client client,
  SecureKeyValueStore? store,
  AccountDirectory? directory,
  DesktopPrefs? prefs,
  bool library = false,
  Widget signedInHome = const Text('library', key: Key('signed-in-home')),
}) async {
  final memory = store ?? MemorySecureKeyValueStore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(apiUrl: 'http://localhost:8787'),
        ),
        authBootstrapProvider.overrideWithValue(
          Future<AuthBootstrap?>.value(
            const AuthBootstrap(
              providerId: 'firebase',
              firebase: _publicConfig,
            ),
          ),
        ),
        authHttpClientProvider.overrideWithValue(client),
        securePersistorProvider.overrideWithValue(
          SecureStoragePersistor(store: memory),
        ),
        if (directory != null)
          accountDirectoryProvider.overrideWithValue(directory),
        if (prefs != null) desktopPrefsProvider.overrideWithValue(prefs),
        if (library) ...[
          itemsRepositoryProvider.overrideWithValue(FakeItemsRepository()),
          commentsRepositoryProvider.overrideWithValue(
            FakeCommentsRepository(),
          ),
          personsRepositoryProvider.overrideWithValue(FakePersonsRepository()),
          usageRepositoryProvider.overrideWithValue(FakeUsageRepository()),
          jobsRepositoryProvider.overrideWithValue(FakeJobsRepository()),
          collectionsStoreProvider.overrideWithValue(MemoryCollectionsStore()),
        ],
      ],
      child: MaterialApp(home: AuthShell(signedInHome: signedInHome)),
    ),
  );
  await tester.pumpAndSettle();
  return memory;
}

Future<void> _createAccount(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('firebase-toggle-mode')));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const Key('firebase-email')),
    'a@example.com',
  );
  await tester.enterText(find.byKey(const Key('firebase-password')), 'secret');
  await tester.tap(find.byKey(const Key('firebase-submit')));
  await tester.pumpAndSettle();
}

Future<void> _writeStoredSession(
  SecureKeyValueStore store, {
  AccountDirectory? directory,
  String localId = 'uid-1',
  String email = 'a@example.com',
  String idToken = 'id-1',
  String refreshToken = 'refresh-1',
}) async {
  final session = FirebaseSession(
    idToken: idToken,
    refreshToken: refreshToken,
    expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    localId: localId,
    email: email,
  );
  await FirebaseAccountRoster(
    secure: store,
    directory: directory ?? MemoryAccountDirectory(),
  ).remember(session);
}