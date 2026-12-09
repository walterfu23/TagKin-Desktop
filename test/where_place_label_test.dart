import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tagkin_desktop/item_lists/export_photo_transition.dart';
import 'package:tagkin_desktop/item_lists/export_sequence_size.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_controller.dart';
import 'package:tagkin_desktop/prefs/desktop_prefs_store.dart';
import 'package:tagkin_desktop/theme/theme_palettes.dart';
import 'package:tagkin_desktop/ui/format_local_datetime.dart';
import 'package:tagkin_desktop/where/reverse_geocoder.dart';
import 'package:tagkin_desktop/where/where_label_resolver.dart';
import 'package:tagkin_desktop/where/where_place_label.dart';

void main() {
  group('parseLatLngTag', () {
    test('parses pre-pass GPS tags', () {
      final c = parseLatLngTag('37.7749,-122.4194');
      expect(c?.lat, closeTo(37.7749, 1e-6));
      expect(c?.lng, closeTo(-122.4194, 1e-6));
    });

    test('rejects place labels and out-of-range', () {
      expect(parseLatLngTag('restaurant'), isNull);
      expect(parseLatLngTag('91,0'), isNull);
      expect(parseLatLngTag('0,181'), isNull);
    });
  });

  group('near city', () {
    test('parseNearCity reads the city', () {
      expect(parseNearCity('near Taipei'), 'Taipei');
      expect(parseNearCity('Taipei'), isNull);
    });

    test('approximate place displays near the city', () {
      final display = formatWhereDisplay(
        const PlaceParts(locality: 'Austin', approximate: true),
      );
      expect(display.label, 'near Austin');
      expect(display.locality, 'Austin');
    });
  });

  group('formatWherePlaceLabel', () {
    const sf = PlaceParts(
      locality: 'San Francisco',
      administrativeArea: 'CA',
      country: 'United States',
      isoCountryCode: 'US',
    );

    test('same country omits country by default', () {
      expect(
        formatWherePlaceLabel(
          sf,
          deviceCountryCode: 'US',
          familiarRegions: 'CA',
        ),
        'San Francisco',
      );
    });

    test('showCountryWhenSameCountry keeps country', () {
      expect(
        formatWherePlaceLabel(
          sf,
          deviceCountryCode: 'US',
          familiarRegions: 'CA',
          showCountryWhenSameCountry: true,
        ),
        'San Francisco, United States',
      );
    });

    test('showStateWhenSameState keeps state when home matches', () {
      expect(
        formatWherePlaceLabel(
          sf,
          deviceCountryCode: 'US',
          familiarRegions: 'CA',
          showStateWhenSameState: true,
        ),
        'San Francisco, CA',
      );
    });

    test('empty familiarRegions always shows state', () {
      expect(
        formatWherePlaceLabel(sf, deviceCountryCode: 'US'),
        'San Francisco, CA',
      );
    });

    test('different country includes country name', () {
      expect(
        formatWherePlaceLabel(
          const PlaceParts(
            locality: 'Paris',
            administrativeArea: 'Île-de-France',
            country: 'France',
            isoCountryCode: 'FR',
          ),
          deviceCountryCode: 'US',
        ),
        'Paris, Île-de-France, France',
      );
    });

    test('missing city still shows region', () {
      expect(
        formatWherePlaceLabel(
          const PlaceParts(
            administrativeArea: 'California',
            country: 'United States',
            isoCountryCode: 'US',
          ),
          deviceCountryCode: 'US',
        ),
        'California',
      );
    });
  });

  group('DesktopPrefs', () {
    test('defaults: where flags off; face overlays on; recents 20', () {
      expect(DesktopPrefs.defaults.showCountryWhenSameCountry, isFalse);
      expect(DesktopPrefs.defaults.showStateWhenSameState, isFalse);
      expect(DesktopPrefs.defaults.multiColumnSort, isFalse);
      expect(DesktopPrefs.defaults.showFaceOverlays, isTrue);
      expect(DesktopPrefs.defaults.familiarRegions, '');
      expect(DesktopPrefs.defaults.libraryPageSize, 50);
      expect(DesktopPrefs.defaults.recentCollectionsLimit, 20);
      expect(DesktopPrefs.defaults.nearDuplicateThreshold, 4);
      expect(DesktopPrefs.defaults.sampleMinIntervalMs, 1000);
      expect(DesktopPrefs.defaults.sampleMaxIntervalMs, 15000);
      expect(DesktopPrefs.sampleMaxIntervalMsMax, 60000);
      expect(DesktopPrefs.defaults.softMaxFramesPerItem, 50);
      expect(DesktopPrefs.softMaxFramesPerItemMax, 50);
      expect(DesktopPrefs.defaults.sceneCutThreshold, 0.3);
      expect(DesktopPrefs.defaults.facesDetectScoreThreshold, 0.2);
      expect(DesktopPrefs.defaults.facesTrayPageLimit, 500);
      expect(
        DesktopPrefs.defaults.autoConfirmHighConfidencePersonMatches,
        isTrue,
      );
      expect(DesktopPrefs.defaults.autoConfirmMinConfidencePercent, 95);
      expect(DesktopPrefs.defaults.jobsPollIntervalSeconds, 2);
      expect(DesktopPrefs.defaults.dateTimeFormat, DateTimeDisplayFormat.local);
      expect(DesktopPrefs.defaults.exportPhotoStillDurationSeconds, 2.5);
      expect(
        DesktopPrefs.defaults.exportPhotoStillDurationSecondsOrDefault,
        2.5,
      );
      expect(
        DesktopPrefs.defaults.exportPhotoTransition,
        ExportPhotoTransition.crossDissolve,
      );
      expect(DesktopPrefs.defaults.exportPhotoTransitionSeconds, 1.0);
      expect(DesktopPrefs.defaults.exportPhotoTransitionSecondsOrDefault, 1.0);
      expect(
        DesktopPrefs.defaults.exportSequenceSize,
        ExportSequenceSize.matchSmallest,
      );
      expect(
        DesktopPrefs.defaults.exportSequenceSizeOrDefault,
        ExportSequenceSize.matchSmallest,
      );
      expect(DesktopPrefs.defaults.exportMusicLoopCount, 2);
      expect(DesktopPrefs.defaults.exportMusicLoopCountOrDefault, 2);
      expect(DesktopPrefs.defaults.exportSoundtrackUnderVideoPercent, 5);
      expect(
        DesktopPrefs.defaults.exportSoundtrackUnderVideoPercentOrDefault,
        5,
      );
      expect(DesktopPrefs.exportPhotoStillDurationSecondsMin, 0.5);
      expect(DesktopPrefs.exportPhotoStillDurationSecondsMax, 10.0);
      expect(DesktopPrefs.exportPhotoStillDurationSecondsStep, 0.5);
      expect(DesktopPrefs.exportPhotoTransitionSecondsMin, 0.1);
      expect(DesktopPrefs.exportPhotoTransitionSecondsMax, 2.0);
      expect(DesktopPrefs.exportPhotoTransitionSecondsStep, 0.1);
      expect(DesktopPrefs.exportSoundtrackUnderVideoPercentMin, 0);
      expect(DesktopPrefs.exportSoundtrackUnderVideoPercentMax, 100);
      expect(DesktopPrefs.exportSoundtrackUnderVideoPercentStep, 1);
      expect(DesktopPrefs.exportMusicLoopCountMin, 1);
      expect(DesktopPrefs.exportMusicLoopCountMax, 10);
      expect(DesktopPrefs.exportMusicLoopCountStep, 1);
    });

    test('round-trips through JSON including new prefs', () async {
      final dir = await Directory.systemTemp.createTemp('tagkin_prefs_');
      addTearDown(() => dir.delete(recursive: true));
      final store = DesktopPrefsStore(supportDir: dir);
      const prefs = DesktopPrefs(
        showCountryWhenSameCountry: true,
        showStateWhenSameState: true,
        multiColumnSort: true,
        showFaceOverlays: false,
        familiarRegions: 'CA',
        libraryPageSize: 25,
        recentCollectionsLimit: 10,
        nearDuplicateThreshold: 6,
        sampleMinIntervalMs: 800,
        sampleMaxIntervalMs: 12000,
        softMaxFramesPerItem: 40,
        sceneCutThreshold: 0.4,
        facesDetectScoreThreshold: 0.35,
        facesTrayPageLimit: 200,
        autoConfirmHighConfidencePersonMatches: false,
        autoConfirmMinConfidencePercent: 75,
        jobsPollIntervalSeconds: 5,
        dateTimeFormat: DateTimeDisplayFormat.iso24,
        exportPhotoStillDurationSeconds: 4.0,
        exportPhotoTransition: ExportPhotoTransition.dipToWhite,
        exportPhotoTransitionSeconds: 1.5,
        exportSequenceSize: ExportSequenceSize.p4k,
        exportMusicPrompt: 'quiet piano',
        exportSoundtrackUnderVideoPercent: 20,
        exportMusicLoopCount: 4,
      );
      await store.save(prefs);
      expect(await store.load(), prefs);
    });

    test('video sample bounds match the built-in fallbacks', () {
      expect(DesktopPrefs.defaults.sampleMinIntervalMs, 1000);
      expect(DesktopPrefs.defaults.sampleMaxIntervalMs, 15000);
      expect(DesktopPrefs.sampleMaxIntervalMsMin, 500);
      expect(DesktopPrefs.sampleMaxIntervalMsMax, 60000);
      expect(DesktopPrefs.defaults.softMaxFramesPerItem, 50);
      expect(DesktopPrefs.softMaxFramesPerItemMin, 10);
      expect(DesktopPrefs.softMaxFramesPerItemMax, 50);
    });

    test('fromJson clamps legacy video sample prefs to the current ranges', () {
      final prefs = DesktopPrefs.fromJson({
        'video.sampleMaxIntervalMs': 120000,
        'video.softMaxFramesPerItem': 500,
      });
      expect(prefs.sampleMaxIntervalMs, DesktopPrefs.sampleMaxIntervalMsMax);
      expect(prefs.softMaxFramesPerItem, DesktopPrefs.softMaxFramesPerItemMax);
    });

    test('fromJson defaults showFaceOverlays to true when missing', () {
      final prefs = DesktopPrefs.fromJson({
        'where.showCountryWhenSameCountry': false,
        'ui.multiColumnSort': false,
        // Removed pref: an old file's key is ignored and not written back.
        'ui.recentViewsLimit': 5,
      });
      expect(prefs.showFaceOverlays, isTrue);
      expect(prefs.recentCollectionsLimit, 20);
      expect(prefs.toJson().containsKey('ui.recentViewsLimit'), isFalse);
      expect(prefs.libraryPageSize, 50);
      expect(prefs.dateTimeFormat, DateTimeDisplayFormat.local);
      expect(prefs.dateTimeFormatOrLocal, DateTimeDisplayFormat.local);
    });

    test('fromJson clamps export photo still duration', () {
      expect(
        DesktopPrefs.fromJson({
          'export.photoStillDurationSeconds': 99,
        }).exportPhotoStillDurationSeconds,
        DesktopPrefs.exportPhotoStillDurationSecondsMax,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.photoStillDurationSeconds': 0.1,
        }).exportPhotoStillDurationSeconds,
        DesktopPrefs.exportPhotoStillDurationSecondsMin,
      );
      expect(DesktopPrefs.fromJson({}).exportPhotoStillDurationSeconds, 2.5);
    });

    test('fromJson clamps export photo transition duration', () {
      expect(
        DesktopPrefs.fromJson({
          'export.photoTransitionSeconds': 9,
        }).exportPhotoTransitionSeconds,
        DesktopPrefs.exportPhotoTransitionSecondsMax,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.photoTransitionSeconds': 0.01,
        }).exportPhotoTransitionSeconds,
        DesktopPrefs.exportPhotoTransitionSecondsMin,
      );
      expect(DesktopPrefs.fromJson({}).exportPhotoTransitionSeconds, 1.0);
      expect(
        DesktopPrefs.fromJson({}).exportPhotoTransition,
        ExportPhotoTransition.crossDissolve,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.photoTransition': 'none',
        }).exportPhotoTransition,
        ExportPhotoTransition.none,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.photoTransition': 'nope',
        }).exportPhotoTransition,
        ExportPhotoTransition.crossDissolve,
      );
    });

    test('fromJson keeps export music prompt', () {
      expect(
        DesktopPrefs.fromJson({
          'export.musicPrompt': 'quiet piano',
        }).exportMusicPrompt,
        'quiet piano',
      );
      expect(DesktopPrefs.fromJson({}).exportMusicPrompt, '');
    });

    test('fromJson clamps export soundtrack under video percent', () {
      expect(
        DesktopPrefs.fromJson({
          'export.soundtrackUnderVideoPercent': 200,
        }).exportSoundtrackUnderVideoPercent,
        DesktopPrefs.exportSoundtrackUnderVideoPercentMax,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.soundtrackUnderVideoPercent': -5,
        }).exportSoundtrackUnderVideoPercent,
        DesktopPrefs.exportSoundtrackUnderVideoPercentMin,
      );
      expect(DesktopPrefs.fromJson({}).exportSoundtrackUnderVideoPercent, 5);
    });

    test('fromJson clamps export music loop count', () {
      expect(
        DesktopPrefs.fromJson({
          'export.musicLoopCount': 40,
        }).exportMusicLoopCount,
        DesktopPrefs.exportMusicLoopCountMax,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.musicLoopCount': 0,
        }).exportMusicLoopCount,
        DesktopPrefs.exportMusicLoopCountMin,
      );
      expect(DesktopPrefs.fromJson({}).exportMusicLoopCount, 2);
    });

    test('fromJson export sequence size defaults and parses', () {
      expect(
        DesktopPrefs.fromJson({}).exportSequenceSize,
        ExportSequenceSize.matchSmallest,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.sequenceSize': 'matchSmallest',
        }).exportSequenceSize,
        ExportSequenceSize.matchSmallest,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.sequenceSize': '1080p',
        }).exportSequenceSize,
        ExportSequenceSize.p1080,
      );
      expect(
        DesktopPrefs.fromJson({'export.sequenceSize': '4k'}).exportSequenceSize,
        ExportSequenceSize.p4k,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.sequenceSize': 'matchLargest',
        }).exportSequenceSize,
        ExportSequenceSize.matchLargest,
      );
      expect(
        DesktopPrefs.fromJson({
          'export.sequenceSize': 'nope',
        }).exportSequenceSize,
        ExportSequenceSize.matchSmallest,
      );
    });

    test('fromJson migrates where.homeState to familiarRegions', () {
      final prefs = DesktopPrefs.fromJson({'where.homeState': 'California'});
      expect(prefs.familiarRegions, 'California');
    });

    test('normalizeFamiliarRegionsCsv trims dedupes and drops empties', () {
      expect(
        normalizeFamiliarRegionsCsv(' California, , nevada, California '),
        'California, nevada',
      );
      expect(normalizeFamiliarRegionsCsv(', ,'), '');
      expect(normalizeFamiliarRegionsCsv(''), '');
    });

    test('invalidFamiliarRegionTokens lists letter-less tokens', () {
      expect(invalidFamiliarRegionTokens('CA, -, NV'), ['-']);
      expect(invalidFamiliarRegionTokens('123, --'), ['123', '--']);
      expect(invalidFamiliarRegionTokens('CA, Nevada'), isEmpty);
    });

    test('isValidFamiliarRegionToken letter rule', () {
      expect(isValidFamiliarRegionToken('CA'), isTrue);
      expect(isValidFamiliarRegionToken('zzz'), isTrue);
      expect(isValidFamiliarRegionToken('Île-de-France'), isTrue);
      expect(isValidFamiliarRegionToken('-'), isFalse);
      expect(isValidFamiliarRegionToken('123'), isFalse);
      expect(isValidFamiliarRegionToken(''), isFalse);
    });

    test('normalizeFamiliarRegionsCsv drops invalid tokens', () {
      expect(normalizeFamiliarRegionsCsv('CA, -, NV, wa'), 'CA, NV, wa');
      expect(normalizeFamiliarRegionsCsv('zzz'), 'zzz');
      expect(normalizeFamiliarRegionsCsv('-'), '');
    });

    test('fromJson normalizes messy familiarRegions CSV', () {
      final prefs = DesktopPrefs.fromJson({
        'where.familiarRegions': ' CA, , ca, Nevada ',
      });
      expect(prefs.familiarRegions, 'CA, Nevada');
    });

    test('addFamiliarRegion appends and dedupes', () async {
      final dir = await Directory.systemTemp.createTemp('tagkin_prefs_fam_');
      addTearDown(() => dir.delete(recursive: true));
      final controller = DesktopPrefsController(
        store: DesktopPrefsStore(supportDir: dir),
      );
      expect(await controller.addFamiliarRegion('California'), isTrue);
      expect(controller.prefs.familiarRegions, 'California');
      expect(await controller.addFamiliarRegion('california'), isFalse);
      expect(await controller.addFamiliarRegion('Nevada'), isTrue);
      expect(controller.prefs.familiarRegions, 'California, Nevada');
    });

    test('CSV familiarRegions matches any entry', () {
      expect(
        formatWherePlaceLabel(
          const PlaceParts(
            locality: 'Reno',
            administrativeArea: 'Nevada',
            country: 'United States',
            isoCountryCode: 'US',
          ),
          deviceCountryCode: 'US',
          familiarRegions: 'California, Nevada',
        ),
        'Reno',
      );
    });

    test('restoreDefaults writes factory prefs', () async {
      final dir = await Directory.systemTemp.createTemp(
        'tagkin_prefs_restore_',
      );
      addTearDown(() => dir.delete(recursive: true));
      final controller = DesktopPrefsController(
        store: DesktopPrefsStore(supportDir: dir),
      );
      await controller.update(
        const DesktopPrefs(libraryPageSize: 12, recentCollectionsLimit: 3),
      );
      await controller.restoreDefaults();
      expect(controller.prefs, DesktopPrefs.defaults);
      expect(
        await DesktopPrefsStore(supportDir: dir).load(),
        DesktopPrefs.defaults,
      );
    });

    test(
      'restoreDefaults resets theme to Cream and scope to All collections',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'tagkin_prefs_restore_theme_',
        );
        addTearDown(() => dir.delete(recursive: true));
        final controller = DesktopPrefsController(
          store: DesktopPrefsStore(supportDir: dir),
        );
        await controller.update(
          controller.prefs.copyWith(
            themeId: 'plum',
            themeScope: ThemeScope.collection,
          ),
        );
        expect(controller.prefs.themeId, 'plum');
        expect(controller.prefs.themeScope, ThemeScope.collection);
        await controller.restoreDefaults();
        expect(controller.prefs.themeId, 'cream');
        expect(controller.prefs.themeScope, ThemeScope.all);
        final stored = await DesktopPrefsStore(supportDir: dir).load();
        expect(stored.themeId, 'cream');
        expect(stored.themeScope, ThemeScope.all);
      },
    );
  });

  group('WhereLabelResolver', () {
    test('maps GPS tags via geocoder; passes scene labels through', () async {
      final resolver = WhereLabelResolver(
        geocoder: FakeReverseGeocoder({
          FakeReverseGeocoder.key(37.77, -122.42): const PlaceParts(
            locality: 'San Francisco',
            administrativeArea: 'CA',
            country: 'United States',
            isoCountryCode: 'US',
          ),
        }),
        deviceCountryCodeProvider: () => 'US',
        prefsProvider: () => const DesktopPrefs(familiarRegions: 'NY'),
      );

      expect(await resolver.resolve('restaurant'), 'restaurant');
      expect(await resolver.resolve('37.77,-122.42'), 'San Francisco, CA');
    });

    test('shows near city when the place is approximate', () async {
      final resolver = WhereLabelResolver(
        geocoder: FakeReverseGeocoder({
          FakeReverseGeocoder.key(30.27, -97.74): const PlaceParts(
            locality: 'Austin',
            approximate: true,
          ),
        }),
        deviceCountryCodeProvider: () => 'US',
      );
      expect(await resolver.resolve('30.27,-97.74'), 'near Austin');
      final tagged = await resolver.resolveTagged(
        'near Taipei',
        city: true,
      );
      expect(tagged.label, 'near Taipei');
      expect(tagged.locality, 'Taipei');
    });

    test('keeps raw coords when geocode returns nothing', () async {
      final resolver = WhereLabelResolver(
        geocoder: FakeReverseGeocoder({}),
        deviceCountryCodeProvider: () => 'US',
      );
      expect(await resolver.resolve('10.0,20.0'), '10.0,20.0');
    });
  });

  group('collapseWhereDisplays', () {
    test('shows the city before a scene that was listed first', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            WhereDisplay.plain('restaurant'),
            const WhereDisplay(label: 'Taipei', locality: 'Taipei'),
          ]))
            e.label,
        ],
        ['Taipei', 'restaurant'],
      );
    });

    test('keeps near city and strips that city from the scene', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            const WhereDisplay(label: 'near Taipei', locality: 'Taipei'),
            WhereDisplay.plain('Taipei restaurant'),
          ]))
            e.label,
        ],
        ['near Taipei', 'restaurant'],
      );
    });

    test('keeps city and strips that prefix from the scene', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            const WhereDisplay(label: 'Los Altos', locality: 'Los Altos'),
            WhereDisplay.plain('Los Altos parking lot'),
          ]))
            e.label,
        ],
        ['Los Altos', 'parking lot'],
      );
    });

    test('keeps GPS city/state and strips locality from the scene', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            const WhereDisplay(
              label: 'Los Altos, CA',
              locality: 'Los Altos',
              region: 'CA',
              regionName: 'CA',
            ),
            WhereDisplay.plain('Los Altos parking lot'),
          ]))
            e.label,
        ],
        ['Los Altos, CA', 'parking lot'],
      );
    });

    test('keeps city plus an unrelated scene', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            const WhereDisplay(
              label: 'San Francisco, CA',
              locality: 'San Francisco',
              region: 'CA',
              regionName: 'CA',
            ),
            WhereDisplay.plain('restaurant'),
          ]))
            e.label,
        ],
        ['San Francisco, CA', 'restaurant'],
      );
    });

    test('park does not subsume parking lot', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            WhereDisplay.plain('park'),
            WhereDisplay.plain('parking lot'),
          ]))
            e.label,
        ],
        ['park', 'parking lot'],
      );
    });

    test('non-city prefix is still omitted', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            WhereDisplay.plain('beach'),
            WhereDisplay.plain('beach house'),
          ]))
            e.label,
        ],
        ['beach house'],
      );
    });

    test('exact case-insensitive dedupe keeps first spelling', () {
      expect(
        [
          for (final e in collapseWhereDisplays([
            WhereDisplay.plain('Los Altos'),
            WhereDisplay.plain('los altos'),
          ]))
            e.label,
        ],
        ['Los Altos'],
      );
    });
  });
}
