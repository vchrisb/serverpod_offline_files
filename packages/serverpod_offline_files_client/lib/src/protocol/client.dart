/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_offline_files_client/src/protocol/offline_file_download.dart' as _iswadqvh;
import 'package:serverpod_offline_files_client/src/protocol/offline_file_upload.dart' as _i3p95ur6;

/// Moves the bytes of files, whose rows `serverpod_offline_sync` synchronizes. Each call is about a
/// file of a space, by default the account's own.
/// {@category Endpoint}
class EndpointOfflineFiles extends _isc.EndpointRef {
  EndpointOfflineFiles(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'serverpod_offline_files.offlineFiles';

  /// Keeps room for a file and says where to upload it.
  _ida.Future<_i3p95ur6.OfflineFileUpload> createUpload(
    _isc.UuidValue fileId, {
    _isc.UuidValue? space,
  }) => caller.callServerEndpoint<_i3p95ur6.OfflineFileUpload>(
    'serverpod_offline_files.offlineFiles',
    'createUpload',
    {
      'fileId': fileId,
      'space': space,
    },
  );

  /// Checks what was uploaded. The file is only safe once this has returned.
  _ida.Future<void> confirmUpload(
    _isc.UuidValue fileId, {
    _isc.UuidValue? space,
  }) => caller.callServerEndpoint<void>(
    'serverpod_offline_files.offlineFiles',
    'confirmUpload',
    {
      'fileId': fileId,
      'space': space,
    },
  );

  /// Returns a link to download a file, with its size and digest.
  _ida.Future<_iswadqvh.OfflineFileDownload> createDownload(
    _isc.UuidValue fileId, {
    _isc.UuidValue? space,
  }) => caller.callServerEndpoint<_iswadqvh.OfflineFileDownload>(
    'serverpod_offline_files.offlineFiles',
    'createDownload',
    {
      'fileId': fileId,
      'space': space,
    },
  );

  /// Which of [fileIds] the server has.
  _ida.Future<Set<_isc.UuidValue>> confirmed(
    Set<_isc.UuidValue> fileIds, {
    _isc.UuidValue? space,
  }) => caller.callServerEndpoint<Set<_isc.UuidValue>>(
    'serverpod_offline_files.offlineFiles',
    'confirmed',
    {
      'fileIds': fileIds,
      'space': space,
    },
  );
}

class Caller extends _isc.ModuleEndpointCaller {
  Caller(_isc.ServerpodClientShared client) : super(client);

  late final EndpointOfflineFiles offlineFiles = EndpointOfflineFiles(this);

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {'serverpod_offline_files.offlineFiles': offlineFiles};
}
