import 'package:serverpod/serverpod.dart';

/// Return all live file IDs in the space using the supplied transaction.
/// This runs under the space write lock. Do not start a nested transaction.
typedef OfflineFileReferences =
    Future<Set<UuidValue>> Function(Session session, UuidValue space, Transaction transaction);

/// The limits, the storage and the reference lookup of the module.
class OfflineFilesConfig {
  /// The defaults suit small attachments in the private storage.
  const OfflineFilesConfig({
    this.maxFileSize = 10 * 1024 * 1024,
    this.maxSpaceSize = 2 * 1024 * 1024 * 1024,
    this.reservationDuration = const Duration(hours: 1),
    this.linkDuration = const Duration(minutes: 10),
    this.storageId = 'private',
    this.references,
  });

  /// In bytes, for one file.
  final int maxFileSize;

  /// In bytes, for all files of a space.
  final int maxSpaceSize;

  /// How long room is kept for an upload.
  final Duration reservationDuration;

  /// How long a link for an upload or a download works.
  final Duration linkDuration;

  /// A storage of Serverpod that is not public. It must support [UploadOptions.preventOverwrite], for
  /// S3 with `PresignedPutUploadStrategy`. Otherwise uploads fail.
  final String storageId;

  /// Without it, no file is ever marked as unreferenced.
  final OfflineFileReferences? references;
}

final _configs = Expando<OfflineFilesConfig>('offlineFiles');

/// Configures the module on a server.
extension OfflineFilesConfiguration on Serverpod {
  /// Call it before the server starts, to change the limits.
  void configureOfflineFiles(OfflineFilesConfig config) {
    if (config.maxSpaceSize <= 0) {
      throw ArgumentError.value(config.maxSpaceSize, 'maxSpaceSize', 'Must be positive');
    }
    if (config.maxFileSize <= 0 || config.maxFileSize > config.maxSpaceSize) {
      throw ArgumentError.value(config.maxFileSize, 'maxFileSize', 'Must be positive and fit in the space');
    }
    if (config.linkDuration <= Duration.zero) {
      throw ArgumentError.value(config.linkDuration, 'linkDuration', 'Must be positive');
    }
    if (config.reservationDuration <= config.linkDuration) {
      throw ArgumentError.value(config.reservationDuration, 'reservationDuration', 'Must exceed linkDuration');
    }
    if (config.storageId.trim().isEmpty) {
      throw ArgumentError.value(config.storageId, 'storageId', 'Must not be blank');
    }
    _configs[this] = config;
  }

  /// What [configureOfflineFiles] has set, or the defaults.
  OfflineFilesConfig get offlineFilesConfig => _configs[this] ?? const OfflineFilesConfig();
}
