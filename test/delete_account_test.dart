import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tagkin_desktop/api/api_client.dart';
import 'package:tagkin_desktop/api/me_repository.dart';
import 'package:tagkin_desktop/app_shell.dart';
import 'package:tagkin_desktop/auth/account_deleted.dart';
import 'package:tagkin_desktop/persons/collection.dart';
import 'package:tagkin_desktop/persons/collections_controller.dart';
import 'package:tagkin_desktop/persons/collections_store.dart';
import 'package:tagkin_desktop/prefs/delete_account_controller.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_controller.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_store.dart';
import 'package:tagkin_desktop/prefs/settings_page.dart';

import 'fake_credits_repository.dart';
import 'fake_usage_repository.dart';

const _requestId = '11111111-1111-4111-8111-111111111111';

ApiClient _client(MockClient mock) => ApiClient(
  baseUrl: 'http://api.test',
  tokenProvider: () => 'tok',
  httpClient: mock,
)..recordRequests = true;

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  group('deleteAccountConfirmationMatches', () {
    test('email is compared case-insensitively and trimmed', () {
      expect(
        deleteAccountConfirmationMatches(
          'Ann@Example.com',
          '  ann@example.COM ',
        ),
        isTrue,
      );
      expect(
        deleteAccountConfirmationMatches('ann@example.com', 'bob@example.com'),
        isFalse,
      );
      expect(deleteAccountConfirmationMatches('ann@example.com', ''), isFalse);
    });

    test('an account with no email confirms with DELETE only', () {
      expect(deleteAccountConfirmationMatches(null, 'DELETE'), isTrue);
      expect(deleteAccountConfirmationMatches('  ', ' DELETE '), isTrue);
      expect(deleteAccountConfirmationMatches(null, 'delete'), isFalse);
      expect(deleteAccountConfirmationMatches(null, 'x@y.z'), isFalse);
    });
  });

  group('MeRepository.deleteMyAccount', () {
    test(
      'POSTs confirmEmail + requestId to /me/delete, no owner field',
      () async {
        final mock = MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/me/delete');
          return _json({'deleted': true, 'remoteFailed': 2});
        });
        final client = _client(mock);
        final result = await MeRepository(client).deleteMyAccount(
          confirmEmail: 'ann@example.com',
          requestId: _requestId,
        );
        expect(result.deleted, isTrue);
        expect(result.remoteFailed, 2);
        final sent = client.recordedRequests.single;
        expect(jsonDecode(sent.body!), {
          'confirmEmail': 'ann@example.com',
          'requestId': _requestId,
        });
        expect(sent.bodyContainsOwnerField, isFalse);
        client.close();
      },
    );
  });

  group('DeleteAccountController', () {
    test(
      'clears local state only after the server deleted the account',
      () async {
        final mock = MockClient(
          (_) async => _json({'deleted': true, 'remoteFailed': 0}),
        );
        var cleared = 0;
        await DeleteAccountController(
          repository: MeRepository(_client(mock)),
          clearLocal: () async => cleared++,
        ).delete(' ann@example.com ');
        expect(cleared, 1);
      },
    );

    test(
      'a failed delete keeps local state and reuses one requestId on retry',
      () async {
        final ids = <String>[];
        var fail = true;
        final mock = MockClient((request) async {
          ids.add((jsonDecode(request.body) as Map)['requestId'] as String);
          if (fail) {
            return _json({
              'code': 'account_delete_failed',
              'message': 'Try again',
            }, 503);
          }
          return _json({'deleted': true, 'remoteFailed': 0});
        });
        var cleared = 0;
        final controller = DeleteAccountController(
          repository: MeRepository(_client(mock)),
          clearLocal: () async => cleared++,
          newRequestId: () => _requestId,
        );
        await expectLater(
          controller.delete('ann@example.com'),
          throwsA(isA<ApiException>()),
        );
        expect(cleared, 0);
        fail = false;
        await controller.delete('ann@example.com');
        expect(cleared, 1);
        expect(ids, [_requestId, _requestId]);
      },
    );
  });

  group('CollectionsStore.clear', () {
    test('forgets only this account catalog file', () async {
      final dir = Directory.systemTemp.createTempSync('tagkin-clear-');
      addTearDown(() => dir.deleteSync(recursive: true));
      const catalog = CollectionsFile(
        collections: [
          Collection(id: 'c1', name: 'Family', leafFolders: ['/tmp/family']),
        ],
      );
      final mine = CollectionsStore(supportDir: dir, accountKey: 'user-a');
      final other = CollectionsStore(supportDir: dir, accountKey: 'user-b');
      await mine.save(catalog);
      await other.save(catalog);

      await mine.clear();

      expect((await mine.load()).collections, isEmpty);
      expect((await other.load()).collections, hasLength(1));
      await mine.clear(); // already gone: no error
    });
  });

  group('Settings Delete account', () {
    late MemoryCollectionsStore store;
    late List<http.Request> sent;
    late int leaveCalls;

    Future<void> openSettings(
      WidgetTester tester, {
      required String? email,
      required http.Response Function(http.Request) onDelete,
    }) async {
      store = MemoryCollectionsStore(
        const CollectionsFile(
          collections: [
            Collection(id: 'c1', name: 'Family', leafFolders: ['/tmp/family']),
          ],
        ),
      );
      sent = [];
      leaveCalls = 0;
      final mock = MockClient((request) async {
        sent.add(request);
        if (request.url.path == '/me') {
          return _json({
            'id': '22222222-2222-4222-8222-222222222222',
            'email': ?email,
            'createdAt': '2026-07-18T00:00:00.000Z',
          });
        }
        return onDelete(request);
      });
      final prefs = DesktopPrefsController(store: MemoryDesktopPrefsStore());
      await prefs.load();
      tester.view.physicalSize = const Size(1000, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            desktopPrefsControllerProvider.overrideWith((ref) => prefs),
            usageRepositoryProvider.overrideWithValue(FakeUsageRepository()),
            creditsRepositoryProvider.overrideWithValue(
              FakeCreditsRepository(),
            ),
            apiClientProvider.overrideWithValue(_client(mock)),
            collectionsStoreProvider.overrideWithValue(store),
            accountDeletedProvider.overrideWithValue(() async => leaveCalls++),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  key: const Key('open-settings'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsPage(),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open-settings')));
      await tester.pumpAndSettle();
      final tile = find.byKey(const Key('settings-delete-account'));
      await tester.scrollUntilVisible(
        tile,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
    }

    FilledButton confirmButton(WidgetTester tester) => tester
        .widget<FilledButton>(find.byKey(const Key('delete-account-confirm')));

    testWidgets('Delete stays disabled until the email matches, then deletes', (
      tester,
    ) async {
      await openSettings(
        tester,
        email: 'ann@example.com',
        onDelete: (_) => _json({'deleted': true, 'remoteFailed': 0}),
      );
      expect(find.byKey(const Key('delete-account-dialog')), findsOneWidget);
      expect(confirmButton(tester).onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('delete-account-confirm-field')),
        'someone@else.com',
      );
      await tester.pump();
      expect(confirmButton(tester).onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('delete-account-confirm-field')),
        'ANN@example.com',
      );
      await tester.pump();
      expect(confirmButton(tester).onPressed, isNotNull);
      await tester.tap(find.byKey(const Key('delete-account-confirm')));
      await tester.pumpAndSettle();

      final del = sent.singleWhere((r) => r.url.path == '/me/delete');
      expect(jsonDecode(del.body)['confirmEmail'], 'ANN@example.com');
      expect(find.byType(SettingsPage), findsNothing);
      expect(leaveCalls, 1);
      expect((await store.load()).collections, isEmpty);
    });

    testWidgets('the dialog says what is deleted and what stays', (
      tester,
    ) async {
      await openSettings(
        tester,
        email: 'ann@example.com',
        onDelete: (_) => _json({'deleted': true, 'remoteFailed': 0}),
      );
      expect(
        find.textContaining(
          'permanently deletes your TagKin account now: your library, '
          'people, faces, tags, comments, corrections, credits, and sign-in',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('It cannot be undone.'), findsOneWidget);
      expect(
        find.textContaining(
          'Your original photos and videos are never touched.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'A record of any paid credit purchase stays for accounting, '
          'with no link to you.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('an account with no email confirms with DELETE', (
      tester,
    ) async {
      await openSettings(
        tester,
        email: null,
        onDelete: (_) => _json({'deleted': true, 'remoteFailed': 0}),
      );
      await tester.enterText(
        find.byKey(const Key('delete-account-confirm-field')),
        'DELETE',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('delete-account-confirm')));
      await tester.pumpAndSettle();
      expect(leaveCalls, 1);
    });

    testWidgets('an API error is shown and nothing local is cleared', (
      tester,
    ) async {
      await openSettings(
        tester,
        email: 'ann@example.com',
        onDelete: (_) => _json({
          'code': 'account_delete_failed',
          'message': 'Could not remove sign-in',
        }, 503),
      );
      await tester.enterText(
        find.byKey(const Key('delete-account-confirm-field')),
        'ann@example.com',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('delete-account-confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delete-account-error')), findsOneWidget);
      expect(find.text('Could not remove sign-in'), findsOneWidget);
      expect(find.byKey(const Key('delete-account-dialog')), findsOneWidget);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(leaveCalls, 0);
      expect((await store.load()).collections, hasLength(1));
      expect(confirmButton(tester).onPressed, isNotNull);
    });

    testWidgets('Cancel leaves the account and Settings alone', (tester) async {
      await openSettings(
        tester,
        email: 'ann@example.com',
        onDelete: (_) => _json({'deleted': true, 'remoteFailed': 0}),
      );
      await tester.tap(find.byKey(const Key('delete-account-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('delete-account-dialog')), findsNothing);
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(sent.where((r) => r.url.path == '/me/delete'), isEmpty);
      expect(leaveCalls, 0);
    });
  });
}

/// In-memory prefs store for Settings widget tests.
class MemoryDesktopPrefsStore extends DesktopPrefsStore {
  MemoryDesktopPrefsStore() : super(supportDir: null);

  DesktopPrefs _prefs = DesktopPrefs.defaults;

  @override
  Future<DesktopPrefs> load() async => _prefs;

  @override
  Future<void> save(DesktopPrefs prefs) async {
    _prefs = prefs;
  }
}
