# UI goldens (ZOD-UI-015)

Every public `shared_ui` widget has golden images in four combinations: dark and light theme, English and Hebrew (RTL). A deliberate pixel change fails CI until its golden is updated with a logged reason.

The goldens complement the existing sheet tests in `packages/shared_ui/test/widgets/`, which pin tokens, geometry, semantics, hover and pressed states. They do not replace them.

## What is compared

- `packages/shared_ui/test/goldens/images/<Component>/<case>.<combo>.png`, where `<combo>` is `dark-en`, `dark-he`, `light-en` or `light-he`.
- Each component has a `states` case (its variants and sizes, plus disabled and selected forms) and, when it takes keyboard focus, a `focus` case (the focus ring on the first focusable control).
- Rendering is at a device pixel ratio of 1, in a fixed-size cell on the theme's background, with the bundled fonts. The comparison is pixel-exact: **there is no tolerance**.
- Hover and pressed are not golden-tested (they need a held pointer); the sheet tests cover them.

The goldens are generated and compared on **Windows only**, the platform the project's other pixel tests are calibrated on and where `Full suite` runs in CI. On another OS the golden tests skip with a printed reason. When `CI` is set they fail instead of skipping, so a runner change cannot hide them.

## Files

| Path (under `packages/shared_ui/test/`) | Role |
|---|---|
| `support/golden_harness.dart` | `GoldenSpec`, `GoldenCase`, `GoldenCombo`, `defineGoldenSpec`, `renderGoldenImage` |
| `support/golden_comparator.dart` | The comparator: exact, refuses an update with no reason, names failure files per component |
| `support/golden_coverage.dart` | Discovery used by the coverage guard |
| `goldens/specs/*_specs.dart` | One spec per component, grouped by family; `all_specs.dart` lists every family |
| `goldens/specs/exclusions.dart` | Components deliberately without goldens, each with a reason (empty today) |
| `goldens/component_goldens_test.dart` | Runs every spec |
| `goldens/golden_coverage_guard_test.dart` | Fails when a public widget has neither a spec nor an exclusion |
| `goldens/MANIFEST.sha256` | SHA-256 of every PNG; checked in `Core` by `test/architecture/golden_manifest_test.dart` |
| `goldens/UPDATES.md` | Dated log of every update, with its reason |
| `goldens/failures/` | Failure images from a local or CI run (git-ignored) |

## Adding a component

1. Write its spec in the matching `goldens/specs/<family>_specs.dart`: a `states` case, a `focus` case if it is focusable, and `covers` for any public helper widgets it renders. Use `GoldenCopy` (`copy.l10n.*`, `copy.pick(en, he)`) so the Hebrew image shows Hebrew copy. Mark a case `languageNeutral` only when it shows no text.
2. If the family is new, add it to `specs/all_specs.dart`.
3. Run the update tool (below). Open every new PNG and check it: mirrored in Hebrew, nothing clipped, themes visibly different.
4. Commit the spec, the PNGs, `MANIFEST.sha256` and `UPDATES.md` together.

The coverage guard finds public widgets by reading `lib/shared_ui.dart` and every file it exports, wherever that file is under `lib/` and in either quote style; an exported file that cannot be read fails the guard. It discovers classes that extend `StatelessWidget` or `StatefulWidget`, or implement `PreferredSizeWidget`. A widget built on another base class is not discovered, and re-exports made through other files are not followed.

## Updating goldens

Run this only when a pixel change is intended. `flutter test --update-goldens` on its own is refused.

```
dart run tool/goldens/update.dart --reason "<why>" [--only <Component>]
```

- The reason is required. The tool refuses a missing reason and a non-Windows host.
- It regenerates the goldens, rewrites `MANIFEST.sha256` and appends a dated entry (reason, files added, changed, removed) to `UPDATES.md`.
- When nothing changed it prints `no change` and touches nothing.
- `--flutter <path>` names the Flutter executable; on Windows that is `flutter.bat`. By default the tool uses `.fvm/flutter_sdk` when present.
- `--only ZodiannToast` selects one component (it does not match `ZodiannToastHost`).

Review the diff of the images, not only the code, before committing.

The tool compares against `MANIFEST.sha256`, not against what is on disk. **To remove a golden** (a renamed case, a deleted component), delete its PNGs, then run the tool: it logs them as removed and rewrites the manifest. If a run fails part-way, the images it did update stay on disk; the tool names them, leaves the manifest and the log alone, and the next successful run logs them.

A PNG changed without the tool fails the manifest check in `Core`.

## When CI renders differently

If `Full suite` fails on a golden, the `golden-failures` artifact holds the images from the runner: `<Component>/<case>.<combo>_testImage.png` is what the runner rendered, beside `_masterImage`, `_isolatedDiff` and `_maskedDiff`.

If the change is intended, or the runner renders differently from the local machine, adopt the runner's images instead of loosening the comparison:

```
dart run tool/goldens/update.dart --adopt <downloaded artifact dir> --reason "<why>"
```

`--adopt` copies only the `_testImage.png` files onto goldens that already exist, rewrites the manifest and logs the entry as an adopt. Any other file in the directory is a usage error and nothing is touched.

## Budgets

The PNGs total about 1.3 MB (132 files) and the golden tests add about 17 s locally. If either grows past 8 MB or 60 s of added `Full suite` time, stop and decide deliberately, for example by trimming cases.
