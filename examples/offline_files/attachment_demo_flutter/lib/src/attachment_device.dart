import 'dart:async';
import 'dart:io';

import 'package:attachment_demo/src/last_opened.dart';
import 'package:attachment_demo/src/switchable_transport.dart';
import 'package:attachment_demo_client/attachment_demo_client.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';
import 'package:serverpod_offline_sync_client/serverpod_offline_sync_client.dart';

/// One device of an account, with its own database and files. This is all of the integration; the rest
/// of the demo only shows it.
class AttachmentDevice._(
  final String name,
  final UuidValue _account,
  final Client _client,
  final OfflineSyncDatabaseSession _session,
  final OfflineFiles _files,
  final SwitchableTransport _transport,
  final LastOpened _lastOpened,
  final DateTime Function() _now, {

  /// Whether it downloads every file, or only those that are opened.
  required final bool downloadsAll,
}) extends ChangeNotifier {
  static const _retryDelay = Duration(seconds: 2);

  List<Attachment> _attachments = const [];
  Map<UuidValue, OfflineFile> _rows = const {};

  bool _isOnline = true;
  bool _isConnected = false;
  bool _isClosed = false;

  /// Completes when the connection is switched on or off, or the device is closed.
  Completer<void> _switched = Completer();

  final List<StreamSubscription<void>> _subscriptions = [];
  late final Future<void> _syncing;

  /// Opens what [directory] has of the [account], also without a connection. [now] is for tests.
  static Future<AttachmentDevice> open({
    required String name,
    required UuidValue account,
    required Uri server,
    required Directory directory,
    bool downloadsAll = true,
    DateTime Function() now = DateTime.now,
  }) async {
    await directory.create(recursive: true);
    final client = Client('$server')..authKeyProvider = _DemoKey(account);
    final session = await client.createSyncSession(
      path.join(directory.path, 'account.db'),
      isDebugMode: kDebugMode,
      persistentUserId: account,
    );
    final transport = SwitchableTransport(client);
    final lastOpened = await LastOpened.load(File(path.join(directory.path, 'last_opened.json')));
    final files = await client.offlineFiles.open(
      session,
      userId: account,
      directory: Directory(path.join(directory.path, 'files')),
      eagerDownloads: downloadsAll,
      transport: transport,
    );
    return AttachmentDevice._(
      name,
      account,
      client,
      session,
      files,
      transport,
      lastOpened,
      now,
      downloadsAll: downloadsAll,
    ).._start();
  }

  /// The newest first.
  List<Attachment> get attachments => _attachments;

  OfflineFilesStatus get status => _files.status;

  /// Whether its switch is on. The server may be away all the same; see [isConnected].
  bool get isOnline => _isOnline;

  bool get isConnected => _isConnected;

  set isOnline(bool isOnline) {
    if (isOnline == _isOnline || _isClosed) return;
    _isOnline = isOnline;
    _transport.isOnline = isOnline;
    _tellSwitched();
    // Ends an exchange that is under way.
    if (!isOnline) unawaited(_client.closeStreamingMethodConnections());
    notifyListeners();
  }

  /// What the synchronized row says about the file, which may arrive before the file.
  OfflineFile? fileOf(Attachment attachment) => _rows[attachment.fileId];

  bool isOnDevice(Attachment attachment) => _files.isOnDevice(attachment.fileId);

  /// Saves the bytes first, and then the attachment and its file in one transaction, so neither is
  /// ever there without the other. Needs no connection.
  Future<void> add(String name, Uint8List bytes, {required String contentType}) async {
    final file = await _files.stage(bytes, contentType: contentType);
    try {
      await _session.db.transactionForUser(_account, (transaction) async {
        await _files.insert([file], transaction: transaction);
        await Attachment.db.insertRow(
          _session,
          Attachment(name: name, fileId: file.id!),
          transaction: transaction,
        );
      }, spaceId: _files.space);
    } on Object {
      await _files.discard([file]);
      rethrow;
    }
  }

  /// The bytes, which are downloaded first if they are not here. Throws a [FileNotAvailableException] if
  /// that fails.
  Future<Uint8List> read(Attachment attachment) async {
    final wasOnDevice = isOnDevice(attachment);
    final bytes = await _files.read(attachment.fileId);
    // The status only counts what is downloaded without being asked for.
    if (!wasOnDevice) _notify();
    return bytes;
  }

  /// Like [read], for the user to look at. Notes the time for [freeUpSpace], which a thumbnail must not.
  Future<Uint8List> view(Attachment attachment) async {
    final bytes = await read(attachment);
    if (!_isClosed) _lastOpened.opened(attachment.fileId, _now());
    return bytes;
  }

  /// Removes files from this device that no attachment refers to any more, and those the user has not opened for
  /// [unopenedFor]. Returns how many. Needs a connection, as the module first asks whether the server has them.
  /// Opening an attachment downloads its file again.
  Future<int> freeUpSpace({required Duration unopenedFor}) async {
    final now = _now();
    final attachments = await Attachment.db.find(_session, where: (t) => t.spaceEquals(_files.space));
    final used = {for (final attachment in attachments) attachment.fileId};
    final localFiles = _files.localFiles;
    _lastOpened.update(localFiles, now);
    final evicted = await _files.evict({
      ...localFiles.difference(used),
      ..._lastOpened.notOpenedSince(now.subtract(unopenedFor)),
    });
    if (!_isClosed) _lastOpened.update(_files.localFiles, now);
    _notify();
    return evicted.length;
  }

  /// Removes the attachment from all devices. Its bytes stay, as another device may still refer to
  /// them: on a device until [freeUpSpace], and on the server, which marks them as unreferenced.
  Future<void> remove(Attachment attachment) => Attachment.db.deleteRow(_session, attachment);

  /// Nothing of the device is used any more once this has returned.
  Future<void> close() async {
    if (_isClosed) return;
    _isClosed = true;
    _tellSwitched();
    await _client.closeStreamingMethodConnections();
    await _syncing;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _files.close();
    await _session.close();
    _client.close();
    dispose();
  }

  void _start() {
    _subscriptions
      ..add(
        _session.db.watch<Attachment>().listen((attachments) {
          // The ids begin with the time.
          _attachments = [...attachments]..sort((a, b) => b.id!.uuid.compareTo(a.id!.uuid));
          _notify();
        }),
      )
      ..add(
        _session.db.watch<OfflineFile>().listen((rows) {
          _rows = {for (final row in rows) row.id!: row};
          _notify();
        }),
      )
      ..add(
        _files.statusChanges.listen((_) {
          if (!_isClosed) _lastOpened.update(_files.localFiles, _now());
          _notify();
        }),
      );
    _lastOpened.update(_files.localFiles, _now());
    _syncing = _synchronize();
  }

  /// Synchronizes until the device is closed, and tries again after a failure.
  Future<void> _synchronize() async {
    while (!_isClosed) {
      final switched = _switched = Completer();
      if (_isOnline) {
        try {
          await _client.offlineFiles.syncOnce(_session);
          if (!switched.isCompleted) {
            _setConnected(true);
            final sync = _client.offlineFiles.syncContinuously(_session);
            try {
              await Future.any([sync.done, switched.future]);
            } finally {
              await sync.cancel();
            }
          }
        } on Object catch (error) {
          if (!switched.isCompleted) debugPrint('$name could not synchronize: $error');
        }
        _setConnected(false);
        // As after a failure, or when the server has ended it.
        await Future.any([switched.future, Future<void>.delayed(_retryDelay)]);
      } else {
        await switched.future;
      }
    }
  }

  void _setConnected(bool isConnected) {
    if (isConnected == _isConnected) return;
    _isConnected = isConnected;
    _notify();
  }

  void _tellSwitched() {
    if (!_switched.isCompleted) _switched.complete();
  }

  void _notify() {
    if (!_isClosed) notifyListeners();
  }
}

/// The demo's server believes it. A real app signs in with the authentication of Serverpod.
class const _DemoKey(final UuidValue account) implements ClientAuthKeyProvider {
  @override
  Future<String?> get authHeaderValue async => 'Bearer $account';
}
