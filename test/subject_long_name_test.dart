import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/app/theme.dart';
import 'package:nexus/data/app_store.dart';
import 'package:nexus/screens/study/study_screen.dart';

void main() {
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets(
      'long subject name fits card and opens week editor scale=$scale',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();

        try {
          const name = '合成タイマー教科';
          final store = AppStore.seed();
          addTearDown(store.dispose);
          store.addSubject(name: name);
          await tester.pumpWidget(
            AppScope(
              store: store,
              child: MaterialApp(
                theme: NexusTheme.dark,
                home: const Scaffold(body: StudyScreen()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final title = find.text(name).first;
          await tester.ensureVisible(title);
          await tester.pumpAndSettle();
          expect(title.hitTestable(), findsOneWidget);
          expect(tester.getSemantics(title).label, contains(name));
          await tester.tap(title);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('数字を押すとその日の勉強時間を編集できます'), findsOneWidget);
          expect(find.text('教科を削除'), findsNothing);
          expect(store.visibleSubjects.single.name, name);
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}
