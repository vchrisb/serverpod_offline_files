import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:serverpod_client/serverpod_client.dart';
import 'package:sqlite3/sqlite3.dart';

/// The files in a directory, each under its id. Next to a file added here lies an empty one that
/// says so until the server has confirmed it, and another one takes the place of a file removed here:
///
/// * `<id>.added`: its row may not be committed yet. Without a row at the next start, the file is
///   from a transaction that was rolled back.
/// * `<id>.pending`: its row was seen. Such a file is never deleted, even if the row disappears.
/// * `<id>.evicted`: its bytes were removed to save space, and are only downloaded again on request.
class FileStore {
  FileStore._(this._directory, this._lock);

  final Database _lock;

  final Directory _directory;
  final Set<UuidValue> _stored = {};
  final Set<UuidValue> _added = {};
  final Set<UuidValue> _pending = {};
  final Set<UuidValue> _evicted = {};
  var _parts = 0;

  /// The last change of a marker. They wait for each other, as several callers can note the same.
  Future<void> _marking = Future.value();

  /// Hold a transaction on a separate, empty SQLite file for the store's lifetime.
  /// Dart file locks alone allow multiple owners across isolates on Unix.
  static Future<FileStore> open(Directory directory) async {
    await directory.create(recursive: true);
    final lock = sqlite3.open(path.join(await directory.resolveSymbolicLinks(), '.offline-files.lock'));
    try {
      // No data is committed. Keep SQLite's rollback journal out of the store.
      lock.execute('PRAGMA journal_mode = MEMORY');
      lock.execute('BEGIN EXCLUSIVE');
      return FileStore._(directory, lock);
    } on SqliteException catch (error) {
      lock.close();
      if (error.resultCode == SqlError.SQLITE_BUSY || error.resultCode == SqlError.SQLITE_LOCKED) {
        throw StateError('The offline files directory is already open: ${directory.path}');
      }
      rethrow;
    }
  }

  /// Releases the directory, so that another store can open it.
  void close() => _lock.close();

  /// Recover only after taking ownership and reading the current database state.
  /// [isVisible] tells whether a row is there that is not hidden.
  Future<void> recover(
    Future<bool> Function(UuidValue id) hasRow, {
    required bool Function(UuidValue id) isVisible,
  }) async {
    await for (final entity in _directory.list()) {
      if (entity is! File) continue;
      final id = UuidValue.fromString(path.basenameWithoutExtension(entity.path));
      switch (path.extension(entity.path)) {
        case '' when id.isValid:
          _stored.add(id);
        case '.added' when id.isValid:
          _added.add(id);
        case '.pending' when id.isValid:
          _pending.add(id);
        case '.evicted' when id.isValid:
          _evicted.add(id);
        case '.part':
          await entity.delete();
      }
    }
    for (final id in {..._added}) {
      if (await hasRow(id)) {
        await markPending(id);
      } else {
        await discard(id);
      }
    }
    for (final id in {..._evicted}) {
      if (has(id) || !isVisible(id)) await _forgetEviction(id);
    }
  }

  /// Whether the bytes of [id] are here.
  bool has(UuidValue id) => _stored.contains(id);

  /// The files whose bytes are here.
  Set<UuidValue> get stored => _stored;

  /// Added here with a row, and not confirmed by the server.
  Set<UuidValue> get pending => _pending;

  /// Added here, and their rows not seen yet.
  Set<UuidValue> get added => _added;

  /// Whether [id] was added here, and its row not seen yet.
  bool isAdded(UuidValue id) => _added.contains(id);

  /// Whether the bytes of [id] were removed by [evict], and not downloaded since.
  bool isEvicted(UuidValue id) => _evicted.contains(id);

  /// Writes a new file completely, before its row.
  Future<void> add(UuidValue id, Uint8List bytes) async {
    await _file(id, '.added').create();
    _added.add(id);
    final part = newPart(id);
    try {
      await part.writeAsBytes(bytes, flush: true);
      await keep(id, part);
    } on Object {
      if (part.existsSync()) await part.delete();
      await discard(id);
      rethrow;
    }
  }

  /// The bytes, or null if they have disappeared.
  Future<Uint8List?> read(UuidValue id) async {
    try {
      return await _file(id).readAsBytes();
    } on PathNotFoundException {
      _stored.remove(id);
      return null;
    }
  }

  /// How long the file of [id] is, or null if it has disappeared.
  Future<int?> length(UuidValue id) async {
    try {
      return await _file(id).length();
    } on PathNotFoundException {
      _stored.remove(id);
      return null;
    }
  }

  /// To write a file into, which becomes the one of [id] with [keep].
  File newPart(UuidValue id) => _file(id, '.${_parts++}.part');

  /// Makes [part], once completely written, the file of [id].
  Future<void> keep(UuidValue id, File part) async {
    await part.rename(_file(id).path);
    _stored.add(id);
    if (_evicted.contains(id)) await _forgetEviction(id);
  }

  /// Notes that the row of [id] is committed, but the server has not confirmed the file.
  Future<void> markPending(UuidValue id) => _mark(() async {
    if (_pending.contains(id)) return;
    if (_added.contains(id)) {
      await _file(id, '.added').rename(_file(id, '.pending').path);
      _added.remove(id);
    } else {
      try {
        await _file(id, '.pending').create();
      } on FileSystemException {
        // As on a full device. It is noted until the end, and the check at the next start finds it again.
      }
    }
    _pending.add(id);
  });

  /// Notes that the server has the file of [id].
  Future<void> markConfirmed(UuidValue id) => _mark(() async {
    if (!_pending.contains(id)) return;
    try {
      await _file(id, '.pending').delete();
    } on PathNotFoundException {
      // It could not be created.
    }
    _pending.remove(id);
  });

  /// Removes a file whose row was never committed.
  Future<void> discard(UuidValue id) => _mark(() async {
    if (!_added.contains(id)) return;
    for (final extension in ['', '.added']) {
      final file = _file(id, extension);
      if (file.existsSync()) await file.delete();
    }
    _stored.remove(id);
    _added.remove(id);
  });

  /// Removes the bytes of [id] to save space, unless they may be the only ones. With [isNoted], it is
  /// remembered. Returns whether they were removed.
  Future<bool> evict(UuidValue id, {required bool isNoted}) => _mark(() async {
    if (!has(id) || _added.contains(id) || _pending.contains(id)) return false;
    try {
      await _file(id).delete();
    } on PathNotFoundException {
      // Something else was faster.
    }
    _stored.remove(id);
    if (isNoted) {
      _evicted.add(id);
      try {
        await _file(id, '.evicted').create();
      } on FileSystemException {
        // As on a full device. It is remembered until the end, and may be downloaded again after that.
      }
    }
    return true;
  });

  Future<void> _forgetEviction(UuidValue id) async {
    _evicted.remove(id);
    try {
      await _file(id, '.evicted').delete();
    } on PathNotFoundException {
      // It could not be created.
    }
  }

  Future<T> _mark<T>(Future<T> Function() change) {
    final result = _marking.then((_) => change());
    _marking = result.then((_) {}, onError: (_) {});
    return result;
  }

  File _file(UuidValue id, [String extension = '']) => File(path.join(_directory.path, '${id.uuid}$extension'));
}

extension on UuidValue {
  bool get isValid => Uuid.isValidUUID(fromString: uuid);
}
