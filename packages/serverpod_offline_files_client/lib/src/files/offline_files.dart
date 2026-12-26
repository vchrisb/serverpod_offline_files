import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:serverpod_client/serverpod_client.dart';
import 'package:serverpod_database/serverpod_database.dart' show Transaction;
import 'package:serverpod_offline_files_client/src/files/file_not_available_exception.dart';
import 'package:serverpod_offline_files_client/src/files/file_store.dart';
import 'package:serverpod_offline_files_client/src/files/offline_files_status.dart';
import 'package:serverpod_offline_files_client/src/files/offline_files_transport.dart';
import 'package:serverpod_offline_files_client/src/files/retry_delays.dart';
import 'package:serverpod_offline_files_client/src/protocol/protocol.dart';
import 'package:serverpod_offline_sync_client/serverpod_offline_sync_client.dart'
    show
        IncludeTombstonedRows,
        OfflineSyncClientExtension,
        OfflineSyncDatabaseSession,
        OfflineSyncOnMergeSuccess,
        OfflineSyncSpaceMember,
        OfflineSyncSubscription,
        OfflineSyncSpaceMembership,
        OfflineSyncSpaceRole,
        OfflineSyncSpaceRoleWriteAccess,
        SpaceUuidFilter;

/// Binds the generated module caller to the application's authenticated client.
extension OfflineFilesClientExtension on ServerpodClientShared {
  static final _clients = Expando<OfflineFilesClient>();

  /// The offline files of this client, always the same instance.
  OfflineFilesClient get offlineFiles => _clients[this] ??= OfflineFilesClient(this);
}

/// Opens the stores of files and coordinates their transfers with row sync.
class OfflineFilesClient {
  /// Use `client.offlineFiles` instead, which keeps one instance per client.
  OfflineFilesClient(this._client);

  final ServerpodClientShared _client;
  final _stores = Expando<Set<OfflineFiles>>();

  /// Sync rows once, then refresh every open store on this session, even if
  /// there were no merges. Transfers run independently of the row exchange.
  Future<void> syncOnce(
    OfflineSyncDatabaseSession session, {
    OfflineSyncOnMergeSuccess? onMergeSuccess,
  }) async {
    await _client.offlineSync.syncOnce(session, onMergeSuccess: onMergeSuccess);
    await Future.wait([for (final store in _stores[session] ?? const <OfflineFiles>{}) store.wake()]);
  }

  /// Keep rows in sync and retry transfers when their space makes progress.
  /// The caller owns the subscription and cancels it before closing the session.
  OfflineSyncSubscription syncContinuously(
    OfflineSyncDatabaseSession session, {
    OfflineSyncOnMergeSuccess? onMergeSuccess,
  }) {
    final stores = _stores[session] ??= {};
    for (final store in stores) {
      store._retry();
    }
    return _client.offlineSync.syncContinuously(
      session,
      onMergeSuccess: (event) async {
        await onMergeSuccess?.call(event);
        for (final store in stores) {
          if (store.space == event.spaceUuid) store._retryAfterMerge();
        }
      },
    );
  }

  /// Open one store per account and space. Use the same [userId] as createSyncSession.
  /// The directory must be private to this store. A second open throws [StateError].
  Future<OfflineFiles> open(
    OfflineSyncDatabaseSession session, {
    required UuidValue userId,
    required Directory directory,
    UuidValue? space,
    int concurrency = 3,
    bool eagerDownloads = true,
    RetryDelays? delays,
    OfflineFilesTransport? transport,
  }) async {
    if (concurrency < 1) throw ArgumentError.value(concurrency, 'concurrency');
    final owner = space ?? userId;
    final role = await OfflineSyncSpaceMembership.roleOf(session, userUuid: userId, spaceUuid: owner);
    if (role == null) {
      throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
    }
    final store = await FileStore.open(directory);
    OfflineFiles? opened;
    try {
      final rows = {
        for (final row in await OfflineFile.db.find(session, where: (t) => t.spaceEquals(owner))) row.id!: row,
      };
      await store.recover(
        (id) async => rows.containsKey(id) || await _wasInserted(session, userId, owner, id),
        isVisible: rows.containsKey,
      );
      final files = OfflineFiles._(
        session,
        userId,
        owner,
        role,
        eagerDownloads,
        store,
        transport ?? ServerpodOfflineFilesTransport(_client, space: space),
        stores: _stores[session] ??= {},
        concurrency: concurrency,
        delays: delays ?? RetryDelays(),
      ).._rows = rows;
      opened = files;
      files._rowsSubscription = session.db
          .watch<OfflineFile>(where: OfflineFile.t.spaceEquals(owner))
          .asyncMap(files._withRole)
          .listen(files._onRows);
      if (owner != userId) {
        // Role-only changes do not emit merge events or change file rows. Do not
        // filter with distinct(): [_refreshRole] may have applied a change that the
        // throttled watch skipped, and _onRole ignores repeated roles anyway.
        final t = OfflineSyncSpaceMember.t;
        files._membership = session.db
            .watch<OfflineSyncSpaceMember>(where: t.userUuid.equals(userId) & t.space.uuidSpaceId.equals(owner))
            .map((rows) => rows.singleOrNull?.role)
            .listen(files._onRole);
      }
      files._stores.add(files);
      files._sortAll();
      files._schedule();
      return files;
    } catch (_) {
      if (opened == null) {
        store.close();
      } else {
        await opened.close();
      }
      rethrow;
    }
  }
}

// A tombstone proves the insert committed even if the row disappeared before
// scheduling the first upload. Never feed hidden rows to the transfer scheduler.
Future<bool> _wasInserted(OfflineSyncDatabaseSession session, UuidValue user, UuidValue space, UuidValue id) async {
  final row = await OfflineFile.db.findFirstRow(
    session,
    where: (t) => t.id.equals(id) & t.spaceEquals(space) & t.includeHiddenRows,
  );
  if (row != null) return true;
  // Revoked memberships hide even tombstones. Defer cleanup until we have access.
  if (user != space && await OfflineSyncSpaceMembership.roleOf(session, userUuid: user, spaceUuid: space) == null) {
    throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
  }
  return false;
}

/// The files of one space on this device.
///
/// There is no queue: what is to be done follows from the rows, from the files on the device and from
/// what the server says, so it goes on after a restart. Use [OfflineFilesClient.syncOnce] or
/// [OfflineFilesClient.syncContinuously] to coordinate transfers with row sync.
class OfflineFiles {
  OfflineFiles._(
    this._session,
    this._userId,
    this.space,
    this._role,
    this._eagerDownloads,
    this._store,
    this._transport, {
    required this._stores,
    required this._concurrency,
    required this._delays,
  });

  final OfflineSyncDatabaseSession _session;
  final UuidValue _userId;

  /// The space of the files. The account's own has the id of the user.
  final UuidValue space;
  OfflineSyncSpaceRole? _role;
  final bool _eagerDownloads;
  final FileStore _store;
  final OfflineFilesTransport _transport;
  final Set<OfflineFiles> _stores;
  final int _concurrency;
  final RetryDelays _delays;

  /// By id.
  Map<UuidValue, OfflineFile> _rows = {};

  /// Unconfirmed copies, including those waiting for write access.
  ///
  /// This and the next three follow from the rows, the files and the role. [_sort] keeps them up to date,
  /// as looking at all files after each transfer would take long.
  final Set<UuidValue> _uploads = {};

  /// What to fetch without being asked, the newest first.
  final Set<UuidValue> _downloads = SplayTreeSet((a, b) => b.uuid.compareTo(a.uuid));

  /// Files that another device has not uploaded yet.
  final Set<UuidValue> _elsewhere = {};

  /// Files that only this device had, and whose bytes are missing or wrong.
  final Set<UuidValue> _lost = {};

  /// The transfers that run.
  final Map<UuidValue, Future<void>> _running = {};

  /// The files somebody reads, once for each. They are not evicted meanwhile.
  final List<UuidValue> _reading = [];

  /// Who waits for a file that is not here.
  final Map<UuidValue, Completer<void>> _requests = {};

  /// The files that failed for a reason of their own, and when to try them again.
  final Map<UuidValue, _Failure> _failures = {};

  /// Files whose bytes are not the right ones, or have disappeared. They count as missing until downloaded again.
  final Set<UuidValue> _broken = {};

  /// How often in a row the server could not be reached, and until when to leave it alone.
  int _disconnections = 0;
  DateTime? _pausedUntil;

  /// The same for downloads by themselves, while the device has no room for them.
  int _timesFull = 0;
  DateTime? _fullUntil;

  /// Check the whole cache once, then only blocked copies on a reader’s next wake.
  bool _isReconciled = false;
  bool _recheckPending = false;
  Future<void>? _reconciliation;

  /// Local operations that must finish before releasing the directory.
  final Set<Future<void>> _operations = {};
  Future<void>? _closingStore;

  Timer? _timer;
  StreamSubscription<List<OfflineFile>>? _rowsSubscription;
  StreamSubscription<OfflineSyncSpaceRole?>? _membership;
  bool _isClosed = false;

  /// Ends what waits for the server at the moment.
  final Set<void Function()> _waits = {};
  final StreamController<OfflineFilesStatus> _statusChanges = StreamController.broadcast();
  OfflineFilesStatus _status = const OfflineFilesStatus();

  /// What is still to be transferred now.
  OfflineFilesStatus get status => _status;

  /// Each change of [status], without the current one.
  Stream<OfflineFilesStatus> get statusChanges => _statusChanges.stream;

  /// Whether [read] needs no connection.
  bool isOnDevice(UuidValue id) => _store.has(id) && !_broken.contains(id);

  /// Adds a file: its bytes at once, and its row in [transaction], along with what refers to it. If
  /// that is rolled back, the bytes are removed at the next start.
  Future<OfflineFile> add(Uint8List bytes, {required String contentType, Transaction? transaction}) async {
    final file = await stage(bytes, contentType: contentType);
    await insert([file], transaction: transaction);
    return file;
  }

  /// Writes only the bytes of a file, for its row to follow with [insert]. *Why:* several large files
  /// would keep a transaction open for long.
  Future<OfflineFile> stage(Uint8List bytes, {required String contentType}) async {
    _checkOpen();
    if (!_role.canWrite) throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
    final id = const Uuid().v7obj();
    final digest = await _digestOf(bytes);
    _checkOpen();
    await _track(_store.add(id, bytes));
    _sort(id);
    return OfflineFile(id: id, contentType: contentType, byteSize: bytes.length, sha256: digest);
  }

  /// Adds the rows of files from [stage]. If supplied, [transaction] must
  /// target this store's space. Let an error roll back the transaction.
  Future<void> insert(List<OfflineFile> files, {Transaction? transaction}) async {
    _checkOpen();
    if (files.isEmpty) return;
    if (transaction != null) {
      final inserted = await OfflineFile.db.insert(_session, files, transaction: transaction);
      // One batch always lands in one space. The sync engine hides its local id.
      final row = await OfflineFile.db.findFirstRow(
        _session,
        where: (t) => t.id.equals(inserted.first.id!) & t.spaceEquals(space),
        transaction: transaction,
      );
      if (row == null) throw StateError('The transaction belongs to a different file space.');
      return;
    }
    await _session.db.transactionForUser(
      _userId,
      (tx) => OfflineFile.db.insert(_session, files, transaction: tx),
      spaceId: space,
    );
  }

  /// Removes the bytes of those of the [files] from [stage] that have no row.
  Future<void> discard(Iterable<OfflineFile> files) async {
    _checkOpen();
    for (final OfflineFile(:id) in files) {
      if (!await _wasInserted(_session, _userId, space, id!)) {
        _checkOpen();
        await _track(_store.discard(id));
        _sort(id);
      }
    }
  }

  /// The bytes of a file, which is downloaded first if needed. Throws a [FileNotAvailableException]
  /// if that fails.
  Future<Uint8List> read(UuidValue id) async {
    _checkOpen();
    _reading.add(id);
    try {
      return await _read(id);
    } finally {
      _reading.remove(id);
    }
  }

  Future<Uint8List> _read(UuidValue id) async {
    if (space != _userId) await _checkMembership();
    final cached = _broken.contains(id) ? null : await _store.read(id);
    if (_isClosed) throw FileNotAvailableException(id, 'closed');
    if (_role == null) throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
    if (cached != null) {
      if (cached.length == (_rows[id]?.byteSize ?? cached.length)) return cached;
      _broken.add(id);
    }
    _sort(id);
    final request = _requests.putIfAbsent(id, Completer.new);
    _schedule();
    await request.future;
    if (space != _userId) await _checkMembership();
    return await _store.read(id) ?? (throw FileNotAvailableException(id));
  }

  /// All files whose bytes take up space on this device. Also those that only this device has, and those
  /// whose row has disappeared, as after a cleanup on the server.
  Set<UuidValue> get localFiles => {..._store.stored};

  /// Removes the bytes of those of [ids] from this device that need not be here, to save space. Returns
  /// the ones it has removed.
  ///
  /// Never removes what may be the only copy. A file stays that is still to be uploaded, or that the
  /// server does not have when asked now, or that is being transferred or read. If the server cannot be asked,
  /// this throws and removes nothing. It need not be asked about files whose row has disappeared.
  ///
  /// The rows stay, and other devices keep their copies. A removed file is not downloaded by itself any
  /// more, but [read] fetches it again.
  Future<Set<UuidValue>> evict(Iterable<UuidValue> ids) async {
    _checkOpen();
    if (space != _userId) await _checkMembership();
    final candidates = ids.where(_canEvict).toSet();
    final withRow = candidates.where(_rows.containsKey).toSet();
    final Set<UuidValue> confirmed;
    try {
      confirmed = withRow.isEmpty ? const {} : await _unlessClosed(_transport.confirmed(withRow));
    } on _Closed {
      throw StateError('The files are closed');
    }
    if (_role == null) throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
    final evicted = <UuidValue>{};
    for (final id in candidates) {
      if (_isClosed) break;
      // Much can have happened since, also that a row has arrived.
      final hasRow = _rows.containsKey(id);
      if (!_canEvict(id) || hasRow && !confirmed.contains(id)) continue;
      final removal = _store.evict(id, isNoted: hasRow);
      await _track(removal);
      if (await removal) {
        evicted.add(id);
        _broken.remove(id);
      }
      _sort(id);
    }
    _schedule();
    return evicted;
  }

  bool _canEvict(UuidValue id) =>
      _store.has(id) &&
      !_store.isAdded(id) &&
      !_store.pending.contains(id) &&
      !_running.containsKey(id) &&
      !_reading.contains(id);

  Future<void> _refreshRole() async {
    final role = await OfflineSyncSpaceMembership.roleOf(_session, userUuid: _userId, spaceUuid: space);
    _onRole(role);
  }

  void _onRole(OfflineSyncSpaceRole? role) {
    if (_isClosed || role == _role) return;
    _role = role;
    _sortAll();
    _retry();
    if (role != null) return;
    for (final request in _requests.values) {
      request.completeError(OfflineFilesException(problem: OfflineFilesProblem.accessDenied));
    }
    _requests.clear();
  }

  Future<void> _checkMembership() async {
    await _refreshRole();
    _checkOpen();
    if (_role == null) throw OfflineFilesException(problem: OfflineFilesProblem.accessDenied);
  }

  /// Tries at once what waits after a failure. Once it has returned, [status] knows of all files whose
  /// rows are committed.
  Future<void> wake() async {
    if (_isClosed) return;
    await _track(_refresh());
    _retry();
  }

  Future<void> _track(Future<void> operation) async {
    _operations.add(operation);
    try {
      await operation;
    } finally {
      _operations.remove(operation);
    }
  }

  void _retry() {
    _fullUntil = null;
    for (final failure in _failures.values) {
      failure.retryAt = null;
    }
    _retryAfterMerge();
  }

  /// Tries at once only what an exchange of rows can help: there is a connection, and the server may have
  /// a missing row now. In a busy space, all others would hardly ever wait.
  void _retryAfterMerge() {
    if (_isClosed) return;
    // Another writer may have restored a missing server copy in the meantime.
    _recheckPending = _role == OfflineSyncSpaceRole.readOnly && _store.pending.isNotEmpty;
    _pausedUntil = null;
    for (final failure in _failures.values) {
      if (failure.error case OfflineFilesException(problem: OfflineFilesProblem.notSynchronized)) {
        failure.retryAt = null;
      }
    }
    _schedule();
  }

  Future<void> _refresh() async {
    _onRows(await _withRole(await OfflineFile.db.find(_session, where: (t) => t.spaceEquals(space))));
  }

  /// Learns the role after [rows] were read and before they are used. A revocation hides them, which
  /// must not look as if nothing were left to upload. A grant can also change without any of them.
  Future<List<OfflineFile>> _withRole(List<OfflineFile> rows) async {
    if (space != _userId && !_isClosed) await _track(_refreshRole());
    return rows;
  }

  /// Ends the transfers. The files and the database are not used any more once this has returned.
  Future<void> close() => _closingStore ??= _close();

  Future<void> _close() async {
    try {
      _stores.remove(this);
      _isClosed = true;
      for (final end in _waits) {
        end();
      }
      _waits.clear();
      _timer?.cancel();
      _transport.close();
      await _membership?.cancel();
      await _rowsSubscription?.cancel();
      await Future.wait([
        ..._running.values,
        ?_reconciliation,
        for (final operation in _operations) operation.then((_) {}, onError: (_) {}),
      ]);
      for (final MapEntry(key: id, value: request) in _requests.entries) {
        request.completeError(FileNotAvailableException(id, 'closed'));
      }
      _requests.clear();
      await _statusChanges.close();
    } finally {
      _store.close();
    }
  }

  void _checkOpen() {
    if (_isClosed) throw StateError('The files are closed');
  }

  void _onRows(List<OfflineFile> rows) {
    if (_isClosed) return;
    for (final row in rows) {
      // Another device has uploaded it: no reason to wait any longer.
      if (row.uploadedAt != null && _rows[row.id!]?.uploadedAt == null) _failures.remove(row.id);
    }
    _rows = {for (final row in rows) row.id!: row};
    _sortAll();
    _schedule();
  }

  /// Starts what can be done now.
  void _schedule() {
    if (_isClosed) return;
    final now = DateTime.now();
    final isPaused = _pausedUntil?.isAfter(now) ?? false;
    if (_role != null && !isPaused && (!_isReconciled || _recheckPending) && _reconciliation == null) {
      _reconciliation = _reconcile().whenComplete(() {
        _reconciliation = null;
        _schedule();
      });
    }
    while (_role != null && _running.length < _concurrency) {
      final (id, transfer) = _next(now, isPaused: isPaused) ?? (null, null);
      if (id == null || transfer == null) break;
      _running[id] = _run(id, transfer).whenComplete(() {
        _running.remove(id);
        _sort(id);
        _schedule();
      });
    }
    _setTimer(now);
    _updateStatus();
  }

  /// What someone waits for, then what only this device has, then the newest files. Of the last two,
  /// those that failed less often come first, so that a few that always fail do not hold up the others.
  (UuidValue, Future<void> Function(UuidValue id))? _next(DateTime now, {required bool isPaused}) {
    bool isFree(UuidValue id) => !_running.containsKey(id);
    for (final id in _requests.keys) {
      if (isFree(id)) return (id, _download);
    }
    if (isPaused) return null;
    bool isDue(UuidValue id) => isFree(id) && !(_failures[id]?.retryAt?.isAfter(now) ?? false);
    if (_role.canWrite) {
      UuidValue? next;
      for (final id in _uploads) {
        if (isDue(id) && (next == null || _attempts(id) < _attempts(next))) next = id;
        if (next != null && _attempts(next) == 0) break;
      }
      if (next != null) return (next, _upload);
    }
    if (_fullUntil?.isAfter(now) ?? false) return null;
    UuidValue? next;
    for (final id in _downloads) {
      if (isDue(id) && (next == null || _attempts(id) < _attempts(next))) next = id;
      if (next != null && _attempts(next) == 0) break;
    }
    return next == null ? null : (next, _download);
  }

  /// How often the transfer of a file failed in a row, for whatever reason.
  int _attempts(UuidValue id) => _failures[id]?.attempts ?? 0;

  /// Notes again what is to be done with [id]. Call it after each change of its bytes or markers, except
  /// during its transfer.
  void _sort(UuidValue id) {
    final row = _rows[id];
    final isHere = isOnDevice(id);
    final isPending = _store.pending.contains(id);
    void put(Set<UuidValue> files, {required bool belongs}) => belongs ? files.add(id) : files.remove(id);
    // When membership is revoked sync hides the rows. The pending markers
    // still identify committed bytes that must survive until a re-grant. Of those
    // only added, nobody can tell any more whether their rows were committed.
    put(_uploads, belongs: isHere && (isPending || _store.isAdded(id)) && (row != null || _role == null));
    // A file that got lost here is always fetched again.
    put(
      _downloads,
      belongs: row?.uploadedAt != null && !isHere && (_eagerDownloads && !_store.isEvicted(id) || isPending),
    );
    put(_elsewhere, belongs: row != null && row.uploadedAt == null && !isHere && !isPending);
    put(_lost, belongs: row != null && !isHere && isPending);
  }

  /// The same for all files, after the rows or the role have changed.
  void _sortAll() {
    for (final files in [_uploads, _downloads, _elsewhere, _lost]) {
      files.clear();
    }
    _rows.keys.forEach(_sort);
    _store.pending.forEach(_sort);
    _store.added.forEach(_sort);
  }

  Future<void> _run(UuidValue id, Future<void> Function(UuidValue id) transfer) async {
    try {
      await transfer(id);
      _failures.remove(id);
      _disconnections = 0;
      _pausedUntil = null;
      if (isOnDevice(id)) _requests.remove(id)?.complete();
    } on _Closed {
      // Goes on at the next start.
    } on Object catch (error) {
      if (_isClosed) return;
      final failure = _failures[id] ??= _Failure();
      failure.attempts += 1;
      if (_isDisconnection(error)) {
        _pause();
      } else {
        failure
          ..error = error
          ..count += 1
          ..retryAt = DateTime.now().add(_delays.after(failure.count));
        if (_isFull(error)) _pauseDownloads();
      }
      _requests.remove(id)?.completeError(FileNotAvailableException(id, error));
    }
  }

  /// Whether an error has nothing to do with the file it came with, so that others would fail too.
  static bool _isDisconnection(Object error) => switch (error) {
    OfflineFilesException() || FileSystemException() || HttpException() || _WrongBytes() => false,
    ServerpodClientUnauthorized() => true,
    ServerpodClientHttpException() => false,
    _ => true,
  };

  /// Whether the device has no room left. Another file would be fetched in vain.
  static bool _isFull(Object error) =>
      error is FileSystemException &&
      switch (error.osError?.errorCode) {
        final code? when Platform.isWindows => code == 39 || code == 112,
        28 => true,
        // The quota of the user.
        final code => code == (Platform.isMacOS || Platform.isIOS ? 69 : 122),
      };

  void _pauseDownloads() {
    if (_fullUntil?.isAfter(DateTime.now()) ?? false) return;
    _fullUntil = DateTime.now().add(_delays.after(++_timesFull));
  }

  void _pause() {
    // Transfers that ran at the same time fail together, which counts once.
    if (_pausedUntil?.isAfter(DateTime.now()) ?? false) return;
    _pausedUntil = DateTime.now().add(_delays.after(++_disconnections));
  }

  /// Asks which of the files on the device the server has. `uploadedAt` does not tell for sure, as a
  /// device can write it as well, and a confirmation may not have arrived.
  Future<void> _reconcile() async {
    _recheckPending = false;
    final ids = {
      for (final id in _isReconciled ? _store.pending : _store.stored)
        if (_rows.containsKey(id)) id,
    };
    // The others may be uploaded in the meantime, which makes the answer outdated for them.
    final unmarked = ids.where((id) => !_store.pending.contains(id) && !_store.isAdded(id)).toSet();
    try {
      final confirmed = ids.isEmpty ? <UuidValue>{} : await _unlessClosed(_transport.confirmed(ids));
      for (final id in ids) {
        if (_isClosed) return;
        if (_store.isEvicted(id)) continue;
        if (confirmed.contains(id)) {
          // Keeps the marker of a wrong copy until the right one is here.
          try {
            if (await _isWrong(id)) {
              _broken.add(id);
            } else {
              await _store.markConfirmed(id);
            }
          } on FileSystemException {
            // Cannot be read now. It keeps its marker, and must not hold up the others.
          }
        } else if (unmarked.contains(id)) {
          await _store.markPending(id);
        }
        _sort(id);
      }
      _isReconciled = true;
    } on _Closed {
      return;
    } on Object {
      _recheckPending = true;
      _pause();
    }
  }

  /// Whether the copy of [id] is missing or not the file. Compares the digest only while it is pending, as
  /// reading all files at each start would take long.
  Future<bool> _isWrong(UuidValue id) async {
    if (_broken.contains(id)) return true;
    final row = _rows[id];
    final length = await _store.length(id);
    if (row == null) return false;
    if (length != row.byteSize) return true;
    if (!_store.pending.contains(id)) return false;
    final bytes = await _store.read(id);
    return bytes == null || await _digestOf(bytes) != row.sha256;
  }

  Future<void> _upload(UuidValue id) async {
    if (_store.isAdded(id)) await _store.markPending(id);
    final row = _rows[id];
    if (row == null) return;
    final bytes = await _store.read(id);
    // Noted as lost from now on.
    if (bytes == null) return;
    if (bytes.length != row.byteSize) {
      _broken.add(id);
      return;
    }
    // A retry can run between the membership sync and the application's wake.
    if (space != _userId) {
      await _refreshRole();
      if (!_role.canWrite || _isClosed) return;
    }
    final OfflineFileUpload upload;
    try {
      upload = await _unlessClosed(_transport.createUpload(id));
    } on OfflineFilesException catch (error) {
      if (error.problem != OfflineFilesProblem.notAvailable) rethrow;
      // The server had it and has retired it, but its row has not disappeared here yet.
      await _store.markConfirmed(id);
      return;
    }
    if (upload.description case final description?) {
      if (!_role.canWrite) return;
      await _unlessClosed(_transport.upload(description, bytes));
      if (!_role.canWrite) return;
      try {
        await _unlessClosed(_transport.confirmUpload(id));
      } on OfflineFilesException catch (error) {
        if (error.problem == OfflineFilesProblem.damaged && await _digestOf(bytes) != row.sha256) {
          _broken.add(id);
          return;
        }
        rethrow;
      }
    } else if (await _digestOf(bytes) != row.sha256) {
      // The server has it from another device, and nobody has checked this copy.
      _broken.add(id);
      return;
    }
    if (_isClosed) return;
    await _store.markConfirmed(id);
  }

  Future<void> _download(UuidValue id) async {
    final download = await _unlessClosed(_transport.createDownload(id));
    // The row says what is expected, and the server if that has not arrived.
    final byteSize = _rows[id]?.byteSize ?? download.byteSize;
    final digest = _rows[id]?.sha256 ?? download.sha256;
    final part = _store.newPart(id);
    final chunks = StreamIterator(_transport.download(download.url));
    try {
      final sink = await part.open(mode: FileMode.writeOnly);
      try {
        final result = _DigestSink();
        final hash = sha256.startChunkedConversion(result);
        var length = 0;
        while (await _unlessClosed(chunks.moveNext())) {
          length += chunks.current.length;
          if (length > byteSize) throw const _WrongBytes();
          hash.add(chunks.current);
          await sink.writeFrom(chunks.current);
        }
        hash.close();
        if (length != byteSize || '${result.digest}' != digest) throw const _WrongBytes();
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (_isClosed) throw const _Closed();
      if (_role == null) return;
      await _store.keep(id, part);
      _broken.remove(id);
      _timesFull = 0;
      _fullUntil = null;
      // The server had it, so a copy that got lost here is no longer the only one.
      await _store.markConfirmed(id);
    } finally {
      // Does not wait for a server that does not answer.
      unawaited(chunks.cancel().then((_) {}, onError: (_) {}));
      if (part.existsSync()) await part.delete();
    }
  }

  /// The result of [action], or [_Closed] as soon as the files are closed.
  ///
  /// *Why not `Future.any` with a future for the end:* that would keep something of each action, such as
  /// of each chunk of a download, for as long as the files are open.
  Future<T> _unlessClosed<T>(Future<T> action) {
    final result = Completer<T>();
    void end() => result.completeError(const _Closed());
    _isClosed ? end() : _waits.add(end);
    action.then<void>(
      (value) {
        if (_waits.remove(end)) result.complete(value);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (_waits.remove(end)) result.completeError(error, stackTrace);
      },
    );
    return result.future;
  }

  /// For the first thing that waits after a failure.
  void _setTimer(DateTime now) {
    _timer?.cancel();
    final paused = _pausedUntil;
    final next = paused != null && paused.isAfter(now)
        ? paused
        : [?_fullUntil, for (final failure in _failures.values) ?failure.retryAt]
              .where((time) => time.isAfter(now))
              .fold<DateTime?>(null, (first, time) => first == null || time.isBefore(first) ? time : first);
    _timer = next == null ? null : Timer(next.difference(now) + const Duration(milliseconds: 1), _schedule);
  }

  void _updateStatus() {
    final canWrite = _role.canWrite;
    final status = OfflineFilesStatus(
      uploads: canWrite ? _uploads.length : 0,
      blockedUploads: canWrite ? 0 : _uploads.length,
      downloads: _downloads.length,
      elsewhere: _elsewhere.length,
      lost: {..._lost},
      problem: [
        if (canWrite)
          for (final MapEntry(key: id, value: failure) in _failures.entries)
            if (failure.error case OfflineFilesException(
              :final problem,
            ) when _uploads.contains(id) && _isRefusal(problem))
              problem,
      ].firstOrNull,
    );
    if (status == _status) return;
    _status = status;
    _statusChanges.add(status);
  }

  /// Whether waiting alone does not help.
  static bool _isRefusal(OfflineFilesProblem problem) => switch (problem) {
    OfflineFilesProblem.accessDenied ||
    OfflineFilesProblem.invalid ||
    OfflineFilesProblem.tooLarge ||
    OfflineFilesProblem.quotaExceeded => true,
    _ => false,
  };

  /// In another isolate, to keep large files off the calling isolate.
  static Future<String> _digestOf(Uint8List bytes) => Isolate.run(() => '${sha256.convert(bytes)}');
}

class _Failure {
  /// The last one of the file's own.
  Object? error;

  /// How often it failed for a reason of its own.
  int count = 0;

  /// The same, with the times that the server could not be reached.
  int attempts = 0;
  DateTime? retryAt;
}

class _DigestSink implements Sink<Digest> {
  late final Digest digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}

class _Closed implements Exception {
  const _Closed();
}

/// What was downloaded is not the file.
class _WrongBytes implements Exception {
  const _WrongBytes();
}
