// The context runs at 24 kHz. Send 200 ms batches of mono, little-endian PCM.
class VoicePCM extends AudioWorkletProcessor {
  buffer = new Int16Array(4800);
  offset = 0;
  constructor() {
    super();
    this.port.onmessage = () => {
      if (this.offset)
        this.port.postMessage(this.buffer.buffer.slice(0, this.offset * 2));
      this.offset = 0;
      this.port.postMessage("flushed");
    };
  }
  process(inputs) {
    for (const value of inputs[0]?.[0] ?? []) {
      this.buffer[this.offset++] = Math.round(
        Math.max(-1, Math.min(1, value)) * 32767,
      );
      if (this.offset === this.buffer.length) {
        this.port.postMessage(this.buffer.buffer, [this.buffer.buffer]);
        this.buffer = new Int16Array(4800);
        this.offset = 0;
      }
    }
    return true;
  }
}
registerProcessor("slotswap-voice-pcm", VoicePCM);
