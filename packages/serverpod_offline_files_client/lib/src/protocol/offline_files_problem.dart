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

enum OfflineFilesProblem implements _isc.SerializableModel {
  /// The account may not do this in the space.
  accessDenied,

  /// The row of the file has not arrived at the server.
  notSynchronized,

  /// The row of the file is not one the server can accept.
  invalid,
  tooLarge,

  /// The space has no room for the file.
  quotaExceeded,

  /// There is no reservation, or it has expired. Create the upload again.
  notReserved,

  /// The bytes have not arrived.
  notUploaded,

  /// Other bytes than announced have arrived. They are gone.
  damaged,

  /// The server does not have the file.
  notAvailable;

  static OfflineFilesProblem fromJson(String name) {
    switch (name) {
      case 'accessDenied':
        return OfflineFilesProblem.accessDenied;
      case 'notSynchronized':
        return OfflineFilesProblem.notSynchronized;
      case 'invalid':
        return OfflineFilesProblem.invalid;
      case 'tooLarge':
        return OfflineFilesProblem.tooLarge;
      case 'quotaExceeded':
        return OfflineFilesProblem.quotaExceeded;
      case 'notReserved':
        return OfflineFilesProblem.notReserved;
      case 'notUploaded':
        return OfflineFilesProblem.notUploaded;
      case 'damaged':
        return OfflineFilesProblem.damaged;
      case 'notAvailable':
        return OfflineFilesProblem.notAvailable;
      default:
        throw ArgumentError('Value "$name" cannot be converted to "OfflineFilesProblem"');
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
