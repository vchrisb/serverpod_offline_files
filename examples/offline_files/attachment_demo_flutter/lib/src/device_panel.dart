import 'dart:async';
import 'dart:typed_data';

import 'package:attachment_demo/src/attachment_device.dart';
import 'package:attachment_demo/src/sample_image.dart';
import 'package:attachment_demo_client/attachment_demo_client.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mime/mime.dart';
import 'package:serverpod_offline_files_client/serverpod_offline_files_client.dart';

/// What the server takes by default. A larger file would wait forever.
const maxFileSize = 10 * 1024 * 1024;

/// How long a file can stay unopened before "Free up space" removes it from the device.
const unopenedFor = Duration(days: int.fromEnvironment('UNOPENED_DAYS', defaultValue: 30));

/// One device: its connection, what is still to be transferred, and its attachments.
class const DevicePanel({super.key, required final AttachmentDevice device}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: device,
    builder: (context, _) => Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            title: Text(device.name, style: Theme.of(context).textTheme.titleLarge),
            subtitle: Text(_connection),
            value: device.isOnline,
            onChanged: (isOnline) => device.isOnline = isOnline,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => unawaited(_run(context, _addSample)),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Add sample image'),
                ),
                OutlinedButton.icon(
                  onPressed: () => unawaited(_run(context, _addFile)),
                  icon: const Icon(Icons.attach_file),
                  label: const Text('Add file'),
                ),
                OutlinedButton.icon(
                  onPressed: device.isConnected ? () => unawaited(_run(context, () => _freeUpSpace(context))) : null,
                  icon: const Icon(Icons.cleaning_services_outlined),
                  label: const Text('Free up space'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(describeStatus(device.status), style: Theme.of(context).textTheme.bodySmall),
          ),
          const Divider(),
          Expanded(
            child: device.attachments.isEmpty
                ? const Center(child: Text('No attachments yet'))
                : ListView(
                    children: [
                      for (final attachment in device.attachments)
                        _AttachmentTile(key: ValueKey(attachment.id), device: device, attachment: attachment),
                    ],
                  ),
          ),
        ],
      ),
    ),
  );

  String get _connection {
    final downloads = device.downloadsAll ? 'downloads every file' : 'downloads a file when it is opened';
    if (!device.isOnline) return 'Offline, $downloads';
    return '${device.isConnected ? 'Connected' : 'Looking for the server'}, $downloads';
  }

  Future<void> _addSample() async {
    final now = TimeOfDay.now();
    await device.add(
      'Sample ${now.hour}:${'${now.minute}'.padLeft(2, '0')}.png',
      await sampleImage(),
      contentType: 'image/png',
    );
  }

  Future<void> _freeUpSpace(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final count = await device.freeUpSpace(unopenedFor: unopenedFor);
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (count) {
          0 => 'There is nothing to remove from this device',
          1 => 'Removed 1 file from this device',
          _ => 'Removed $count files from this device',
        }),
      ),
    );
  }

  Future<void> _addFile() async {
    final file = await openFile();
    if (file == null) return;
    if (await file.length() > maxFileSize) throw const _TooLarge();
    final bytes = await file.readAsBytes();
    await device.add(
      file.name,
      bytes,
      contentType: file.mimeType ?? lookupMimeType(file.name, headerBytes: bytes) ?? 'application/octet-stream',
    );
  }
}

/// What the module says is still to be done.
String describeStatus(OfflineFilesStatus status) {
  if (status.problem case final problem?) return 'The server refuses a file: ${problem.name}';
  if (status.lost.isNotEmpty) return '${status.lost.length} lost before the server had them';
  final parts = [
    if (status.uploads > 0) '${status.uploads} to upload',
    if (status.downloads > 0) '${status.downloads} to download',
    if (status.elsewhere > 0) '${status.elsewhere} still on another device',
  ];
  return parts.isEmpty ? 'Nothing to transfer' : parts.join(', ');
}

class const _AttachmentTile({super.key, required final AttachmentDevice device, required final Attachment attachment})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final file = device.fileOf(attachment);
    final isHere = device.isOnDevice(attachment);
    final isImage = file?.contentType.startsWith('image/') ?? false;
    final (icon, text) = switch ((isHere, file?.uploadedAt != null)) {
      (true, true) => (Icons.cloud_done_outlined, 'On this device and the server'),
      (true, false) => (Icons.cloud_upload_outlined, 'Only on this device'),
      (false, true) => (Icons.cloud_download_outlined, 'On the server'),
      (false, false) => (Icons.hourglass_empty, 'Still on another device'),
    };
    return ListTile(
      leading: SizedBox.square(
        dimension: 48,
        child: isHere && isImage
            ? _Thumbnail(device: device, attachment: attachment)
            : Icon(isImage ? Icons.image_outlined : Icons.insert_drive_file_outlined),
      ),
      title: Text(attachment.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        spacing: 4,
        children: [
          Icon(icon, size: 16),
          Flexible(child: Text([text, if (file != null) _size(file.byteSize)].join(', '))),
        ],
      ),
      trailing: IconButton(
        tooltip: 'Delete on all devices',
        onPressed: () => unawaited(_run(context, () => device.remove(attachment))),
        icon: const Icon(Icons.delete_outline),
      ),
      onTap: () => unawaited(_run(context, () => _open(context, isImage: isImage))),
    );
  }

  Future<void> _open(BuildContext context, {required bool isImage}) async {
    final bytes = await device.view(attachment);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(attachment.name),
        content: isImage
            ? Image.memory(bytes, errorBuilder: (_, _, _) => const Text('This image cannot be shown'))
            : Text('${_size(bytes.length)} on ${device.name}'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }
}

/// Reads the bytes once, and only if they are on the device.
class const _Thumbnail({required final AttachmentDevice device, required final Attachment attachment})
    extends StatefulWidget {
  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState() extends State<_Thumbnail> {
  late final Future<Uint8List> _bytes = widget.device.read(widget.attachment);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, snapshot) => switch (snapshot.data) {
      final bytes? => Image.memory(
        bytes,
        cacheWidth: 96,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      ),
      null => const Icon(Icons.image_outlined),
    },
  );
}

class const _TooLarge() implements Exception;

/// Tells what went wrong with [action].
Future<void> _run(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
  } on Object catch (error) {
    debugPrint('$error');
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (error) {
          FileNotAvailableException() => 'The file is not on this device, and cannot be downloaded now',
          _TooLarge() => 'The file is larger than ${_size(maxFileSize)}',
          _ => 'That did not work: $error',
        }),
      ),
    );
  }
}

String _size(int bytes) => bytes < 1024 * 1024
    ? '${(bytes / 1024).toStringAsFixed(1)} KiB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
