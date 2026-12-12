import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/app/app.dart';
import 'package:nexus/cloud/nexus_cloud.dart';
import 'package:nexus/data/app_store.dart';
import 'package:nexus/data/models.dart';
import 'package:nexus/widgets/nexus_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  for (final daysAgo in [0, 1]) {
    test(
      'daily study counter restores before existing rollover daysAgo=$daysAgo',
      () {
        final now = DateTime.now();
        final savedDay = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: daysAgo));
        final store = AppStore.seed();
        final bundle = store.toCloudMap()
          ..['todayStudyDate'] = savedDay.toIso8601String()
          ..['todayStudyLoggedSeconds'] = 1200;
        store.applyCloudMap(bundle);
        expect(store.todayStudyDate, savedDay);
        expect(store.todayStudyLoggedSeconds, 1200);
        expect(store.todayStudySeconds(), daysAgo == 0 ? 1200 : 0);
        expect(store.dailyStudyGoalMinutes, 120);
        store.dispose();
      },
    );
  }
  test('legacy bundle without daily counter keys preserves existing state', () {
    final store = AppStore.seed();
    store.todayStudyLoggedSeconds = 600;
    final savedDay = store.todayStudyDate;
    final bundle = store.toCloudMap()
      ..remove('todayStudyDate')
      ..remove('todayStudyLoggedSeconds');
    store.applyCloudMap(bundle);
    expect(store.todayStudyDate, savedDay);
    expect(store.todayStudyLoggedSeconds, 600);
    store.dispose();
  });
  for (final mode in ['preset', 'slider']) {
    testWidgets('Home study goal $mode survives cold guest restore', (
      tester,
    ) async {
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
      final subject = store.addSubject(name: '合成教科');
      store.addStudySession(
        subjectId: subject.id,
        minutes: 20,
        focus: StudyFocus.three,
        loggedSeconds: 1200,
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      final initial = store.dailyStudyGoalMinutes;
      final before = await disk.getAll();
      expect(
        jsonDecode(
          before['flutter.nexus_user_data_v2_guest'] as String,
        )['dailyStudyGoalMinutes'],
        initial,
      );
      expect(
        jsonDecode(
          before['flutter.nexus_cloud_v1'] as String,
        )['live']['guest']['dailyStudyGoalMinutes'],
        initial,
      );
      await tester.ensureVisible(find.text('今日の目標'));
      await tester.pumpAndSettle();
      expect(find.text('今日の目標').hitTestable(), findsOneWidget);
      await tester.tap(find.text('今日の目標'));
      await tester.pumpAndSettle();
      if (mode == 'preset') {
        final chip = find.widgetWithText(ChoiceChip, '1時間');
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        expect(chip.hitTestable(), findsOneWidget);
        await tester.tap(chip);
      } else {
        final slider = find.byType(Slider);
        await tester.ensureVisible(slider);
        await tester.pumpAndSettle();
        expect(slider.hitTestable(), findsOneWidget);
        final bounds = tester.getRect(slider);
        await tester.tapAt(Offset(bounds.right - 24, bounds.center.dy));
      }
      await tester.pumpAndSettle();
      final chosen = store.dailyStudyGoalMinutes;
      expect(chosen, isNot(initial));
      if (mode == 'preset') {
        expect(chosen, 60);
      } else {
        expect(chosen, greaterThan(300));
      }
      await tester.tap(find.widgetWithText(FilledButton, '閉じる'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      void check(Map<String, dynamic> bundle) {
        expect(bundle['dailyStudyGoalMinutes'], chosen);
        expect(bundle['todayStudyLoggedSeconds'], 1200);
        expect(bundle['sessions'], hasLength(1));
        expect(bundle['sessions'][0]['subjectId'], subject.id);
        expect(bundle['sessions'][0]['minutes'], 20);
      }

      final after = await disk.getAll();
      check(
        Map<String, dynamic>.from(
          jsonDecode(after['flutter.nexus_user_data_v2_guest'] as String),
        ),
      );
      check(
        Map<String, dynamic>.from(
          jsonDecode(
            after['flutter.nexus_cloud_v1'] as String,
          )['live']['guest'],
        ),
      );
      // Original Store remains alive: do not let dispose's flush hide missing writes.
      SharedPreferences.resetStatic();
      final cloud = NexusCloud();
      await cloud.enterGuestSession();
      final restored = AppStore.seed();
      await restored.attachCloud(cloud);
      check(restored.toCloudMap());
      expect(restored.remainingStudyMinutes(), chosen - 20);
      restored.dispose();
      cloud.dispose();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  }
}
