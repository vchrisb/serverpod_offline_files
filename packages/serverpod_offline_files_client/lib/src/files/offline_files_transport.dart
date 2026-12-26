import 'dart:async';
import 'dart:io' show HttpException;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:serverpod_client/serverpod_client.dart';
import 'package:serverpod_offline_files_client/src/protocol/protocol.dart';

/// The way to the server. Tests replace it to let it fail.
abstract interface class OfflineFilesTransport {
  /// Asks where to upload a file. Without a description, the server has it already.
  Future<OfflineFileUpload> createUpload(UuidValue fileId);

  /// Its end says nothing about success: only [confirmUpload] does.
  Future<void> upload(String description, Uint8List bytes);

  /// Has the server check the uploaded bytes. The file is only safe once this has returned.
  Future<void> confirmUpload(UuidValue fileId);

  /// Asks for a link to download a file, and what to expect there.
  Future<OfflineFileDownload> createDownload(UuidValue fileId);

  /// The bytes at [url]. Throws if there is an error or a long silence. An [HttpException] means that
  /// the storage answered and refused this file, so that others are still tried.
  Stream<List<int>> download(String url);

  /// Which of [fileIds] the server has.
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds);

  /// Ends the downloads.
  void close();
}

/// Transfers files through the module's endpoint and the links it hands out.
class ServerpodOfflineFilesTransport implements OfflineFilesTransport {
  /// For the files of [space], through the connection and authentication of [client].
  ServerpodOfflineFilesTransport(
    ServerpodClientShared client, {
    this.space,
    this.timeout = const Duration(seconds: 30),
    this.slowestUpload = 16 * 1024,
  }) : _endpoint = Caller(client).offlineFiles;

  /// The space of the files, or null for the account's own.
  final UuidValue? space;

  /// For a call, and for a silence during a download.
  final Duration timeout;

  /// Bytes per second. A slower upload is given up.
  final int slowestUpload;

  static const _maxConfirmed = 500;

  final EndpointOfflineFiles _endpoint;
  final http.Client _http = http.Client();

  @override
  Future<OfflineFileUpload> createUpload(UuidValue fileId) =>
      _endpoint.createUpload(fileId, space: space).timeout(timeout);

  /// With a time limit, as Serverpod 4.2.0 can wait forever if the server cannot be reached
  /// (serverpod/serverpod#5969).
  @override
  Future<void> upload(String description, Uint8List bytes) => FileUploader(
    description,
  ).uploadByteData(ByteData.sublistView(bytes)).timeout(timeout + Duration(seconds: bytes.length ~/ slowestUpload));

  /// Takes longer, as the server reads the whole file.
  @override
  Future<void> confirmUpload(UuidValue fileId) => _endpoint.confirmUpload(fileId, space: space).timeout(timeout * 2);

  @override
  Future<OfflineFileDownload> createDownload(UuidValue fileId) =>
      _endpoint.createDownload(fileId, space: space).timeout(timeout);

  @override
  Stream<List<int>> download(String url) async* {
    final uri = Uri.parse(url);
    final response = await _http.send(http.Request('GET', uri)).timeout(timeout);
    if (response.statusCode != 200) {
      // Without the query, which has the key.
      throw HttpException('Status ${response.statusCode}', uri: uri.replace(query: ''));
    }
    yield* response.stream.timeout(timeout);
  }

  @override
  Future<Set<UuidValue>> confirmed(Set<UuidValue> fileIds) async {
    final ids = fileIds.toList();
    return {
      for (var start = 0; start < ids.length; start += _maxConfirmed)
        ...await _endpoint.confirmed(ids.skip(start).take(_maxConfirmed).toSet(), space: space).timeout(timeout),
    };
  }

  @override
  void close() => _http.close();
}
