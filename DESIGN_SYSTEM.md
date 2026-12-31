# My Fitness Tale — Design System

This document is the single source of truth for **both humans and AI agents** building or modifying UI in My Fitness Tale.

> **TL;DR for AI Agents & Contributors**
>
> 1. Import primitives from `lib/src/ui/core/design_system/design_system.dart` and shared fitness-domain widgets from `lib/src/ui/common/common.dart`.
> 2. **Never** use raw banned Material widgets (`Card`, `ElevatedButton`, `OutlinedButton`, `TextButton`, `IconButton`, `FloatingActionButton`, `TextFormField`, `DropdownButton*`, `SwitchListTile`, `CheckboxListTile`, `Dialog`, `AlertDialog`, `showDialog`, `showModalBottomSheet`, `SnackBar`, `SegmentedButton`, `LinearProgressIndicator`, `Chip`, `FilterChip`, `showDatePicker`, `showTimePicker`, `showDateRangePicker`, or bare `CircularProgressIndicator`) outside `lib/src/ui/core/design_system/`.
> 3. **Never** prop-drill layout sizes or `ThemeData`. Resolve tokens inside `build()` via `context.appSizes`, `context.appColors`, `context.appBarTokens`, and `context.appTheme`.
> 4. **Keep all surfaces square** (`BeveledRectangleBorder` / `BorderRadius.zero`). Never use `BorderRadius.circular(...)`.
> 5. Enforcement is automated: `test/src/architecture/design_system_guard_test.dart` runs in `flutter test` and fails on layer or primitive violations unless annotated with `// design-system-allow: <reason>`.
> 6. For interaction patterns, live debounced search, latency budgets, and loading/stale/empty/error states, see [UX_GUIDELINES.md](UX_GUIDELINES.md).

---

## 1. Visual Identity & Non-Negotiable Principles

| Principle | Specification |
|---|---|
| **Geometry** | Square / sharp corners everywhere (`BeveledRectangleBorder()`, `BorderRadius.zero`). Never add rounded corners to cards, buttons, badges, chips, inputs, modals, bottom sheets, or snackbars. |
| **Brand Palette** | Brand orange `#DB7B5B` (`kPrimaryOrangeValue` / `kPrimaryOrangeSwatch`), accent `Colors.orangeAccent`, high-contrast monochrome surfaces (Light: `grey.shade100` scaffold / `white` cards; Dark: `grey.shade900` scaffold / `black` cards). |
| **Typography** | `Roboto Mono` across body/labels; `Major Mono Display` for `displayLarge` (36), `titleLarge` (22), and `AppBar` titles. Bundled locally (`GoogleFonts.config.allowRuntimeFetching = false`). |
| **Responsiveness** | Portrait mode enforced at runtime. Every screen, modal, and bottom sheet must render cleanly at **320px width** and **200% OS text scaling** with zero `RenderFlex` overflows. |
| **Accessibility** | Minimum **48×48dp** interactive tap targets (`sizes.minTapTarget`), explicit `tooltip` on every icon button, semantic state on toggles (`AppSwitch` / `AppSwitchTile`), and readable light/dark contrast via `context.appColors`. |
| **Loading States** | Use `AppSkeleton` / `AppSkeleton.sliver` (`Skeletonizer`) wrapping the target layout or `AppSkeleton.listPlaceholder()` / `AppSkeleton.detailPlaceholder()` — never bare centered `CircularProgressIndicator` placeholders or raw `Skeletonizer`/`SliverSkeletonizer`. |

---

## 2. Three-Layer UI Architecture

```mermaid
flowchart TD
    DS["lib/src/ui/core/design_system/\nPure Design System (Zero Domain Imports)\nTokens · App* Primitives · Structural Composites"]
    CORE["lib/src/ui/core/\nThemeGenerator · Formatters · ViewModel State Helpers"]
    COMMON["lib/src/ui/common/\nShared Fitness-Domain Widgets & Feature Shells\nBadges · Muscles · Media · Search · History · Cards"]
    FEAT["lib/src/ui/<feature>/\n8 Feature Modules\nScreens · Cubits · Feature-Specific Widgets"]
    DATA["lib/src/data/\nModels · Repositories · DTOs · Enums"]

    FEAT --> COMMON
    FEAT --> DS
    FEAT --> CORE
    FEAT --> DATA
    COMMON --> DS
    COMMON --> CORE
    COMMON --> DATA
    CORE --> DS
```

### Hard Import Rules (Automated Guard)

- **`lib/src/ui/core/design_system/`**: **100% domain-agnostic.** Must never import `data/models/`, `data/repositories/`, `data/services/`, `ui/common/`, or any `ui/<feature>/`.
- **`lib/src/ui/common/`**: Shared fitness-domain widgets and multi-feature shells built on `core/design_system/`. May import `data/` DTOs/enums and `core/`. Must never import any `ui/<feature>/`.
- **`lib/src/ui/<feature>/`**: Feature screens, Cubits, and genuinely feature-specific widgets built on `core/design_system/` and `common/`.
- **One public widget per file**: Filename matches the class name. Small private (`_`) helpers used only inside that file are allowed.

---

## 3. Design Tokens

Always access tokens via `BuildContext` extensions exported from `package:myfitnesstale/src/ui/core/design_system/design_system.dart`:

```dart
final theme = context.appTheme;
final colors = context.appColors;
final sizes = context.appSizes;
```

> **Test Safety**: `context.appColors` falls back to `AppColorsExtension.fromBrightness(theme.brightness)` and `context.appSizes` falls back to `AppBreakPoint.fromContext(context)` when `ThemeGenerator` isn't attached, so bare `MaterialApp` widget tests work automatically. To force a specific breakpoint in a test, wrap the widget in `AppSizesScope(sizes: AppSizes.xs, child: ...)`.

### 3.1 Semantic Colors (`context.appColors` / `AppColorsExtension`)

Never branch on `theme.brightness == Brightness.dark ? Colors.grey[...] : ...` or hardcode `Colors.red` / `Colors.green` in UI widgets.

| Token | Light | Dark | Intended Use |
|---|---|---|---|
| `primary` | `#DB7B5B` | `#DB7B5B` | Primary actions, active indicators, brand accents |
| `primaryEmphasis` | `#B5431C` | `#DB7B5B` | High-contrast primary text/borders on light cards |
| `secondary` | `Colors.orangeAccent` | `Colors.orangeAccent` | Secondary actions, input borders, highlights |
| `scaffoldBackground` | `grey.shade100` | `grey.shade900` | Page canvas behind cards |
| `surface` | `Colors.white` | `Colors.black` | Cards, dialogs, bottom sheets, app bar |
| `surfaceVariant` | `grey.shade200` | `grey.shade800` | Progress bar tracks, media placeholders, subtle fills |
| `border` / `borderSubtle` | `grey.shade400` / `grey.shade300` | `grey.shade700` / `grey.shade800` | Outlines and hairlines |
| `divider` | `grey.shade300` | `grey.shade800` | Horizontal/vertical dividers (`AppDivider`) |
| `textPrimary` | `Colors.black` | `Colors.white` | Primary copy |
| `textMuted` | `grey.shade800` | `grey.shade400` | Secondary headings, neutral action icons |
| `textSubtle` | `grey.shade600` | `grey.shade400` | Metadata, hints, empty-state descriptions |
| `onPrimary` | `Colors.black` | `Colors.black` | Text/icons rendered on top of `primary` / `secondary` fills |
| `disabled` | `grey.shade600` | `grey.shade400` | Disabled controls, borders, and labels |
| `danger` / `onDanger` | `red.shade700` / `Colors.white` | `red.shade400` / `Colors.black` | Destructive actions, errors, favorites |
| `success` / `onSuccess` | `green.shade800` / `Colors.white` | `green.shade400` / `Colors.black` | Completed states, success snackbars |
| `warning` | `#8A4B00` | `amber.shade400` | Cautions, in-progress/pending warnings |
| `info` | `blue.shade700` | `blue.shade400` | Informational callouts and badges |
| `water` | `cyan.shade900` | `cyan.shade300` | Water intake progress and chips |
| `accentPurple` | `purple.shade700` | `purple.shade300` | Calorie cycling badges and accents |
| `accentTeal` | `teal.shade800` | `teal.shade300` | Cardio/statistics accents |
| `accentOrange` | `#B34700` | `orange.shade300` | Intermediate/maintain accents |
| `musclePrimary` | `#B5431C` | `#FF8A5B` | Primary target muscle highlight on compact anatomy thumbnails |
| `muscleSecondary` | `#E8925E` | `#C8643B` | Secondary target muscle highlight on compact anatomy thumbnails |
| `muscleNeutral` | `#D9D9D9` | `#3A3A3A` | Unhighlighted muscles on compact anatomy thumbnails |
| `muscleOutline` | `#6E6E6E` | `#7A7A7A` | Body silhouette strokes on compact anatomy thumbnails |
| `accentDeepOrange` | `deepOrange.shade900` | `deepOrange.shade300` | Intermediate-advanced accents |
| `accentLightGreen` | `lightGreen.shade900` | `lightGreen.shade300` | Beginner-intermediate accents |
| `accentAmber` | `#8C6200` | `amber.shade300` | Hypertrophy/amber accents |
| `scrim` | `Colors.black` | `Colors.black` | Modal/crop overlay scrims |

### 3.2 Responsive Scale (`context.appSizes` / `AppSizes`)

BreakPoint ratios: `xs` (<600dp: `0.8`), `sm` (≥600dp: `0.9`), `md` (≥900dp: `1.0`), `lg` (≥1200dp: `1.1`), `xl` (≥1536dp: `1.2`).

| Category | Tokens (`md = 1.0` base values) |
|---|---|
| **Padding** | `eighthPadding` (2), `quarterPadding` (4), `thirdPadding` (5.3), `halfPadding` (8), `padding` (16), `doublePadding` (32), `viewPadding` (10), `margins` (10) |
| **Spacing** | `quarterSpacing` (3.5), `halfSpacing` (7), `spacing` (14), `betweenSpacing` (17.5), `doubleSpacing` (28), `inputSpacing` (15) |
| **Typography** | `smallFontSize` (13), `mediumSmallFontSize` (15.6), `fontSize` (16), `subtitleFontSize` (18), `sectionTitleFontSize` (21), `titleFontSize` (26), `mainTitleFontSize` (32.5), `doubleTitleFontSize` (52) |
| **Icons** | `iconXs` (15), `iconSm` (19.2), `iconMd` (25), `iconLg` (30), `iconXl` (62.5), `iconHero` (100); text-paired: `bodyIconSize`, `subtitleIconSize`, `sectionTitleIconSize`, `titleIconSize`, `compactIconSize` |
| **Constraints** | `minTapTarget` (≥48), `formFieldMinWidth` (192), `modalMaxWidth` (520), `mediaMaxHeight` (325), `progressBarHeight`, `switchThumbSize`, `settingsLabelWidth` (171), `chartAxisNameSize` (28), `chartBottomReservedSize` (32), `chartLeftReservedSize` (40), `elevation` (2), `thumbnailSize` (55.25), `illustrationEmblemSize` (50), `illustrationEmptyWidth` (156), `illustrationEmptyHeight` (97.5), `segmentedGaugeHeight` (10.5), `ratioBarHeight` (7), `waterGaugeHeight` (22.4), `accentBarWidth` (3.2), `gaugeGap` (1.96), `gaugeBorderWidth` (1), `legendSwatchSize` (8.45) |

---

## 4. Quick Decision Matrix ("Need X → Use Y")

| What You Need (or Raw Material Widget to Avoid) | Use Instead | Package / Layer |
|---|---|---|
| Page scaffold (fixed or scrolling) | `AppScaffold(title:, body:, scrollable:)` | `design_system.dart` |
| Primary filled CTA (`ElevatedButton`) | `AppElevatedButton(label:, onPressed:, icon?, fullWidth?)` | `design_system.dart` |
| Secondary outlined CTA (`OutlinedButton`) | `AppOutlinedButton(label:, onPressed:, icon?, isDestructive?)` | `design_system.dart` |
| Inline / dialog text action (`TextButton`) | `AppTextButton(label:, onPressed:, icon?, isDense?, isDestructive?)` | `design_system.dart` |
| Icon action (`IconButton`) | `AppIconButton` / `AppEditIconButton` / `AppDeleteIconButton` | `design_system.dart` |
| Floating Action Button (`FloatingActionButton`) | `AppFab(tooltip:, onPressed:, icon?, label?)` | `design_system.dart` |
| Save/Cancel or Edit/Delete or Detail action stack | `AppButtonRow` / `AppSaveButtons` / `AppMutationButtons` / `AppActionButtons` | `design_system.dart` |
| Segmented toggle (`SegmentedButton`) | `AppSegmentedButton<T>` (or `ExerciseTypeToggle` for Strength/Cardio) | `design_system.dart` / `common.dart` |
| Card surface (`Card`) | `AppCard` / `AppCard.listItem` | `design_system.dart` |
| Tinted-bordered notice/error/highlight box | `AppCallout(tone:, message:, icon?, action?)` | `design_system.dart` |
| Titled page section / Form section / Form header / Accordion | `AppSection` / `AppFormSection` / `AppFormSectionHeader` / `AppExpandingSection` / `AppExpandingInputSection` | `design_system.dart` |
| Text input (`TextFormField`) | `AppTextFormField(showClearButton?, showObscureToggle?)` | `design_system.dart` |
| Select dropdown (`DropdownButton*`) | `AppDropdown<T>` | `design_system.dart` |
| Toggle switch (`Switch` / `SwitchListTile`) | `AppSwitch` / `AppSwitchTile` / `AppIconsSwitch` | `design_system.dart` |
| Checkbox row (`CheckboxListTile`) | `AppCheckboxTile` | `design_system.dart` |
| Responsive multi-column form row | `AppResponsiveFields` | `design_system.dart` |
| Reorderable add/remove list input | `AppDynamicListInput<T>` | `design_system.dart` |
| Number wheel / bottom-sheet wheel picker (`showModalBottomSheet`) | `AppWheelPickerField` / `showAppWheelPicker` / `AppNumberWheel` | `design_system.dart` |
| Date / Time / Date-Range picker (`showDatePicker` etc.) | `AppDatePickerField` / `AppTimePickerField` / `AppDateRangeFilterBar` | `design_system.dart` |
| Modal picker trigger button (select exercise/workout) | `AppSelectionButton` | `design_system.dart` |
| Modal dialog (`Dialog` / `showDialog`) | `AppModal` + `showAppModal<T>` | `design_system.dart` |
| Confirmation / destructive dialog (`AlertDialog`) | `AppConfirmationDialog` + `showAppConfirmationDialog` | `design_system.dart` |
| Bottom sheet (`showModalBottomSheet`) | `AppBottomSheet` + `showAppBottomSheet<T>` | `design_system.dart` |
| Toast / snackbar (`ScaffoldMessenger` + `SnackBar`) | `AppSnackBar.showInfo` / `showSuccess` / `showError` | `design_system.dart` |
| Status badge or tag chip (`Chip` / `FilterChip`) | `AppBadge` / `AppChip` | `design_system.dart` |
| Key/value or stacked stat display | `AppMetricTile(layout: inline \| stacked)` / `AppDetailNumber` | `design_system.dart` |
| Linear progress bar (`LinearProgressIndicator`) | `AppLinearProgressBar` (or `AppSegmentedGauge` for hero gauges) | `design_system.dart` |
| Theme-adapted blueprint SVG (`SvgPicture.asset`) | `AppIllustration.emblem` / `AppIllustration.emptyState` / `AppIllustration.compactEmptyState` (backed by `ThemedSvgLoader`) | `design_system.dart` |
| Square thumbnail frame for list-card leading images | `AppThumbnailFrame(size:, backgroundColor:, borderColor:, child:)` (default `sizes.thumbnailSize`, compacting to `sizes.compactThumbnailSize` when `compact: true` or text scale >= 1.5x; `AppThumbnailFrame.resolveInnerSize(...)` computes exact child SVG sizes without `LayoutBuilder`) | `design_system.dart` |
| Read-only 7-day cadence strip | `AppCadenceGrid(cells:)` + `AppCadenceCell` + `AppCadenceCellState` | `design_system.dart` |
| Segmented gauge / stacked ratio bar | `AppSegmentedGauge`, `AppStackedRatioBar` | `design_system.dart` |
| Domain list-card fallback thumbnails | `EntityVisualThumbnail`, `ExerciseVisualThumbnail`, `WorkoutVisualThumbnail`, `EquipmentVisualThumbnail`, `FoodCategoryThumbnail`, `MiniMusclesThumbnail` | `common.dart` |
| Macro nutrient colors & P/C/F calorie-weighted strip | `MacroColors`, `MacroRatioStrip` | `common.dart` |
| Horizontal paged carousel | `AppCarousel` | `design_system.dart` |
| Infinite-scroll list / grid | `AppPaginatedList<T>` / `AppPaginatedGrid<T>` | `design_system.dart` |
| Time-series line chart (`fl_chart`) | `AppLineChart<T>` | `design_system.dart` |
| Loading state (`CircularProgressIndicator` / `Skeletonizer`) | `AppSkeleton` / `AppSkeleton.sliver` / `AppSkeleton.listPlaceholder()` / `detailPlaceholder()` | `design_system.dart` |
| Empty state / error state / detail error screen | `AppEmptyState` / `AppErrorState` / `AppEntityErrorScreen` / `AppNotFoundScreen` | `design_system.dart` |
| Latest record / Active goal / History / Search / Duplicate modal | `LatestRecordCard` / `ActiveGoalCard` / `RecordHistorySection` / `EntitySearchModal` / `ChartPointDetailsModal` / `EntityHeaderEditCard` / `DuplicateEntityModal` | `common.dart` |
| Domain badges, muscles, favorite/created-by, media | `DifficultyBadge`, `SetTypeBadge`, `CardioSetTypeBadge`, `GoalPhaseBadge`, `ProgressStatusBadge`, `OptionalBadge`, `MuscleBadge`, `MuscleGroupBadge`, `MusclesCarousel`, `FavoriteIconButton`, `FavoriteCheckbox`, `CreatedByCheckbox`, `CardioDurationInput`, `AppPicture`, `AppVideoPlayer` | `common.dart` |

---

## 5. Core Design System Catalog (`lib/src/ui/core/design_system/`)

Single import:
```dart
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
```

### Buttons (`widgets/buttons/`)
- `AppElevatedButton` — primary/secondary/destructive filled CTA; `icon` optional, `uppercase: true` default, `fullWidth: false`.
- `AppOutlinedButton` — outlined secondary/destructive CTA; `label` required, `icon` optional, `filled` switches card vs scaffold background.
- `AppTextButton` — compact or standard text action (`icon` optional, `isDestructive`, `isSecondary`, `uppercase`). Use `AppTextButton(isDense: true)` (or `AppIconButton` / menu actions) for `AppBar` / `AppScaffold(actions: ...)` — never `AppElevatedButton`.
- `AppIconButton` — requires `tooltip`, supports `AppIconButtonSize.small | medium | large`, grays out on `isLoading || onPressed == null`.
- `AppEditIconButton` & `AppDeleteIconButton` — semantic icon button presets.
- `AppFab` — sharp `BeveledRectangleBorder` FAB (standard or extended via `label`).
- `AppSegmentedButton<T>` — square `SegmentedButton` wrapper.
- `AppButtonRow` — lays out 2+ buttons side-by-side at equal width, stretches a single child full width, and stacks vertically on narrow widths or high text scale (`>= 1.5x`). Safely handles unbounded width constraints.
- `AppSaveButtons`, `AppMutationButtons`, `AppActionButtons` — composed button bars for editors and detail screens (`AppMutationButtons` reuses `AppButtonRow`; `AppActionButtons` renders responsive rows for `Start`/`History`, optional secondary outlined action + `Duplicate`, and flush `AppMutationButtons`).

### Surfaces & Layout (`widgets/surfaces/`, `widgets/layout/`)
- `AppCard` & `AppCard.listItem` — standard square card (`padding`, `margin`, `onTap`, `borderColor`, `fullWidth`).
- `AppCallout` — tinted-bordered container (`tone: info | warning | danger | success | accent | neutral`, optional `icon`, `action`, or custom `child`).
- `AppScaffold` — standard branded scaffold (`scrollable: true` replaces legacy `ResponsiveScaffold` without duplicate `SafeArea`s). Automatically shows a `Go to Home` icon button before `actions` on deep pushed routes (`showHomeButton` / `homeEnabled` / `onHome` overrides, plus `AppHomeNavigationScope` app-level policy and `AppScaffold.navigateHome(context)` which clears imperative routes and resets the Home shell tab).
- `AppSection` — titled section with optional `icon`, `trailing`, and `wrapInCard`.
- `AppFormSectionHeader` — bold Title Case section header (`sectionTitleFontSize`, `colors.textPrimary`) with optional bare monochrome leading `icon` (`sectionTitleIconSize`) and optional `trailing` widget.
- `AppFormSection` — semi-brutalist form section built on `AppFormSectionHeader` with optional `subtitle` and optional flat borderless square `AppCard` wrapper (inherits theme card elevation; pass `borderColor` only for semantic states such as errors).
- `AppExpandingSection` & `AppExpandingInputSection` — square accordions (`titleFontSize`, `initiallyExpanded`).
- `AppResponsiveFields` — auto-wrapping responsive form grid that reacts to width and `MediaQuery.textScalerOf(context)`.
- `AppDivider`, `AppIcon` — theme-aware divider and SVG brand logo (no rounded placeholders).

### Inputs & Pickers (`widgets/inputs/`, `widgets/pickers/`)
- `AppTextFormField` — sharp-bordered input with `showClearButton`/`onClear` and `showObscureToggle`.
- `AppDropdown<T>` — dense-height-compensated sharp dropdown with optional `emptyLabel`.
- `AppSwitch`, `AppSwitchTile`, `AppIconsSwitch` — square accessible toggle controls with `Semantics` and ≥48dp touch targets.
- `AppCheckbox` — square-cornered accessible checkbox with a sharp mitered check mark, `Semantics(checked:)`, and ≥48dp touch target.
- `AppCheckboxTile` — tappable list tile composing `AppCheckbox` with `controlAffinity` support.
- `AppCollapsibleFilters` — square toggleable `"Filters (N)"` container with active-count badge and optional `"Clear"` button for secondary search controls.
- `AppDynamicListInput<T>` — reorderable add/remove list input with transparent drag proxies (both `ReorderableListView` and `SliverReorderableList`, preserving child state via `GlobalObjectKey` in sliver mode and uniform bottom spacing). Supply `duplicate` for a lazy item menu with copy, delete, and accessible movement. Supports `selectionMode` checkboxes, `confirmDelete`, and post-removal `onDeleted(oldIndex, removed)` for safe Undo snackbars. Use `showAdd: false` when the scaffold provides a persistent add action.
- `AppSelectionButton` — outlined entity-picker trigger field.
- `AppNumberWheel`, `AppWheelPickerSheet` / `showAppWheelPicker`, `AppWheelPickerField` — 1..N column Cupertino wheel picker bottom sheets & form fields (320px/200% scale safe).
- `AppDatePickerField`, `AppTimePickerField`, `AppDateRangeFilterBar` — localized date/time/range pickers.

### Display & Data (`widgets/display/`)
- `AppBadge` — square tinted-bordered status badge with optional leading `icon` and `isCompact` (also used by `MuscleGroupBadge` and `MuscleBadge`).
- `AppChip` — square tag chip (`surfaceVariant` fill, `borderSubtle` outline, `shrinkWrap` tap target when non-interactive) or selectable filter chip (`selected` + `onSelected`).
- `AppMetricTile` — inline (`Label: Value`) or stacked (`Value` over `Label`) metric display with optional icon.
- `AppDetailNumber` — primary-colored square index badge.
- `AppLinearProgressBar` — sharp `BorderRadius.zero` progress indicator.
- `AppSegmentedGauge` — sharp horizontal segmented progress gauge painted via `CustomPaint` (`AppCarousel.getDryLayout`-safe), unclamped non-negative `value` with `overfillColor` + border cue (WCAG 1.4.1), bypasses tween when `MediaQuery.disableAnimationsOf(context)` is `true`, `Skeleton.replace`, and `Semantics(container: true)`.
- `AppStackedRatioBar` & `AppRatioSegment` — sharp proportional horizontal strip painted via `CustomPaint` with value-equatable tweening, optional `animate` flag (disable on static list cards), neutral all-zero track, `Semantics(container: true)`, `Skeleton.replace`, and optional wrapping legend.
- `ThemedSvgLoader` — `SvgAssetLoader` using a value-equal `ColorMapper` storing only primitive `Color` fields to remap `#FF6B00`, `#111111`, `#777777`, and `#E5E5E5` while preserving alpha and isolating `flutter_svg` cache keys per theme/accent.
- `AppIllustration` (`emblem` / `emptyState` / `compactEmptyState`) — renders theme-adapted blueprint SVGs via `ThemedSvgLoader` with `Skeleton.replace` and zero internal `Column`s. Supports optional `primaryStrokeColor` / `subtleStrokeColor` overrides (compact empty states default to subdued `colors.textSubtle`). **Constraint:** SVGs rendered via `AppIllustration` may only use the 4 placeholder hex token colors mapped by `ThemedSvgLoader` (`#FF6B00`, `#111111`, `#777777`, `#E5E5E5`).
- `AppThumbnailFrame` — square container (`BorderRadius.zero`, `1px` `colors.border` default, `colors.surfaceVariant` default backing, optional `backgroundColor`/`borderColor`, default `sizes.thumbnailSize`, compacting to `sizes.compactThumbnailSize` when `compact: true` or text scale >= 1.5x) for leading list-card photos and SVG fallbacks. Exposes static `resolveSize(...)` and `resolveInnerSize(...)`.
- `AppCadenceGrid` & `AppCadenceCell` — read-only sharp geometric cadence strip (`completed`, `missed`, `scheduled` solid square, `optional` hollow square, `rest`, `empty` vector dash; orthogonal `isToday` bold `colors.primaryEmphasis` outer border and label). Avoids `LayoutBuilder` (`AppCarousel.getDryLayout`-safe), uses per-cell `Skeleton.replace` and `Semantics(container: true)`.
- `AppBottomNavBar` & `AppBottomNavItem` (`widgets/layout/`) — wraps Flutter's `BottomNavigationBar` (`fixed`, `elevation: 0`, `barKey` forwarded directly to the inner bar) with a sharp RTL-aware top active indicator bar (`TweenAnimationBuilder` bypassed when `MediaQuery.disableAnimationsOf(context)` is `true`) and 2-state blueprint SVGs.
- `AppCarousel` — natural-height horizontal paging carousel with underline tab indicators.
- `AppPaginatedList<T>` & `AppPaginatedGrid<T>` — infinite-scroll views with skeleton loading, empty state, and loading footer.
- `AppLineChart<T>` — time-series `fl_chart` wrapper with `AppLineChartPoint<T>`, axis formatting, and point-tap callbacks.

### Feedback & Overlays (`widgets/feedback/`)
- `AppModal` + `showAppModal<T>` — scrollable or fixed-height (`scrollable: false`, `compact: true`) sharp dialog with accessible close button.
- `AppGuardedModal` — `AppModal` wrapper that guards accidental close/back-navigation while `isBusy` or `isDirty` (prompting to discard unsaved changes) and renders an optional top-level `errorMessage` callout.
- `AppConfirmationDialog` + `showAppConfirmationDialog` — unified confirmation modal (standard or `isDestructive: true`).
- `AppBottomSheet` + `showAppBottomSheet<T>` — sharp safe-area bottom sheet constrained to 85% viewport height.
- `AppSnackBar` — `showInfo`, `showSuccess`, `showError` (clears current snackbar queue with a per-messenger monotonic token so rapid back-to-back deletes never trip `controller.close()` assertions; displays a dismiss `X` close icon button by default via `showCloseIcon: true`, overridable with `showCloseIcon: false`, while preserving drag-down dismissal).
- `AppEmptyState` & `AppEmptyState.list` — card or inline empty state (`illustration:` → `icon:`; `AppEmptyState.list` defaults to `assets/svgs/empty_states/empty_search.svg` when neither `illustration` nor `icon` is provided, and accepts `subtitle:` and `scrollable: false` for `SliverFillRemaining`).
- `AppErrorState`, `AppEntityErrorScreen`, `AppNotFoundScreen` — standardized error blocks and full-screen fallbacks.
- `AppSkeleton` — `Skeletonizer` wrapper + `sliver()` (square `TextBoneBorderRadius(BorderRadius.zero)`), `listPlaceholder()`, and `detailPlaceholder()`.

---

## 6. Shared Domain Layer Catalog (`lib/src/ui/common/`)

Single import:
```dart
import 'package:myfitnesstale/src/ui/common/common.dart';
```

- **Badges (`badges/`)**: `DifficultyBadge`, `SetTypeBadge`, `CardioSetTypeBadge`, `GoalPhaseBadge`, `ProgressStatusBadge`, `OptionalBadge`, `MuscleBadge`, `MuscleGroupBadge`.
- **Summary & Editor Cards (`cards/`)**: `LatestRecordCard`, `ActiveGoalCard`, `DraftEntityHeaderCard`, `EntityHeaderEditCard`, `WorkoutSetSummary`.
- **Modals (`modals/`)**: `DuplicateEntityModal`, `showDuplicateEntityModal`.
- **History & Charts (`history/`)**: `RecordHistorySection` (header + optional chart/list toggle + date-range filter + content), `ChartPointDetailsModal`.
- **Controls (`controls/`)**: `ExerciseTypeToggle`, `CardioDurationInput`, `FavoriteIconButton`, `FavoriteCheckbox`, `CreatedByIcon`, `CreatedByCheckbox`.
- **Editors (`editors/`)**: `EditorWorkspace` (supports `controller`, `sectionTrailingBuilder`, `bottomBarBuilder`, `onBackOverride`, `onBeforeSave`, and draft-safe `onHome`), `EditorWorkspaceController` / `EditorWorkspaceScope` / `EditorWorkspaceHomeBridge`, `EditorItem` / `EditorItem.action` (supports `showChevron`, `guardSheetDismiss`, and `workspaceBridge`), `EditorFormStyle`, `EditorRowNotifier`, `EditorRowsController`, `EditorRowsHost`, `UnpublishedEditors`, `EditorChoiceOption` (supports `enabled` for disabled card/button choices), `showEditorChoiceModal`, `confirmEditorItemDelete`, `EditorUndoSnackBarController`, `openEditorForm` (supports `initialDirty`, `guardSheetDismiss`, and `workspaceBridge`).
- **Search (`search/`)**: `CommonEntitySearchForm`, `SearchFavoriteForm`, `EntitySearchModal`, `ModalSearchForm`, `ModalSearchCard`, `ModalSearchEntityName`, `LiveSearchField` (debounced-ready search input wrapping `AppTextFormField` in `ValueListenableBuilder<TextEditingValue>` for zero parent rebuilds on keystroke, `TextInputAction.search`, and instant Clear), `LiveSearchResultsFrame` (stable `Stack` overlay showing a top indeterminate `AppLinearProgressBar` and dimmed `0.55` `IgnorePointer` over existing items during same-tab live search refreshes), `LiveSearchFormMixin`.
- **Muscles (`muscles/`)**: `MusclesDiagram`, `MusclesSvgLoader`, `MusclesData`, `MusclesWrap`, `MusclesCarousel`.
- **Media (`media/`)**: `AppPicture` (supports `showBorder`, `compactFallback`, `cacheHeight`, `allowNetwork`, and `AppPicture.hasValidPicture`), `EntityPictureFormField` (shared None / URL / Upload+4:3 Crop picker with `keyPrefix`), `AppPictureEditor` + `showPictureEditorDialog`, `AppVideoPlayer`, `YoutubeVideoPlayer`.
- **Presentation Mappers (`utils/`)**: `CreatedByPresentation`, `ProgressStatusPresentation`, `WeightGoalPhasePresentation`, `MacroColors` (Protein: `info`, Carbs: `accentTeal`, Fat: `accentPurple`).
- **Visuals (`visuals/`)**: `MacroRatioStrip` (calorie-weighted `4P + 4C + 9F` ratio bar built on `AppStackedRatioBar` and `MacroColors`), `EntityVisualThumbnail` (shared photo-vs-SVG wrapper using `EntityThumbnail.errorFallbackBuilder`), `MiniMusclesThumbnail` (compact legend-free `muscles-front-back.svg` using `AppColorsExtension` `musclePrimary`/`muscleSecondary`/`muscleNeutral`/`muscleOutline` tokens; `framed: false` for `EntityThumbnail.errorFallbackBuilder`), `CardioSvgResolver`, `EquipmentSvgResolver`, `ExerciseVisualThumbnail`, `WorkoutVisualThumbnail`, `EquipmentVisualThumbnail`, `FoodCategoryThumbnail`.

---

## 7. Escape Hatches & Contribution Protocol

### When to Keep a Widget Feature-Local vs Extract

1. **Always check `design_system.dart` and `common.dart` first.** Compose feature widgets out of those building blocks.
2. **Extract to `lib/src/ui/core/design_system/`** when a pattern is **domain-agnostic** and reused across 2+ places (zero `data/` imports).
3. **Extract to `lib/src/ui/common/`** when a pattern depends on **fitness domain DTOs/enums** and is shared by 2+ features.
4. **Keep in `lib/src/ui/<feature>/widgets/`** when it is genuinely specific to one feature's flow or layout.

### Using the Guard Escape Hatch

If a genuinely custom widget needs a banned Material widget (for example, a determinate circular countdown timer ring in `ActiveRestTimer`, or the root navigation `Scaffold` in `MainNavigationScreen`), annotate the exact line or the line immediately above it with a non-empty reason:

```dart
// design-system-allow: determinate countdown timer ring
CircularProgressIndicator(value: progress)
```

Never add `// design-system-allow:` to silence a normal button, card, dialog, snackbar, or loading spinner — use or extend the design system instead.

### Checklist for Adding a New Design System Primitive

1. Place one public widget per file in the matching subfolder under `lib/src/ui/core/design_system/widgets/` with the GPL-3.0 copyright header.
2. Prefix the class with `App*`; resolve sizes/colors via `context.appSizes` and `context.appColors` (no `sizes` or `ThemeData` params).
3. Enforce sharp corners (`BeveledRectangleBorder` / `BorderRadius.zero`), ≥48dp tap targets, and proper disabled/loading states.
4. Export it from `lib/src/ui/core/design_system/design_system.dart`.
5. Add unit/widget tests in `test/src/design_system/` (including narrow-width & 200% text scaling coverage).
6. Document it in `DESIGN_SYSTEM.md` and run `dart format`, `dart analyze`, and `flutter test` (which automatically executes `test/src/architecture/design_system_guard_test.dart`).
