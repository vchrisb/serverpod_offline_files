import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart' show OfflineFilesConfig;
import 'package:serverpod_offline_files_test_client/serverpod_offline_files_test_client.dart';
import 'package:serverpod_offline_sync_client/serverpod_offline_sync_client.dart'
    show OfflineSyncSentMerge, OfflineSyncSpaceMember, OfflineSyncSpaceRole;
import 'package:test/test.dart';

import '../support/file_devices.dart';
import '../support/server_files.dart';
import '../support/test_server.dart';

Matcher _notAvailable = throwsA(isA<FileNotAvailableException>());

Matcher _refused(OfflineFilesProblem problem) =>
    throwsA(isA<OfflineFilesException>().having((error) => error.problem, 'problem', problem));

void main() {
  final server = useTestServer();
  late UuidValue account;
  late FileDevice tablet;
  late FileDevice phone;

  Future<FileDevice> open(UuidValue account) => FileDevice.open(account, port: server().port);

  Future<OfflineFiles> shared(FileDevice device, UuidValue space, {TestTransport? transport}) async {
    final store = await device.device.client.offlineFiles.open(
      device.device.session,
      userId: device.device.account,
      space: space,
      directory: Directory('${device.directory.path}-shared'),
      eagerDownloads: false,
      transport: transport,
    );
    addTearDown(store.close);
    return store;
  }

  Future<UuidValue> uploadShared(UuidValue space, Uint8List bytes) async {
    final writer = await shared(tablet, space);
    final id = (await writer.add(bytes, contentType: 'application/octet-stream')).id!;
    await tablet.sync();
    if (writer.status.uploads > 0) await writer.statusChanges.firstWhere((s) => s.uploads == 0);
    await writer.close();
    return id;
  }

  setUp(() async {
    account = await server().newAccount();
    tablet = await open(account);
    phone = await open(account);
  });

  test('a successful empty sync retries pending uploads before their backoff expires', () async {
    final delays = _LongRetry();
    final device = await FileDevice.open(account, port: server().port, delays: delays);
    device.transport.isOffline = true;
    final id = (await device.add(randomBytes())).id!;
    await delays.failed.future;
    // Send the metadata alone. The following round has nothing left to send.
    await device.device.sync();
    device.transport.isOffline = false;
    var merges = 0;
    await device.device.client.offlineFiles.syncOnce(device.device.session, onMergeSuccess: (_) => merges++);
    expect(merges, 0);
    await device.until((status) => status.isDone);
    expect(await server().call(objectsOf, account), [id]);
  });

  test('syncOnce forwards incoming changes and leaves another session on the client alone', () async {
    final delays = _LongRetry();
    final pending = await FileDevice.open(account, port: server().port, delays: delays);
    pending.transport.isOffline = true;
    final file = await pending.add(randomBytes());
    await delays.failed.future;
    await pending.device.sync();
    pending.transport.isOffline = false;
    final attempts = pending.transport.count('createUpload');

    final client = pending.device.client;
    final other = await client.createSyncSession(
      '${pending.device.databasePath}.other',
      persistentUserId: account,
    );
    addTearDown(other.close);
    final spaces = <UuidValue>{};
    await client.offlineFiles.syncOnce(other, onMergeSuccess: (event) => spaces.add(event.spaceUuid));
    expect(spaces, {account});
    expect(await OfflineFile.db.findById(other, file.id!), isNotNull);
    expect(pending.transport.count('createUpload'), attempts);
    expect(pending.files.status.uploads, 1);
  });

  test('continuous sync retries an upload after acknowledgement and forwards merge events', () async {
    final delays = _LongRetry();
    final device = await FileDevice.open(account, port: server().port, delays: delays);
    device.transport.isOffline = true;
    final id = (await device.add(randomBytes())).id!;
    await delays.failed.future;
    final acknowledged = Completer<void>();
    final running = device.device.client.offlineFiles.syncContinuously(
      device.device.session,
      onMergeSuccess: (event) async {
        if (event is OfflineSyncSentMerge && !acknowledged.isCompleted) {
          expect(event.spaceUuid, account);
          await Future<void>.delayed(Duration.zero);
          device.transport.isOffline = false;
          acknowledged.complete();
        }
      },
    );
    try {
      await acknowledged.future;
      await device.until((status) => status.isDone);
      expect(await server().call(objectsOf, account), [id]);
    } finally {
      await running.cancel();
      await running.done;
    }
  });

  test('changes of other rows do not retry a refused upload or a full device', () async {
    final delays = RetryDelays(first: const Duration(minutes: 5));
    await tablet.add(randomBytes(1000));
    await tablet.finish();
    final device = await FileDevice.open(account, port: server().port, delays: delays);
    device.transport.onDownload = (_) => Stream.error(
      FileSystemException('Full on purpose', '', OSError('No space left on device', Platform.isWindows ? 112 : 28)),
    );
    await device.add(randomBytes(testMaxFileSize + 1));
    var merges = 0;
    final running = device.device.client.offlineFiles.syncContinuously(
      device.device.session,
      onMergeSuccess: (_) => merges++,
    );
    try {
      // The upload waited for its row before.
      await device.until((status) => status.problem == OfflineFilesProblem.tooLarge && status.downloads == 1);
      while (device.transport.count('createDownload') == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      device.transport.calls.clear();
      for (var i = 0; i < 5; i++) {
        final before = merges;
        await Attachment.db.insertRow(tablet.device.session, Attachment(fileId: const Uuid().v7obj()));
        await tablet.device.sync();
        while (merges == before) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(device.transport.calls, isEmpty);
      await device.files.wake();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(device.transport.count('createUpload'), 1);
      expect(device.transport.count('createDownload'), 1);
    } finally {
      await running.cancel();
      await running.done;
    }
  });

  test('continuous sync notices a promotion without a file row change', () async {
    final space = await server().call(share, (account, await server().newAccount()));
    await tablet.sync();
    final transport = TestTransport(tablet.device.client, space: space)..isOffline = true;
    final files = await shared(tablet, space, transport: transport);
    final id = (await files.add(randomBytes(), contentType: 'image/webp')).id!;
    await tablet.sync();
    await server().call(setWriteAccess, (space, account, false));
    await tablet.sync();
    expect(files.status.blockedUploads, 1);
    transport.isOffline = false;
    final running = tablet.device.client.offlineFiles.syncContinuously(tablet.device.session);
    try {
      await server().call(setWriteAccess, (space, account, true));
      if (!files.status.isDone) await files.statusChanges.firstWhere((s) => s.isDone);
      expect(await server().call(objectsOf, space), [id]);
    } finally {
      await running.cancel();
      await running.done;
    }
  });

  test('a promotion right after a demotion is not lost', () async {
    final space = await server().call(share, (account, await server().newAccount()));
    await tablet.sync();
    final transport = TestTransport(tablet.device.client, space: space)..isOffline = true;
    final files = await shared(tablet, space, transport: transport);
    await files.add(randomBytes(), contentType: 'image/webp');
    Future<void> setRole(OfflineSyncSpaceRole role) => OfflineSyncSpaceMember.db.updateWhere(
      tablet.device.session,
      columnValues: (t) => [t.role(role)],
      where: (t) => t.userUuid.equals(account),
    );
    // Watching the database merges changes within 30 ms, so it may never report the demotion.
    // Several rounds, as that depends on the timing.
    for (var round = 0; round < 5; round++) {
      await setRole(OfflineSyncSpaceRole.readWrite);
      await setRole(OfflineSyncSpaceRole.readOnly);
      await files.wake();
      await setRole(OfflineSyncSpaceRole.readWrite);
      if (files.status.uploads == 0) {
        await files.statusChanges
            .firstWhere((status) => status.uploads == 1)
            .timeout(const Duration(seconds: 5), onTimeout: () => fail('Still ${files.status} in round $round'));
      }
    }
  });

  test('a shared file cannot be inserted in a personal transaction', () async {
    final space = await server().call(share, (account, await server().newAccount()));
    await tablet.sync();
    final writer = await shared(tablet, space);
    await expectLater(
      tablet.device.session.db.transaction(
        (tx) => writer.add(randomBytes(), contentType: 'image/webp', transaction: tx),
      ),
      throwsStateError,
    );
    expect(await OfflineFile.db.find(tablet.device.session), isEmpty);
  });

  test('on-demand mode waits for a read even after the upload is confirmed', () async {
    final bytes = randomBytes();
    final file = await tablet.add(bytes);
    await tablet.finish();
    await phone.files.close();
    await phone.device.sync();
    final transport = TestTransport(phone.device.client);
    final files = await phone.device.client.offlineFiles.open(
      phone.device.session,
      userId: account,
      directory: phone.directory,
      eagerDownloads: false,
      transport: transport,
    );
    addTearDown(files.close);
    await files.wake();
    expect(transport.count('createDownload'), 0);
    expect(files.status.isDone, isTrue);
    expect(await files.read(file.id!), bytes);
    expect(transport.count('createDownload'), 1);
  });

  test('a second open cannot discard a staged file during recovery', () async {
    final bytes = randomBytes();
    final staged = await tablet.files.stage(bytes, contentType: 'image/png');
    await expectLater(
      tablet.device.client.offlineFiles.open(
        tablet.device.session,
        userId: account,
        directory: Directory('${tablet.directory.path}/.'),
      ),
      throwsStateError,
    );
    await tablet.files.insert([staged]);
    await tablet.finish();
    await phone.finish();
    expect(await phone.files.read(staged.id!), bytes);
  });

  test('concurrent opens have one owner and close allows reopening', () async {
    await tablet.files.close();
    Future<OfflineFiles?> attempt() async {
      try {
        final store = await tablet.device.client.offlineFiles.open(
          tablet.device.session,
          userId: account,
          directory: tablet.directory,
        );
        addTearDown(store.close);
        return store;
      } on StateError {
        return null;
      }
    }

    final stores = (await Future.wait([attempt(), attempt()])).nonNulls;
    expect(stores, hasLength(1));
    await stores.single.close();
    expect(await attempt(), isNotNull);
  });

  test('invalid storage settings are rejected before replacing the current configuration', () async {
    for (final entry in const {
      'short reservation': OfflineFilesConfig(reservationDuration: Duration(minutes: 5)),
      'equal lifetimes': OfflineFilesConfig(reservationDuration: Duration(minutes: 10)),
      'zero link': OfflineFilesConfig(linkDuration: Duration.zero),
      'negative reservation': OfflineFilesConfig(reservationDuration: Duration(seconds: -1)),
      'zero file limit': OfflineFilesConfig(maxFileSize: 0),
      'negative space limit': OfflineFilesConfig(maxSpaceSize: -1),
      'oversized file limit': OfflineFilesConfig(maxFileSize: 11, maxSpaceSize: 10),
      'empty storage ID': OfflineFilesConfig(storageId: '  '),
    }.entries) {
      expect(await server().call(rejectsConfiguration, entry.value), isTrue, reason: entry.key);
    }
  });

  test('a link is withheld when issuing it took the reservation margin', () async {
    tablet.transport.isOffline = true;
    final file = await tablet.add(randomBytes());
    await tablet.device.sync();
    final original = await server().call(useMinimalMargin, null);
    final transport = ServerpodOfflineFilesTransport(tablet.device.client);
    addTearDown(transport.close);
    try {
      await expectLater(transport.createUpload(file.id!), _refused(OfflineFilesProblem.notReserved));
    } finally {
      await server().call(restoreConfig, original);
    }
    expect((await transport.createUpload(file.id!)).description, isNotNull);
  });

  test('a storage that cannot prevent overwrites gets no upload link', () async {
    tablet.transport.isOffline = true;
    final file = await tablet.add(randomBytes());
    await tablet.device.sync();
    final original = await server().call(useMultipartStorage, null);
    final transport = ServerpodOfflineFilesTransport(tablet.device.client);
    addTearDown(transport.close);
    try {
      // The error of the storage, which the server does not translate.
      await expectLater(transport.createUpload(file.id!), throwsA(isA<ServerpodClientInternalServerError>()));
    } finally {
      await server().call(restoreConfig, original);
    }
    expect((await transport.createUpload(file.id!)).description, isNotNull);
  });

  test('zero concurrency is rejected before opening a store', () async {
    await expectLater(
      tablet.device.client.offlineFiles.open(
        tablet.device.session,
        userId: account,
        directory: Directory('${tablet.directory.path}-invalid'),
        concurrency: 0,
      ),
      throwsArgumentError,
    );
  });

  test('shared transfers follow the space, role and membership of each device', () async {
    final reader = await open(await server().newAccount());
    final space = await server().call(share, (account, reader.device.account));
    await tablet.sync();
    await reader.sync();

    final bytes = randomBytes();
    final id = await uploadShared(space, bytes);
    await tablet.sync();
    expect(await server().call(objectsOf, space), [id]);
    expect(await server().call(objectsOf, account), isEmpty);
    final personal = Caller(tablet.device.client).offlineFiles;
    await expectLater(personal.createUpload(id), _refused(OfflineFilesProblem.notSynchronized));

    await reader.sync();
    final files = await shared(reader, space);
    expect(files.isOnDevice(id), isFalse);
    expect(files.status.downloads, 0);
    expect(await files.read(id), bytes);
    expect(reader.files.isOnDevice(id), isFalse);
    expect(reader.files.status.downloads, 0);
    final endpoint = Caller(reader.device.client).offlineFiles;
    expect(await endpoint.confirmed({id}, space: space), {id});
    await expectLater(endpoint.createUpload(id, space: space), _refused(OfflineFilesProblem.accessDenied));
    await expectLater(endpoint.confirmUpload(id, space: space), _refused(OfflineFilesProblem.accessDenied));

    await server().call(revokeReader, (space, reader.device.account));
    await expectLater(endpoint.createDownload(id, space: space), _refused(OfflineFilesProblem.accessDenied));
    await reader.sync();
    await expectLater(files.read(id), _refused(OfflineFilesProblem.accessDenied));
    await files.close();
    await expectLater(shared(reader, space), _refused(OfflineFilesProblem.accessDenied));
  });

  test('a read-only cache waits for write access before recovering a missing server copy', () async {
    final reader = await open(await server().newAccount());
    final space = await server().call(share, (account, reader.device.account));
    await tablet.sync();
    final bytes = randomBytes();
    final id = await uploadShared(space, bytes);
    await tablet.sync();

    await reader.sync();
    final first = await shared(reader, space);
    expect(await first.read(id), bytes);
    await first.close();
    await server().call(forget, (space, id));

    final transport = TestTransport(reader.device.client, space: space);
    final files = await shared(reader, space, transport: transport);
    if (files.status.blockedUploads == 0) await files.statusChanges.firstWhere((s) => s.blockedUploads == 1);
    expect(files.status.problem, isNull);
    expect(files.status.isDone, isFalse);
    expect(files.status.uploads, 0);
    expect(transport.count('createUpload'), 0);
    expect(await files.read(id), bytes);

    await server().call(setWriteAccess, (space, reader.device.account, true));
    await reader.sync();
    if (!files.status.isDone) await files.statusChanges.firstWhere((s) => s.isDone);
    expect(await server().call(objectsOf, space), [id]);
    expect(transport.count('createUpload'), 1);
  });

  test('a demoted writer keeps pending bytes through restart, revocation and re-grant', () async {
    final space = await server().call(share, (account, await server().newAccount()));
    await tablet.sync();
    final offline = TestTransport(tablet.device.client, space: space)..isOffline = true;
    final writer = await shared(tablet, space, transport: offline);
    final bytes = randomBytes();
    final id = (await writer.add(bytes, contentType: 'image/webp')).id!;
    await tablet.sync();
    expect(writer.status.uploads, 1);

    await server().call(setWriteAccess, (space, account, false));
    await tablet.sync();
    expect(writer.status.uploads, 0);
    expect(writer.status.blockedUploads, 1);
    await writer.close();

    final transport = TestTransport(tablet.device.client, space: space);
    final files = await shared(tablet, space, transport: transport);
    expect(files.status.blockedUploads, 1);
    expect(await files.read(id), bytes);
    await expectLater(files.add(bytes, contentType: 'image/webp'), _refused(OfflineFilesProblem.accessDenied));

    await server().call(revokeReader, (space, account));
    await tablet.sync();
    await expectLater(files.read(id), _refused(OfflineFilesProblem.accessDenied));
    expect(files.status.uploads, 0);
    expect(files.status.blockedUploads, 1);
    expect(files.isOnDevice(id), isTrue);

    await server().call(setWriteAccess, (space, account, false));
    await tablet.sync();
    expect(await files.read(id), bytes);
    expect(transport.count('createUpload'), 0);

    await server().call(setWriteAccess, (space, account, true));
    await tablet.sync();
    if (!files.status.isDone) await files.statusChanges.firstWhere((s) => s.isDone);
    expect(transport.count('createUpload'), 1);
    expect(await server().call(objectsOf, space), [id]);
  });

  for (final revokes in [false, true]) {
    test('a confirmation tells that ${revokes ? 'all' : 'write'} access was lost during the check', () async {
      final space = await server().call(share, (account, await server().newAccount()));
      await tablet.sync();
      final files = await shared(
        tablet,
        space,
        transport: TestTransport(tablet.device.client, space: space)..isOffline = true,
      );
      final bytes = randomBytes();
      final id = (await files.add(bytes, contentType: 'image/webp')).id!;
      await tablet.device.sync();
      final transport = ServerpodOfflineFilesTransport(tablet.device.client, space: space);
      addTearDown(transport.close);
      await transport.upload((await transport.createUpload(id)).description!, bytes);
      await server().call(restrictDuringCheck, (space, id, account, revokes: revokes));
      await expectLater(transport.confirmUpload(id), _refused(OfflineFilesProblem.accessDenied));
      expect(await server().call(objectsOf, space), isEmpty);
    });
  }

  test('a pending copy that disappears before the server confirms it is fetched again', () async {
    final space = await server().call(share, (account, await server().newAccount()));
    await tablet.sync();
    final lossy = TestTransport(tablet.device.client, space: space);
    final confirmed = Completer<void>();
    lossy.onConfirm = (confirm) async {
      await confirm();
      if (!confirmed.isCompleted) confirmed.complete();
      throw const SocketException('The answer is lost');
    };
    final writer = await shared(tablet, space, transport: lossy);
    final bytes = randomBytes();
    final id = (await writer.add(bytes, contentType: 'image/webp')).id!;
    await tablet.sync();
    await confirmed.future;
    await writer.close();
    // Without write access, only the answer of the server decides about the copy.
    await server().call(setWriteAccess, (space, account, false));
    await tablet.device.sync();

    final transport = TestTransport(tablet.device.client, space: space);
    transport.onConfirmed = () => File('${tablet.directory.path}-shared/$id').delete();
    final files = await shared(tablet, space, transport: transport);
    expect(files.status.blockedUploads, 1);
    await files.statusChanges.firstWhere((s) => s.isDone).timeout(const Duration(seconds: 10));
    // On demand, and nobody has read it.
    expect(files.isOnDevice(id), isTrue);
    expect(await files.read(id), bytes);
  });

  test('a revocation before the first upload attempt still counts the new file', () async {
    final space = await server().call(share, (account, await server().newAccount()));
    await tablet.sync();
    final files = await tablet.device.client.offlineFiles.open(
      tablet.device.session,
      userId: account,
      space: space,
      directory: Directory('${tablet.directory.path}-shared'),
      transport: TestTransport(tablet.device.client, space: space)..isOffline = true,
      delays: _LongRetry(),
    );
    addTearDown(files.close);
    // Pauses the uploads.
    await expectLater(files.read(const Uuid().v7obj()), _notAvailable);
    final id = (await files.add(randomBytes(), contentType: 'image/webp')).id!;
    if (files.status.uploads == 0) await files.statusChanges.firstWhere((s) => s.uploads == 1);
    expect(File('${tablet.directory.path}-shared/$id.added').existsSync(), isTrue);
    final changes = <OfflineFilesStatus>[];
    files.statusChanges.listen(changes.add);
    await server().call(revokeReader, (space, account));
    await tablet.device.sync();
    if (files.status.blockedUploads == 0) await files.statusChanges.firstWhere((s) => s.blockedUploads == 1);
    // Not even for a moment, whether the rows or the role disappear first.
    expect(changes.where((status) => status.isDone), isEmpty);
    expect(files.isOnDevice(id), isTrue);
    expect(files.status.blockedUploads, 1);
    expect(files.status.isDone, isFalse);
  });

  test('a downgrade during upload leaves confirmation to server maintenance', () async {
    final space = await server().call(share, (account, await server().newAccount()));
    await tablet.sync();
    final transport = TestTransport(tablet.device.client, space: space)..isOffline = true;
    final files = await shared(tablet, space, transport: transport);
    final bytes = randomBytes();
    final id = (await files.add(bytes, contentType: 'image/webp')).id!;
    await tablet.sync();
    final uploaded = Completer<void>();
    final resume = Completer<void>();
    transport.onUpload = (upload) async {
      await upload();
      uploaded.complete();
      await resume.future;
    };
    transport.isOffline = false;
    await files.wake();
    await uploaded.future;
    await server().call(setWriteAccess, (space, account, false));
    await tablet.sync();
    resume.complete();
    await pumpEventQueue();
    await files.close();
    expect(transport.count('confirmUpload'), 0);
    expect(await server().call(objectsOf, space), isEmpty);

    // Maintenance can verify the upload without another device sending the bytes.
    final reader = await shared(tablet, space);
    expect(reader.status.blockedUploads, 1);
    await server().call(expireReservations, space);
    await server().call(maintain, null);
    await tablet.sync();
    if (!reader.status.isDone) await reader.statusChanges.firstWhere((s) => s.isDone);
    expect(await reader.read(id), bytes);
    expect(await server().call(objectsOf, space), [id]);
  });

  test('revoking a reader interrupts a read already waiting for bytes', () async {
    final reader = await open(await server().newAccount());
    final space = await server().call(share, (account, reader.device.account));
    await tablet.sync();
    final id = await uploadShared(space, randomBytes());
    await reader.sync();
    final transport = TestTransport(reader.device.client, space: space);
    final started = Completer<void>();
    final resume = Completer<void>();
    transport.onDownload = (bytes) async* {
      started.complete();
      await resume.future;
      yield* bytes;
    };
    final files = await shared(reader, space, transport: transport);
    final result = expectLater(files.read(id), _refused(OfflineFilesProblem.accessDenied));
    await started.future;
    await server().call(revokeReader, (space, reader.device.account));
    await reader.sync();
    await result;
    resume.complete();
    await files.close();
    expect(files.isOnDevice(id), isFalse);
  });

  group('A file', () {
    test('reaches another device', () async {
      final bytes = randomBytes();
      final file = await tablet.add(bytes);
      expect(await tablet.files.read(file.id!), bytes);
      await tablet.finish();
      await phone.finish();
      expect(phone.files.isOnDevice(file.id!), isTrue);
      expect(await phone.files.read(file.id!), bytes);
    });

    test('can be empty or as large as allowed', () async {
      final empty = await tablet.add(Uint8List(0));
      final bytes = randomBytes(testMaxFileSize);
      final large = await tablet.add(bytes);
      await tablet.finish();
      await phone.finish();
      expect(await phone.files.read(empty.id!), isEmpty);
      expect(await phone.files.read(large.id!), bytes);
    });

    test('is there with what refers to it, or not at all', () async {
      late UuidValue id;
      await expectLater(
        tablet.device.session.db.transaction((transaction) async {
          id = (await tablet.files.add(randomBytes(), contentType: 'image/webp', transaction: transaction)).id!;
          throw const FormatException('Something else failed');
        }),
        throwsFormatException,
      );
      await tablet.sync();
      expect(tablet.files.status.uploads, 0);
      await tablet.restart();
      expect(tablet.fileOf(id).existsSync(), isFalse);
      expect(tablet.directory.listSync().map((entry) => entry.uri.pathSegments.last), ['.offline-files.lock']);
    });

    test('is uploaded after a restart offline', () async {
      tablet.transport.isOffline = true;
      final bytes = randomBytes();
      final file = await tablet.add(bytes);
      await tablet.restart(transport: TestTransport(tablet.device.client)..isOffline = true);
      expect(tablet.files.status.uploads, 1);
      expect(await tablet.files.read(file.id!), bytes);
      tablet.transport.isOffline = false;
      await tablet.finish();
      await phone.finish();
      expect(await phone.files.read(file.id!), bytes);
    });

    test('waits for its row', () async {
      final file = await tablet.add(randomBytes());
      await expectLater(
        tablet.transport.createUpload(file.id!),
        _refused(OfflineFilesProblem.notSynchronized),
      );
      expect(tablet.files.status.uploads, 1);
      expect(tablet.files.status.problem, isNull);
      await tablet.finish();
    });

    test('that another device still has to upload is not available yet', () async {
      tablet.transport.isOffline = true;
      final bytes = randomBytes();
      final file = await tablet.add(bytes);
      await tablet.device.sync();
      await phone.sync();
      await phone.until((status) => status.elsewhere == 1);
      await expectLater(phone.files.read(file.id!), _notAvailable);
      tablet.transport.isOffline = false;
      await tablet.finish();
      await phone.finish();
      expect(phone.files.status.elsewhere, 0);
      expect(await phone.files.read(file.id!), bytes);
    });

    test('counts as not uploaded from the start', () async {
      tablet.transport.isOffline = true;
      await tablet.device.session.db.transaction(
        (transaction) => tablet.files.add(randomBytes(), contentType: 'image/webp', transaction: transaction),
      );
      await tablet.files.wake();
      expect(tablet.files.status.uploads, 1);
    });

    test('survives a hidden row before its first upload attempt', () async {
      final delays = _LongRetry();
      final device = await FileDevice.open(account, port: server().port, delays: delays);
      device.transport.isOffline = true;
      await device.add(randomBytes());
      await delays.failed.future;
      final bytes = randomBytes();
      final staged = await device.files.stage(bytes, contentType: 'image/png');
      await device.device.session.db.transaction((tx) => device.files.insert([staged], transaction: tx));
      final id = staged.id!;
      await OfflineFile.db.deleteRow(device.device.session, staged);
      await device.files.discard([staged]);
      expect(await device.fileOf(id).readAsBytes(), bytes);
      expect(device.transport.calls.where((call) => call.$2 == id), isEmpty);
      await device.restart(transport: TestTransport(device.device.client)..isOffline = true);
      expect(await device.fileOf(id).readAsBytes(), bytes);
      expect(device.fileOf(id, '.pending').existsSync(), isTrue);
    });

    test('is kept if its row disappears', () async {
      tablet.transport.isOffline = true;
      final file = await tablet.add(randomBytes());
      await tablet.restart(transport: TestTransport(tablet.device.client)..isOffline = true);
      await OfflineFile.db.deleteRow(tablet.device.session, file);
      await tablet.restart();
      expect(tablet.fileOf(file.id!).existsSync(), isTrue);
    });
  });

  group('An upload', () {
    test('goes on by itself once there is a connection', () async {
      await tablet.device.sync();
      tablet.transport.isOffline = true;
      await tablet.add(randomBytes());
      await tablet.device.sync();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(tablet.files.status.uploads, 1);
      tablet.transport.isOffline = false;
      // Without a wake.
      await tablet.until((status) => status.uploads == 0);
    });

    test('is not repeated if only the answer of the confirmation is lost', () async {
      final file = await tablet.add(randomBytes());
      var uploads = 0;
      tablet.transport
        ..onUpload = (upload) {
          uploads++;
          return upload();
        }
        ..onConfirm = (confirm) async {
          await confirm();
          tablet.transport.onConfirm = null;
          throw const SocketException('The answer is lost');
        };
      await tablet.finish();
      expect(uploads, 1);
      expect(await server().call(objectsOf, account), [file.id]);
    });

    test('is confirmed if only its own answer is lost', () async {
      final file = await tablet.add(randomBytes());
      tablet.transport.onUpload = (upload) async {
        await upload();
        tablet.transport.onUpload = null;
        throw const SocketException('The answer is lost');
      };
      await tablet.finish();
      expect(await server().call(objectsOf, account), [file.id]);
    });

    test('is confirmed after the server crashed between checking and noting it', () async {
      final bytes = randomBytes();
      final file = await tablet.add(bytes);
      tablet.transport.onConfirm = (confirm) async {
        tablet.transport.onConfirm = null;
        await server().call(verifyOnly, (account, file.id!));
        await confirm();
      };
      await tablet.finish();
      await phone.finish();
      expect(await phone.files.read(file.id!), bytes);
    });

    test('is repeated if other bytes arrived', () async {
      final bytes = randomBytes();
      final file = await tablet.add(bytes);
      tablet.transport.onUpload = (_) async {
        tablet.transport.onUpload = null;
        await server().call(storeWrong, (account, file.id!, bytes.length));
      };
      await tablet.finish();
      expect(tablet.transport.count('confirmUpload'), greaterThan(1));
      await phone.finish();
      expect(await phone.files.read(file.id!), bytes);
    });

    test('can be confirmed several times at once', () async {
      final file = await tablet.add(randomBytes());
      tablet.transport.onConfirm = (confirm) => Future.wait([for (var i = 0; i < 5; i++) confirm()]);
      await tablet.finish();
      expect(await server().call(objectsOf, account), [file.id]);
      expect(await server().call(reservationsOf, account), isEmpty);
    });

    test('cannot replace a confirmed file', () async {
      final bytes = randomBytes();
      final file = await tablet.add(bytes);
      String? link;
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      tablet.transport.onConfirm = (confirm) async {
        link = (await transport.createUpload(file.id!)).description;
        await confirm();
      };
      await tablet.finish();
      await transport.upload(link!, randomBytes(bytes.length));
      expect((await transport.createUpload(file.id!)).description, isNull);
      await phone.finish();
      expect(await phone.files.read(file.id!), bytes);
    });

    test('of more or fewer bytes than announced is refused', () async {
      tablet.transport.isOffline = true;
      final bytes = randomBytes();
      final file = await tablet.add(bytes);
      await tablet.device.sync();
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      for (final length in [bytes.length + 1, bytes.length - 1]) {
        await transport.upload((await transport.createUpload(file.id!)).description!, randomBytes(length));
        await expectLater(transport.confirmUpload(file.id!), _refused(OfflineFilesProblem.notUploaded));
      }
      tablet.transport.isOffline = false;
      await tablet.finish();
    });

    test('is made again if the server has lost its confirmation', () async {
      final file = await tablet.add(randomBytes());
      await tablet.finish();
      await server().call(forget, (account, file.id!));
      await tablet.restart();
      await tablet.until((status) => status.uploads == 1);
      await tablet.until((status) => status.uploads == 0);
      expect(await server().call(objectsOf, account), [file.id]);
    });

    test('that always takes too long does not hold up the others', () async {
      tablet.transport.isOffline = true;
      for (var i = 0; i < 6; i++) {
        await tablet.add(randomBytes(1000));
      }
      final transport = TestTransport(tablet.device.client);
      final rows = await OfflineFile.db.find(tablet.device.session);
      // As many as there are transfers at once.
      transport.tooSlow.addAll([for (final row in rows.take(3)) row.id!]);
      await tablet.device.sync();
      await tablet.files.close();
      final files = await tablet.device.client.offlineFiles.open(
        tablet.device.session,
        userId: account,
        transport: transport,
        directory: tablet.directory,
        // Longer than the calls, so that all have failed before the next attempt.
        delays: RetryDelays(first: const Duration(seconds: 1), longest: const Duration(seconds: 1)),
      );
      addTearDown(files.close);
      await files.statusChanges.firstWhere((s) => s.uploads == 3).timeout(const Duration(seconds: 10));
      expect(await server().call(objectsOf, account), unorderedEquals([for (final row in rows.skip(3)) row.id]));
    });

    test('is not repeated for an answer that was outdated when it arrived', () async {
      tablet.transport.isOffline = true;
      await tablet.add(randomBytes());
      await tablet.device.sync();
      final transport = TestTransport(tablet.device.client);
      final resume = Completer<void>();
      final answered = Completer<void>();
      transport.onConfirmed = () async {
        answered.complete();
        await resume.future;
      };
      await tablet.restart(transport: transport);
      await answered.future;
      await tablet.until((status) => status.uploads == 0);
      final changes = <OfflineFilesStatus>[];
      tablet.files.statusChanges.listen(changes.add);
      resume.complete();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(changes, isEmpty);
      expect(transport.count('createUpload'), 1);
    });

    for (final (name, length) in [('shorter', 100), ('changed', 20 * 1024)]) {
      test('whose copy is $name is replaced once another device has restored it', () async {
        final bytes = randomBytes();
        final id = (await tablet.add(bytes)).id!;
        await tablet.finish();
        await phone.finish();
        await server().call(forget, (account, id));
        await tablet.restart(meanwhile: () => tablet.fileOf(id).writeAsBytes(randomBytes(length)));
        await tablet.until((status) => status.lost.contains(id));
        expect(tablet.files.isOnDevice(id), isFalse);
        await phone.restart();
        await phone.until((status) => status.uploads == 1);
        await phone.until((status) => status.isDone);
        await tablet.sync();
        await tablet.until((status) => status.isDone);
        expect(await tablet.files.read(id), bytes);
        await tablet.restart();
        expect(await tablet.files.read(id), bytes);
      });
    }

    test('that cannot be read does not hold up the others', () async {
      // The server has it, but the answer is lost.
      tablet.transport.onConfirm = (confirm) async {
        await confirm();
        throw const SocketException('Interrupted');
      };
      final id = (await tablet.add(randomBytes())).id!;
      await tablet.sync();
      while ((await server().call(objectsOf, account)).isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      tablet.transport.isOffline = true;
      final transport = TestTransport(tablet.device.client);
      var answers = 0;
      transport.onConfirmed = () async => answers++;
      void allow(String mode) => expect(Process.runSync('chmod', [mode, tablet.fileOf(id).path]).exitCode, 0);
      await tablet.restart(transport: transport, meanwhile: () async => allow('000'));
      // Longer than several pauses.
      await Future<void>.delayed(const Duration(seconds: 1));
      expect(answers, 1);
      expect(tablet.files.status.uploads, 1);
      expect(tablet.fileOf(id, '.pending').existsSync(), isTrue);
      allow('600');
      await tablet.files.wake();
      await tablet.until((status) => status.isDone);
    });

    test('that was confirmed is fetched again if the copy got shorter', () async {
      final bytes = randomBytes();
      final id = (await tablet.add(bytes)).id!;
      await tablet.finish();
      await tablet.restart(meanwhile: () => tablet.fileOf(id).writeAsBytes(randomBytes(100)));
      expect(await tablet.files.read(id), bytes);
    });

    test('is made again even if its marker cannot be written', () async {
      final id = (await tablet.add(randomBytes())).id!;
      await tablet.finish();
      await server().call(forget, (account, id));
      void allow(String mode) => expect(Process.runSync('chmod', [mode, tablet.directory.path]).exitCode, 0);
      addTearDown(() => allow('700'));
      // As on a full device.
      await tablet.restart(meanwhile: () async => allow('500'));
      await tablet.until((status) => status.uploads == 1);
      await tablet.until((status) => status.isDone);
      expect(await server().call(objectsOf, account), [id]);
      expect(tablet.fileOf(id, '.pending').existsSync(), isFalse);
    });

    test('whose bytes got lost is reported', () async {
      tablet.transport.isOffline = true;
      final gone = await tablet.add(randomBytes());
      final changed = await tablet.add(randomBytes());
      await tablet.restart(
        meanwhile: () async {
          await tablet.fileOf(gone.id!).delete();
          await tablet.fileOf(changed.id!).writeAsBytes(randomBytes());
        },
      );
      await tablet.sync();
      await tablet.until((status) => status.uploads == 0);
      expect(tablet.files.status.lost, {gone.id, changed.id});
      expect(await server().call(objectsOf, account), isEmpty);
    });
  });

  group('A download', () {
    late Uint8List bytes;
    late OfflineFile file;

    setUp(() async {
      bytes = randomBytes(100 * 1024);
      file = await tablet.add(bytes);
      await tablet.finish();
    });

    test('that is interrupted begins again', () async {
      phone.transport.onDownload = (_) async* {
        phone.transport.onDownload = null;
        yield bytes.sublist(0, 1000);
        throw const SocketException('Interrupted');
      };
      await phone.sync();
      await phone.until((status) => status.downloads == 1);
      await phone.until((status) => status.isDone);
      expect(await phone.files.read(file.id!), bytes);
      expect(
        phone.directory.listSync().map((entry) => entry.uri.pathSegments.last),
        unorderedEquals(['.offline-files.lock', file.id!.uuid]),
      );
    });

    for (final (name, wrong) in [
      ('other bytes', randomBytes(100 * 1024)),
      ('too few bytes', randomBytes(1000)),
      ('too many bytes', randomBytes(200 * 1024)),
    ]) {
      test('of $name is not kept', () async {
        phone.transport.onDownload = (_) => Stream.value(wrong);
        await phone.device.sync();
        await phone.until((status) => status.downloads == 1);
        await expectLater(phone.files.read(file.id!), _notAvailable);
        expect(phone.files.isOnDevice(file.id!), isFalse);
        phone.transport.onDownload = null;
        await phone.finish();
        expect(await phone.files.read(file.id!), bytes);
      });
    }

    test('that finds the device full holds back the others, but no uploads', () async {
      for (var i = 0; i < 9; i++) {
        await tablet.add(randomBytes(1000));
      }
      await tablet.finish();
      final delays = _LongRetry();
      final full = await FileDevice.open(account, port: server().port, delays: delays);
      full.transport.onDownload = (_) => Stream.error(
        FileSystemException('Full on purpose', '', OSError('No space left on device', Platform.isWindows ? 112 : 28)),
      );
      await full.sync();
      await delays.failed.future;
      await pumpEventQueue();
      // As many as there are transfers at once.
      expect(full.transport.count('createDownload'), lessThanOrEqualTo(3));
      final id = (await full.add(randomBytes(1000))).id!;
      // Tries the downloads once more.
      await full.sync();
      await full.until((status) => status.uploads == 0);
      expect(await server().call(objectsOf, account), contains(id));
      expect(full.transport.count('createDownload'), lessThanOrEqualTo(6));
      expect(full.files.status.downloads, 10);

      full.transport.onDownload = null;
      expect(await full.files.read(file.id!), bytes);
      await full.sync();
      await full.until((status) => status.isDone);
    });

    test('of a file that is read comes before all others', () async {
      final others = [for (var i = 0; i < 6; i++) await tablet.add(randomBytes(1000))];
      // Those made in the same millisecond are in no order.
      final ids = [for (final other in others) other.id!]..sort((a, b) => b.uuid.compareTo(a.uuid));
      await tablet.finish();
      final isAsked = Completer<void>();
      phone.transport.onDownload = (bytes) async* {
        await isAsked.future;
        yield* bytes;
      };
      await phone.sync();
      await phone.until((status) => status.downloads == 7);
      // The oldest would be the last.
      final reading = phone.files.read(file.id!);
      isAsked.complete();
      expect(await reading, bytes);
      await phone.finish();
      final order = [
        for (final (call, id) in phone.transport.calls)
          if (call == 'createDownload') id,
      ];
      expect(order, hasLength(7));
      expect(order, [...ids.take(3), file.id, ...ids.skip(3)]);
    });

    test('is not started twice for several who read it', () async {
      await phone.device.sync();
      final results = await Future.wait([for (var i = 0; i < 4; i++) phone.files.read(file.id!)]);
      expect(results, everyElement(bytes));
      expect(phone.transport.count('createDownload'), 1);
    });

    test('leaves nothing in memory for each chunk', () async {
      const chunks = 50000;
      final content = Uint8List(chunks);
      final id = (await tablet.add(content)).id!;
      await tablet.finish();
      await phone.device.sync();
      phone.transport.onDownload = (_) => Stream.fromIterable(Iterable.generate(chunks, (_) => const [0]));
      Future<int> memoryAfter(int times) async {
        for (var i = 0; i < times; i++) {
          final copy = phone.fileOf(id);
          if (copy.existsSync()) await copy.delete();
          expect(await phone.files.read(id), content);
        }
        return ProcessInfo.currentRss;
      }

      // The first ones let the heap grow to what it needs.
      final before = await memoryAfter(2);
      // It was more than 100 MB when each chunk left something.
      expect(await memoryAfter(4) - before, lessThan(50 * 1024 * 1024));
    });

    test('ends with the files', () async {
      final hangs = Completer<void>();
      phone.transport.onDownload = (_) async* {
        yield bytes.sublist(0, 1000);
        await hangs.future;
      };
      await phone.device.sync();
      final reading = expectLater(phone.files.read(file.id!), _notAvailable);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await phone.files.close().timeout(const Duration(seconds: 2));
      await reading;
      hangs.complete();
      expect(phone.directory.listSync().map((entry) => entry.uri.pathSegments.last), ['.offline-files.lock']);
      await expectLater(phone.files.read(file.id!), throwsStateError);
    });

    test('cannot be read without the temporary credentials', () async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      addTearDown(transport.close);
      final url = Uri.parse((await transport.createDownload(file.id!)).url);
      if (s3Port != null) {
        expect(url.port, s3Port);
        expect(url.path, '/offline-files/$account/${file.id}');
      }
      final unsigned = url.replace(query: '');
      await expectLater(transport.download('$unsigned').drain<void>(), throwsA(anything));
      expect(await transport.download('$url').expand((chunk) => chunk).toList(), bytes);
    });

    test('needs a link that has not expired', () async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      final url = (await transport.createDownload(file.id!)).url;
      expect(await transport.download(url).expand((chunk) => chunk).toList(), bytes);
      if (s3Port == null) {
        await server().call(expireLinks, null);
      } else {
        await Future<void>.delayed(s3LinkDuration + const Duration(seconds: 1));
      }
      await expectLater(transport.download(url).drain<void>(), throwsA(anything));
    });

    test('fails while offline and works afterwards', () async {
      phone.transport.isOffline = true;
      await phone.device.sync();
      await expectLater(phone.files.read(file.id!), _notAvailable);
      phone.transport.isOffline = false;
      expect(await phone.files.read(file.id!), bytes);
    });
  });

  group('Eviction', () {
    test('frees the space for good, until somebody reads the file', () async {
      final bytes = randomBytes();
      final id = (await tablet.add(bytes)).id!;
      final kept = (await tablet.add(randomBytes())).id!;
      await tablet.finish();
      await phone.finish();
      expect(phone.files.localFiles, {id, kept});

      expect(await phone.files.evict([id, const Uuid().v7obj()]), {id});
      expect(phone.fileOf(id).existsSync(), isFalse);
      expect(phone.files.isOnDevice(id), isFalse);
      expect(phone.files.localFiles, {kept});
      expect(await phone.files.evict([id]), isEmpty);
      // Eager downloads leave it alone, also after a restart.
      phone.transport.calls.clear();
      await phone.sync();
      expect(phone.files.status.isDone, isTrue);
      await phone.restart();
      await phone.sync();
      await pumpEventQueue();
      expect(phone.files.status.isDone, isTrue);
      expect(phone.transport.count('createDownload'), 0);
      expect(phone.files.localFiles, {kept});
      // The others are not affected.
      expect(tablet.files.localFiles, {id, kept});

      expect(await phone.files.read(id), bytes);
      await phone.restart();
      expect(phone.files.localFiles, {id, kept});
      expect(phone.fileOf(id, '.evicted').existsSync(), isFalse);
    });

    test('keeps what may be the only copy', () async {
      final lost = (await tablet.add(randomBytes())).id!;
      await tablet.finish();
      tablet.transport.isOffline = true;
      final pending = (await tablet.add(randomBytes())).id!;
      final staged = (await tablet.files.stage(randomBytes(), contentType: 'image/webp')).id!;
      final all = {lost, pending, staged};
      // The server cannot be asked.
      await expectLater(tablet.files.evict(all), throwsA(isA<SocketException>()));
      expect(tablet.files.localFiles, all);
      tablet.transport.isOffline = false;
      await server().call(forget, (account, lost));
      expect(await tablet.files.evict(all), isEmpty);
      expect(tablet.files.localFiles, all);
    });

    test('needs no connection for files whose row is gone', () async {
      final id = (await tablet.add(randomBytes())).id!;
      await tablet.finish();
      await server().call(maintain, null);
      await server().call(ageMark, (account, id));
      await server().call(expireUploads, account);
      expect(await server().call(collect, account), 1);
      await tablet.sync();
      expect(await OfflineFile.db.find(tablet.device.session), isEmpty);
      expect(tablet.files.localFiles, {id});
      tablet.transport.isOffline = true;
      expect(await tablet.files.evict(tablet.files.localFiles), {id});
      expect(tablet.directory.listSync().map((entry) => entry.uri.pathSegments.last), ['.offline-files.lock']);
    });

    test('does not take a file away from somebody who reads it', () async {
      final bytes = randomBytes();
      final id = (await tablet.add(bytes)).id!;
      await tablet.finish();
      await phone.finish();
      final reading = phone.files.read(id);
      expect(await phone.files.evict([id]), isEmpty);
      expect(await reading, bytes);
      for (var i = 0; i < 20; i++) {
        // Also while it is downloaded again.
        await phone.files.evict([id]);
        final (read, _, _) = await (
          phone.files.read(id),
          phone.files.evict([id]),
          Future<void>.delayed(Duration(milliseconds: i), () => phone.files.evict([id])),
        ).wait;
        expect(read, bytes);
      }
    });

    test('needs access to the space, but not to write', () async {
      final reader = await open(await server().newAccount());
      final space = await server().call(share, (account, reader.device.account));
      await tablet.sync();
      final id = await uploadShared(space, randomBytes());
      await reader.sync();
      final files = await shared(reader, space);
      await files.read(id);
      expect(await files.evict([id]), {id});
      await files.read(id);
      await server().call(revokeReader, (space, reader.device.account));
      await reader.sync();
      await expectLater(files.evict([id]), _refused(OfflineFilesProblem.accessDenied));
      expect(files.localFiles, {id});
    });
  });

  group('The limits', () {
    test('refuse a file that is too large', () async {
      await tablet.add(randomBytes(testMaxFileSize + 1));
      final small = await tablet.add(randomBytes());
      await tablet.sync();
      await tablet.until((status) => status.problem == OfflineFilesProblem.tooLarge && status.uploads == 1);
      // It does not keep others back.
      expect(await server().call(objectsOf, account), [small.id]);
    });

    test('refuse what does not fit into the space, also at once', () async {
      for (var i = 0; i < 4; i++) {
        await tablet.add(randomBytes(testMaxFileSize));
        await phone.add(randomBytes(testMaxFileSize));
      }
      await Future.wait([tablet.sync(), phone.sync()]);
      await tablet.until((status) => status.problem != null);
      await phone.until((status) => status.problem != null);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(await server().call(objectsOf, account), hasLength(2));
      expect(tablet.files.status.uploads + phone.files.status.uploads, 6);
      expect(tablet.files.status.problem, OfflineFilesProblem.quotaExceeded);
    });

    test('count a reservation once, and not any more once it has expired', () async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      tablet.transport.isOffline = true;
      final files = [for (var i = 0; i < 3; i++) await tablet.add(randomBytes(testMaxFileSize))];
      await tablet.device.sync();
      for (var i = 0; i < 3; i++) {
        await transport.createUpload(files[0].id!);
      }
      await transport.createUpload(files[1].id!);
      await expectLater(transport.createUpload(files[2].id!), _refused(OfflineFilesProblem.quotaExceeded));
      await server().call(expireReservations, account);
      await transport.createUpload(files[2].id!);
      await expectLater(transport.confirmUpload(files[0].id!), _refused(OfflineFilesProblem.notReserved));
      await expectLater(transport.confirmUpload(files[2].id!), _refused(OfflineFilesProblem.notUploaded));
    });
  });

  test('Another account can neither get, confirm nor replace a file', () async {
    final file = await tablet.add(randomBytes());
    await tablet.finish();
    final stranger = await open(await server().newAccount());
    final endpoint = Caller(stranger.device.client).offlineFiles;
    for (final space in [null, account]) {
      final problem = space == null ? OfflineFilesProblem.notAvailable : OfflineFilesProblem.accessDenied;
      await expectLater(endpoint.createDownload(file.id!, space: space), _refused(problem));
    }
    await expectLater(endpoint.createUpload(file.id!), _refused(OfflineFilesProblem.notSynchronized));
    await expectLater(endpoint.confirmUpload(file.id!), _refused(OfflineFilesProblem.notReserved));
    await expectLater(endpoint.createUpload(file.id!, space: account), _refused(OfflineFilesProblem.accessDenied));
    await expectLater(endpoint.confirmUpload(file.id!, space: account), _refused(OfflineFilesProblem.accessDenied));
    await expectLater(endpoint.confirmed({file.id!}, space: account), _refused(OfflineFilesProblem.accessDenied));
    expect(await endpoint.confirmed({file.id!}), isEmpty);
  });

  group('A link made by the server', () {
    late Uint8List bytes;
    late OfflineFile file;

    setUp(() async {
      bytes = randomBytes();
      file = await tablet.add(bytes);
      await tablet.finish();
    });

    Future<List<int>> get(String url) async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      addTearDown(transport.close);
      return transport.download(url).expand((chunk) => chunk).toList();
    }

    test('works without membership for as long as asked', () async {
      final (short, _) = await server().call(linkFor, (account, file.id!, const Duration(seconds: 1)));
      final (long, _) = await server().call(linkFor, (account, file.id!, const Duration(days: 7)));
      final (usual, _) = await server().call(linkFor, (account, file.id!, null));
      expect(await get(usual!), bytes);
      // Longer than the default of the tests with S3 too.
      await Future<void>.delayed(s3LinkDuration + const Duration(seconds: 1));
      await expectLater(get(short!), throwsA(anything));
      expect(await get(long!), bytes);
    });

    test('says what the file is and how to save it only if asked', () async {
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      Future<(String?, String?)> headers(String? contentType, String? name) async {
        final url = await server().call(describedLinkFor, (account, file.id!, contentType, name));
        final response = await (await client.getUrl(Uri.parse(url))).close();
        expect(response.statusCode, HttpStatus.ok);
        expect(await response.expand((chunk) => chunk).toList(), bytes);
        return (response.headers.contentType?.mimeType, response.headers.value('content-disposition'));
      }

      const attachment = "attachment; filename*=UTF-8''my%20photo.jpg";
      expect(await headers('image/jpeg', null), ('image/jpeg', null));
      expect(await headers('image/jpeg', 'my photo.jpg'), ('image/jpeg', attachment));
      expect(await headers(null, 'my photo.jpg'), ('application/octet-stream', attachment));
      // The links before have changed nothing about the file.
      expect(await headers(null, null), ('application/octet-stream', null));
    });

    test('needs a positive duration', () async {
      await expectLater(server().call(linkFor, (account, file.id!, Duration.zero)), throwsStateError);
    });

    test('is only made for a confirmed file of an existing space', () async {
      final refused = (null, OfflineFilesProblem.notAvailable.name);
      final other = await server().newAccount();
      await (await open(other)).sync();
      expect(await server().call(hasSpace, other), isTrue);
      expect(await server().call(linkFor, (other, file.id!, null)), refused);

      tablet.transport.isOffline = true;
      final pending = await tablet.add(randomBytes());
      await tablet.device.sync();
      expect(await server().call(linkFor, (account, pending.id!, null)), refused);

      await server().call(deleteSpace, account);
      expect(await server().call(objectsOf, account), [file.id]);
      expect(await server().call(linkFor, (account, file.id!, null)), refused);
    });
  });

  test('Without a valid sign-in, transfers wait and the files stay', () async {
    final bytes = randomBytes();
    final file = await tablet.add(bytes);
    await tablet.finish();
    await server().revoke(account);
    final later = await tablet.add(bytes);
    await tablet.files.wake();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(tablet.files.status.uploads, 1);
    expect(await tablet.files.read(file.id!), bytes);
    expect(await tablet.files.read(later.id!), bytes);
    await server().let(account);
    await tablet.finish();
  });

  group('Opt-in retention', () {
    test('requires a live space, complete lookup and positive grace period', () async {
      final id = (await tablet.add(randomBytes())).id!;
      await tablet.finish();
      await server().call(maintain, null);
      await server().call(ageMark, (account, id));
      await server().call(expireUploads, account);
      await expectLater(server().call(collectWithoutLookup, account), throwsStateError);
      await expectLater(server().call(collectImmediately, account), throwsStateError);
      await server().call(deleteSpace, account);
      await expectLater(server().call(collect, account), throwsStateError);
      expect(await server().call(hasSpace, account), isFalse);
      expect(await server().call(isStored, (account, id)), isTrue);
    });

    test('maintenance retains old objects and a fresh reference restarts the grace period', () async {
      final session = tablet.device.session;
      final id = (await tablet.add(randomBytes())).id!;
      await tablet.finish();
      expect(await server().call(collect, account), 0);
      await server().call(ageMark, (account, id));
      await server().call(expireUploads, account);
      await server().call(maintain, null);
      expect(await server().call(isStored, (account, id)), isTrue);

      final attachment = await Attachment.db.insertRow(session, Attachment(fileId: id));
      await tablet.sync();
      expect(await server().call(collect, account), 0);
      expect(await server().call(unreferencedOf, account), isEmpty);
      await Attachment.db.deleteRow(session, attachment);
      await tablet.sync();
      expect(await server().call(collect, account), 0);
      expect(await server().call(collect, account), 0);
      expect(await server().call(isStored, (account, id)), isTrue);
      await server().call(ageMark, (account, id));
      expect(await server().call(collect, account), 1);
      expect(await server().call(collect, account), 0);
      expect(await server().call(isStored, (account, id)), isFalse);
    });

    test('retirement waits for links, survives interruption and reclaims quota only after deletion', () async {
      final id = (await tablet.add(randomBytes(testMaxFileSize))).id!;
      final kept = (await tablet.add(randomBytes(testMaxFileSize))).id!;
      await tablet.finish();
      await server().call(maintain, null);
      await server().call(ageMark, (account, id));
      expect(await server().call(collect, account), 0);
      await server().call(expireUploads, account);
      await expectLater(server().call(collectWithoutStorage, account), throwsStateError);
      expect(await server().call(isStored, (account, id)), isTrue);
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      addTearDown(transport.close);
      expect(await transport.confirmed({id, kept}), {kept});
      await expectLater(transport.createDownload(id), _refused(OfflineFilesProblem.notAvailable));
      await expectLater(transport.createUpload(id), _refused(OfflineFilesProblem.notAvailable));
      await expectLater(transport.confirmUpload(id), _refused(OfflineFilesProblem.notAvailable));
      tablet.transport.isOffline = true;
      final next = (await tablet.add(randomBytes(testMaxFileSize))).id!;
      await tablet.device.sync();
      await expectLater(transport.createUpload(next), _refused(OfflineFilesProblem.quotaExceeded));
      await server().call(maintain, null);
      expect(await server().call(isStored, (account, id)), isFalse);
      expect(await server().call(isStored, (account, kept)), isTrue);
      expect((await transport.createUpload(next)).description, isNotNull);
    });

    test('a device that has not heard of a retirement keeps its copy, but does not wait for an upload', () async {
      final bytes = randomBytes();
      final id = (await tablet.add(bytes)).id!;
      await tablet.finish();
      await server().call(maintain, null);
      await server().call(ageMark, (account, id));
      await server().call(expireUploads, account);
      expect(await server().call(collect, account), 1);
      await tablet.restart();
      await tablet.until((status) => status.uploads == 1);
      await tablet.until((status) => status.isDone);
      expect(tablet.transport.count('createUpload'), 1);
      expect(tablet.fileOf(id, '.pending').existsSync(), isFalse);
      expect(await tablet.files.read(id), bytes);
    });

    test('a late offline reference can be repaired from cached bytes after a restart', () async {
      final bytes = randomBytes();
      final old = (await tablet.add(bytes)).id!;
      await tablet.finish();
      await phone.finish();
      final late = await Attachment.db.insertRow(phone.device.session, Attachment(fileId: old));
      await server().call(maintain, null);
      await server().call(ageMark, (account, old));
      await server().call(expireUploads, account);
      expect(await server().call(collect, account), 1);
      await phone.sync();
      await phone.restart();
      final session = phone.device.session;
      expect(await OfflineFile.db.findById(session, old), isNull);
      expect((await Attachment.db.findById(session, late.id!))!.fileId, old);
      final other = await open(account);
      await other.finish();
      await expectLater(other.files.read(old), _notAvailable);
      expect((await Attachment.db.findById(other.device.session, late.id!))!.fileId, old);
      final cached = await phone.files.read(old);
      expect(cached, bytes);
      final fresh = await session.db.transaction((tx) async {
        final file = await phone.files.add(cached, contentType: 'image/webp', transaction: tx);
        await Attachment.db.updateRow(session, late.copyWith(fileId: file.id!), transaction: tx);
        return file.id!;
      });
      await phone.finish();
      await other.finish();
      expect((await Attachment.db.findById(other.device.session, late.id!))!.fileId, fresh);
      expect(await other.files.read(fresh), bytes);
      await expectLater(other.files.read(old), _notAvailable);
      expect(await server().call(isStored, (account, old)), isFalse);
    });
  });

  group('Every night', () {
    test('maintenance leaves a deleted space and its retained objects alone', () async {
      final file = await tablet.add(randomBytes());
      await tablet.finish();
      await server().call(deleteSpace, account);
      await server().call(maintain, null);
      expect(await server().call(hasSpace, account), isFalse);
      expect(await server().call(objectsOf, account), [file.id]);
    });

    test('the files of a deleted space are deleted, and those that arrive late too', () async {
      final file = await tablet.add(randomBytes());
      await tablet.finish();
      final other = await open(await server().newAccount());
      final kept = await other.add(randomBytes());
      await other.finish();
      tablet.transport.isOffline = true;
      final late = await tablet.add(randomBytes());
      await tablet.device.sync();
      await ServerpodOfflineFilesTransport(tablet.device.client).createUpload(late.id!);

      await expectLater(server().call(deleteFiles, account), throwsStateError);
      expect(await server().call(isStored, (account, file.id!)), isTrue);
      await server().call(deleteSpace, account);
      expect(await server().call(deleteFiles, account), isFalse);
      expect(await server().call(isStored, (account, file.id!)), isFalse);

      await server().call(storeWrong, (account, late.id!, 3));
      await server().call(expireUploads, account);
      expect(await server().call(deleteFiles, account), isTrue);
      expect(await server().call(isStored, (account, late.id!)), isFalse);
      expect(await server().call(objectsOf, account), isEmpty);
      expect(await server().call(reservationsOf, account), isEmpty);
      expect(await server().call(isStored, (other.device.account, kept.id!)), isTrue);
    });

    test('a live attachment protects its file until the reference is removed', () async {
      final session = tablet.device.session;
      final attachment = await session.db.transaction((tx) async {
        final file = await tablet.files.add(randomBytes(), contentType: 'image/webp', transaction: tx);
        return Attachment.db.insertRow(session, Attachment(fileId: file.id!), transaction: tx);
      });
      await tablet.finish();
      await server().call(maintain, null);
      expect(await server().call(unreferencedOf, account), isEmpty);
      await Attachment.db.deleteRow(session, attachment);
      await tablet.sync();
      await server().call(maintain, null);
      expect(await server().call(unreferencedOf, account), {attachment.fileId});
    });

    test('requests that wait for a busy space do not hold up other spaces', () async {
      final other = await open(await server().newAccount());
      final requests = <Future<OfflineFileUpload> Function()>[];
      for (final device in [tablet, other]) {
        device.transport.isOffline = true;
        final id = (await device.add(randomBytes())).id!;
        await device.device.sync();
        final transport = ServerpodOfflineFilesTransport(device.device.client);
        requests.add(() => transport.createUpload(id));
      }
      await server().call(holdSpace, (account, const Duration(seconds: 3)));
      var finished = 0;
      // More than can work at once.
      final waiting = [for (var i = 0; i < 10; i++) requests.first().whenComplete(() => finished++)];
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await requests.last();
      expect(finished, 0);
      await Future.wait(waiting);
    });

    test('the space cannot be deleted while a request works in it', () async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      tablet.transport.isOffline = true;
      final id = (await tablet.add(randomBytes())).id!;
      await tablet.device.sync();
      var isDone = false;
      final deletion = server().call(deleteMeanwhile, (account, maintains: false)).whenComplete(() => isDone = true);
      while (!isDone) {
        await transport.createUpload(id);
      }
      expect(await deletion, isTrue);
      expect(await server().call(reservationsOf, account), [id]);
    });

    test('more requests at once than there are connections all succeed', () async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      tablet.transport.isOffline = true;
      final id = (await tablet.add(randomBytes())).id!;
      await tablet.device.sync();
      final uploads = [for (var i = 0; i < 50; i++) transport.createUpload(id)];
      for (final upload in await Future.wait(uploads).timeout(const Duration(seconds: 15))) {
        expect(upload.description, isNotNull);
      }
    });

    test('the space cannot be deleted while the maintenance works in it', () async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      tablet.transport.isOffline = true;
      final bytes = randomBytes();
      final id = (await tablet.add(bytes)).id!;
      await tablet.device.sync();
      await transport.upload((await transport.createUpload(id)).description!, bytes);
      await server().call(expireReservations, account);
      expect(await server().call(deleteMeanwhile, (account, maintains: true)), isTrue);
      expect(await server().call(objectsOf, account), [id]);
      await server().call(deleteSpace, account);
      expect(await server().call(hasSpace, account), isFalse);
    });

    for (final deletesSpace in [false, true]) {
      test('a file is not confirmed if its ${deletesSpace ? 'space' : 'upload'} is removed meanwhile', () async {
        final transport = ServerpodOfflineFilesTransport(tablet.device.client);
        tablet.transport.isOffline = true;
        final bytes = randomBytes();
        final id = (await tablet.add(bytes)).id!;
        await tablet.device.sync();
        await transport.upload((await transport.createUpload(id)).description!, bytes);
        await server().call(expireReservations, account);
        await server().call(maintainInterrupted, (account, id, deletesSpace: deletesSpace));
        expect(await server().call(objectsOf, account), isEmpty);
        expect(await server().call(hasSpace, account), !deletesSpace);
        if (deletesSpace) expect(await server().call(deleteFiles, account), isTrue);
      });
    }

    test('an upload that was not confirmed is settled', () async {
      final transport = ServerpodOfflineFilesTransport(tablet.device.client);
      tablet.transport.isOffline = true;
      final bytes = randomBytes();
      final [right, wrong, missing] = [for (var i = 0; i < 3; i++) await tablet.add(bytes)];
      await tablet.device.sync();
      await transport.upload((await transport.createUpload(right.id!)).description!, bytes);
      await transport.createUpload(wrong.id!);
      await server().call(storeWrong, (account, wrong.id!, bytes.length));
      await transport.createUpload(missing.id!);
      await server().call(maintain, null);
      expect(await server().call(reservationsOf, account), hasLength(3));
      await server().call(expireReservations, account);
      await server().call(maintain, null);
      expect(await server().call(reservationsOf, account), isEmpty);
      expect(await server().call(objectsOf, account), [right.id]);
      // The others can still be uploaded.
      tablet.transport.isOffline = false;
      await tablet.finish();
      expect(await server().call(objectsOf, account), hasLength(3));
    });
  });
}

/// Observe the first failed attempt and ensure the timer cannot rescue a test.
class _LongRetry() extends RetryDelays {
  final failed = Completer<void>();

  @override
  Duration after(int failures) {
    if (!failed.isCompleted) failed.complete();
    return const Duration(hours: 1);
  }
}
