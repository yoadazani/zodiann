# ZOD-XLS-009 phone measurement evidence

What this holds: the raw logcat output of every phone launch of `apps/astro_mobile/integration_test/export_budget_test.dart` (Galaxy A51, profile build, side-by-side application id), the two analysis scripts that read it, and their outputs. The conclusions are in `../ZOD-XLS-009-export-performance.md`; this directory is only the evidence behind its figures. Nothing here was edited after capture, and nothing was reconstructed.

## Layout

| path | content |
|---|---|
| `raw-logs/xls009_*.txt` | `adb logcat -s flutter` output, byte for byte as captured, CRLF line ends included (`.gitattributes` marks the directory `-text` so git does not normalise them; see also "Overlap" below) |
| `scripts/xls009_windows.js` | reads the raw logs, removes duplicate lines, pairs every export window with its idle window and prints one row per window with a pass flag for each condition |
| `scripts/xls009_agg.js` | reads the pairs the first script wrote and prints pass counts, original-gate results and pairwise comparisons |
| `results/xls009_all_windows.txt` | output of the first script (every window of every launch) |
| `results/xls009_aggregates.txt` | output of the second script |
| `results/pairs.json` | the pairs, as the first script wrote them |

Reproduce (from this directory, with Node; the scripts read the logs from the directory named by `TEMP` and write `pairs.json` to the one named by `SP`):

```
mkdir out
TEMP=$PWD/raw-logs SP=$PWD/out node scripts/xls009_windows.js > out/xls009_all_windows.txt
TEMP=$PWD/raw-logs SP=$PWD/out node scripts/xls009_agg.js > out/xls009_aggregates.txt
```

The outputs were reproduced from this copy and match `results/` exactly (the scripts split on `\r?\n`). The hashes below are of the log files as captured (CRLF) and of the scripts as written; the `results/` files are generated and are not hashed.

## Launches

The scripts number the launches `L1` to `L6` in order of their process id; the spike's own "launch 1, 2, 3" are L2, L3 and L6.

| ID | process id | where it is | what it ran | status |
|---|---|---|---|---|
| L1 | 28539 | `xls009_log.txt` | the first run of the test, an earlier version of it | **excluded from every figure** (below) |
| L2 | 29137 | `xls009_run2.txt` | time part (18 runs) and 3 export/idle pairs; spike "launch 1" | valid; window start before the fix |
| L3 | 29388 | `xls009_run3.txt` | the same build again; spike "launch 2" | valid; window start before the fix |
| L4 | 29880 | `xls009_diag.txt` | 6 pairs of the real export and 6 pairs of the CPU spin; time part skipped | valid; window start before the fix |
| L5 | 30241 | `xls009_diag2.txt` | 6 pairs of the real export and 6 pairs of the export without the file write; time part skipped | valid; window start before the fix |
| L6 | 30881 | `xls009_final.txt` | the whole test after the window-start fix: time part (18 runs) and 6 export/idle pairs; spike "launch 3" | valid; **the only launch with the corrected window start** |

### Build flags and test version of each launch

The flags below are what the logs imply and what was typed in the session; they were not written down at the time, and the exact test sources of L4 and L5 were not saved separately.

| ID | `--dart-define`s given to `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/export_budget_test.dart` | test source |
|---|---|---|
| L2, L3 | none (the defaults: 3 pairs, the real export only, time part included) | the file as committed in `ad903245` (no variants yet) |
| L4 | `XLS009_VARIANTS=export,spin`, `XLS009_PAIRS=6`, `XLS009_SKIP_TIME=true` | the working tree at the time (the `spin` variant), later committed in `97845c12` |
| L5 | `XLS009_VARIANTS=export,bytes`, `XLS009_PAIRS=6`, `XLS009_SKIP_TIME=true` | the working tree at the time (the `bytes` variant), later committed in `97845c12` |
| L6 | `XLS009_PAIRS=6` | the file as committed in `e7bda9d4` (the corrected window start) |
| L1 | not recorded | an earlier version that was never committed |

The 24 "real export" pairs of the spike are L2 (3) + L3 (3) + L4 export (6) + L5 export (6) + L6 (6). The 12 `spin` and `bytes` pairs are diagnostics and are never counted among the 24. The 54 time runs are 18 each from L2, L3 and L6.

## L1: why it is excluded

L1 was run before the test kept only the frames of each window. That version of the test was never committed. The reason it is excluded is a deviation from the plan, not its results:

- **the window (the deviation from the plan):** each window kept every frame from its start to the end of the 2 s wait that follows it, so its `frame_count` is 288 to 304 against 169 to 182 in every other launch, and its figures describe longer, different windows (the plan's window ends with the export; the timestamp filter was added afterwards);

Two more differences make it not comparable, though neither is a deviation from the plan:

- the animated widget was a rotating sweep-gradient, which is expensive for the raster thread (the solid box replaced it; the plan only says "a continuously rotating widget");
- the log was read with `adb logcat -d` (the method the plan's Task 3 step names), which lost lines: its time part and the first pair are missing, so only pairs 2 and 3 (4 lines) were kept.

The two pairs it did keep are in `results/xls009_all_windows.txt` under `L1`, so they can be seen; they are not in any count, and they are not comparable with the others because of the window length. Its figures were seen when the test was changed; the decision to change it was made on the configuration (windows and widget), and no gate had been judged.

## Overlap in the raw logs

The log-capturing processes of earlier launches kept running, so later launches also appear in the earlier files (for example, `xls009_run2.txt` holds L2, L3, L4 and L5). The scripts remove duplicate lines (identical text including the timestamp), so each window is counted once. `xls009_log.txt` is the only file with L1 and `xls009_final.txt` the only one with L6.

## Not here, and why

- **A throwaway tally script** used for the first aggregate tables. It was edited afterwards to read a single file and no longer reproduces them. Its numbers (the 18 real-export pairs of L2 to L5, and the `spin` and `bytes` pairs) are reproduced by the "before the window-start fix" and the variant sections of `results/xls009_aggregates.txt`.
- **Anything from a log that was lost:** L1's time part and first pair (see above). No figure of those exists.
- **Device identifiers:** none. The logs contain only the `flutter` tag; they were searched for the phone's serial and it does not appear. They do contain the addresses of local Dart VM service sessions of the runs (ephemeral ports of debug sessions that ended with the run).

## SHA-256 of the files as captured

```
e832dfc1d1f608b843cb3b9397393ad657038f7b7077eb869e5ead8c9dc7827e  raw-logs/xls009_diag.txt
947dd65609cbdf562b91fa8cadd102294c411e2c8967d838e8ae5fd6354ea701  raw-logs/xls009_diag2.txt
96d57f340da2f61f37fe21d927ed90bb00b230fa3f02d23599b01da69339d749  raw-logs/xls009_final.txt
db3d9843cf1c025ea7dc4ebdcc671105873443a84955551cc1e220a7dc7423c3  raw-logs/xls009_log.txt
771bd038ab05f2d4823657c342548101a352abb9a0d29f6afed2323871c7deb8  raw-logs/xls009_run2.txt
73fc0742cb87abf4c2605719e22f9a6733b79075f3bd0ea2610090dad1d3b325  raw-logs/xls009_run3.txt
194079d1c86375ce22be859c06909451855f24a575f0efc9de3c947d31f530ab  scripts/xls009_agg.js
50cf428062a110f8e9c08e0bd1fb762c243db53598b2a2dc38bbfe6fea05277c  scripts/xls009_windows.js
```
