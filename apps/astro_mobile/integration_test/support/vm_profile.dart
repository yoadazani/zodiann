// A sampling-profiler helper for the profile investigations: connects to the
// app's own VM service and prints the functions with the most samples.
import 'dart:developer' as developer;
import 'dart:isolate' show Isolate;

import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart' as vms;
import 'package:vm_service/vm_service_io.dart';

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

late vms.VmService _vm;
vms.VmService get profilerVm => _vm;
late String _isolateId;
var _periodMicros = 1000;

Future<void> connectProfiler() async {
  final info = await developer.Service.controlWebServer(enable: true);
  final uri = info.serverWebSocketUri;
  expect(uri, isNotNull, reason: 'the VM service did not start');
  _vm = await vmServiceConnectUri(uri.toString());
  _isolateId = developer.Service.getIsolateId(Isolate.current)!;
  for (final (flag, value) in [
    ('profiler', 'true'),
    ('profile_period', '250'),
  ]) {
    try {
      final r = await _vm.setFlag(flag, value);
      _print('PROF setFlag $flag ${r.runtimeType}');
    } on Object catch (e) {
      _print('PROF setFlag $flag failed: $e');
    }
  }
  final flags = await _vm.getFlagList();
  final period = flags.flags?.firstWhere(
    (f) => f.name == 'profile_period',
    orElse: () => vms.Flag(),
  );
  _print('PROF profile_period=${period?.valueAsString}');
  _periodMicros = int.tryParse(period?.valueAsString ?? '') ?? 1000;
}

String _nameOf(vms.ProfileFunction f) {
  final fn = f.function;
  if (fn is vms.FuncRef) {
    final owner = fn.owner;
    final ownerName = owner is vms.ClassRef
        ? owner.name
        : owner is vms.LibraryRef
        ? owner.uri?.split('/').last
        : owner is vms.FuncRef
        ? owner.name
        : null;
    return '${ownerName ?? '?'}.${fn.name}';
  }
  if (fn is vms.NativeFunction) return 'native ${fn.name}';
  return '$fn';
}

Future<int> profilerNow() async => (await _vm.getVMTimelineMicros()).timestamp!;

/// Runs [action] and prints the top functions by inclusive and exclusive time
/// of the samples taken meanwhile.
Future<void> sampled(String scenario, Future<void> Function() action) async {
  final t0 = await profilerNow();
  await action();
  final t1 = await profilerNow();
  final cpu = await _vm.getCpuSamples(_isolateId, t0, t1 - t0);
  final functions = cpu.functions!;
  final names = [for (final f in functions) _nameOf(f)];
  final inclusive = <int, int>{};
  final exclusive = <int, int>{};
  final samples = cpu.samples ?? const <vms.CpuSample>[];
  for (final s in samples) {
    final stack = s.stack ?? const <int>[];
    if (stack.isEmpty) continue;
    exclusive.update(stack.first, (v) => v + 1, ifAbsent: () => 1);
    for (final i in stack.toSet()) {
      inclusive.update(i, (v) => v + 1, ifAbsent: () => 1);
    }
  }
  final period = (cpu.samplePeriod ?? _periodMicros) / 1000;
  _print(
    'PROF $scenario window_ms=${(t1 - t0) / 1000} samples=${samples.length} period_ms=$period',
  );
  void top(String kind, Map<int, int> ticks, int count) {
    final order = ticks.keys.toList()
      ..sort((a, b) => ticks[b]!.compareTo(ticks[a]!));
    for (final i in order.take(count)) {
      _print(
        'PROF $scenario $kind ${(ticks[i]! * period).toStringAsFixed(0)}ms ${names[i]}',
      );
    }
  }

  top('incl', inclusive, 45);
  top('excl', exclusive, 14);
}
