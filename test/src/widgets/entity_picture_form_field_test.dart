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

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';

Uint8List _tinyValidJpg() {
  final image = img.Image(width: 80, height: 60);
  img.fill(image, color: img.ColorRgb8(255, 128, 0));
  return Uint8List.fromList(img.encodeJpg(image));
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'EntityPictureFormField handles None/Upload/Recrop/Remove with keyPrefix',
    (tester) async {
      EntityPictureSelection? latest;
      final sampleBytes = _tinyValidJpg();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: EntityPictureFormField(
                keyPrefix: 'custom-photo',
                pickImageBytes: (ImageSource source) async => sampleBytes,
                editPictureBytes: (bytes) async => bytes,
                onChanged: (selection) => latest = selection,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('custom-photo-camera')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('custom-photo-gallery')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('custom-photo-camera')));
      await tester.pumpAndSettle();
      expect(latest?.hasUpload, isTrue);
      expect(find.byKey(const ValueKey('custom-photo-recrop')), findsOneWidget);
      expect(find.byKey(const ValueKey('custom-photo-remove')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('custom-photo-remove')));
      await tester.pumpAndSettle();
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();
      expect(latest?.mode, EntityPictureSourceMode.none);
      expect(latest?.hasUpload, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'validateSelection blocks empty Upload mode and surfaces inline error',
    (tester) async {
      final key = GlobalKey<EntityPictureFormFieldState>();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: EntityPictureFormField(key: key, onChanged: (_) {}),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();

      expect(key.currentState!.validateSelection(), isFalse);
      await tester.pump();
      expect(
        find.text('Please upload a 4:3 photo or select None'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'clears cached local upload after committing None or valid URL, keeps it across invalid URL',
    (tester) async {
      EntityPictureSelection? latest;
      const staged = PictureDto(
        storage: PictureStorage.files,
        uri: 'staged.jpg',
      );

      Widget buildField() => MaterialApp(
        theme: ThemeGenerator.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: EntityPictureFormField(
              initialPicture: staged,
              onChanged: (selection) => latest = selection,
            ),
          ),
        ),
      );

      // 1. Invalid URL keeps cached local selection alive.
      await tester.pumpWidget(buildField());
      await tester.tap(find.text('URL'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Photo URL'),
        'https://',
      );
      await tester.pump();
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(latest?.picture?.uri, 'staged.jpg');

      // 2. Valid URL clears cached local selection.
      await tester.tap(find.text('URL'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Photo URL'),
        'https://example.com/a.jpg',
      );
      await tester.pump();
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(latest?.picture, isNull);
      expect(latest?.hasUpload, isFalse);

      // 3. Selecting None clears cached local selection.
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: EntityPictureFormField(
                key: const ValueKey('none-case'),
                initialPicture: staged,
                onChanged: (selection) => latest = selection,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('None'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Upload'));
      await tester.pumpAndSettle();
      expect(latest?.picture, isNull);
      expect(latest?.hasUpload, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
