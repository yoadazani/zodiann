import 'dart:io';

// Run from the repository root's apps/astro_mobile: dart run <this file> <out file>
import '../../../../../apps/astro_mobile/integration_test/support/frame_study_log.dart';

void main(List<String> a) {
  final out = StringBuffer();
  void p(String s) => out.writeln('12-28 15:00:00.000  1  1 I flutter : $s');
  const frame = 16667, base = 451696000000;
  final frames = <List<int>>[], times = <List<int>>[];
  var fn = 100; // gap at one place
  final n = 12200;
  for (var i = 0; i < n; i++) {
    if (i == 5000) fn += 1; // one unreported frame
    final v = base + i * frame;
    frames.add([fn++, v, 1500, 6000, v + 9000]);
    times.add([v + 40, 3000000 + i * frame]);
  }
  final windows = <String>[];
  final orders = ['IEI', 'EII', 'IIE'];
  var idx = 0;
  var t = 3000000;
  for (var b = 0; b < 19; b++) {
    final o = orders[b % 3];
    for (var k = 0; k < 3; k++) {
      final t0 = base + (t ~/ frame) * frame;
      windows.add(
        'XLS009S window ${idx++} block=$b cold=${b == 0 ? 1 : 0} order=$o slot=$k cond=${o[k]} t0=${t0 + 40} swCallUs=$t swEndUs=${t + 2000000} lastFrameAtEnd=${t0 + 2000040} exportMs=${o[k] == 'E' ? 900 : 0} bytes=${o[k] == 'E' ? 90000 : 0}',
      );
      t += 3500000;
    }
  }
  final fl = encodeLines('frames', frames), tl = encodeLines('ftimes', times);
  p(
    'XLS009S config mode=pilot blocks=18 seed=90009 windowUs=2000000 leadUs=20000 gapMs=1500 warmupMs=3000 exportsPerWindow=1 coldBlocks=1 scheduleBlocks=19 maxRecords=25 maxLineChars=900 frameFields=5',
  );
  windows.forEach(p);
  fl.forEach(p);
  tl.forEach(p);
  p(
    'XLS009S end frames=${frames.length} frameLines=${fl.length} framesCrc=${recordsChecksum(frames)} ftimes=${times.length} ftimeLines=${tl.length} ftimesCrc=${recordsChecksum(times)} windows=${windows.length} lateCallbacks=2 swTotalUs=$t',
  );
  File(a[0]).writeAsStringSync(out.toString());
  stdout.writeln(
    'frame lines ${fl.length}, ftime lines ${tl.length}, longest ${[...fl, ...tl].map((l) => l.length).reduce((x, y) => x > y ? x : y)}',
  );
}
