# ZOD-TST-006: Astrolog cross-check (ACC-3)

ACC-3 (specification): "A comparison against Astrolog with identical settings (geocentric, tropical, the same node type). A gap above one arcsecond must be explained."

Plan: [`docs/plans/ZOD-TST-006-astrolog-cross-check.md`](../plans/ZOD-TST-006-astrolog-cross-check.md).

## 1. What ran

**Program.** Astrolog 8.00, the official Windows command-line archive `https://www.astrolog.org/ftp/ast80cli.zip`. It is GPL v2 and is not in this repository: only its output numbers, its switches and these hashes are. The site publishes no checksum, so these are the pin:

| File | SHA-256 |
|---|---|
| `ast80cli.zip` | `0f35b75b002a20aeea71554cc096f105febba5c73a7fa495b11a6b59af38d6d8` |
| `astrolog.exe` | `80b30f757434d2884a354e2ee12c1b56802816ef1e1613291e84027581d4c811` |
| `astrolog.as` | `682399329ce42e4f0f75218b7aaedb0705a3293f9f8133cf87c0dd2226b3469d` |
| `ephem/sepl_18.se1` | `20aa1c1d68d98895493aef8a4d67d596823309d55078f6d7a9bdbe0d0c7e8d80` |
| `ephem/semo_18.se1` | `1aca59fbd7f73d3882768a847890304261051c5ed965b952b4c9d7c5951833a4` |

**Instants.** The 64 instants of the shared date set (`reference_dates.json` version 2), each with the TT the app gives it (`jdTt` in `horizons_reference.json`).

**Switches** (`<jd>` is a Julian day):

| Run | Switches |
|---|---|
| matched (`<jdTt>`) | `-qj <jd> -Yz0 0 -sd =b0 =b1 _s _Yn _YT _YV _Yn0 -R0 -R Sun Moo Mer Ven Mar Jup Sat Ura Nep Plu Nor -v` |
| default (`<jdUt>`) | the same without `-Yz0 0`: Astrolog adds its own delta T |
| mean-equinox node (`<jdTt>`) | the matched run with `=Yn0` (nutation off) in place of `_Yn0` |

`_s` tropical, `_Yn` mean node, `_YT` apparent positions, `_YV` geocentric. `-sd =b0 =b1` prints decimal degrees with 11 decimals.

**Output.** `packages/astro_core/test/fixtures/astrolog_reference.json`, and its constant copy for the device test. To regenerate (Windows only), follow the header of `packages/ephemeris_swiss/tool/gen_astrolog_reference.dart`, then run `tool/gen_astrolog_copy.dart`. The generator refuses another file, an `ASTROLOG`, `ASTR*` or `SE_EPHE_PATH` environment variable, and a run that did not read its data files.

**A trap the generator guards against.** When Astrolog cannot read its data files it uses its built-in ephemeris and still exits 0. This was seen from a folder with a long path (it warns "Swiss Ephemeris file path longer than 255 characters") and from a folder without the files (no warning). So the program is run from a short folder, and every ten-body value is required to differ from a run without data files.

## 2. Results

**Matched time, ten bodies, worst difference from the app's `SwissEphemeris` adapter (arcseconds; limit 1).** CI: the vendored library compiled with GCC 15.2.0 on `windows-latest` (the same values as the local run with GCC 5.1.0). Device: Galaxy A51 (SM-A515F), Android 13, API 33, arm64-v8a, at `a910a5e`.

| Body | CI | Device | Astrolog against JPL Horizons |
|---|---|---|---|
| Sun | 0.0000017 | 0.0000017 | 0.243 |
| Moon | 0.0000252 | 0.0000252 | 0.243 |
| Mercury | 0.0000036 | 0.0000036 | 0.243 |
| Venus | 0.0000021 | 0.0000069 | 0.242 |
| Mars | 0.0000013 | 0.0000013 | 0.243 |
| Jupiter | 0.0000004 | 0.0000004 | 0.228 |
| Saturn | 0.0000002 | 0.0000002 | 0.252 |
| Uranus | 0.0000001 | 0.0000001 | 0.560 |
| Neptune | 0.0000001 | 0.0000001 | 0.198 |
| Pluto | 0.0000001 | 0.0000001 | 0.246 |

All 640 rows are within 1 arcsecond on both. The adapter asks the library in TT within 1e-8 days of `jdTt` from 1972, and in UT before 1972 such that UT plus delta T is within the same of `jdTt`.

## 3. Explained gaps

No tolerance was loosened. Every gap above 1 arcsecond belongs to one of these two causes, and a test checks each.

### (a) Astrolog's default time convention

Astrolog reads civil time as Universal Time and adds the library's delta T. From 1972 the app uses the published leap seconds instead ([ZOD-EPH-002](ZOD-EPH-002-time-scale.md)); beyond the leap-second table it holds the last offset, while the library forecasts delta T.

**Check** (`ephemeris_swiss/test/accuracy/astrolog_cross_check_test.dart`): at all 640 rows, default minus matched equals the body's speed times (library delta T minus the app's TT − UT) within 0.01 arcseconds; worst 0.000055 (Moon, 2100-12-31T23:59:59Z). So the whole default-run difference is the time convention.

**The 39 rows above 1 arcsecond**, default run minus the app, in arcseconds:

| Instant (UTC) | Moon | Mercury | Venus | Sun |
|---|---|---|---|---|
| 2040-01-01T00:00:00Z | 1.3001 | | | |
| 2045-01-01T00:00:00Z | 2.4353 | | | |
| 2049-05-11T00:00:00Z | 2.6502 | | | |
| 2050-01-01T00:00:00Z | 3.0344 | | | |
| 2055-01-01T00:00:00Z | 3.4563 | | | |
| 2060-01-01T00:00:00Z | 4.5154 | | | |
| 2061-07-28T18:30:00Z | 4.4816 | | | |
| 2065-01-01T00:00:00Z | 6.0016 | | | |
| 2070-01-01T00:00:00Z | 6.5195 | | | |
| 2075-01-01T00:00:00Z | 6.7346 | | | |
| 2080-01-01T00:00:00Z | 8.5636 | 1.0470 | | |
| 2085-01-01T00:00:00Z | 10.3811 | 1.0961 | | |
| 2090-01-01T00:00:00Z | 10.0254 | | 1.0260 | |
| 2095-01-01T00:00:00Z | 11.1831 | | 1.1302 | |
| 2099-12-31T23:59:59Z | 14.0108 | 1.6227 | 1.2026 | 1.0188 |
| 2100-01-01T00:00:00Z | 14.0108 | 1.6227 | 1.2026 | 1.0188 |
| 2100-01-01T12:00:00Z | 14.0349 | 1.6245 | 1.2021 | 1.0189 |
| 2100-07-01T00:00:00Z | 11.9460 | | | |
| 2100-12-31T00:00:00Z | 15.0208 | 1.4620 | 1.2804 | 1.0391 |
| 2100-12-31T23:59:59Z | 14.6963 | 1.4284 | 1.2805 | 1.0392 |

Rows: Moon 20, Mercury 7, Venus 7, Sun 5. The test pins this set, so a new or a vanished gap fails. Some rows lie close to the limit: just under it, Venus 2085 at 0.9156, Sun 2095 at 0.9231 and Sun 2100-07-01 at 0.9627; just over, among them the Sun at 1.0188 to 1.0189 (2099-12-31T23:59:59Z, 2100-01-01T00:00:00Z and 12:00:00Z) and Venus 2090 at 1.0260.

### (b) The lunar node

The app has the mean node only. Its formula (specification) is on the **mean** equinox of date, the frame confirmed in ZOD-TST-001 (D6). Astrolog's "mean node" includes nutation (the **true** equinox). At the 64 instants the app and Astrolog's matched run differ by 0.31 to 25.2 arcseconds, 60 of them by more than 1, in both directions.

The gap has two parts, each checked in `astro_core/test/accuracy/astrolog_reference_test.dart`:

| Part | Check | Measured worst |
|---|---|---|
| Astrolog without nutation is the library's mean node | within 0.001 arcseconds of `swiss_mean_node.json` | 0.0000018 |
| The specification's formula against it | within 0.01 degrees (36 arcseconds, the node tolerance of ZOD-TST-001) | 7.8 |
| The rest, Astrolog with minus without nutation, is nutation in longitude | within 1 arcsecond of a four-term series (Meeus, chapter 22) | 0.19 |

The default run's node differs from the matched run's by at most 0.054 arcseconds.

## 4. Limits

- **Not an independent check of the astronomy.** Astrolog bundles Swiss Ephemeris 2.10.03, the app's version, with data files based on the same JPL DE441. ACC-3 checks the app's settings, adapter, node and the times it asks at. ACC-1 (JPL Horizons) checks the astronomy.
- **Not a check of the time conversion.** The matched TT is the app's own (`test/horizons_reference_time_test.dart` checks it against Horizons). The 1-arcsecond limit alone resolves time only to about 2 seconds (the Moon moves about 0.5 arcseconds per second); the request-time test is what pins the time.
- The data files are different builds (Astrolog's generated 2026-04-14, the app's 2026-05-26, different bytes). In a one-off planning run, not repeated by any test, Astrolog printed the same longitudes with the app's two files as with its own at all 640 rows.
- CI compares the library compiled on the runner, not the Android build; the Android build, the FFI binding and the lock are compared only on a device. The node is compared in CI only.
- 64 instants only. iOS and the astronomy-engine backup are not covered.

## 5. A known difference, for the product

Astrology tools such as Astrolog show the mean node with nutation; the app shows the specification's mean-equinox formula. They can differ by up to 26.3 arcseconds (daily sweep 1900 to 2100, ZOD-TST-001 design section 7; 25.2 at these 64 instants), and near a degree boundary show a different degree. Nothing was changed and no task is opened (owner decision, 2026-12-01).
