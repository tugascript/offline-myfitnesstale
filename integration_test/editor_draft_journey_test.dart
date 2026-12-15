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

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Drafts survive reopening, isolate plans and clear after discard',
    (tester) async {
      final harness = DeviceTestHarness();
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      final first = EditorDraftCubit('basic:1');
      expect(await first.flush('draft'), isTrue);
      await first.close();
      final second = EditorDraftCubit('basic:1');
      final plan = EditorDraftCubit('plan:1');
      expect(await second.read(), 'draft');
      expect(await plan.read(), isNull);
      expect(await second.flush(null), isTrue);
      expect(await second.read(), isNull);
      await second.close();
      await plan.close();
    },
  );
}
