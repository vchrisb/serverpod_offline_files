import 'dart:async';
import 'dart:collection';

import 'package:serverpod/serverpod.dart';
import 'package:serverpod_offline_files_server/src/generated/protocol.dart';
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' show OfflineSyncSpace;

/// Whether [space] is there. It can be deleted right after, unless [withOfflineFilesSpace] prevents it.
Future<bool> offlineFilesSpaceExists(Session session, UuidValue space) async =>
    await OfflineSyncSpace.db.findFirstRow(session, where: (t) => t.uuidSpaceId.equals(space)) != null;

/// Runs [action], which may begin a sync transaction, and keeps [space] from being deleted until it
/// ends. Refuses a space that is not there, as the sync transaction would create it.
///
/// This takes a transaction of its own, next to the one of [action]. Only so many run at once that
/// the pool has connections left for [action], and only one for each space: the others would wait for
/// its lock anyway, and hold up other spaces. A pool of less than 3 has no connection to spare: there,
/// the space is only checked before.
Future<T> withOfflineFilesSpace<T>(Session session, UuidValue space, Future<T> Function() action) async {
  final guards = _guards[session.serverpod] ??= _Guards(_guardsOf(session.serverpod));
  if (guards.isEmpty) {
    if (!await offlineFilesSpaceExists(session, space)) throw _noSpace();
    return action();
  }
  return guards.run(
    space,
    () => session.db.transaction((guard) async {
      // Someone who writes in the space and then deletes it in one transaction can wait for this one,
      // while [action] waits for them. The database cannot see that, so it ends this one after a while.
      await session.db.unsafeExecute(
        "SET LOCAL idle_in_transaction_session_timeout = '1min'",
        transaction: guard,
      );
      final row = await OfflineSyncSpace.db.findFirstRow(
        session,
        where: (t) => t.uuidSpaceId.equals(space),
        transaction: guard,
        // Goes along with the lock of the sync transaction, but not with a deletion.
        lockMode: LockMode.forKeyShare,
      );
      if (row == null) throw _noSpace();
      return action();
    }),
  );
}

OfflineFilesException _noSpace() => OfflineFilesException(problem: OfflineFilesProblem.notSynchronized);

/// Each needs a connection for itself and one for its action, and one of them all may need a third,
/// for a storage in the database.
int _guardsOf(Serverpod pod) =>
    ((pod.config.database?.maxConnectionCount ?? DatabaseConfig.defaultMaxConnectionCount) - 1) ~/ 2;

final _guards = Expando<_Guards>('offlineFilesSpaces');

/// The guards of a server that run or wait.
class _Guards {
  _Guards(int count) : isEmpty = count <= 0, _all = _Slots(count);

  final bool isEmpty;
  final _Slots _all;
  final Map<UuidValue, _Slots> _spaces = {};

  Future<T> run<T>(UuidValue space, Future<T> Function() action) async {
    final queue = _spaces[space] ??= _Slots(1);
    try {
      return await queue.run(() => _all.run(action));
    } finally {
      if (queue.isIdle && identical(_spaces[space], queue)) _spaces.remove(space);
    }
  }
}

/// Lets a limited number of actions run at once, in the order they came.
class _Slots {
  _Slots(this._count) : _free = _count;

  final int _count;
  int _free;
  final Queue<Completer<void>> _waiting = Queue();

  bool get isIdle => _free == _count;

  Future<T> run<T>(Future<T> Function() action) async {
    if (_free > 0) {
      _free--;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    try {
      return await action();
    } finally {
      // Hands the slot over, or gives it back.
      if (_waiting.isEmpty) {
        _free++;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }
}
