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

/// How to upload a file.
abstract class OfflineFileUpload implements _isc.SerializableModel, _isc.ProtocolSerialization {
  OfflineFileUpload._({this.description});

  factory OfflineFileUpload({String? description}) = _OfflineFileUploadImpl;

  factory OfflineFileUpload.fromJson(Map<String, dynamic> jsonSerialization) {
    return OfflineFileUpload(description: jsonSerialization['description'] as String?);
  }

  /// For the `FileUploader`, or null if the server has the file already.
  String? description;

  /// Returns a shallow copy of this [OfflineFileUpload]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  OfflineFileUpload copyWith({String? description});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFileUpload',
      if (description != null) 'description': description,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFileUpload',
      if (description != null) 'description': description,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _OfflineFileUploadImpl extends OfflineFileUpload {
  _OfflineFileUploadImpl({String? description}) : super._(description: description);

  /// Returns a shallow copy of this [OfflineFileUpload]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  OfflineFileUpload copyWith({Object? description = _Undefined}) {
    return OfflineFileUpload(description: description is String? ? description : this.description);
  }
}
