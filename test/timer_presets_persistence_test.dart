import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/app/app.dart';
import 'package:nexus/cloud/nexus_cloud.dart';
import 'package:nexus/core/format.dart';
import 'package:nexus/data/app_store.dart';
import 'package:nexus/data/models.dart';
import 'package:nexus/widgets/nexus_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  test(
    'legacy missing presets retain defaults; custom presets retain order',
    () {
      expect(UserSettings.fromJson(null).timerPresets, [25, 50, 90]);
      expect(UserSettings.fromJson({'reduceMotion': true}).timerPresets, [
        25,
        50,
        90,
      ]);
      expect(
        UserSettings.fromJson({
          'timerPresets': [40, 10],
        }).timerPresets,
        [40, 10],
      );
    },
  );
  testWidgets(
    'timer long-press deletion persists empty presets and allows adding again',
    (tester) async {
      final previous = SharedPreferencesStorePlatform.instance;
      final disk = InMemorySharedPreferencesStore.empty();
      SharedPreferencesStorePlatform.instance = disk;
      SharedPreferences.resetStatic();
      addTearDown(() {
        SharedPreferencesStorePlatform.instance = previous;
        SharedPreferences.resetStatic();
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const NexusApp());
      final nav = find.byType(NexusNavBar);
      for (var i = 0; i < 40 && nav.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await CloudScope.read(tester.element(nav)).enterGuestSession();
      await tester.pumpAndSettle();
      final store = AppScope.read(tester.element(nav));
      final subject = store.addSubject(name: '合成');
      store.updateSettings(store.settings.copyWith(reduceMotion: true));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();

      Future<void> checkSaved(List<int> expected) async {
        void check(Map<String, dynamic> bundle) {
          expect(bundle['settings']['timerPresets'], expected);
          expect(bundle['settings']['reduceMotion'], true);
          expect(bundle['subjects'][0]['id'], subject.id);
        }

        final data = await disk.getAll();
        check(
          Map<String, dynamic>.from(
            jsonDecode(data['flutter.nexus_user_data_v2_guest'] as String),
          ),
        );
        check(
          Map<String, dynamic>.from(
            jsonDecode(
              data['flutter.nexus_cloud_v1'] as String,
            )['live']['guest'],
          ),
        );
        // Keep the original store alive so dispose cannot rescue a missing write.
        SharedPreferences.resetStatic();
        final cloud = NexusCloud();
        await cloud.enterGuestSession();
        final restored = AppStore.seed();
        await restored.attachCloud(cloud);
        try {
          check(restored.toCloudMap());
        } finally {
          restored.dispose();
          cloud.dispose();
        }
      }

      await checkSaved([25, 50, 90]);
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('集中タイマー'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('集中タイマー').hitTestable(), findsOneWidget);
      await tester.tap(find.text('集中タイマー'));
      await tester.pumpAndSettle();
      for (final minutes in [25, 50, 90]) {
        final chip = find.widgetWithText(ActionChip, studyGoalLabel(minutes));
        expect(chip.hitTestable(), findsOneWidget);
        await tester.longPress(chip);
        await tester.pumpAndSettle();
        expect(store.settings.timerPresets, isNot(contains(minutes)));
      }
      expect(store.settings.timerPresets, isEmpty);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      await checkSaved([]);

      final add = find.widgetWithText(ActionChip, '追加');
      expect(add.hitTestable(), findsOneWidget);
      final currentMinutes = store.timerTotalSeconds ~/ 60;
      expect(currentMinutes, greaterThan(0));
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(store.settings.timerPresets, [currentMinutes]);
      final added = find.widgetWithText(
        ActionChip,
        studyGoalLabel(currentMinutes),
      );
      expect(added.hitTestable(), findsOneWidget);
      await tester.tap(added);
      await tester.pumpAndSettle();
      expect(store.timerTotalSeconds, currentMinutes * 60);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      await checkSaved([currentMinutes]);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
}
