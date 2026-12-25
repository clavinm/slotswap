import {
  Input,
  BufferSource,
  WEBM,
  MP4,
  MP3,
  WAVE,
  EncodedPacketSink,
} from "mediabunny";
export async function inspectAudio(bytes: Uint8Array, maxSeconds: number) {
  const input = new Input({
    source: new BufferSource(bytes),
    formats: [WEBM, MP4, MP3, WAVE],
  });
  try {
    const format = await input.getFormat();
    const tracks = await input.getTracks();
    const audio = await input.getPrimaryAudioTrack();
    if (tracks.length !== 1 || !audio)
      throw new Error("Expected one audio track");
    // Streaming WebM often omits duration. Inspect packets and bound both the
    // timeline and accumulated audio so forged container durations cannot pass.
    let first: number | undefined,
      end = 0,
      total = 0,
      count = 0;
    for await (const p of new EncodedPacketSink(audio).packets(
      undefined,
      undefined,
      { metadataOnly: true },
    )) {
      first ??= p.timestamp;
      total += p.duration;
      end = Math.max(end, p.timestamp + p.duration - first);
      if (
        ++count > 16000 ||
        !Number.isFinite(total + end) ||
        Math.max(total, end) > maxSeconds + 0.15
      )
        throw new Error("Recording too long");
    }
    if (!count || Math.max(total, end) < 0.1)
      throw new Error("Empty recording");
    const seconds = Math.max(end, total);
    if (format === WEBM) return ["webm", "audio/webm", seconds] as const;
    if (format === MP4) return ["m4a", "audio/mp4", seconds] as const;
    if (format === MP3) return ["mp3", "audio/mpeg", seconds] as const;
    return ["wav", "audio/wav", seconds] as const;
  } finally {
    input.dispose();
  }
}
export async function boundedBytes(req: Request, limit: number) {
  if (Number(req.headers.get("content-length") ?? 0) > limit)
    throw new RangeError();
  const reader = req.body?.getReader();
  if (!reader) throw new Error("Empty request");
  const parts: Uint8Array[] = [];
  let size = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > limit) {
        await reader.cancel();
        throw new RangeError();
      }
      parts.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  return Buffer.concat(parts, size);
}
