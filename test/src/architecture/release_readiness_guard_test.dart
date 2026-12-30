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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/services/diagnostics/local_crash_log_service.dart';

void main() {
  test('LocalCrashLogService.appVersion matches pubspec.yaml version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\S+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(match!.group(1), LocalCrashLogService.appVersion);
  });

  test('iOS PrivacyInfo.xcprivacy declares Required Reason APIs and is wired in Xcode', () {
    final manifestFile = File('ios/Runner/PrivacyInfo.xcprivacy');
    expect(manifestFile.existsSync(), isTrue);
    final manifest = manifestFile.readAsStringSync();
    expect(
      RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>').hasMatch(manifest),
      isTrue,
    );
    expect(manifest, contains('NSPrivacyAccessedAPICategoryUserDefaults'));
    expect(manifest, contains('<string>CA92.1</string>'));
    expect(manifest, contains('NSPrivacyAccessedAPICategoryFileTimestamp'));
    expect(manifest, contains('<string>C617.1</string>'));
    expect(manifest, contains('<string>DDA9.1</string>'));
    expect(manifest, contains('<string>3B52.1</string>'));

    final pbxproj = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(
      pbxproj,
      contains('/* PrivacyInfo.xcprivacy */ = {isa = PBXFileReference;'),
    );
    expect(
      pbxproj,
      contains(
        '/* PrivacyInfo.xcprivacy in Resources */ = {isa = PBXBuildFile;',
      ),
    );
    expect(pbxproj, contains('/* PrivacyInfo.xcprivacy in Resources */,'));
  });

  test('Android R8/ProGuard config enables minification, shrinking, rules, and fail-closed signing', () {
    final rulesFile = File('android/app/proguard-rules.pro');
    expect(rulesFile.existsSync(), isTrue);
    final rules = rulesFile.readAsStringSync();
    expect(
      rules,
      contains('com.kiwiscript.myfitnesstale.ScheduledBackupWorker'),
    );
    expect(
      rules,
      contains('np.com.sarbagyastha.youtube_player_android.pigeon.**'),
    );
    expect(rules, isNot(contains('com.sun.jna')));

    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('isMinifyEnabled = true'));
    expect(gradle, contains('isShrinkResources = true'));
    expect(gradle, contains('"proguard-rules.pro"'));
    expect(gradle, contains('hasReleaseSigning'));
    expect(gradle, contains('allowDebugReleaseSigning'));
    expect(gradle, contains('GradleException'));
  });

  test('GPLv3, App Store exception, third-party, and font OFL licenses are bundled lazily', () {
    expect(File('LICENSE').existsSync(), isTrue);
    expect(File('APPLE_APP_STORE_EXCEPTION.md').existsSync(), isTrue);
    expect(File('assets/fonts/OFL-MajorMonoDisplay.txt').existsSync(), isTrue);
    expect(File('assets/fonts/OFL-RobotoMono.txt').existsSync(), isTrue);

    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- LICENSE'));
    expect(pubspec, contains('- APPLE_APP_STORE_EXCEPTION.md'));
    expect(pubspec, contains('- THIRD_PARTY_LICENSES.md'));
    expect(pubspec, contains('- assets/fonts/'));

    final mainSource = File('lib/main.dart').readAsStringSync();
    expect(mainSource, contains('Future.wait'));
    expect(mainSource, contains("loadString('LICENSE', cache: false)"));
    expect(mainSource, contains("'APPLE_APP_STORE_EXCEPTION.md'"));
    expect(mainSource, contains("'THIRD_PARTY_LICENSES.md'"));
    expect(mainSource, contains("'assets/fonts/OFL-MajorMonoDisplay.txt'"));
    expect(mainSource, contains("'assets/fonts/OFL-RobotoMono.txt'"));
  });
}
