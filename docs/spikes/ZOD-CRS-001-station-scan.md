# ZOD-CRS-001: Swiss Ephemeris speed, stations and time steps

2026-11-28. Measurements for the segment-splitting design. **Host build** of the
vendored Swiss Ephemeris (`native/swisseph/upstream`, nine `SWEOBJ` sources,
TDM-GCC 5.1.0, `-O2 -DTLSOFF`) with the packaged `sepl_18.se1` / `semo_18.se1`.
Every sample was checked to come from the data files. Android and iOS were not
used. Nothing here changes the adapter or a threshold. The sources and raw
outputs are in `ZOD-CRS-001-station-scan/`.

Flags are the production ones, `SEFLG_SWIEPH | SEFLG_SPEED`, unless a table
says `NOGDEFL` (gravitational deflection off, for comparison only).

**Time axis.** `station_scan.c`, `conjunction_scan.c`, `neptune_flip.c` and
`second_rescan.c` call `swe_calc_ut` (the library's own delta T). From 1972 the
app uses leap seconds instead (`ZOD-EPH-002-time-scale.md`), so instants after
1972 differ from the app's by that convention gap. `step1972.c`, `time_steps.c`
and `mercury2023.c` use the app's conversion.

## Reproduce

```
U=native/swisseph/upstream
for f in swedate swehouse swejpl swemmoon swemplan sweph swephlib swecl swehel; do
  gcc -O2 -w -DTLSOFF -c $U/$f.c -o $f.o
done
gcc -O2 -w -DTLSOFF -I $U <program>.c *.o -o <program> -lm
./<program> packages/ephemeris_swiss/assets/ephe
```

Run times on the development machine: `station_scan` 40 min,
`conjunction_scan` 5 min, `second_rescan` 45 s, the others seconds.

## 1. Hourly scan, 1900-01-01 to 2101-01-01 (`station_scan.c`)

Speeds in degrees per day, acceleration in degrees per day squared. "Near-zero
acceleration" is the largest hourly `|Δv|/Δt` with both speeds below 10% of the
body's reference speed.

| Body | Max abs speed | Min speed | Speed sign changes | Same count with NOGDEFL | Min gap between changes (days) | Near-zero acceleration | Largest acceleration, any speed (NOGDEFL) | Max motion per hour (deg) |
|---|---|---|---|---|---|---|---|---|
| Sun | 1.01986 | +0.95294 | 0 | yes | - | - | 0.00067 (0.00067) | 0.0425 |
| Moon | 15.39572 | +11.76000 | 0 | yes | - | - | 0.515 (0.515) | 0.6415 |
| Mercury | 2.20274 | -1.38651 | 1266 | yes | 19.75 | 0.19699 | 0.228 (0.199) | 0.0918 |
| Venus | 1.25891 | -0.63276 | 252 | yes | 40.88 | 0.042446 | 0.0424 (0.0424) | 0.0525 |
| Mars | 0.79140 | -0.40113 | 188 | yes | 59.92 | 0.015133 | 0.0405 (0.0151) | 0.0330 |
| Jupiter | 0.24238 | -0.13657 | 368 | yes | 117.46 | 0.0035248 | 0.441 (0.0035) | 0.0101 |
| Saturn | 0.13301 | -0.08283 | 388 | yes | 133.63 | 0.0019164 | 0.463 (0.0019) | 0.0055 |
| Uranus | 0.06659 | -0.04393 | 398 | yes | 149.00 | 0.00097482 | 0.901 (0.00097) | 0.0028 |
| Neptune | 0.04235 | -0.02839 | 400 | yes | 156.38 | 0.00060297 | 0.574 (0.00060) | 0.0018 |
| Pluto | 0.04051 | -0.02827 | 400 | yes | 156.17 | 0.00062534 | 0.244 (0.00063) | 0.0017 |

Also, for both flag sets:

* No hour with equal speed signs at both ends in which the longitude moved
  against that sign.
* At every sign change, a one-minute scan of the two days either side finds
  exactly one sign change.
* The longitude at the zero of the speed and the true turning point of the
  longitude differ by at most 0.0011 arcseconds (Venus).

The large "any speed" accelerations of the production flags are the deflection
glitches near solar conjunction
(`ZOD-EPH-004-swiss-speed-reference.md`).

## 2. Solar conjunctions at one minute (`conjunction_scan.c`)

Every planet-Sun conjunction in longitude from 1900 to 2100, ±1.5 days.

| Body | Conjunctions | Sign flips | Lowest speed in direct windows | Largest change per minute |
|---|---|---|---|---|
| Mercury | 1267 | 0 | 1.5696 | 0.0469 |
| Venus | 251 | 0 | 1.2282 | 0.0016 |
| Mars | 95 | 0 | 0.6362 | 0.0004 |
| Jupiter | 184 | 0 | 0.2024 | 0.0059 |
| Saturn | 194 | 0 | 0.0909 | 0.0008 |
| Uranus | 198 | 0 | 0.0080 | 0.0236 |
| Neptune | 200 | **2** | **-0.000373** | 0.0036 |
| Pluto | 200 | 0 | 0.0075 | 0.0005 |

"Direct windows" excludes the inferior conjunctions of Mercury and Venus, where
the body is retrograde.

## 3. Uranus and Neptune at one second (`second_rescan.c`)

Every minute near a conjunction with a speed low enough to hide a flip (below
0.030 Uranus, 0.008 Neptune) was rescanned at one second: 222 minutes for
Uranus (no reversal, lowest speed 0.007574), 76 for Neptune (one reversal).
**This is the only reversal found for any body from 1900 to 2100 besides the
ordinary stations of section 1.** It is a sampled result: the bound between
samples rests on the measured change rates.

## 4. The Neptune reversal (`neptune_flip.c`)

* 1920-08-03T23:26:43Z to 23:36:14Z, about 9.5 minutes, lowest speed -0.000374.
* The **longitude itself** decreases for those minutes, by 0.0066 arcseconds in
  all; it is not only the reported speed.
* With `NOGDEFL` the speed is flat at 0.037061.
* Neptune is then about 41 arcseconds from the Sun's centre, behind the solar
  disc, so the effect comes from the library's deflection model.
* Longitude 131.26987 degrees: 971 arcseconds from the nearest whole degree, so
  no degree crossing is affected.
* 0.0066 arcseconds is below CRS-A3's 0.01.

## 5. Time-scale steps (`step1972.c`, `time_steps.c`)

At the 28 instants where TT as a function of UTC steps (1972-01-01 and the 27
later leap seconds), longitude one microsecond before and at the instant, ten
bodies:

* No jump contains a whole degree. The closest approach is 3.006 arcseconds
  (Uranus, 1994-07-01, jump 0.0016).
* Largest jumps at a leap second: Moon 0.63, Mercury 0.088, Venus 0.052, Sun
  0.042 arcseconds, forward in time.
* At 1972-01-01 TT goes **backward** 46 ms: the longitude jumps against the
  motion (Moon 0.027 arcseconds). No body is then within 176 arcseconds of a
  whole degree.

## 6. Mercury, April and May 2023 (`mercury2023.c`)

A retrograde loop for the tests, at the app's time conversion: stations at
2023-04-21T08:34:56Z (longitude 45.62131) and 2023-05-15T03:16:43Z (35.84978).
Degrees 36 to 45 are each crossed three times. These values come from the same
library as production, so they are **not** independent test expectations.

## Limits

Host build only; the same data files and sources as the app, a different
compiler. The scans are sampled. The astronomy-engine backup was not measured.

## 7. Independent station times from JPL Horizons

Retrieved 2026-11-28 (target body source DE441): `COMMAND=199`,
`CENTER=500@399`, `EPHEM_TYPE=OBSERVER`, `QUANTITIES=31`, `TIME_TYPE=UT`,
`ANG_FORMAT=DEG`, `EXTRA_PREC=YES`, `STEP_SIZE=1 h`, from 2023-04-20 20:00 to
04-21 20:00 and from 05-14 15:00 to 05-15 15:00. A least-squares cubic through
the 25 longitudes of each window (`fit_station.dart.txt`; run it as a `.dart`
file with both output files as arguments), zero of its derivative:

| Station | Instant (UTC) | Longitude | Largest residual |
|---|---|---|---|
| Turns retrograde | 2023-04-21T08:34:56Z | 45.621300 | 0.0015″ |
| Turns direct | 2023-05-15T03:16:43Z | 35.849769 | 0.0010″ |

Both instants equal section 6's to the second. These are the independent
expectations for the device test.

## 8. Station distances and full revolutions (`revolutions.c`)

A walk over 1900-01-01 to 2101-01-01 (library time axis; the Moon hourly, the
others every six hours; the node by the app's formula) that restarts at every
speed sign change and counts each completed 360 degrees since the restart.

| Body | Stations | Completed revolutions | Closest station longitude to a whole degree |
|---|---|---|---|
| Sun | 0 | 201 | n/a |
| Moon | 0 | 2687 | n/a |
| Mercury | 1266 | 0 | 1.1786″ (1923-01-20) |
| Venus | 252 | 125 | 3.3049″ |
| Mars | 188 | 93 | 21.0208″ |
| Jupiter | 368 | 0 | 3.9248″ |
| Saturn | 388 | 0 | 8.2130″ |
| Uranus | 398 | 0 | 2.2271″ |
| Neptune | 400 | 0 | 4.2775″ |
| Pluto | 400 | 0 | 14.5069″ |
| Node | 0 | 10 | n/a |

The Moon over 3,660 days from 2000-01-01: 133 completed revolutions, the last
partial one at 347.2 degrees.

* No station longitude is within 1.17″ of a whole degree, far beyond the
  0.0011″ gap of section 1.
* A station longitude is a property of the orbit, so the app's time conversion
  does not move it.
* Segments split only at stations would exceed one revolution for the Sun, the
  Moon, the node, Venus and Mars.
