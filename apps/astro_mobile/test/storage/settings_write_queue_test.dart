// ZOD-DAT-010: one ordered queue for every settings write, which can be held
// while "Delete all data" runs so no write lands after the clear.
import 'dart:async';

import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_storage/shared_storage.dart';

void main() {
  test('writes run one after another, in the order they were queued', () async {
    final queue = SettingsWriteQueue();
    final log = <String>[];
    final gate = Completer<void>();
    queue.enqueue(() async {
      await gate.future;
      log.add('slow');
    });
    queue.enqueue(() async => log.add('fast'));
    await Future<void>.delayed(Duration.zero);
    expect(log, isEmpty);
    gate.complete();
    await queue.hold();
    expect(log, ['slow', 'fast']);
  });

  test('hold waits for the writes in flight, then holds later ones', () async {
    final queue = SettingsWriteQueue();
    final log = <String>[];
    final gate = Completer<void>();
    queue.enqueue(() async {
      await gate.future;
      log.add('before');
    });
    final held = queue.hold();
    queue.enqueue(() async => log.add('during'));
    gate.complete();
    await held;
    expect(log, ['before'], reason: 'the write queued during the hold waits');
    queue.release(discard: false);
    await queue.idle();
    expect(log, ['before', 'during']);
  });

  test('release with discard drops what was held and never runs it', () async {
    final queue = SettingsWriteQueue();
    final log = <String>[];
    await queue.hold();
    queue.enqueue(() async => log.add('a'));
    queue.enqueue(() async => log.add('b'));
    queue.release(discard: true);
    await queue.idle();
    expect(log, isEmpty);
    queue.enqueue(() async => log.add('after'));
    await queue.idle();
    expect(log, ['after'], reason: 'the queue works normally after a release');
  });

  test('release without discard runs what was held, in order', () async {
    final queue = SettingsWriteQueue();
    final log = <String>[];
    await queue.hold();
    queue.enqueue(() async => log.add('a'));
    queue.enqueue(() async => log.add('b'));
    queue.release(discard: false);
    await queue.idle();
    expect(log, ['a', 'b']);
  });

  test('a storage failure is swallowed and later writes still run', () async {
    final queue = SettingsWriteQueue();
    final log = <String>[];
    queue.enqueue(
      () async => throw StorageException(StorageFailureKind.full, 'x'),
    );
    queue.enqueue(() async => log.add('next'));
    await queue.idle();
    expect(log, ['next']);
  });

  test('a bug goes to the zone and later writes still run', () async {
    final errors = <Object>[];
    final queue = SettingsWriteQueue();
    final log = <String>[];
    await runZonedGuarded(() async {
      queue.enqueue(() async => throw StateError('bug'));
      queue.enqueue(() async => log.add('next'));
      await queue.idle();
    }, (e, _) => errors.add(e));
    expect(errors.single, isA<StateError>());
    expect(log, ['next']);
  });

  test('flushHeld runs what was held but keeps the hold', () async {
    final queue = SettingsWriteQueue();
    final log = <String>[];
    await queue.hold();
    queue.enqueue(() async => log.add('first'));
    queue.flushHeld();
    await queue.idle();
    expect(log, ['first']);
    // Still held: a later write waits, and a second hold is still a bug.
    queue.enqueue(() async => log.add('later'));
    await queue.idle();
    expect(log, ['first']);
    expect(queue.hold, throwsStateError);
    queue.release(discard: true);
    await queue.idle();
    expect(log, ['first'], reason: 'the later write was discarded');
  });

  test('hold twice is a bug', () async {
    final queue = SettingsWriteQueue();
    await queue.hold();
    expect(queue.hold, throwsStateError);
  });
}
