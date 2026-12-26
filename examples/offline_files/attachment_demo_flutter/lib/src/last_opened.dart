import 'dart:convert';
import 'dart:io';

import 'package:attachment_demo_client/attachment_demo_client.dart';

/// When the user last opened each file on this device. The module does not know, as it cannot tell opening a file
/// from reading it for a thumbnail. Not synchronized, as each device has its own.
class LastOpened._(final File _file, final Map<UuidValue, DateTime> _times) {
  /// Reads what [file] has from before a restart.
  static Future<LastOpened> load(File file) async {
    if (!file.existsSync()) return LastOpened._(file, {});
    try {
      final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return LastOpened._(file, {
        for (final MapEntry(:key, :value) in json.entries)
          UuidValue.withValidation(key): DateTime.parse(value as String),
      });
    } on FormatException {
      // Without the times, files only stay longer.
      return LastOpened._(file, {});
    }
  }

  void opened(UuidValue id, DateTime now) {
    _times[id] = now.toUtc();
    _save();
  }

  /// Counts files that are new on the device as opened [now], as those never opened would stay forever otherwise.
  /// Forgets those that are gone.
  void update(Set<UuidValue> localFiles, DateTime now) {
    final before = _times.length;
    _times.removeWhere((id, _) => !localFiles.contains(id));
    final added = localFiles.where((id) => !_times.containsKey(id)).toList();
    if (added.isEmpty && _times.length == before) return;
    for (final id in added) {
      _times[id] = now.toUtc();
    }
    _save();
  }

  /// The files not opened after [time].
  Set<UuidValue> notOpenedSince(DateTime time) => {
    for (final MapEntry(:key, :value) in _times.entries)
      if (!value.isAfter(time)) key,
  };

  /// Under another name first, so that a crash does not leave half a file.
  void _save() {
    final json = {for (final MapEntry(:key, :value) in _times.entries) key.uuid: value.toIso8601String()};
    File('${_file.path}.new')
      ..writeAsStringSync(jsonEncode(json))
      ..renameSync(_file.path);
  }
}
