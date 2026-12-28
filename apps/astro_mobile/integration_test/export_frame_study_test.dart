// ZOD-XLS-009 frame-isolation study, PILOT recorder
// (docs/plans/ZOD-XLS-009-frame-isolation-test-plan.md, Task 2 and Task 3).
//
// It records and judges nothing. A continuous animation runs from the warm-up
// to the end of the launch; every FrameTiming and every frame time of the
// persistent frame callback is kept in memory. Blocks of three equal windows
// (one export, two idle) run in a seeded, balanced order with a plain-animation
// gap after each window. NOTHING is printed while blocks run: after the last
// block the animation stops, recording is switched off, the totals are taken,
// and only then are the records printed.
//
// Only the pilot mode exists here. Any other XLS009S_MODE (sensitivity,
// confirmatory) is refused: those runs are not authorised and not built.
//
// Lines (logcat tag `flutter`). The frames and ftimes lines are produced by
// support/frame_study_log.dart: each carries its chunk number, record count and
// checksum. Every printed line (also config, window and end) goes through
// `_emit`, which refuses a line past the length guard; the config, window and
// end lines carry no checksum, and a lost window line shows as a window count
// that differs from the end line's:
//   XLS009S config ...                       the parameters of the launch
//   XLS009S window <i> ...                   one per window
//   XLS009S frames <chunk> <n> <records> #c  FrameTiming records, each:
//                                            frameNumber, vsyncStart us,
//                                            build us, raster us, rasterFinish us
//   XLS009S ftimes <chunk> <n> <records> #c  persistent-frame-callback frame time
//                                            us and Stopwatch us
//   XLS009S end ...                          the totals taken BEFORE printing;
//                                            lateCallbacks counts frame callbacks
//                                            after recording stopped (read after
//                                            printing by design; not in the totals)
//
// Build (side-by-side application id only; never the installed app):
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true -t integration_test/export_frame_study_test.dart
import 'dart:io';
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

import 'support/frame_study_log.dart';
import 'support/frame_study_schedule.dart';

const _blocks = int.fromEnvironment('XLS009S_BLOCKS', defaultValue: 18);
const _seed = int.fromEnvironment('XLS009S_SEED', defaultValue: 90009);
const _mode = String.fromEnvironment('XLS009S_MODE', defaultValue: 'pilot');
const _warmupMillis = 3000;
const _drainMillis = 2000;
const _printPaceMillis = 3;

/// Prints one payload after checking it against the guard; a line past the
/// guard fails the run instead of being cut silently by the phone.
void _emit(String payload) {
  if (payload.length > maxLineChars) {
    throw StateError(
      'log line of ${payload.length} characters passes the guard',
    );
  }
  // ignore: avoid_print
  print(payload);
}

SquareSheetInput get _input => SquareSheetInput(
  mode: SquareMode.datetime,
  size: SquareConfig.maxSize,
  anchor: 46383.25,
);

/// One export as the app will do it: the bytes on the isolate, then the file,
/// deleted at once. Returns the byte count.
Future<int> _exportToFile() async {
  final exportedAt = DateTime.now().copyWith(isUtc: true);
  final bytes = await buildExportBytes(_input, exportedAt: exportedAt);
  final file = File(
    '${Directory.systemTemp.path}/xls009s_${bytes.length}.xlsx',
  );
  await file.writeAsBytes(bytes, flush: true);
  await file.delete();
  expect(bytes[0], 0x50); // 'P' of the ZIP signature
  expect(bytes[1], 0x4B); // 'K'
  return bytes.length;
}

/// A widget that draws every frame while it runs: a rotating solid box (the
/// workload of ZOD-XLS-009's earlier phone test).
class Spinner extends StatefulWidget {
  const Spinner({super.key});

  @override
  State<Spinner> createState() => SpinnerState();
}

class SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  void stop() => controller.stop();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RotationTransition(
          turns: controller,
          child: const SizedBox(
            width: 240,
            height: 240,
            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xFF1E88E5)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Window {
  _Window({
    required this.index,
    required this.block,
    required this.cold,
    required this.order,
    required this.slot,
    required this.export,
    required this.t0,
    required this.swCallUs,
  });

  final int index;
  final int block;
  final bool cold;
  final String order;
  final int slot;
  final bool export;
  final int t0;
  final int swCallUs;
  int swEndUs = 0;
  int lastFrameAtEnd = 0;
  int exportMs = 0;
  int bytes = 0;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'pilot: continuous animation, randomized blocks, one export per window',
    timeout: const Timeout(Duration(minutes: 20)),
    semanticsEnabled: false,
    (tester) async {
      if (_mode != 'pilot') {
        throw StateError(
          'XLS009S_MODE=$_mode is not built or authorised; only pilot exists.',
        );
      }
      // The cold block first (its order drawn with the seed), then the
      // analysed blocks, balanced.
      final analysed = blockOrders(blocks: _blocks, seed: _seed);
      final cold = blockOrders(blocks: 3, seed: _seed + 1).first;
      final schedule = [cold, ...analysed];

      // FrameTiming records: frameNumber, vsyncStart, build, raster, rasterFinish.
      final frames = <List<int>>[];
      // Persistent-callback records: frame time, Stopwatch.
      final times = <List<int>>[];
      final windows = <_Window>[];
      var recording = true;
      var lateCallbacks = 0;

      final clock = Stopwatch()..start();
      var lastFrameMicros = 0;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        lastFrameMicros = SchedulerBinding
            .instance
            .currentSystemFrameTimeStamp
            .inMicroseconds;
        if (recording) {
          times.add([lastFrameMicros, clock.elapsedMicroseconds]);
        } else {
          lateCallbacks++;
        }
      });
      void watch(List<FrameTiming> timings) {
        if (!recording) return;
        for (final t in timings) {
          frames.add([
            t.frameNumber,
            t.timestampInMicroseconds(FramePhase.vsyncStart),
            t.buildDuration.inMicroseconds,
            t.rasterDuration.inMicroseconds,
            t.timestampInMicroseconds(FramePhase.rasterFinish),
          ]);
        }
      }

      SchedulerBinding.instance.addTimingsCallback(watch);

      final spinner = GlobalKey<SpinnerState>();
      await tester.pumpWidget(Spinner(key: spinner));
      await Future<void>.delayed(const Duration(milliseconds: _warmupMillis));

      var index = 0;
      for (var b = 0; b < schedule.length; b++) {
        final order = schedule[b];
        for (var k = 0; k < order.length; k++) {
          final w = _Window(
            index: index++,
            block: b,
            cold: b == 0,
            order: orderName(order),
            slot: k,
            export: order[k] == Slot.export,
            t0: lastFrameMicros,
            swCallUs: clock.elapsedMicroseconds,
          );
          final since = Stopwatch()..start();
          if (w.export) {
            w.bytes = await _exportToFile();
            w.exportMs = since.elapsedMilliseconds;
          }
          final rest = windowMicros - since.elapsedMicroseconds;
          if (rest > 0) {
            await Future<void>.delayed(Duration(microseconds: rest));
          }
          w.swEndUs = clock.elapsedMicroseconds;
          w.lastFrameAtEnd = lastFrameMicros;
          windows.add(w);
          await Future<void>.delayed(const Duration(milliseconds: gapMillis));
        }
      }

      // The animation stops; the last timings arrive in batches. Then recording
      // is switched off and the totals are taken, BEFORE anything is printed.
      spinner.currentState!.stop();
      await Future<void>.delayed(const Duration(milliseconds: _drainMillis));
      recording = false;
      SchedulerBinding.instance.removeTimingsCallback(watch);
      final frameTotal = frames.length;
      final timeTotal = times.length;
      final frameSum = recordsChecksum(frames);
      final timeSum = recordsChecksum(times);
      final swTotalUs = clock.elapsedMicroseconds;

      final frameLines = encodeLines('frames', frames);
      final timeLines = encodeLines('ftimes', times);

      _emit(
        'XLS009S config mode=$_mode blocks=$_blocks seed=$_seed '
        'windowUs=$windowMicros leadUs=$leadMicros gapMs=$gapMillis '
        'warmupMs=$_warmupMillis exportsPerWindow=1 coldBlocks=1 '
        'scheduleBlocks=${schedule.length} maxRecords=$maxRecordsPerLine '
        'maxLineChars=$maxLineChars frameFields=5',
      );
      for (final w in windows) {
        _emit(
          'XLS009S window ${w.index} block=${w.block} cold=${w.cold ? 1 : 0} '
          'order=${w.order} slot=${w.slot} cond=${w.export ? 'E' : 'I'} '
          't0=${w.t0} swCallUs=${w.swCallUs} swEndUs=${w.swEndUs} '
          'lastFrameAtEnd=${w.lastFrameAtEnd} exportMs=${w.exportMs} '
          'bytes=${w.bytes}',
        );
        await Future<void>.delayed(
          const Duration(milliseconds: _printPaceMillis),
        );
      }
      for (final l in frameLines) {
        _emit(l);
        await Future<void>.delayed(
          const Duration(milliseconds: _printPaceMillis),
        );
      }
      for (final l in timeLines) {
        _emit(l);
        await Future<void>.delayed(
          const Duration(milliseconds: _printPaceMillis),
        );
      }
      _emit(
        'XLS009S end frames=$frameTotal frameLines=${frameLines.length} '
        'framesCrc=$frameSum ftimes=$timeTotal ftimeLines=${timeLines.length} '
        'ftimesCrc=$timeSum windows=${windows.length} '
        'lateCallbacks=$lateCallbacks swTotalUs=$swTotalUs',
      );
      expect(windows, hasLength(schedule.length * 3));
    },
  );
}
