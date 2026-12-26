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
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' as _izehhkf5;
import '../endpoints/offline_files_endpoint.dart' as _iysr3zhw;

class Endpoints extends _is.EndpointDispatch {
  @override
  void initializeEndpoints(_is.Server server) {
    initializeOwnEndpoints(server);
    modules['serverpod_offline_sync'] = _izehhkf5.Endpoints()..initializeOwnEndpoints(server);
  }

  @override
  void initializeOwnEndpoints(_is.Server server) {
    var endpoints = <String, _is.Endpoint>{
      'offlineFiles': _iysr3zhw.OfflineFilesEndpoint()
        ..initialize(
          server,
          'offlineFiles',
          'serverpod_offline_files',
        ),
    };
    connectors['offlineFiles'] = _is.EndpointConnector(
      name: 'offlineFiles',
      endpoint: endpoints['offlineFiles']!,
      methodConnectors: {
        'createUpload': _is.MethodConnector(
          name: 'createUpload',
          params: {
            'fileId': _is.ParameterDescription(
              name: 'fileId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
            'space': _is.ParameterDescription(
              name: 'space',
              type: _is.getType<_is.UuidValue?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['offlineFiles'] as _iysr3zhw.OfflineFilesEndpoint).createUpload(
                session,
                params['fileId'],
                space: params['space'],
              ),
        ),
        'confirmUpload': _is.MethodConnector(
          name: 'confirmUpload',
          params: {
            'fileId': _is.ParameterDescription(
              name: 'fileId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
            'space': _is.ParameterDescription(
              name: 'space',
              type: _is.getType<_is.UuidValue?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['offlineFiles'] as _iysr3zhw.OfflineFilesEndpoint).confirmUpload(
                session,
                params['fileId'],
                space: params['space'],
              ),
        ),
        'createDownload': _is.MethodConnector(
          name: 'createDownload',
          params: {
            'fileId': _is.ParameterDescription(
              name: 'fileId',
              type: _is.getType<_is.UuidValue>(),
              nullable: false,
            ),
            'space': _is.ParameterDescription(
              name: 'space',
              type: _is.getType<_is.UuidValue?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['offlineFiles'] as _iysr3zhw.OfflineFilesEndpoint).createDownload(
                session,
                params['fileId'],
                space: params['space'],
              ),
        ),
        'confirmed': _is.MethodConnector(
          name: 'confirmed',
          params: {
            'fileIds': _is.ParameterDescription(
              name: 'fileIds',
              type: _is.getType<Set<_is.UuidValue>>(),
              nullable: false,
            ),
            'space': _is.ParameterDescription(
              name: 'space',
              type: _is.getType<_is.UuidValue?>(),
              nullable: true,
            ),
          },
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
              ) async => (endpoints['offlineFiles'] as _iysr3zhw.OfflineFilesEndpoint).confirmed(
                session,
                params['fileIds'],
                space: params['space'],
              ),
        ),
      },
    );
  }
}
