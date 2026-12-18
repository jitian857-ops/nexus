import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/app/app.dart';
import 'package:nexus/cloud/nexus_cloud.dart';
import 'package:nexus/data/app_store.dart';
import 'package:nexus/widgets/nexus_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  testWidgets('goal step completion and undo survive cold guest restore', (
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
    final due = DateTime(2027, 1, 10);
    store.addGoal(
      title: '合成目標',
      current: 2,
      target: 10,
      dueAt: due,
      subGoalTitles: ['合成手順A', '合成手順B'],
    );
    store.addGoal(
      title: '別の目標',
      current: 0,
      target: 4,
      dueAt: due,
      subGoalTitles: ['別の手順'],
    );
    final goalId = store.goals.first.id;
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    await tester.tap(find.descendant(of: nav, matching: find.text('Study')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('合成手順A'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    for (final done in [true, false]) {
      await tester.ensureVisible(find.text('合成手順A'));
      await tester.pumpAndSettle();
      expect(find.text('合成手順A').hitTestable(), findsOneWidget);
      await tester.tap(find.text('合成手順A'));
      await tester.pumpAndSettle();
      expect(store.goals.first.subGoals.first.done, done);
      expect(store.goals.first.progress, done ? 0.5 : 0);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      void check(Map<String, dynamic> bundle) {
        final goals = bundle['goals'] as List;
        expect(goals, hasLength(2));
        final goal = goals.singleWhere((g) => g['id'] == goalId);
        expect(goal['title'], '合成目標');
        expect(goal['current'], 2);
        expect(goal['target'], 10);
        expect(goal['dueAt'], due.toIso8601String());
        expect(goal['subGoals'][0]['done'], done);
        expect(goal['subGoals'][1]['done'], false);
        expect(goal['subGoals'][0]['title'], '合成手順A');
        expect(goal['subGoals'][1]['title'], '合成手順B');
        expect(
          goals.singleWhere((g) => g['id'] != goalId)['subGoals'][0]['done'],
          false,
        );
      }

      final data = await disk.getAll();
      check(
        Map<String, dynamic>.from(
          jsonDecode(data['flutter.nexus_user_data_v2_guest'] as String),
        ),
      );
      check(
        Map<String, dynamic>.from(
          jsonDecode(data['flutter.nexus_cloud_v1'] as String)['live']['guest'],
        ),
      );
      // Check stored data before original Store disposal can flush it.
      SharedPreferences.resetStatic();
      final cloud = NexusCloud();
      await cloud.enterGuestSession();
      final restored = AppStore.seed();
      await restored.attachCloud(cloud);
      check(restored.toCloudMap());
      expect(restored.goals.first.progress, done ? 0.5 : 0);
      restored.dispose();
      cloud.dispose();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}


