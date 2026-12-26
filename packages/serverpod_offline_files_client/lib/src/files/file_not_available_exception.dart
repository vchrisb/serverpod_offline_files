import 'package:serverpod_client/serverpod_client.dart';

/// A file is neither on the device nor could it be downloaded now. It may be later.
class FileNotAvailableException implements Exception {
  const FileNotAvailableException(this.fileId, [this.cause]);

  final UuidValue fileId;
  final Object? cause;

  @override
  String toString() => 'FileNotAvailableException: $fileId${cause == null ? '' : ' ($cause)'}';
}
