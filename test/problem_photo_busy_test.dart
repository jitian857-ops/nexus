import 'dart:async';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:nexus/app/app.dart';
import 'package:nexus/cloud/nexus_cloud.dart';
import 'package:nexus/data/app_store.dart';
import 'package:nexus/widgets/nexus_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PendingPicker extends ImagePickerPlatform {
  int calls = 0;
  final pending = Completer<XFile?>();
  bool fail = false;
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    calls++;
    if (fail) throw StateError('synthetic picker failure');
    if (calls == 1) return pending.future;
    return null;
  }
}

void main() {
  for (final action in ['cancel', 'error', 'leave', 'photo']) {
    testWidgets(
      'photo action prevents duplicate picker and resets after $action',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final old = ImagePickerPlatform.instance;
        final picker = PendingPicker();
        ImagePickerPlatform.instance = picker;
        addTearDown(() => ImagePickerPlatform.instance = old);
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
        store.addSubject(name: '合成');
        await tester.tap(
          find.descendant(of: nav, matching: find.text('Study')),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('問題を記録'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        final position = tester.getCenter(find.text('問題を記録'));
        await tester.tapAt(position);
        await tester.tapAt(position);
        expect(picker.calls, 1);
        await tester.pump();
        expect(find.text('写真を準備しています'), findsOneWidget);
        if (action == 'leave') {
          await tester.pumpWidget(const SizedBox());
          picker.pending.complete(null);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(picker.calls, 1);
          return;
        }
        if (action == 'photo') {
          picker.pending.complete(
            XFile.fromData(
              Uint8List.fromList(img.encodePng(img.Image(width: 1, height: 1))),
              mimeType: 'image/png',
            ),
          );
          var paintedPreparation = false;
          tester.binding.addPostFrameCallback((_) {
            paintedPreparation = find.text('写真を準備しています').evaluate().isNotEmpty;
          });
          await tester.pump();
          expect(paintedPreparation, isTrue);
          await tester.pumpAndSettle();
          expect(find.byType(TextField), findsNWidgets(2));
          expect(find.text('問題を入力しています'), findsOneWidget);
          expect(picker.calls, 1);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.text('問題を記録'), findsOneWidget);
          expect(store.problems, isEmpty);
          return;
        }
        if (action == 'error') {
          picker.fail = true;
          picker.pending.completeError(StateError('synthetic'));
        } else {
          picker.pending.complete(null);
        }
        await tester.pumpAndSettle();
        expect(find.text('問題を記録'), findsOneWidget);
        expect(store.problems, isEmpty);
        await tester.tap(find.text('問題を記録'));
        await tester.pumpAndSettle();
        expect(picker.calls, 4);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

