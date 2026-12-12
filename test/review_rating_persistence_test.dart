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
  for (final entry in {
    'もう一度': 'again',
    '難しい': 'hard',
    '普通': 'normal',
    '簡単': 'easy',
  }.entries) {
    testWidgets('review ${entry.value} survives cold guest restore', (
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
      final today = DateTime.now();
      store.setFocusedDate(today.subtract(const Duration(days: 1)));
      final subject = store.addSubject(name: '復習保存_合成');
      final problem = store.addProblem(
        subjectId: subject.id,
        title: '合成問題',
        answer: '合成解答',
      );
      store.setFocusedDate(today);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      final rated = store.reviewCards.firstWhere((c) => c.intervalStep == 1);
      final untouched = store.reviewCards.firstWhere(
        (c) => c.intervalStep == 5,
      );
      await tester.tap(find.descendant(of: nav, matching: find.text('Study')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('復習する'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('復習する'));
      await tester.pumpAndSettle();
      expect(find.text('合成解答'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, entry.key));
      await tester.pumpAndSettle();
      expect(
        store.reviewCards.firstWhere((c) => c.id == rated.id).status,
        'done',
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      void check(Map<String, dynamic> bundle) {
        final cards = bundle['reviewCards'] as List;
        expect(cards, hasLength(2));
        final card = cards.singleWhere((c) => c['id'] == rated.id);
        expect(card['status'], 'done');
        expect(card['lastRating'], entry.value);
        expect(card['problemId'], problem.id);
        expect(card['dueAt'], rated.dueAt.toIso8601String());
        expect(card['intervalStep'], 1);
        final other = cards.singleWhere((c) => c['id'] == untouched.id);
        expect(other['status'], 'pending');
        expect(other['lastRating'], isNull);
        expect(other['intervalStep'], 5);
        expect(bundle['problems'], hasLength(1));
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
      // Read the stored bundle before disposing the original Store: dispose itself flushes.
      SharedPreferences.resetStatic();
      final cloud = NexusCloud();
      await cloud.enterGuestSession();
      final restored = AppStore.seed();
      await restored.attachCloud(cloud);
      check(restored.toCloudMap());
      restored.setFocusedDate(today);
      expect(restored.reviewDueCount(), 0);
      restored.dispose();
      cloud.dispose();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  }
}
