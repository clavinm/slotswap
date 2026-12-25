const endpoint = "/api/search/voice/live";

// The compressed recorder stays active so a lost live connection can fall back
// to one bounded upload. Only a completed transcript can enter search review.
export function liveTranscript(
  stream: MediaStream,
  language: string,
  partial: (text: string) => void,
) {
  const abort = new AbortController();
  let token = "",
    text = "",
    stopped = false;
  let ctx: AudioContext | undefined;
  let port: MessagePort | undefined;
  let flushed = () => {};
  let chain = Promise.resolve();
  const beforeReady: ArrayBuffer[] = [];
  let complete: (v: string) => void = () => {};
  const result = new Promise<string>((resolve) => {
    complete = resolve;
  });
  function close() {
    abort.abort();
    if (ctx && ctx.state !== "closed") void ctx.close().catch(() => {});
    complete("");
  }
  async function upload(data?: ArrayBuffer) {
    const r = await fetch(endpoint + (data ? "" : "?action=finish"), {
      method: "PATCH",
      headers: {
        "X-Voice-Session": token,
        "Content-Type": "application/octet-stream",
      },
      body: data,
      signal: abort.signal,
    });
    if (!r.ok) throw new Error("Live connection lost.");
  }
  function queue(data: ArrayBuffer) {
    if (abort.signal.aborted || stopped) return;
    if (token) chain = chain.then(() => upload(data)).catch(close);
    else if (beforeReady.length < 300) beforeReady.push(data);
  }
  async function start() {
    ctx = new AudioContext({ sampleRate: 24000 });
    await ctx.audioWorklet.addModule("/audio/voice-pcm.js");
    if (abort.signal.aborted) return;
    const node = new AudioWorkletNode(ctx, "slotswap-voice-pcm", {
      numberOfOutputs: 0,
    });
    port = node.port;
    port.onmessage = (e) => (e.data === "flushed" ? flushed() : queue(e.data));
    ctx.createMediaStreamSource(stream).connect(node);
    await ctx.resume();
    const response = await fetch(
      endpoint + (language ? "?language=" + language : ""),
      { method: "POST", signal: abort.signal },
    );
    if (!response.ok || !response.body)
      throw new Error("Live session unavailable.");
    const reader = response.body
      .pipeThrough(new TextDecoderStream())
      .getReader();
    let pending = "";
    while (!abort.signal.aborted) {
      const { done, value } = await reader.read();
      if (done) break;
      pending += value;
      const lines = pending.split("\n");
      pending = lines.pop()!;
      for (const line of lines) {
        if (!line) continue;
        const event = JSON.parse(line);
        if (typeof event.session === "string") {
          token = event.session;
          for (const chunk of beforeReady.splice(0))
            chain = chain.then(() => upload(chunk)).catch(close);
          if (stopped) chain = chain.then(() => upload()).catch(close);
        } else if (typeof event.delta === "string") {
          text = (text + event.delta).slice(0, 1000);
          partial(text);
        } else if (typeof event.transcript === "string") {
          complete((event.searchQuery ?? event.transcript).trim());
        }
      }
    }
    close();
  }
  void start().catch(close);
  return {
    cancel: close,
    async finish() {
      if (port && !abort.signal.aborted)
        await new Promise<void>((resolve) => {
          const timer = setTimeout(resolve, 100);
          flushed = () => {
            clearTimeout(timer);
            resolve();
          };
          port!.postMessage("flush");
        });
      stopped = true;
      if (ctx && ctx.state !== "closed") void ctx.close().catch(() => {});
      if (token) chain = chain.then(() => upload()).catch(close);
      const timeout = setTimeout(close, 1800);
      try {
        return await result;
      } finally {
        clearTimeout(timeout);
        close();
      }
    },
  };
}
