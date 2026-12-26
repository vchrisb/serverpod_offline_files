import 'package:serverpod_client/serverpod_client.dart';
import 'package:serverpod_offline_files_client/src/protocol/protocol.dart';

/// What is still to be transferred.
class OfflineFilesStatus {
  /// By default, with nothing left to transfer.
  const OfflineFilesStatus({
    this.uploads = 0,
    this.blockedUploads = 0,
    this.downloads = 0,
    this.elsewhere = 0,
    this.lost = const {},
    this.problem,
  });

  /// Unconfirmed local copies eligible for upload.
  final int uploads;

  /// Unconfirmed local copies waiting for write access. Keep these bytes. Without any access, it
  /// includes staged files, as nobody can tell whether their rows were committed.
  final int blockedUploads;

  /// Confirmed files still waiting for a download. In on-demand mode, only those that got lost here.
  /// Without those that were evicted.
  final int downloads;

  /// Files that another device has not uploaded yet.
  final int elsewhere;

  /// Files that were added here and whose bytes are missing or wrong. If the server gets them from
  /// another device, they are downloaded and not lost any more.
  final Set<UuidValue> lost;

  /// Why the server refuses an upload, if it does.
  final OfflineFilesProblem? problem;

  /// Whether this device has nothing left to transfer and has lost nothing. Ignores [elsewhere].
  bool get isDone => uploads == 0 && blockedUploads == 0 && downloads == 0 && lost.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is OfflineFilesStatus &&
      other.uploads == uploads &&
      other.blockedUploads == blockedUploads &&
      other.downloads == downloads &&
      other.elsewhere == elsewhere &&
      other.problem == problem &&
      other.lost.length == lost.length &&
      other.lost.containsAll(lost);

  @override
  int get hashCode =>
      Object.hash(uploads, blockedUploads, downloads, elsewhere, problem, Object.hashAllUnordered(lost));

  @override
  String toString() =>
      'OfflineFilesStatus(uploads: $uploads, blockedUploads: $blockedUploads, downloads: $downloads, elsewhere: $elsewhere, '
      'lost: ${lost.length}, problem: $problem)';
}
