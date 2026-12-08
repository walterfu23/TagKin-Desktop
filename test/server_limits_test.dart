import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tagkin_desktop/app_shell.dart';
import 'package:tagkin_desktop/contract/contract.dart';
import 'package:tagkin_desktop/limits/server_limits.dart';
import 'package:tagkin_desktop/persons/collections_controller.dart';
import 'package:tagkin_desktop/persons/collections_store.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_controller.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_store.dart';
import 'package:tagkin_desktop/prefs/settings_page.dart';
import 'package:tagkin_desktop/update/client_identity.dart';
import 'package:tagkin_desktop/update/client_support_providers.dart';

import 'fake_credits_repository.dart';
import 'fake_usage_repository.dart';

void main() {
  test('effective bound is the smaller of the saved pref and the server cap', () {
    final below = boundedPref(
      saved: 10,
      builtInMin: 10,
      builtInMax: 50,
      serverMax: 24,
    );
    expect(below.value, 10);
    final equal = boundedPref(
      saved: 24,
      builtInMin: 10,
      builtInMax: 50,
      serverMax: 24,
    );
    expect(equal.value, 24);
    final above = boundedPref(
      saved: 50,
      builtInMin: 10,
      builtInMax: 50,
      serverMax: 12,
    );
    expect(above.max, 12);
    expect(above.value, 12);
    expect(effectiveAtMost(50, 12), 12);
    expect(effectiveAtMost(8, 12), 8);
  });

  test('a failed limits fetch falls back to 24, 500, and 0–100', () async {
    final controller = ApiLimitsController(
      getLimits: () async => throw Exception('offline'),
    );
    await controller.load();
    expect(controller.current.maxFramesPerItem, 24);
    expect(controller.current.facesTrayPageLimitMax, 500);
    expect(controller.current.autoConfirmMinConfidencePercentMin, 0);
    expect(controller.current.autoConfirmMinConfidencePercentMax, 100);
  });

  test('a loaded limits response replaces the fallback', () async {
    final controller = ApiLimitsController(
      getLimits: () async => const ApiLimits(
        maxFramesPerItem: 7,
        facesTrayPageLimitMax: 120,
        autoConfirmMinConfidencePercentMin: 10,
        autoConfirmMinConfidencePercentMax: 80,
      ),
    );
    await controller.load();
    expect(controller.current.maxFramesPerItem, 7);
    expect(controller.current.facesTrayPageLimitMax, 120);
    expect(controller.current.autoConfirmMinConfidencePercentMin, 10);
    expect(controller.current.autoConfirmMinConfidencePercentMax, 80);
  });

  testWidgets('soft max slider follows a server frame cap of 12', (tester) async {
    final prefs = await _pumpSettings(
      tester,
      limits: const ServerLimits(
        maxFramesPerItem: 12,
        facesTrayPageLimitMax: 500,
        autoConfirmMinConfidencePercentMin: 0,
        autoConfirmMinConfidencePercentMax: 100,
      ),
    );
    final slider = tester.widget<Slider>(
      find.byKey(const Key('pref-soft-max-frames')),
    );
    expect(slider.max, 12);
    expect(slider.value, 12);
    expect(find.textContaining('Ceiling 12'), findsOneWidget);
    expect(prefs.prefs.softMaxFramesPerItem, 50);
  });

  testWidgets('soft max slider defaults to the fallback ceiling of 24', (
    tester,
  ) async {
    await _pumpSettings(tester, limits: ServerLimits.fallback);
    final slider = tester.widget<Slider>(
      find.byKey(const Key('pref-soft-max-frames')),
    );
    expect(slider.max, 24);
    expect(slider.value, 24);
    expect(find.textContaining('Ceiling 24'), findsOneWidget);
  });
}

Future<DesktopPrefsController> _pumpSettings(
  WidgetTester tester, {
  required ServerLimits limits,
}) async {
  final prefs = DesktopPrefsController(store: MemoryDesktopPrefsStore());
  await prefs.load();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        desktopPrefsControllerProvider.overrideWith((ref) => prefs),
        serverLimitsProvider.overrideWithValue(limits),
        usageRepositoryProvider.overrideWithValue(FakeUsageRepository()),
        creditsRepositoryProvider.overrideWithValue(FakeCreditsRepository()),
        collectionsStoreProvider.overrideWithValue(MemoryCollectionsStore()),
        clientIdentityProvider.overrideWithValue(
          const ClientIdentity(version: '1.0.0+1', platform: 'test'),
        ),
      ],
      child: const MaterialApp(home: SettingsPage()),
    ),
  );
  await tester.pumpAndSettle();
  final scrollable = find.byWidgetPredicate(
    (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
  final target = find.byKey(const Key('pref-soft-max-frames'));
  for (var i = 0; i < 20 && target.evaluate().isEmpty; i++) {
    await tester.drag(scrollable, const Offset(0, -400));
    await tester.pump();
  }
  expect(target, findsOneWidget);
  return prefs;
}

class MemoryDesktopPrefsStore extends DesktopPrefsStore {
  MemoryDesktopPrefsStore() : super(supportDir: null);

  DesktopPrefs saved = DesktopPrefs.defaults;

  @override
  Future<DesktopPrefs> load() async => saved;

  @override
  Future<void> save(DesktopPrefs prefs) async {
    saved = prefs;
  }
}
