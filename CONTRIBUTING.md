# Contributing to My Fitness Tale

Thanks for contributing. This guide covers the expectations for humans and coding agents working in this repository.

For architecture, layering, and product guardrails, also read [AGENTS.md](AGENTS.md),
[DESIGN_SYSTEM.md](DESIGN_SYSTEM.md), [UX_GUIDELINES.md](UX_GUIDELINES.md),
[PROJECT_STATE.md](PROJECT_STATE.md), and [SECURITY.md](SECURITY.md).

## Code of collaboration

- Prefer small, focused changes over large mixed PRs.
- Keep the app local-first: offline core flows must keep working without an account or backend.
- Match existing architecture and style before introducing new patterns.
- Do not expand incomplete features (cloud sync, AI trainer, paid plans) unless the change explicitly asks
  for that work.

## Reporting issues

When opening an issue, include:

1. Clear steps to reproduce.
2. Expected vs actual behavior.
3. Environment details: OS, Flutter/Dart versions (`flutter --version`), and target device/emulator when relevant.
4. Logs, screenshots, or stack traces when available.
5. Whether the issue is a bug, regression, or documentation gap.

## Feature requests

Open an issue that describes:

1. The problem or user need.
2. Why it matters for a local-first fitness tracker.
3. A proposed UX or implementation sketch, if you have one.
4. Any impact on offline behavior, schema, or roadmap scope.

## Development setup

Requirements and first-run steps are in [README.md](README.md).

```sh
flutter pub get
flutter run
```

## Making changes

1. Fork the repository (or push from a collaborator remote) and create a branch using the naming guidance below.
2. Follow the MVVM layering and conventions in [AGENTS.md](AGENTS.md).
3. Keep UI, Cubit/ViewModel, repository, DAO, and model responsibilities separated.
4. Add or update unit/widget tests for bug fixes and features when practical.
5. Update docs (`README.md`, `PROJECT_STATE.md`, or feature docs) when behavior or architecture changes.
6. Use the pull request template in [`.github/pull_request_template.md`](.github/pull_request_template.md).

### Branch names

Prefer a short kebab-case description, and include the issue number when the work tracks a GitHub issue:

```text
[<issue-number>-]<description>
```

Examples for fork-based PRs:

```text
add-worktrees-support
42-fix-empty-heads
```

Maintainers and collaborators who push branches to the shared upstream remote should prefix with their GitHub username
so ownership stays clear in the shared branch list:

```text
<github-username>/[<issue-number>-]<description>
```

Examples:

```text
tugascript/add-worktrees-support
tugascript/42-fix-empty-heads
```

To work on a branch in an isolated checkout, create a git worktree under `.tree/`:

```sh
make worktree tugascript/my-feature
make worktree-list
make worktree-rm tugascript/my-feature
```

### Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

Common types: `feat`, `fix`, `build`, `chore`, `ci`, `docs`, `refactor`, `perf`, `test`.

Examples:

```text
feat(exercise_record): add cardio CRUD support
fix(workouts): guard duplicate cardio submissions
docs: clarify offline backup limitations
```

When AI agents contribute, prefer adding a `Co-authored-by` line, but the commit owner should always be a human.

```text
<type>[optional scope]: <description>

Co-authored-by: <Agent Name> <<Agent Email>>
```

Example if you used Cursor:

```text
refactor(ui): resolve ThemeData from context instead of widget params

Co-authored-by: Cursor <cursoragent@cursor.com>
```

### Required checks

Run these before opening a PR:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
dart analyze
flutter test
git diff --check
```

Optional device journeys:

```sh
flutter devices
flutter test integration_test -d <device-id>
```

### File headers

New Dart files need a GPL-3.0 header with your copyright line:

```dart
// Copyright (C) <year> <your name>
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
```

## Pull requests

PRs should:

1. Explain current behavior and new behavior.
2. Link related issues when they exist.
3. Note tests added or explain why tests were not added.
4. Call out schema, migration, or breaking UX changes.
5. Stay scoped to one concern when possible.

### Pull request descriptions

Use [`.github/pull_request_template.md`](.github/pull_request_template.md). Write the minimum text that still
keeps full context: current behavior, new behavior, and any issue link.

Only mark the checklist and PR type boxes that apply. Leave the rest unchecked; do not delete them.

Agents: uncomment the signature at the bottom of the template and replace `<provider>` and `<provider-url>`.

## Guidance for coding agents

Agents should:

1. Read `AGENTS.md`, `DESIGN_SYSTEM.md`, `PROJECT_STATE.md`, and relevant feature docs before editing.
2. Prefer the smallest change that solves the requested task.
3. Preserve local-first behavior and existing MVVM boundaries.
4. Avoid inventing cloud, sync, notification, or subscription behavior unless asked.
5. Run the required checks above when feasible and report what was or was not run.
6. Keep PR/commit messages factual and scoped to the change.

## License

By submitting a contribution, you agree that your work is licensed under the GNU General Public License v3.0 together with the App Store distribution additional permission in [APPLE_APP_STORE_EXCEPTION.md](APPLE_APP_STORE_EXCEPTION.md).
See [LICENSE](LICENSE).
