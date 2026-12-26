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
import 'offline_files_problem.dart' as _iskic4bn;

abstract class OfflineFilesException
    implements _isc.SerializableException, _isc.SerializableModel, _isc.ProtocolSerialization {
  OfflineFilesException._({required this.problem});

  factory OfflineFilesException({required _iskic4bn.OfflineFilesProblem problem}) = _OfflineFilesExceptionImpl;

  factory OfflineFilesException.fromJson(Map<String, dynamic> jsonSerialization) {
    return OfflineFilesException(
      problem: _iskic4bn.OfflineFilesProblem.fromJson((jsonSerialization['problem'] as String)),
    );
  }

  _iskic4bn.OfflineFilesProblem problem;

  /// Returns a shallow copy of this [OfflineFilesException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  OfflineFilesException copyWith({_iskic4bn.OfflineFilesProblem? problem});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFilesException',
      'problem': problem.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFilesException',
      'problem': problem.toJson(),
    };
  }

  @override
  String toString() {
    return 'OfflineFilesException(problem: $problem)';
  }
}

class _OfflineFilesExceptionImpl extends OfflineFilesException {
  _OfflineFilesExceptionImpl({required _iskic4bn.OfflineFilesProblem problem}) : super._(problem: problem);

  /// Returns a shallow copy of this [OfflineFilesException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  OfflineFilesException copyWith({_iskic4bn.OfflineFilesProblem? problem}) {
    return OfflineFilesException(problem: problem ?? this.problem);
  }
}
