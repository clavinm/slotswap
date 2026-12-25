import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/features/discovery/live_voice.dart';

class _UnusedApi extends Fake implements ApiClient {}

void main() {
  test(
    'fallback WAV uses a bounded mono PCM stream with the requested rate',
    () {
      final capture = LiveVoice(_UnusedApi(), 1, (_) {});
      capture.append(Uint8List(48002));
      capture.cancel();
      final audio = capture.wav();
      final header = ByteData.sublistView(audio);
      expect(audio.length, 44 + 48000);
      expect(String.fromCharCodes(audio.take(4)), 'RIFF');
      expect(header.getUint32(24, Endian.little), 24000);
      expect(header.getUint32(40, Endian.little), 48000);
    },
  );
}
