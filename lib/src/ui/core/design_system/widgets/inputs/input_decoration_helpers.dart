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

import 'package:material_ui/material_ui.dart';

import '../../tokens/app_sizes.dart';

/// Internal sharp-cornered [OutlineInputBorder] builder shared across input
/// primitives and theme defaults.
OutlineInputBorder appSharpInputBorder(Color color, {double width = 1.0}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.zero,
    borderSide: BorderSide(color: color, width: width),
  );
}

/// Internal default icon constraints for form input prefix/suffix icons.
BoxConstraints appInputIconConstraints(AppSizes sizes) {
  return BoxConstraints.tightFor(
    width: sizes.fontSize * 2,
    height: sizes.fontSize * 1.5,
  );
}
