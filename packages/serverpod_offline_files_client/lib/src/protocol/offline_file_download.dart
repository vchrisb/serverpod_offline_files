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
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// Where to get a file for a while, and what it has to be.
abstract class OfflineFileDownload implements _isc.SerializableModel, _isc.ProtocolSerialization {
  OfflineFileDownload._({
    required this.url,
    required this.byteSize,
    required this.sha256,
  });

  factory OfflineFileDownload({
    required String url,
    required int byteSize,
    required String sha256,
  }) = _OfflineFileDownloadImpl;

  factory OfflineFileDownload.fromJson(Map<String, dynamic> jsonSerialization) {
    return OfflineFileDownload(
      url: jsonSerialization['url'] as String,
      byteSize: jsonSerialization['byteSize'] as int,
      sha256: jsonSerialization['sha256'] as String,
    );
  }

  String url;

  int byteSize;

  String sha256;

  /// Returns a shallow copy of this [OfflineFileDownload]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  OfflineFileDownload copyWith({
    String? url,
    int? byteSize,
    String? sha256,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFileDownload',
      'url': url,
      'byteSize': byteSize,
      'sha256': sha256,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFileDownload',
      'url': url,
      'byteSize': byteSize,
      'sha256': sha256,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _OfflineFileDownloadImpl extends OfflineFileDownload {
  _OfflineFileDownloadImpl({
    required String url,
    required int byteSize,
    required String sha256,
  }) : super._(
         url: url,
         byteSize: byteSize,
         sha256: sha256,
       );

  /// Returns a shallow copy of this [OfflineFileDownload]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  OfflineFileDownload copyWith({
    String? url,
    int? byteSize,
    String? sha256,
  }) {
    return OfflineFileDownload(
      url: url ?? this.url,
      byteSize: byteSize ?? this.byteSize,
      sha256: sha256 ?? this.sha256,
    );
  }
}
