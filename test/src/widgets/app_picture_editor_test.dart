// Copyright (C) 2026 Afonso Barracha
//
// This file is part of My Fitness Tale.
//
// My Fitness Tale is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// My Fitness Tale is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with My Fitness Tale.  If not, see <https://www.gnu.org/licenses/>.

import 'dart:async';
import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/utils/picture_utils.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';

Uint8List _sampleJpgBytes(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(240, 120, 40));
  return Uint8List.fromList(img.encodeJpg(image));
}

void main() {
  testWidgets('AppPictureEditor configures 4:3 Crop and cancels cleanly', (
    tester,
  ) async {
    final theme = ThemeData();
    var cancelled = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 500,
            child: AppPictureEditor(
              imageBytes: _sampleJpgBytes(800, 600),
              preparePicture: (bytes) async => bytes,
              onSaved: (_) {},
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final crop = tester.widget<Crop>(find.byType(Crop));
    expect(
      crop.aspectRatio,
      closeTo(PictureUtils.horizontalAspectRatio, 0.001),
    );

    await tester.tap(find.text('CANCEL'));
    await tester.pump();
    expect(cancelled, isTrue);
  });

  testWidgets('AppPictureEditor crops and compresses to 4:3 JPEG on SAVE', (
    tester,
  ) async {
    final theme = ThemeData();
    Uint8List? savedBytes;
    final sample = _sampleJpgBytes(800, 600);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 500,
            child: AppPictureEditor(
              imageBytes: sample,
              preparePicture: (bytes) async => bytes,
              compressPicture: PictureUtils.compressHorizontalPicture,
              onSaved: (bytes) => savedBytes = bytes,
              onCancel: () {},
            ),
          ),
        ),
      ),
    );

    // Let Crop's internal compute() image parser complete and mark ready.
    for (var i = 0; i < 30; i++) {
      await tester.pump();
      final saveBtn = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('SAVE'),
          matching: find.byType(ElevatedButton),
        ),
      );
      if (saveBtn.onPressed != null) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }

    await tester.tap(find.text('SAVE'));
    for (var i = 0; i < 40 && savedBytes == null; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }

    expect(savedBytes, isNotNull);
    final decoded = img.decodeJpg(savedBytes!);
    expect(decoded, isNotNull);
    expect(decoded!.width / decoded.height, closeTo(4 / 3, 0.03));
  });

  testWidgets(
    'showPictureEditorDialog disables close while saving and keeps underlying modal open',
    (tester) async {
      final sample = _sampleJpgBytes(800, 600);
      final compressCompleter = Completer<Uint8List>();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: Builder(
              builder: (rootContext) => AppElevatedButton(
                label: 'Open Form',
                onPressed: () {
                  showAppModal<void>(
                    context: rootContext,
                    builder: (formContext) => AppModal(
                      title: 'Equipment Form',
                      child: AppElevatedButton(
                        label: 'Edit Photo',
                        onPressed: () {
                          showPictureEditorDialog(
                            context: formContext,
                            imageBytes: sample,
                            preparePicture: (bytes) async => bytes,
                            compressPicture: (_) => compressCompleter.future,
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN FORM'));
      await tester.pumpAndSettle();
      expect(find.text('Equipment Form'), findsOneWidget);

      await tester.tap(find.text('EDIT PHOTO'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      for (var i = 0; i < 30; i++) {
        await tester.pump();
        final saveBtn = tester.widget<ElevatedButton>(
          find.ancestor(
            of: find.text('SAVE'),
            matching: find.byType(ElevatedButton),
          ),
        );
        if (saveBtn.onPressed != null) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }

      // Close button is enabled before saving.
      final closeFinder = find.byKey(const ValueKey('picture-editor-close'));
      expect(tester.widget<InkWell>(closeFinder).onTap, isNotNull);

      // Start saving: close button must immediately disable.
      await tester.tap(find.text('SAVE'));
      await tester.pump();
      expect(tester.widget<InkWell>(closeFinder).onTap, isNull);

      // Wait until compression callback is in flight.
      for (var i = 0; i < 30 && !compressCompleter.isCompleted; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
      }

      // Even if the crop route is popped externally while compression finishes,
      // the underlying equipment form modal must remain open.
      final cropElement = tester.element(find.byType(AppPictureEditor));
      Navigator.of(cropElement).pop();
      await tester.pump(); // mid-dismissal animation; editor still mounted
      compressCompleter.complete(sample);
      await tester.pumpAndSettle();

      expect(find.text('Equipment Form'), findsOneWidget);
    },
  );

  testWidgets(
    'showPictureEditorDialog keeps close disabled across MediaQuery resize while saving',
    (tester) async {
      final sample = _sampleJpgBytes(400, 300);
      final compressCompleter = Completer<Uint8List>();
      final widthNotifier = ValueNotifier<double>(390);
      addTearDown(widthNotifier.dispose);

      await tester.pumpWidget(
        ValueListenableBuilder<double>(
          valueListenable: widthNotifier,
          builder: (_, width, child) => MediaQuery(
            data: MediaQueryData(size: Size(width, 844)),
            child: child!,
          ),
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showPictureEditorDialog(
                      context: context,
                      imageBytes: sample,
                      preparePicture: (bytes) async => bytes,
                      compressPicture: (_) => compressCompleter.future,
                    );
                  },
                  child: const Text('OPEN CROP'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN CROP'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      for (var i = 0; i < 30; i++) {
        await tester.pump();
        final saveBtn = tester.widget<ElevatedButton>(
          find.ancestor(
            of: find.text('SAVE'),
            matching: find.byType(ElevatedButton),
          ),
        );
        if (saveBtn.onPressed != null) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      }

      await tester.tap(find.text('SAVE'));
      await tester.pump();

      final closeFinder = find.byKey(const ValueKey('picture-editor-close'));
      expect(tester.widget<InkWell>(closeFinder).onTap, isNull);

      // Resize viewport while compression is in flight.
      widthNotifier.value = 412;
      await tester.pump();
      expect(tester.widget<InkWell>(closeFinder).onTap, isNull);

      // Let Crop's async crop() isolate/microtask reach compressPicture.
      for (var i = 0; i < 30; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
      }

      compressCompleter.complete(sample);
      await tester.pumpAndSettle();
    },
  );
}
