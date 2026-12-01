# ZOD-TST-009 Aspect Boundary-Value Suite (T-ASP-1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans and implement task by task, in order, in one session. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add the dedicated T-ASP-1 suite: every row of the aspects table detected exactly at both orb edges and not detected just outside them, so ZOD-ASP-001 criterion 1 can close.

**Architecture:** One new test file in `astro_core/test/accuracy/`. It holds its own literal copy of the specification's table, loops over `AspectKind.values`, and fails for a kind that has no row. Each boundary pair is checked by the test to be exact in doubles before the production verdict is judged. No production code changes.

**Tech Stack:** Dart 3.14.0 / Flutter 3.50.0 (pinned), `package:test`. No new dependency.

**Spec:** `assets/zodiann-specification.md` ("Aspects", T-ASP-1). **Task file:** [`ZOD-TST-009`](../development/testing-qa/ZOD-TST-009-author-the-aspect-boundary-value-test-suite-t-asp-1.md). **Branch:** `task/ZOD-TST-009-aspect-boundary-value-suite` (from `main` @ `8aee505`). Dependency ZOD-ASP-001: merged ([PR #77](https://github.com/yoadazani/zodiann/pull/77)); its start condition (implementation, host tests, independent code review) is met.

## Global Constraints

- The table, in this order: conjunction 0° ±8°, sextile 60° ±4°, square 90° ±6°, trine 120° ±6°, opposition 180° ±8°.
- The rule: "Δ = |wrap180(l₁ − l₂)|. An aspect exists when |Δ − angle| ≤ orb. For each pair the aspects are checked in the order of the table, and the first match decides."
- T-ASP-1: "Aspect detection at boundary values exactly at the defined orb and outside it"; "Every row in the aspects table in this document requires a test".
- Accuracy-suite convention: only the code under test is imported (`show …`); expected values are literals from the specification; no production constant (`kind.angle`, `kind.defaultOrb`) or angle helper (`degreesApart`, `normalizeDegrees`, `signedDegreesBetween`) is used in the suite.
- No change under any `lib/`.
- In Git Bash, first `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"`. Run one test process at a time. If `git status --short` shows the generated files in `packages/shared_ui/lib/l10n/` deleted, restore them with `git checkout -- packages/shared_ui/lib/l10n`.
- Before every commit: `dart run melos run lint` from the root exits 0.
- Commits: `<type>(ZOD-TST-009): …` with the session's attribution trailers; explicit staging only.

## Review Focus

1. A "boundary" pair that is not exact in doubles gives a verdict about a different separation: the test must fail as a construction error. Pinned by the construction check in every case.
2. A "just outside" step that rounds away near 360° leaves the pair on the edge: the step must survive the subtraction. Pinned by the same check (`> orb`).
3. The verdict changes with the order of the two bodies: both orders are judged.
4. A new `AspectKind` is added and the suite still passes: it must fail and name the kind. Pinned by the coverage test and mutant M17.
5. The suite takes its expectations from production, so a wrong constant passes: literal rows, and mutants M6 to M15.

## Decisions

- **Edges are signed: `angle − orb` and `angle + orb` for every row.** Conjunction −8° and opposition 188° are not separations Δ can have (Δ is in `[0, 180]`); built as longitudes they give Δ 8° and Δ 172°. They are still tested, so every row is tested on both sides as the task says.
- **"Just outside" is a step away from the angle,** on both sides. The task text writes `angle ± orb + ε`; a literal `+ ε` on a lower edge would move inside the orb.
- **The step** from an anchor of 0° is one double. From 358° a one-double step on the small other longitude is lost in the subtraction on most edges, so 358° uses 2⁻³⁰°; 2° uses the same step for uniformity.
- **Anchors 0°, 2°, 358°,** each in both orders, so pairs on both sides of 0° are judged. All boundary values are exact in doubles.
- **Each pair is judged through `findAspects` (two bodies) and `aspectBetween`,** which must agree. The task asks for a body pair; `findAspects` is the chart entry point features are to use (PROGRESS, "Aspects"), `aspectBetween` takes the longitudes.
- **Coverage of a new row:** tests are generated from `AspectKind.values` and look the kind up in the literal table. A new kind fails until its row is copied from the specification, and is then covered with no other test change. The expected values cannot come from production, so this one line is the manual part. This assumes the new row, like the five present ones, has boundaries exact in doubles at these anchors, no stepped longitude outside `[0, 360)` and no overlap with another row; otherwise its cases fail and the suite needs a change.
- **Out of scope:** caller orbs (ZOD-ASP-002), the node, first-match order and the pair list stay in ZOD-ASP-001's `test/aspects/`.
- **No failing-test-first step:** the behaviour already exists, so the suite is proven by mutants.
- **Host only, run by CI `Core`** (`dart test` over `astro_core`). Pure arithmetic: nothing to check on a device.

## File Structure

| File | Responsibility |
|---|---|
| `packages/astro_core/test/accuracy/t_asp_1_aspect_boundary_test.dart` (new) | the T-ASP-1 suite |

---

### Task 1: The suite and its mutation proof

**Files:** create `packages/astro_core/test/accuracy/t_asp_1_aspect_boundary_test.dart`.

**Interfaces — consumes** (the only production import): `import 'package:astro_core/astro_core.dart' show AspectKind, Body, EclipticPosition, aspectBetween, findAspects;`

- [ ] **Step 1: Write the suite.** A header comment states T-ASP-1, the independence rules above, the two unreachable signed edges, and "Run from `packages/astro_core`". Test-local parts:

```dart
/// The specification's "Aspects" table, copied by hand. A new row needs a line
/// here.
const _specRows = <AspectKind, ({double angle, double orb})>{
  AspectKind.conjunction: (angle: 0, orb: 8),
  AspectKind.sextile: (angle: 60, orb: 4),
  AspectKind.square: (angle: 90, orb: 6),
  AspectKind.trine: (angle: 120, orb: 6),
  AspectKind.opposition: (angle: 180, orb: 8),
};
const _anchors = <double>[0, 2, 358];
const _nudge = 1 / (1 << 30);
```

  - `double _step(double x, int n)`: the double `n` steps from the positive `x`, by its bits (`ByteData`).
  - `double _apart(double a, double b)`: for longitudes in `[0, 360)`, `d = (a − b).abs()`, then `d <= 180 ? d : 360 − d`. No added shift: a shift rounds.
  - `({double angle, double orb}) _row(AspectKind kind)`: the row, else `fail('No T-ASP-1 case for ${kind.name}: add its row from the specification\'s "Aspects" table.')`.
  - `AspectKind? _detected(double a, double b)`: `findAspects` on `{Body.sun: a, Body.moon: b}` (speed 0); expects `aspectBetween(a, b)` to equal that pair's kind (null for an empty list), with `reason: '$a $b'`; returns it.

  Tests, all inside `group('T-ASP-1', …)`:

```dart
test('every row of the aspects table has a case, in its order', () {
  expect(
    AspectKind.values.where((kind) => !_specRows.containsKey(kind)),
    isEmpty,
    reason: 'add the row from the specification',
  );
  expect(_specRows.keys, orderedEquals(AspectKind.values));
});

for (final kind in AspectKind.values) {
  for (final (side, edge) in [(-1, 'angle − orb'), (1, 'angle + orb')]) {
    test('${kind.name}: detected exactly at $edge', () {
      final (:angle, :orb) = _row(kind);
      for (final anchor in _anchors) {
        final other = (anchor + angle + side * orb) % 360;
        for (final (a, b) in [(anchor, other), (other, anchor)]) {
          expect((_apart(a, b) - angle).abs(), orb, reason: 'built $a $b');
          expect(_detected(a, b), kind, reason: '$a $b');
        }
      }
    });

    test('${kind.name}: not detected just outside $edge', () {
      final (:angle, :orb) = _row(kind);
      for (final anchor in _anchors) {
        final on = (anchor + angle + side * orb) % 360;
        final out = anchor == 0 ? _step(on, side) : on + side * _nudge;
        for (final (a, b) in [(anchor, out), (out, anchor)]) {
          expect(
            (_apart(a, b) - angle).abs(),
            greaterThan(orb),
            reason: 'built $a $b',
          );
          expect(_detected(a, b), isNull, reason: '$a $b');
        }
      }
    });
  }
}
```

- [ ] **Step 2:** In `packages/astro_core`: `dart test test/accuracy/t_asp_1_aspect_boundary_test.dart`, then `dart test test/accuracy -n T-ASP-1`. Expected: each 21 passed. A failure is a finding about the code or the construction: investigate it (superpowers:systematic-debugging); do not change a literal to make it pass, and stop and report if production disagrees with the specification.
- [ ] **Step 3: Mutation proof.** Run every command of this step in `packages/astro_core`. `dart format` the new test file and `git add` it first, so `git checkout -- <path>` restores any mutated file from the index. One mutant at a time: edit, confirm with `git diff --stat`, run the Step 2 file, expect a non-zero exit with failing tests (a compile or load error does not count), restore with `git checkout -- <file>`. If a mutant leaves the suite passing, restore the mutated file first, then strengthen the suite and rerun Steps 2 and 3 (with the new test count), or stop and report it; never drop or reword the mutant. The mutated files are under `lib/src/`.

| Mutant | File | Change |
|---|---|---|
| M1 | `aspects/find_aspects.dart` | `<=` → `<` in the rule |
| M2 | `aspects/find_aspects.dart` | the orb side becomes `… ?? kind.defaultOrb) + 1e-9` |
| M3 | `aspects/find_aspects.dart` | `.abs()` removed from `(apart - kind.angle).abs()` |
| M4 | `ephemeris/angles.dart` | `degreesApart` returns `difference` unwrapped |
| M5 | `ephemeris/angles.dart` | `degreesApart` returns `signedDegreesBetween(first, second).abs()` |
| M6–M10 | `aspects/aspect_kind.dart` | each `defaultOrb` + 1, one per mutant |
| M11–M15 | `aspects/aspect_kind.dart` | each `angle` + 1, one per mutant |
| M16 | `aspects/find_aspects.dart` | `findAspects` passes `orbs: {AspectKind.sextile: 5}` to `aspectBetween` |
| M17 | `aspects/aspect_kind.dart` | a sixth value after opposition: `quincunx(angle: 150, defaultOrb: 3)` |

  For M17 the failures must name `quincunx` (the coverage test and its four cases). Then, with the mutant still applied, add `AspectKind.quincunx: (angle: 150, orb: 3),` to `_specRows`, rerun: all 25 pass (a new row needs only its literal line). Restore both files. While M17 is applied, `shared_ui` (`AspectColors.colorFor`, `ZodiannEntityNames.aspectName`) does not compile: run only the Step 2 file, not lint. After the last mutant: `git diff --exit-code -- lib test` exits 0 and the suite passes (21).
- [ ] **Step 4:** `dart run melos run lint` from the root, re-add the test file if it changed, then **commit** `test(ZOD-TST-009): add the T-ASP-1 aspect boundary-value suite`, with each mutant's failing-test count in the body.

---

### Task 2: Review, verification and records

- [ ] **Step 1: Independent review** of the whole branch by a fresh reviewer (superpowers:requesting-code-review); fix important findings. A changed suite reruns Task 1 Steps 2 and 3.
- [ ] **Step 2: Verify** (superpowers:verification-before-completion), one process at a time, recording counts, exit codes and the code head: `dart run melos run lint`; in `packages/astro_core`, `dart test test/accuracy -n T-ASP-1` (21 passed); from the root, `dart run melos exec --concurrency=1 --dir-exists=test --no-flutter -- dart test` (includes the whole `astro_core` package and the root `test/architecture`) and `dart run melos exec --concurrency=1 --dir-exists=test --flutter -- flutter test`. If a run is interrupted, rerun only what did not run, one package at a time. Run it again after any later fix to code or tests. Expected: every command exits 0 with no failing test. From the root, `git diff --stat main -- '*/lib/*'` prints nothing (inside a package this pathspec matches nothing and proves nothing). Then check `git status --short` and restore deleted l10n files as in Global Constraints.
- [ ] **Step 3: Records.**
  - ZOD-TST-009: tick both criteria with the evidence (file, test count, M17); status Done; mirror in `TASKS.md`.
  - ZOD-ASP-001: tick criterion 1, replacing its "Open until …" remark with the evidence (the criterion's wording is unchanged); status Done; mirror in `TASKS.md`.
  - ZOD-TST-017, a dated note: T-ASP-1 is `packages/astro_core/test/accuracy/t_asp_1_aspect_boundary_test.dart`, run by `Core` on every pull request; it has no device part.
  - `PROGRESS.md`: Project Status, Completed Tasks (both tasks), Current Task, Next Recommended Task, Verification, Git State, and a Technical Decisions entry "ZOD-TST-009 decisions (<date>)": signed edges judged away from the angle; the suite's literal table and its coverage rule; mutants instead of a failing test first.
- [ ] **Step 4: Commit** `docs(ZOD-TST-009): record verification`, push, open the PR into `main`, record its link (workflow Section 8).

---

## Plan review

### Round 1 (2026-12-01): approve after corrections

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The full workspace test run the quality-gate convention requires was dropped | Applied: Task 2 Step 2 |
| M1 | Minor | The mutation proof had no working directory, so its restore check could pass without checking | Applied |
| M2 | Minor | No rule for a surviving mutant; a reformatted file could stay staged | Applied: Steps 3 and 4 |
| M3 | Minor | M17 breaks `shared_ui` compilation while applied | Applied |
| M4 | Minor | The reason given for the 2⁻³⁰° step was only partly true | Applied |
| M5 | Minor | "Covered with no other test change" lacked its conditions | Applied |
| M6 | Minor | `findAspects` was said to be what the app calls; nothing calls it yet | Applied |

### Round 2 (2026-12-01): approve

Round 1's findings are resolved.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-M1 | Minor | The `lib/` diff check had no working directory; the full runs had no expected result | Applied |
| R2-M2 | Minor | A surviving mutant was not restored before the suite was changed | Applied |
| R2-M3 | Minor | The M17 compile break named only one of two switches | Applied |

Open items: none.
