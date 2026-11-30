# ZOD-ASP-001 Aspect Detection Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans and implement task by task, in order, in one session. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Detect the aspect, if any, between every pair of bodies (the node excluded), and give each aspect kind its design colour.

**Architecture:** Two pure functions in `astro_core`: `aspectBetween` (two longitudes to at most one `AspectKind`) and `findAspects` (positions by body to a list of `Aspect` pairs). The angle and default orb live on `AspectKind`; orbs are a parameter that defaults to the table, which ZOD-ASP-002 later feeds from the settings. The separation comes from a new helper, `degreesApart`, beside `signedDegreesBetween`. The colour mapping is one method on `AspectColors` in `shared_ui`, because `astro_core` has no UI.

**Tech Stack:** Dart 3.14.0 / Flutter 3.50.0 (pinned), `package:test`, `flutter_test`. No new dependency.

**Spec:** `assets/zodiann-specification.md` ("Aspects", WH-6, T-ASP-1). **Task file:** [`ZOD-ASP-001`](../development/computation-engine/ZOD-ASP-001-implement-aspect-detection-between-body-pairs.md). **Branch:** `task/ZOD-ASP-001-aspect-detection` (from `main` @ `50b00df`). Dependencies ZOD-EPH-005 and ZOD-FND-012: Done and merged.

## Global Constraints

- The table, verbatim, in this order: conjunction 0° ±8°, sextile 60° ±4°, square 90° ±6°, trine 120° ±6°, opposition 180° ±8°.
- The rule: "Δ = |wrap180(l₁ − l₂)|. An aspect exists when |Δ − angle| ≤ orb. For each pair the aspects are checked in the order of the table, and the first match decides." The bound is inclusive. No tolerance is added.
- "The lunar node does not take part in aspects."
- Colours: conjunction amber (`asp-conj`); sextile and trine turquoise (`asp-soft`); square and opposition red (`asp-hard`).
- `AspectKind` keeps its value order and JSON keys (`entity_keys_test.dart`).
- `astro_core` stays pure Dart (ARCH-2).
- No `UserSettings` class (ZOD-SET-007), no JSON for orbs or `Aspect`, no orb limits beyond finite and not negative (D-1, ZOD-ASP-002), no wheel code (ZOD-WHL-007).
- In Git Bash, first `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"`. Run one test process at a time. If `git status --short` shows the generated files in `packages/shared_ui/lib/l10n/` deleted, restore them with `git checkout -- packages/shared_ui/lib/l10n`.
- Before every commit: `dart run melos run lint` from the root exits 0.
- Commits: `<type>(ZOD-ASP-001): …` with the session's attribution trailers; explicit staging only.

## Review Focus

1. A pair exactly on an orb edge gives a different answer depending on which body comes first (the shifted helper does this): both argument orders must agree. Pinned in Tasks 1 and 2.
2. A pair that straddles 0° (358° and 6°) is judged as 352° apart: it must be 8°. Pinned in Tasks 1 and 2.
3. Orbs wide enough for two rows to match: one aspect per pair, the earlier row. The default table never overlaps, so only caller orbs can show it. Pinned in Task 2.
4. A caller orb that is NaN or negative silently removes an aspect: it must throw, even when no pair is checked. Pinned in Task 2.
5. A body is absent from the map (hidden, or its position failed): the others are still reported, and `findAspects` cannot say a body is missing. The test pins the first half (Task 2); not presenting a partial chart as complete is the caller's job (hand-off to ZOD-WHL-007, Task 4).

## Decisions

- **Δ is computed by a new helper, `degreesApart`, with a direct difference.** PROGRESS "Degree crossings" says to compare longitudes with `signedDegreesBetween`, never by subtraction. That helper computes `normalizeDegrees(to − from + 180) − 180`, and the added 180 rounds. A probe on 2026-12-01 showed: with 0° and `64.00000000000001°` (one double outside the sextile orb) it answers "inside" in one argument order and "outside" in the other; with 0° and `8.000000000000002°` (conjunction) it answers "inside" in both. A direct difference, `d = |a − b|; d > 180 ? 360 − d : d`, is the same in either order and answered all the unwrapped edge cases correctly. For longitudes already in `[0, 360)`, as every `EclipticPosition` is, it rounds at most once; another input is first normalized, which can round for a negative one. `degreesApart` goes into `angles.dart` as the helper for the aspect separation, and the convention line is amended to say so.
- **No tolerance, consequence.** The rule judges the doubles as stored, so a pair written as exactly on an edge can be judged outside it: 10.1° and 18.1° are `8.000000000000002°` apart, no conjunction. Boundary tests use separations that are exact in doubles.
- **Orbs are `Map<AspectKind, double>`; a missing key means the table default.** The smallest thing ZOD-ASP-002 can feed from `UserSettings.orbs` (stored by `AspectKind.name`, ZOD-SET-007). D-1 (editable or fixed) is not decided here.
- **`findAspects` takes `Map<Body, EclipticPosition>`,** which the caller builds from the `EphemerisSuccess` results of `EphemerisPort.position`, one call per body, so longitudes arrive validated. `aspectBetween` takes plain degrees.
- **The node is excluded in `findAspects` and refused by `Aspect`.** `aspectBetween` takes no bodies.
- **`Aspect` holds the two bodies and the kind only.** No separation or distance from exact: no consumer in scope needs it. It is derived and never stored (DATA-2), so it has no JSON.
- **The colour mapping is `AspectColors.colorFor(AspectKind)`** in `shared_ui`, which already depends on `astro_core`. ZOD-WHL-007 and ZOD-WHL-008 use it.
- **T-ASP-1 and criterion 1.** This task tests every edge of its own code. The dedicated per-row suite is ZOD-TST-009. Criterion 1 stays open and this task In Progress until ZOD-TST-009 closes it. ZOD-TST-009 and the other dependent tasks (ZOD-ASP-002, ZOD-WHL-007) may start once this task's implementation, host tests and independent code review have passed; their other dependencies still apply.
- **Host tests only.** Pure arithmetic with no native code or platform call.

## File Structure

| File | Responsibility |
|---|---|
| `packages/astro_core/lib/src/ephemeris/angles.dart` (modify) | adds `degreesApart` |
| `packages/astro_core/lib/src/aspects/aspect_kind.dart` (modify) | adds `angle` and `defaultOrb` |
| `packages/astro_core/lib/src/aspects/aspect.dart` (new) | `Aspect`, one detected pair |
| `packages/astro_core/lib/src/aspects/find_aspects.dart` (new) | `aspectBetween`, `findAspects`, the orb check |
| `packages/astro_core/lib/astro_core.dart` (modify) | exports the two new files |
| `packages/astro_core/test/ephemeris/angles_test.dart` (modify) | `degreesApart` |
| `packages/astro_core/test/aspects/aspect_kind_test.dart` (new) | the table |
| `packages/astro_core/test/aspects/aspect_test.dart` (new) | `Aspect` invariants and equality |
| `packages/astro_core/test/aspects/find_aspects_test.dart` (new) | the rule, the edges, the node, the pairs |
| `packages/shared_ui/lib/src/theme/aspect_colors.dart` (modify) | adds `colorFor` |
| `packages/shared_ui/test/theme/aspect_color_mapping_test.dart` (new) | the mapping |

---

### Task 1: The separation and the table

**Files:** modify `angles.dart`, `aspect_kind.dart`, `angles_test.dart`; create `test/aspects/aspect_kind_test.dart` (all under `packages/astro_core/`).

**Interfaces — consumes:** `normalizeDegrees(double)`. **Produces:** `double degreesApart(double first, double second)`; `AspectKind.angle`, `AspectKind.defaultOrb` (both `double`).

- [ ] **Step 1: Write the failing tests.** In `angles_test.dart` (add `import 'dart:typed_data';` if missing):

```dart
group('degreesApart', () {
  double up(double x) {
    final data = ByteData(8)..setFloat64(0, x);
    data.setInt64(0, data.getInt64(0) + 1);
    return data.getFloat64(0);
  }

  test('is the short way round, 0 to 180, in either order', () {
    for (final (a, b, apart) in <(double, double, double)>[
      (10, 10, 0),
      (0, 64, 64),
      (0, 180, 180),
      (0, 181, 179),
      (356, 4, 8),
      (359.5, 0.5, 1),
      (-10, 10, 20),
      (370, 0, 10),
    ]) {
      expect(degreesApart(a, b), apart, reason: '$a $b');
      expect(degreesApart(b, a), apart, reason: '$b $a');
    }
  });

  test('keeps the last bit of a difference from 0', () {
    for (final edge in <double>[8, 64, 96, 126]) {
      final x = up(edge);
      expect(degreesApart(x, 0), x, reason: '$x');
      expect(degreesApart(0, x), x, reason: '$x');
    }
  });

  test('refuses a non-finite angle', () {
    for (final bad in [double.nan, double.infinity]) {
      expect(() => degreesApart(bad, 0), throwsArgumentError);
      expect(() => degreesApart(0, bad), throwsArgumentError);
    }
  });
});
```

`test/aspects/aspect_kind_test.dart`, one test `'the angles and default orbs are the table, in its order'`:

```dart
expect(
  [for (final kind in AspectKind.values) (kind, kind.angle, kind.defaultOrb)],
  [
    (AspectKind.conjunction, 0.0, 8.0),
    (AspectKind.sextile, 60.0, 4.0),
    (AspectKind.square, 90.0, 6.0),
    (AspectKind.trine, 120.0, 6.0),
    (AspectKind.opposition, 180.0, 8.0),
  ],
);
```

- [ ] **Step 2:** In `packages/astro_core`: `dart test test/ephemeris/angles_test.dart test/aspects/aspect_kind_test.dart`. Expected: FAIL to compile (`degreesApart`, `angle` undefined).
- [ ] **Step 3: Implement.**
  - `degreesApart`: normalize both inputs, take the absolute difference `d`, return `d > 180 ? 360 - d : d`. Its doc: the spec's `|wrap180(l₁ − l₂)|`, in `[0, 180]`; the same in either order (`360 − d` is exact for `d` in `[180, 360]`); for angles already in `[0, 360)` it rounds at most once, and another angle is first normalized, which can round for a negative one; throws `ArgumentError` for a non-finite angle.
  - `AspectKind`: an enhanced enum with `const AspectKind({required this.angle, required this.defaultOrb})` and the five rows. In the doc comment, replace "ZOD-ASP-001 adds the angles and orbs" with what the two fields are, and keep "keep the order and the keys".
- [ ] **Step 4:** Same command, then `dart test test/entity_keys_test.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-ASP-001): add the aspect table and the separation of two longitudes`.

---

### Task 2: Detection

**Files:** create `lib/src/aspects/aspect.dart`, `lib/src/aspects/find_aspects.dart`, `test/aspects/aspect_test.dart`, `test/aspects/find_aspects_test.dart`; modify `lib/astro_core.dart` (all under `packages/astro_core/`).

**Interfaces — consumes:** Task 1; `Body`; `EclipticPosition.longitude`. **Produces:**

```dart
final class Aspect {
  /// Throws [ArgumentError] if a body is the node, or [first] does not come
  /// before [second] in [Body] order.
  Aspect({required this.first, required this.second, required this.kind});
  final Body first;
  final Body second;
  final AspectKind kind;
  // value ==, hashCode, toString
}

AspectKind? aspectBetween(double first, double second,
    {Map<AspectKind, double> orbs = const {}});

List<Aspect> findAspects(Map<Body, EclipticPosition> positions,
    {Map<AspectKind, double> orbs = const {}});
```

- [ ] **Step 1: Write the failing `aspect_test.dart`:** equal fields give equal values and hash codes; changing only `first`, only `second`, or only `kind` each gives an unequal value; `Aspect(first: Body.sun, second: Body.node, …)`, `(sun, sun)` and `(moon, sun)` each `throwsArgumentError`.
- [ ] **Step 2: Write the failing `find_aspects_test.dart`.** Helpers: `step(double x, int n)` (the double `n` steps from `x`, by its bits, as above); `chart(Map<Body, double>)` building positions with speed 0.

```dart
// The edges a separation can reach: kind, edge, the direction away from the angle.
const edges = <(AspectKind, double, int)>[
  (AspectKind.conjunction, 8, 1),
  (AspectKind.sextile, 56, -1),
  (AspectKind.sextile, 64, 1),
  (AspectKind.square, 84, -1),
  (AspectKind.square, 96, 1),
  (AspectKind.trine, 114, -1),
  (AspectKind.trine, 126, 1),
  (AspectKind.opposition, 172, -1),
];
const nudge = 1 / (1 << 30);
```

`aspectBetween` tests:

| Test name | Assertions |
|---|---|
| `every edge is inside exactly at the orb` | per edge: `(edge, 0)`, `(0, edge)`, `(358, edge − 2)`, `(edge − 2, 358)` give the kind |
| `every edge is outside one double further` | `x = step(edge, away)`: `(x, 0)` and `(0, x)` are null |
| `every edge is outside just past the orb across 0°` | `second = edge − 2 + away * nudge`: `(358, second)` and `(second, 358)` are null |
| `each exact angle is its aspect` | `(0, kind.angle)` gives `kind` for every `AspectKind.values` |
| `a separation between the orbs is no aspect` | 30, 45, 75, 105, 150 against 0 are null |
| `the first row that matches decides` | `{conjunction: 35, sextile: 30}`: 30 → conjunction. `{sextile: 20, square: 20}`: 75 → sextile. `{square: 20, trine: 20}`: 105 → square. `{trine: 40, opposition: 40}`: 150 → trine |
| `a given orb replaces only its own row` | `{sextile: 1}`: 60.5 → sextile, 62 → null, 96 → square |
| `an orb of 0 accepts the exact angle only` | `{square: 0}`: 90 → square, `step(90, 1)` and `step(90, -1)` → null |
| `a negative or non-finite orb is refused` | for -1, NaN, infinity as `{opposition: bad}`: `aspectBetween(0, 0, orbs: …)` and `findAspects({}, orbs: …)` `throwsArgumentError` |
| `a non-finite longitude is refused` | `aspectBetween(double.nan, 0)` and `aspectBetween(0, double.infinity)` `throwsArgumentError` |

`findAspects` tests:

| Test name | Assertions |
|---|---|
| `reports each pair once, in Body order` | `chart({sun: 10, moon: 130, mars: 100, jupiter: 190, node: 10})` equals `[(sun, moon, trine), (sun, mars, square), (sun, jupiter, opposition), (moon, jupiter, sextile), (mars, jupiter, square)]` as `Aspect`s |
| `the node never takes part` | all 11 bodies at 0°: 45 aspects, none with `Body.node` as `first` or `second` |
| `one aspect per pair when every row matches` | the ten physical bodies at `index * 17`, every orb 180: 45 aspects, 45 distinct `(first, second)`, all conjunction |
| `does not depend on the map's order` | `chart({pluto: 90, sun: 0})` equals `[Aspect(sun, pluto, square)]` |
| `takes the caller's orbs` | `{sun: 0, moon: 11}`: empty by default; `[conjunction]` with `{conjunction: 12}` |
| `reports only the bodies it is given` | an empty map and one body give `[]`; two bodies with no aspect give `[]` |
| `returns an unmodifiable list` | `result.clear()` `throwsUnsupportedError` |

- [ ] **Step 3:** In `packages/astro_core`: `dart test test/aspects`. Expected: FAIL to compile.
- [ ] **Step 4: Implement** the two files and export them from `astro_core.dart` (alphabetically, beside `aspect_kind.dart`).
  - `find_aspects.dart`: a private `_checkOrbs` throwing `ArgumentError` unless every value is finite and `>= 0`, called by both functions (by `findAspects` before any pair). `aspectBetween` returns the first of `AspectKind.values` with `(apart - kind.angle).abs() <= (orbs[kind] ?? kind.defaultOrb)`, else null. `findAspects` pairs the given non-node bodies in `Body.values` order and returns an unmodifiable list.
  - Docs: the rule is applied to the stored numbers with no added tolerance; a missing orb is the table's; a body not in the map is not reported on; throws `ArgumentError` for a non-finite longitude (from `degreesApart`) and for a refused orb.
- [ ] **Step 5:** In `packages/astro_core`: `dart test test/aspects test/ephemeris/angles_test.dart`, then the whole package: `dart test`. Expected: PASS.
- [ ] **Step 6: Mutation proof.** In `packages/astro_core`, first `git add lib/astro_core.dart lib/src/aspects/aspect.dart lib/src/aspects/find_aspects.dart test/aspects/aspect_test.dart test/aspects/find_aspects_test.dart`, so a mutant shows in `git diff --stat` and `git checkout -- <path>` restores the implemented file from the index. One mutant at a time: edit, confirm with `git diff --stat`, run `dart test test/aspects`, expect FAIL, restore with `git checkout -- <that file>`. After the last one, `git diff --exit-code -- lib test` exits 0 and `dart test test/aspects` passes. Record the results in the commit body.
  - M1 `<=` → `<`; M2 `degreesApart` returns `d` unwrapped; M3 `aspectBetween` walks `AspectKind.values.reversed`; M4 the node filter removed; M5 sextile's default orb 4 → 5; M6 the caller's orbs ignored; M7 `degreesApart` returns `signedDegreesBetween(first, second).abs()`; M8 the orb check removed.
- [ ] **Step 7: Commit** `feat(ZOD-ASP-001): detect the aspects between body pairs`.

---

### Task 3: The colour of each aspect

**Files:** modify `packages/shared_ui/lib/src/theme/aspect_colors.dart`; create `packages/shared_ui/test/theme/aspect_color_mapping_test.dart`.

**Interfaces — consumes:** `AspectKind`; `sampleAspects(int)` in `test/theme/samples.dart`. **Produces:** `Color AspectColors.colorFor(AspectKind kind)`.

- [ ] **Step 1: Write the failing test** `'each aspect takes its design colour'`: with `final colors = sampleAspects(1);`, `[for (final k in AspectKind.values) colors.colorFor(k)]` equals `[colors.conj, colors.soft, colors.hard, colors.soft, colors.hard]`; and `{colors.conj, colors.soft, colors.hard}` has length 3, so the check can tell them apart.
- [ ] **Step 2:** In `packages/shared_ui`: `flutter test test/theme/aspect_color_mapping_test.dart`. Expected: FAIL (`colorFor` undefined).
- [ ] **Step 3: Implement** `colorFor` as an exhaustive `switch`, with no default arm, so a new kind fails to compile.
- [ ] **Step 4:** The same test, then `flutter test` for the whole package. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-ASP-001): map each aspect to its design colour`.

---

### Task 4: Verification, review and records

- [ ] **Step 1: Independent review** of the whole branch by a fresh reviewer (superpowers:requesting-code-review); fix important findings test-first.
- [ ] **Step 2: Verify** (superpowers:verification-before-completion), one process at a time, recording counts and exit codes: `dart run melos run lint`; `dart test test/architecture` (root); `dart run melos exec --concurrency=1 --dir-exists=test --no-flutter -- dart test`; `dart run melos exec --concurrency=1 --dir-exists=test --flutter -- flutter test`. If a run is interrupted, rerun only what did not run, one package at a time.
- [ ] **Step 3: Records.**
  - Task file: tick criteria 2 and 3; leave criterion 1 open, naming ZOD-TST-009; set the status to In Progress and mirror it in `TASKS.md`.
  - A dated note in each of:
    - ZOD-TST-009: the API; the edges in `test/aspects/find_aspects_test.dart` are this task's own tests; the suite in `test/accuracy/` takes literal values from the spec, loops per row, fails when a row has no case, and closes ZOD-ASP-001 criterion 1. Build boundary pairs whose separation is exact in doubles (one body at 0°, or whole degrees such as 358° and edge − 2); an arbitrary decimal pair on an edge can fall outside. Conjunction −8° and opposition +8° are not reachable separations (Δ is in `[0, 180]`); they give the same Δ as the reachable edges. It may start once ZOD-ASP-001's implementation, host tests and independent code review have passed (its other dependencies still apply).
    - ZOD-ASP-002: pass `orbs` to `findAspects`; a missing key is the default; set the orb limits there. It may start once ZOD-ASP-001's implementation, host tests and independent code review have passed (its other dependencies still apply).
    - ZOD-WHL-007: build the map from the `EphemerisSuccess` results of `EphemerisPort.position` for the visible bodies, and call `findAspects`; use `AspectColors.colorFor`; a body whose position failed is absent from the result, so show the failure; check criterion 3's boundary cases with pairs whose separation is exact in doubles. It may start once ZOD-ASP-001's implementation, host tests and independent code review have passed (its other dependencies still apply).
    - ZOD-WHL-008: `AspectColors.colorFor`.
  - `PROGRESS.md`:
    - Current Task, verification, Git State, Next Recommended Task.
    - A Technical Decisions entry "ZOD-ASP-001 decisions (<date>)": `degreesApart` and the amendment to the "Degree crossings" convention; criterion 1 and the start condition for ZOD-TST-009, ZOD-ASP-002 and ZOD-WHL-007. Impacted: ZOD-ASP-002, ZOD-TST-009, ZOD-WHL-007, ZOD-WHL-008.
    - Under Architecture Conventions a short "Aspects (established in ZOD-ASP-001)" entry (use `findAspects` / `aspectBetween` / `colorFor`, never recompute), and add to the "Degree crossings" angle line: "For the separation that decides an aspect (Δ), use `degreesApart`, which takes the direct difference and is the same in either argument order. The crossing code's step and tolerance checks keep `signedDegreesBetween(…).abs()`. The test-code exceptions above still apply."
- [ ] **Step 4: Commit** `docs(ZOD-ASP-001): record verification`, push, open the PR into `main`, record its link (workflow Section 8).

---

## Plan review

### Round 1 (2026-12-01): needs user decision

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The mutation proof could not restore untracked files, so a mutant could be committed | Applied: Task 2 Step 6 stages the files first and ends with a clean-diff check |
| I1 | Important | No Technical Decisions record in Task 4 | Applied |
| I2 | Important | The effect of "no tolerance" was neither stated nor handed on | Applied: Decisions, and the ZOD-TST-009 and ZOD-WHL-007 notes |
| M1 | Minor | The port does not return a map of positions | Applied |
| M2 | Minor | "Rounds at most once" holds only for inputs in `[0, 360)` | Applied: Decisions and Task 1 |
| M3 | Minor | The convention sentence overstated what `degreesApart` is | Applied |
| M4 | Minor | No non-finite longitude case for `aspectBetween`; weak inequality test | Applied |
| M5 | Minor | Missing directories, a doc sentence, an incomplete fallback | Applied |
| U1 | Decision | Add `degreesApart` and amend the convention | Decided: add it (in Decisions) |
| U2 | Decision | How criterion 1 closes and what may start | Decided: tasks stay separate (in Decisions) |

### Round 2 (2026-12-01): approve after corrections

Round 1's findings are resolved; M3's wording was replaced (R2-I1).

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-I1 | Important | "The one place that computes an unsigned separation" contradicts the crossing code's `signedDegreesBetween(…).abs()` checks | Applied: Decisions and the convention sentence in Task 4 are limited to the aspect separation |
| R2-M1 | Minor | "The condition in Decisions" means nothing inside another task file | Applied: the three notes state the condition |

Open items: none.
