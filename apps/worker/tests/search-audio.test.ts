import { expect, it } from "vitest";
import { boundedBytes, inspectAudio } from "../../web/src/server/search/audio";
function wav(seconds: number) {
  const len = Math.round(seconds * 16000) * 2,
    b = Buffer.alloc(44 + len);
  b.write("RIFF");
  b.writeUInt32LE(len + 36, 4);
  b.write("WAVEfmt ", 8);
  b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20);
  b.writeUInt16LE(1, 22);
  b.writeUInt32LE(16000, 24);
  b.writeUInt32LE(32000, 28);
  b.writeUInt16LE(2, 32);
  b.writeUInt16LE(16, 34);
  b.write("data", 36);
  b.writeUInt32LE(len, 40);
  return b;
}
it("validates the actual audio track, duration and container", async () => {
  expect(await inspectAudio(wav(1), 15)).toEqual(["wav", "audio/wav", 1]);
  await expect(inspectAudio(wav(17), 15)).rejects.toThrow();
  await expect(inspectAudio(new Uint8Array([1, 2, 3]), 15)).rejects.toThrow();
});
it("bounds uploads even when the sender omits its content length", async () => {
  await expect(
    boundedBytes(
      new Request("https://local/api", {
        method: "POST",
        body: new Uint8Array(400),
      }),
      256,
    ),
  ).rejects.toThrow(RangeError);
});
