import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/networking/api_client.dart';

/// Native live audio is mono 24 kHz PCM. Keep a bounded local copy for the
/// recorded endpoint if the live session drops, and discard it on disposal.
class LiveVoice {
  LiveVoice(this.api, this.seconds, this.onPartial);
  final ApiClient api;
  final int seconds;
  final void Function(String) onPartial;
  final _all = BytesBuilder();
  final _pending = BytesBuilder();
  final _cancel = CancelToken();
  final _done = Completer<String>();
  Future<void> _writes = Future.value();
  var _session = '';
  var _text = '';
  bool _stopped = false;

  Future<void> connect(String language) async {
    try {
      final events = await api.liveVoiceEvents(language, _cancel);
      await for (final line in events) {
        if (line.isEmpty) continue;
        final event = jsonDecode(line);
        if (event case {'session': final String id}) {
          _session = id;
          _flush();
          if (_stopped) _send(null);
        } else if (event case {'delta': final String delta}) {
          _text += delta;
          if (_text.length <= 1000) onPartial(_text);
        } else if (event case {'transcript': final String finalText}) {
          if (!_done.isCompleted) {
            _done.complete(
              ((event['searchQuery'] as String?) ?? finalText).trim(),
            );
          }
        }
      }
    } on Object catch (_) {
      // The retained audio can still be transcribed by the recorded endpoint.
    } finally {
      cancel();
    }
  }

  void append(Uint8List chunk) {
    if (_stopped) return;
    final room = seconds * 48000 - _all.length;
    if (room <= 0) return;
    final part = chunk.length > room
        ? Uint8List.sublistView(chunk, 0, room)
        : chunk;
    _all.add(part);
    if (!_done.isCompleted) {
      _pending.add(part);
      if (_pending.length >= 9600) _flush();
    }
  }

  void _flush() {
    if (_session.isEmpty || _pending.isEmpty) return;
    final data = _pending.takeBytes();
    for (var offset = 0; offset < data.length; offset += 48000) {
      final end = offset + 48000 < data.length ? offset + 48000 : data.length;
      _send(Uint8List.sublistView(data, offset, end));
    }
  }

  void _send(Uint8List? chunk) {
    _writes = _writes
        .then((_) async {
          if (!_cancel.isCancelled) {
            await api.liveVoiceChunk(_session, chunk, _cancel);
          }
        })
        .catchError((Object _) {
          cancel();
        });
  }

  Future<String> finish() async {
    _stopped = true;
    _flush();
    if (_session.isNotEmpty) _send(null);
    try {
      return await _done.future.timeout(
        const Duration(seconds: 2),
        onTimeout: () => '',
      );
    } finally {
      cancel();
    }
  }

  Uint8List wav() {
    final pcm = _all.takeBytes();
    final header = ByteData(44);
    final bytes = header.buffer.asUint8List();
    bytes.setAll(0, ascii.encode('RIFF'));
    header.setUint32(4, 36 + pcm.length, Endian.little);
    bytes.setAll(8, ascii.encode('WAVEfmt '));
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, 24000, Endian.little);
    header.setUint32(28, 48000, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    bytes.setAll(36, ascii.encode('data'));
    header.setUint32(40, pcm.length, Endian.little);
    return (BytesBuilder()
          ..add(bytes)
          ..add(pcm))
        .takeBytes();
  }

  void cancel() {
    if (!_cancel.isCancelled) _cancel.cancel();
    if (!_done.isCompleted) _done.complete('');
  }
}
