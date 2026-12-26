import 'package:serverpod_client/serverpod_client.dart';

/// A file is neither on the device nor could it be downloaded now. It may be later.
class FileNotAvailableException implements Exception {
  /// For the file [fileId], with the [cause] if it is known.
  const FileNotAvailableException(this.fileId, [this.cause]);

  /// The file that was asked for.
  final UuidValue fileId;

  /// What went wrong, if known.
  final Object? cause;

  @override
  String toString() => 'FileNotAvailableException: $fileId${cause == null ? '' : ' ($cause)'}';
}
