import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Single structured diagnostic event visible in the hidden Release field log.
@immutable
class FieldLogEntry {
  const FieldLogEntry({
    required this.timestamp,
    required this.tag,
    required this.message,
  });

  final DateTime timestamp;
  final String tag;
  final String message;

  String get formattedLine {
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');
    final ss = timestamp.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss [$tag] $message';
  }
}

/// Release-safe in-app diagnostic ring-buffer + optional local log file.
///
/// Essential on iOS release builds where `debugPrint` is stripped and invisible
/// even in Console.app over USB.
class FieldLogger {
  FieldLogger({this.maxEntries = 400, this.enableFilePersistence = true});

  final int maxEntries;
  final bool enableFilePersistence;

  final List<FieldLogEntry> _entries = <FieldLogEntry>[];
  final StreamController<List<FieldLogEntry>> _controller =
      StreamController<List<FieldLogEntry>>.broadcast();
  File? _logFile;

  List<FieldLogEntry> get entries => List<FieldLogEntry>.unmodifiable(_entries);
  Stream<List<FieldLogEntry>> get stream => _controller.stream;

  void log(String tag, String message) {
    final entry = FieldLogEntry(
      timestamp: DateTime.now(),
      tag: tag,
      message: message,
    );
    _entries.add(entry);
    if (_entries.length > maxEntries) {
      _entries.removeAt(0);
    }
    if (!_controller.isClosed) {
      _controller.add(entries);
    }
    if (enableFilePersistence) {
      unawaited(_appendToFile(entry.formattedLine));
    }
  }

  void clear() {
    _entries.clear();
    if (!_controller.isClosed) {
      _controller.add(const <FieldLogEntry>[]);
    }
    if (enableFilePersistence && _logFile != null) {
      unawaited(
        _logFile!.writeAsString('', flush: true).catchError((Object _) => _logFile!),
      );
    }
  }

  String exportAsText() {
    if (_entries.isEmpty) return '(Dnevnik je prazen)';
    return _entries.map((FieldLogEntry e) => e.formattedLine).join('\n');
  }

  Future<void> _appendToFile(String line) async {
    try {
      _logFile ??= await _resolveLogFile();
      await _logFile?.writeAsString(
        '$line\n',
        mode: FileMode.append,
        flush: false,
      );
    } catch (_) {
      // Never impact live telemetry if file IO is unavailable (e.g. unit tests).
    }
  }

  Future<File?> _resolveLogFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'tempo_field_log.txt'));
  }

  void dispose() {
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
  }
}
