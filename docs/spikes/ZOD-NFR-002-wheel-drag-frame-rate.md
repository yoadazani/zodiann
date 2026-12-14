# ZOD-NFR-002: wheel drag frame rate

Measured 2026-12-14. **The automated figures fail the pass rule** (plan `docs/plans/ZOD-NFR-002-wheel-drag-frame-rate.md`, D4). Drags by injected touch show skipped frames on the display. Both causes are now found: labels laid out on every frame (UI thread) and 348 separate tick draws (raster thread).

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, API 33, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625. Awake and kept on, battery saver off, no accessibility service (`semantics` false), battery 100 %.
- **Build:** profile, commit `cf9b9c7`, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/wheel_drag_performance_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`.
- **Rendering backend:** Impeller, OpenGL ES.
- **Load:** 11 body markers and 45 aspect chords, rotate-wheel mode, one revolution every 3 s on the inner disc's rim; 3 s warm-up, then three runs of 10 s.
- The installed `com.zodiann.app` had the same version and install times before and after.

## Figures (ms)

| | Run 1 | Run 2 | Run 3 | Limit |
|---|---|---|---|---|
| Frames | 565 | 557 | 575 | (600 at 60 Hz) |
| Build average / p90 | 12.2 / 15.0 | 12.2 / 15.1 | 12.0 / 14.7 | |
| **Build p99** | **20.4** | **22.8** | **19.0** | ≤ 16 |
| **Build worst** | **34.3** | **34.9** | 30.5 | ≤ 32 |
| Build over 16 ms (frames) | 26 | 38 | 17 | |
| Raster average / p90 | 12.8 / 14.4 | 12.9 / 14.6 | 12.7 / 13.9 | |
| **Raster p99** | **19.2** | **21.0** | **17.0** | ≤ 16 |
| **Raster worst** | 29.0 | 30.4 | **33.3** | ≤ 32 |
| Raster over 16 ms (frames) | 14 | 31 | 16 | |
| Worst frame interval | 50.0 | 41.6 | 33.5 | recorded only |
| Intervals over 25 ms | 34 | 45 | 26 | recorded only |

## Reading

- Every run fails on build p99 and raster p99.
- The averages, about 12 ms for each, leave little of the 16 ms budget on either thread.
- The frames missing from 600 (35, 43, 25) are close to the intervals over 25 ms (34, 45, 26): display frames were skipped during the drag. With build and raster both over budget in places, this is consistent with the app missing frames rather than the test failing to ask for them; it is not proven.
- The cause is examined below.

## Drags by injected touch

Build: `-t integration_test/support/full_load_app.dart`. A scratch helper injected one finger through Android's input service (as `adb shell input` does) at 120 moves a second, on a circle of 300 px radius about the wheel's centre: one turn in 6 s (slow) and in 1 s (fast). Frames on the display were counted with `dumpsys SurfaceFlinger --timestats` over 6 s in the middle of each drag, three runs each, with no profiler attached.

| | Slow 1 | Slow 2 | Slow 3 | Fast 1 | Fast 2 | Fast 3 |
|---|---|---|---|---|---|---|
| Frames shown | 339 | 337 | 339 | 303 | 318 | 308 |
| Shown late (over 17 ms after the previous) | 20 (6 %) | 24 (7 %) | 21 (6 %) | 58 (19 %) | 43 (14 %) | 50 (16 %) |

Nearly all late frames took 33 ms, one display frame skipped; a few took 50 ms.

**Baseline.** The same injector circling on the page below the wheel scrolls it up and down, with no wheel repaint in Dart: 0.8, 2.3, 1.7 % late (slow) and 2.8, 1.4, 1.7 % (fast); the longest interval was 50 ms. Impeller still draws the wheel and the top bar's blur on each of these frames. So some late frames come with this measurement itself, and the wheel drag's 6 to 19 % is well above them.

**What this does not show:** how a person perceives it. No tool here watches motion, and the feel under a real finger (lag) was not measured.

## Cause

From the Flutter VM service (the data DevTools shows): timeline and CPU samples during a 5 s slow and a 5 s fast drag. Profiling slows the app, so the shares matter here and the absolute times less. The timeline buffer kept about 4 s of each drag.

**UI thread.**

- Painting is most of each frame: about 10.7 ms of 13.4 ms on average. Layout is 2 to 3 ms; widget builds are under 0.4 ms each.
- About half of all UI samples are inside `WheelPainter.paint`.
- Inside it, **`TextPainter.layout` is 62 %**, and `TextPainter.paint` 10 %; creating and disposing paragraphs adds more. Every label (12 signs, 24 degree numbers, 11 body glyphs, 11 body degrees) is built, laid out and disposed **on every frame**, though only its position changes.
- `drawLine` (mostly the degree ticks, one call each) is 11 %.
- By layer: body markers 40 %, degree scale 38 %, sign ring 18 %, aspect chords 1 to 2 %.

**Raster thread.** About 12.9 ms a frame (encoding 11 ms), Impeller on OpenGL ES.

- Nine render passes a frame. One takes about 5.4 ms; the other eight about 2.7 ms together.
- Tested below (Rendering experiments). Suspected then: the extra passes come from the top bar's `BackdropFilter` blur (`zodiann_top_bar.dart`), the only one in the app, redone on every frame.
- Suspected then: the roughly 348 separate tick draw calls add to encoding.

**Ruled out:** semantics (off), widget rebuild cost, aspect chord drawing on the UI thread, the integration test harness as the source of the skipped frames (frames are late without it too).

## Rendering experiments

Temporary edits (below), never committed: **no blur** (the top bar without its `BackdropFilter`), **tick paths** (one path per tick class instead of 348 lines), and **both**. Each was built as the measurement test and as the drag build. One session on the same phone, battery 26 to 28 °C; the unchanged build was measured first and again last.

`FrameTiming`, three runs each, in ms (range over the runs):

| Build | UI average | UI p99 | UI worst | Raster average | Raster p99 | Raster worst |
|---|---|---|---|---|---|---|
| Unchanged, first | 12.8–13.0 | 21.0–24.1 | 25.0–30.8 | 13.2–13.5 | 18.3–23.5 | 24.2–34.1 |
| Unchanged, last | 12.3–12.6 | 19.4–21.7 | 23.1–26.4 | 12.9–13.1 | 19.3–20.5 | 24.8–27.8 |
| No blur | 12.1–12.4 | 18.4–22.2 | 28.4–68.8 | 11.7–11.9 | 16.5–20.1 | 27.9–66.6 |
| Tick paths | 11.1–11.2 | 16.8–19.3 | 25.8–36.2 | 8.3–8.5 | 11.7–13.2 | 15.5–22.2 |
| Both | 11.2–11.3 | 18.3–19.5 | 25.4–35.1 | 7.4–7.4 | 10.7–11.4 | 18.5–33.8 |

Frames shown late in wheel drags, % (three runs; screenshots showed every drag turned the wheel and left the page in place):

| Build | Slow | Fast | Longest gap |
|---|---|---|---|
| Unchanged | 14.0, 13.6, 15.0 | 25.4, 25.2, 30.3 | 50 ms |
| No blur | 2.6, 1.7, 1.1 | 5.6, 10.4, 9.4 | 33 ms |
| Tick paths | 1.7, 0.8, 1.4 | 6.8, 7.1, 9.4 | 33 ms |
| Both | 4.4, 2.3, 4.9 | 7.8, 8.4, 8.1 | 50 ms |

**Reading.**

- **The ticks are the main raster cost.** Batching them takes about 4.8 ms off each frame and brings raster p99 and worst within the limits in all three runs. It also takes about 1.5 ms off the UI thread.
- **The blur is a small cost:** about 1.5 ms alone, 1 ms on top of the tick change. Raster passes without removing it.
- **UI p99 still fails in every build**, as expected: the labels are unchanged.
- One no-blur run had a single frame of about 68 ms on both threads at once; its cause is unknown.
- The late-frame figures of a single build vary between sessions: the unchanged build gave 6–7 % slow and 14–19 % fast earlier the same day. They are comparable only within one session. Two other apps were writing to the system log continuously during this session; whether that costs frames was not checked.
- The late-frame order of "tick paths" and "both" contradicts their frame times; three runs are too few to rank them that way.

## Baseline for the late-frame limit

The same injector scrolling the page, with no wheel repaint in Dart, % late:

| Build | Slow | Fast |
|---|---|---|
| Unchanged, 10 runs | 2.3–3.7 (mean 3.0) | 0–2.0 (mean 0.6) |
| No blur, 3 runs | 0–0.3 | 0–0.6 |
| Tick paths, 3 runs | 0–0.3 | 0 |
| Both, 3 runs | 0.6–0.8 | 0–0.8 |

The unchanged build's baseline is not the floor of the method: every build with less raster work, whether the blur or the tick change, scrolled at no more than 0.8 % (18 runs, one session). The baseline therefore depends on the app's raster load, not on the method alone.

The temporary edits:

```diff
diff --git a/packages/shared_ui/lib/src/widgets/zodiann_top_bar.dart b/packages/shared_ui/lib/src/widgets/zodiann_top_bar.dart
--- a/packages/shared_ui/lib/src/widgets/zodiann_top_bar.dart
+++ b/packages/shared_ui/lib/src/widgets/zodiann_top_bar.dart
@@ -178,8 +178,7 @@ class ZodiannTopBar extends StatelessWidget implements PreferredSizeWidget {
                   : SystemUiOverlayStyle.light)
               .copyWith(statusBarColor: ZodiannStates.transparent),
       child: ClipRect(
-        child: BackdropFilter(
-          filter: ImageFilter.blur(sigmaX: _blurSigma, sigmaY: _blurSigma),
+        child: SizedBox(
           // Border-box, as kit.css: Container adds the 1 px bottom border to
           // its padding, so the row gets heightFor(width) − 1.
           child: Container(
```

```diff
diff --git a/packages/feature_wheel/lib/src/canvas/degree_scale_layer.dart b/packages/feature_wheel/lib/src/canvas/degree_scale_layer.dart
--- a/packages/feature_wheel/lib/src/canvas/degree_scale_layer.dart
+++ b/packages/feature_wheel/lib/src/canvas/degree_scale_layer.dart
@@ -1,4 +1,4 @@
-import 'dart:ui' show Offset, Paint, PaintingStyle, StrokeCap;
+import 'dart:ui' show Offset, Paint, PaintingStyle, Path, StrokeCap;
 
 import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;
 
@@ -87,6 +87,8 @@ final class DegreeScaleLayer implements WheelLayer {
     final pointer = context.pointerLongitude;
     final labelStyle = labelStyleOf(context);
 
+    final paths = <TickClass, Path>{};
+    final paints = <TickClass, Paint>{};
     for (final tick in degreeTicks()) {
       final (length, width, color) = switch (tick.tickClass) {
         TickClass.degree => (
@@ -99,19 +101,16 @@ final class DegreeScaleLayer implements WheelLayer {
       };
       final longitude = tick.degree.toDouble();
       // One Paint per line: a recording canvas keeps the object it was given.
-      context.canvas.drawLine(
-        g.offsetOf(longitude, p.tickInnerEdge, pointerLongitude: pointer),
-        g.offsetOf(
-          longitude,
-          p.tickInnerEdge - length,
-          pointerLongitude: pointer,
-        ),
-        Paint()
+      final from = g.offsetOf(longitude, p.tickInnerEdge, pointerLongitude: pointer);
+      final to = g.offsetOf(longitude, p.tickInnerEdge - length, pointerLongitude: pointer);
+      (paths[tick.tickClass] ??= Path())
+        ..moveTo(from.dx, from.dy)
+        ..lineTo(to.dx, to.dy);
+      paints[tick.tickClass] ??= Paint()
           ..style = PaintingStyle.stroke
           ..strokeCap = StrokeCap.butt
           ..strokeWidth = width * g.radius
-          ..color = color,
-      );
+          ..color = color;
 
       if (tick.tickClass != TickClass.ten) continue;
       final label = TextPainter(
@@ -134,5 +133,8 @@ final class DegreeScaleLayer implements WheelLayer {
       );
       label.dispose();
     }
+    for (final entry in paths.entries) {
+      context.canvas.drawPath(entry.value, paints[entry.key]!);
+    }
   }
 }
```

## Validation after the fixes

2026-12-14, commit `0b4c0a7` (labels laid out once; ticks as one path per class), Galaxy A51, profile builds, battery 25.5 to 26.1 °C, `semantics` false. **Result: NFR-P1's pass rule (plan D4 and D9) is not met.** Three conditions fail, each narrowly.

| Condition | Limit | Measured | Result |
|---|---|---|---|
| UI time p99, each of 3 runs | ≤ 16 ms | 15.1, 14.2, 13.2 | Pass |
| UI worst frame, each run | ≤ 32 ms | 19.0, 20.0, 15.7 | Pass |
| Raster time p99, each run | ≤ 16 ms | 15.6, **16.7**, 13.8 | **Fail** (run 2) |
| Raster worst frame, each run | ≤ 32 ms | **32.7**, 27.3, 23.1 | **Fail** (run 1) |
| Late frames, slow, median / worst of 5 | ≤ 2 % / ≤ 3 % | 0.3 / 0.6 | Pass |
| Late frames, fast, median / worst of 5 | ≤ 2 % / ≤ 3 % | 0.6 / 2.0 | Pass |
| Gaps over one skipped frame | none | slow: one **50 ms** gap (run 5); fast: none | **Fail** |
| Session baseline, median | ≤ 1 % | slow 0.3, fast 0 | Valid session |

UI average fell from about 12.5 to 7.8 ms and raster average from about 13 to 9.5 to 10.7 ms; late frames in wheel drags fell from 6 to 30 % to 0 to 2 %. The raster figures are higher than in the tick-path experiment (p99 11.7 to 13.2 ms); why was not investigated.

**Visual equivalence.** On the PC, 96 renders of the whole wheel (four sizes, both themes, English and Hebrew, six rotations) were byte-identical to the old code after the label change; after the tick change some pixels on tick edges differ by at most 10 of 255 levels. On the phone, old and new builds differ in 3 to 16 pixels of the screen (at most 30 levels) at rest and after three identical swipes, which left the wheel in the same position.

The product owner closed ZOD-NFR-002 on these figures, with the three misses standing.

## Not measured

The measured frames include the test binding's pointer overlay. Not measured: GPU time, the crossings table with rows, change-date drag, another phone, iOS, a release build, TalkBack on.
