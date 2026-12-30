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

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';

Widget _wrap(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? ThemeGenerator.lightTheme,
  home: MediaQuery(
    data: const MediaQueryData(size: Size(320, 640), disableAnimations: true),
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppPicture thumbnail & offline modes', () {
    testWidgets(
      'handles blank URI, corrupt bytes, and network disabled in 48dp frame',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            const AppThumbnailFrame(
              size: 48,
              child: AppPicture(
                picture: PictureDto(storage: PictureStorage.files, uri: '   '),
                aspectRatio: 1.0,
                showBorder: false,
                compactFallback: true,
                cacheHeight: 160,
              ),
            ),
          ),
        );
        expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
        expect(find.text('No photo available'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap(
            const AppThumbnailFrame(
              size: 48,
              child: AppPicture(
                picture: PictureDto(
                  storage: PictureStorage.network,
                  uri: 'https://example.invalid/photo.jpg',
                ),
                aspectRatio: 1.0,
                showBorder: false,
                compactFallback: true,
                allowNetwork: false,
                cacheHeight: 160,
              ),
            ),
          ),
        );
        expect(find.byIcon(Icons.link_off_outlined), findsOneWidget);
        expect(find.text('Network preview disabled'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          _wrap(
            AppThumbnailFrame(
              size: 48,
              child: AppPicture.memory(
                memoryBytes: Uint8List.fromList([0, 1, 2, 3]),
                aspectRatio: 1.0,
                showBorder: false,
                compactFallback: true,
                cacheHeight: 160,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() => GoogleFonts.pendingFonts());
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('shows compact fallback when local file is missing', (
      tester,
    ) async {
      final tempDir = Directory.systemTemp.createTempSync('app_pic_thumb_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final storage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
      );

      await tester.pumpWidget(
        _wrap(
          AppThumbnailFrame(
            size: 48,
            child: AppPicture(
              picture: const PictureDto(
                storage: PictureStorage.files,
                uri: 'missing_photo.jpg',
              ),
              storageService: storage,
              aspectRatio: 1.0,
              showBorder: false,
              compactFallback: true,
              cacheHeight: 160,
              allowNetwork: false,
            ),
          ),
        ),
      );
      for (
        var i = 0;
        i < 10 &&
            find.byIcon(Icons.image_not_supported_outlined).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
      expect(find.text('Local photo unavailable'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    test('hasValidPicture rejects null and whitespace URIs', () {
      expect(AppPicture.hasValidPicture(null), isFalse);
      expect(
        AppPicture.hasValidPicture(
          const PictureDto(storage: PictureStorage.files, uri: ''),
        ),
        isFalse,
      );
      expect(
        AppPicture.hasValidPicture(
          const PictureDto(storage: PictureStorage.files, uri: '  \n '),
        ),
        isFalse,
      );
      expect(
        AppPicture.hasValidPicture(
          const PictureDto(storage: PictureStorage.files, uri: 'photo.jpg'),
        ),
        isTrue,
      );
    });

    testWidgets(
      'AppThumbnailFrame reserves 1px border inset on normal and compact frames',
      (tester) async {
        const childKey = ValueKey('opaque-frame-child');
        await tester.pumpWidget(
          _wrap(
            const AppThumbnailFrame(
              size: 48,
              borderColor: Color(0xFFFF0000),
              child: ColoredBox(key: childKey, color: Color(0xFF0000FF)),
            ),
          ),
        );
        expect(
          tester.getSize(find.byType(AppThumbnailFrame)),
          const Size(48, 48),
        );
        expect(tester.getSize(find.byKey(childKey)), const Size(46, 46));

        const compactKey = ValueKey('opaque-compact-child');
        await tester.pumpWidget(
          _wrap(
            const AppThumbnailFrame(
              compact: true,
              borderColor: Color(0xFFFF0000),
              child: ColoredBox(key: compactKey, color: Color(0xFF0000FF)),
            ),
          ),
        );
        final outer = tester.getSize(find.byType(AppThumbnailFrame));
        final inner = tester.getSize(find.byKey(compactKey));
        expect(inner, Size(outer.width - 2, outer.height - 2));
      },
    );

    testWidgets(
      'AppPicture reserves border inset only when showBorder is true',
      (tester) async {
        const borderedKey = ValueKey('bordered-fallback');
        const borderlessKey = ValueKey('borderless-fallback');
        await tester.pumpWidget(
          _wrap(
            SizedBox.square(
              dimension: 60,
              child: AppPicture(
                picture: const PictureDto(
                  storage: PictureStorage.files,
                  uri: '',
                ),
                aspectRatio: 1.0,
                showBorder: true,
                errorFallbackBuilder: (_) => const ColoredBox(
                  key: borderedKey,
                  color: Color(0xFF00FF00),
                ),
              ),
            ),
          ),
        );
        expect(tester.getSize(find.byKey(borderedKey)), const Size(58.5, 58.5));

        await tester.pumpWidget(
          _wrap(
            SizedBox.square(
              dimension: 60,
              child: AppPicture(
                picture: const PictureDto(
                  storage: PictureStorage.files,
                  uri: '',
                ),
                aspectRatio: 1.0,
                showBorder: false,
                errorFallbackBuilder: (_) => const ColoredBox(
                  key: borderlessKey,
                  color: Color(0xFF00FF00),
                ),
              ),
            ),
          ),
        );
        expect(tester.getSize(find.byKey(borderlessKey)), const Size(60, 60));
      },
    );
  });
}
