"use client";
import { useEffect, useEffectEvent, useRef, useState } from "react";
import { Mic, Square, RotateCcw } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogTitle,
  DialogDescription,
  DialogTrigger,
} from "@/components/ui/dialog";
import { liveTranscript } from "./live-transcript";
import "./voice-search.css";

export function VoiceSearch({ onSearch }: { onSearch: (q: string) => void }) {
  const [open, setOpen] = useState(false);
  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger
        type="button"
        className="voice-trigger"
        aria-label="Voice search"
      >
        <Mic size={19} />
      </DialogTrigger>
      <DialogContent className="voice-sheet">
        {open && (
          <Recorder
            onSearch={(q) => {
              setOpen(false);
              onSearch(q);
            }}
          />
        )}
      </DialogContent>
    </Dialog>
  );
}
function Recorder({ onSearch }: { onSearch: (q: string) => void }) {
  const [state, setState] = useState<
      "ready" | "requesting" | "recording" | "processing" | "review" | "error"
    >("ready"),
    [text, setText] = useState(""),
    [error, setError] = useState(""),
    [seconds, setSeconds] = useState(0),
    [bars, setBars] = useState<number[]>(Array(25).fill(3));
  const session = useRef(0),
    release = useRef<() => void>(() => {}),
    finish = useRef<() => void>(() => {});
  const begin = useEffectEvent(() => {
    void record();
  });
  useEffect(() => {
    const autoStart = setTimeout(() => begin(), 0);
    function cancel() {
      session.current++;
      release.current();
    }
    function background() {
      if (document.hidden) {
        cancel();
        setState("ready");
      }
    }
    document.addEventListener("visibilitychange", background);
    return () => {
      clearTimeout(autoStart);
      cancel();
      document.removeEventListener("visibilitychange", background);
    };
  }, []);
  function searchResult(value: string) {
    const query = value.trim();
    if (!query) {
      setError("Try saying a venue or service name.");
      setState("error");
    } else if (query.length > 100) {
      setText(query);
      setState("review");
    } else {
      onSearch(query);
    }
  }
  async function record() {
    const id = ++session.current;
    release.current();
    setState("requesting");
    setError("");
    setSeconds(0);
    setText("");
    let stream: MediaStream | undefined,
      ctx: AudioContext | undefined,
      rec: MediaRecorder | undefined,
      interval: ReturnType<typeof setInterval> | undefined;
    let levelSamples = 0,
      detectedSignal = false;
    let live: ReturnType<typeof liveTranscript> | undefined;
    const abort = new AbortController();
    function closeAudio() {
      clearInterval(interval);
      stream?.getTracks().forEach((t) => t.stop());
      if (ctx && ctx.state !== "closed") void ctx.close().catch(() => {});
    }
    release.current = () => {
      live?.cancel();
      abort.abort();
      if (rec?.state === "recording") rec.stop();
      closeAudio();
    };
    try {
      const res = await fetch("/api/search/voice", { signal: abort.signal });
      if (!res.ok)
        throw new Error(
          "Voice search is unavailable. You can type your search.",
        );
      const config = await res.json();
      if (!config.available)
        throw new Error(
          "Voice search is unavailable. You can type your search.",
        );
      if (id !== session.current) return;
      if (!navigator.mediaDevices?.getUserMedia || !window.MediaRecorder)
        throw new Error("Microphone recording is unavailable in this browser.");
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      if (id !== session.current) {
        closeAudio();
        return;
      }
      const mime = ["audio/webm;codecs=opus", "audio/mp4", "audio/webm"].find(
        (m) => MediaRecorder.isTypeSupported(m),
      );
      if (config.live && window.AudioWorkletNode)
        live = liveTranscript(stream, "", (value) => {
          if (id === session.current) setText(value);
        });
      rec = new MediaRecorder(stream, mime ? { mimeType: mime } : undefined);
      const chunks: Blob[] = [];
      rec.ondataavailable = (e) => {
        if (e.data.size) chunks.push(e.data);
      };
      rec.onstop = async () => {
        closeAudio();
        if (id !== session.current) return;
        if (levelSamples >= 4 && !detectedSignal) {
          live?.cancel();
          setError("Couldn’t hear you clearly. Please try again.");
          setState("error");
          return;
        }
        setState("processing");
        try {
          const final = await live?.finish();
          if (id !== session.current) return;
          if (final) {
            searchResult(final);
            return;
          }
          const form = new FormData();
          form.set(
            "audio",
            new Blob(chunks, { type: rec!.mimeType }),
            "recording",
          );
          const res = await fetch("/api/search/voice", {
            method: "POST",
            body: form,
            signal: abort.signal,
          });
          const data = await res.json();
          if (!res.ok) throw new Error(data.error || "Transcription failed.");
          if (id === session.current) {
            searchResult(data.searchQuery ?? data.transcript);
          }
        } catch (e) {
          if (id === session.current) {
            setError(
              e instanceof Error
                ? e.message
                : "Check your connection and retry.",
            );
            setState("error");
          }
        }
      };
      rec.onerror = () => {
        if (id === session.current) {
          session.current++;
          release.current();
          setError("Recording was interrupted.");
          setState("error");
        }
      };
      const start = performance.now();
      let analyser: AnalyserNode | undefined;
      if (window.AudioContext) {
        ctx = new AudioContext();
        analyser = ctx.createAnalyser();
        analyser.fftSize = 64;
        ctx.createMediaStreamSource(stream).connect(analyser);
      }
      finish.current = () => {
        if (rec?.state === "recording") rec.stop();
      };
      let lastSpeech = 0;
      const samples = new Uint8Array(analyser?.fftSize ?? 0);
      rec.start();
      setState("recording");
      interval = setInterval(() => {
        const elapsed = (performance.now() - start) / 1000;
        setSeconds(Math.floor(elapsed));
        if (analyser) {
          const a = new Uint8Array(analyser.frequencyBinCount);
          analyser.getByteFrequencyData(a);
          if (ctx?.state === "running") {
            analyser.getByteTimeDomainData(samples);
            const rms = Math.sqrt(
              samples.reduce((sum, v) => sum + ((v - 128) / 128) ** 2, 0) /
                samples.length,
            );
            if (rms > 0.017) lastSpeech = performance.now();
            else if (lastSpeech && performance.now() - lastSpeech > 1300)
              finish.current();
            levelSamples++;
            detectedSignal ||= a.some((value) => value > 0);
          }
          setBars(Array.from(a.slice(0, 25), (v) => 3 + v / 8));
        }
        if (elapsed >= config.maxSeconds - 0.2) finish.current();
      }, 80);
    } catch (e) {
      live?.cancel();
      closeAudio();
      if (id === session.current) {
        setError(
          e instanceof DOMException && e.name === "NotAllowedError"
            ? "Allow microphone access in your browser or type your search."
            : e instanceof Error
              ? e.message
              : "Could not start the microphone.",
        );
        setState("error");
      }
    }
  }
  return (
    <>
      <DialogTitle>
        {state === "recording"
          ? "Listening…"
          : state === "processing"
            ? "Transcribing…"
            : state === "review"
              ? "Review your search"
              : "Voice search"}
      </DialogTitle>
      <DialogDescription
        className={state === "recording" ? undefined : "sr-only"}
      >
        Speak to search appointments.
      </DialogDescription>
      <div className="voice-stage">
        <div className="voice-orbit" data-recording={state === "recording"}>
          <Mic size={38} />
        </div>
      </div>
      {state === "recording" && (
        <>
          <div className="voice-bars" aria-hidden>
            {bars.map((h, i) => (
              <i key={i} style={{ height: h }} />
            ))}
          </div>
          {text && <p>{text}</p>}
          <time>0:{String(seconds).padStart(2, "0")}</time>
        </>
      )}
      {error && <p role="alert">{error}</p>}
      {state === "review" && (
        <label>
          What you said
          <input
            autoFocus
            value={text}
            onChange={(e) => setText(e.target.value)}
          />
        </label>
      )}
      <div className="voice-actions">
        {state === "recording" ? (
          <Button type="button" onClick={() => finish.current()}>
            <Square size={16} /> Finish
          </Button>
        ) : (
          <>
            <Button
              type="button"
              variant={state === "review" ? "outline" : "default"}
              disabled={state === "processing" || state === "requesting"}
              onClick={record}
            >
              {state === "review" ? <RotateCcw /> : <Mic />}
              {state === "requesting"
                ? "Opening microphone…"
                : state === "processing"
                  ? "Understanding your search…"
                  : state === "ready"
                    ? "Start recording"
                    : "Try again"}
            </Button>
            {state === "review" && (
              <Button
                type="button"
                disabled={!text.trim() || text.trim().length > 100}
                onClick={() => onSearch(text.trim())}
              >
                Search appointments
              </Button>
            )}
          </>
        )}
      </div>
      {text.trim().length > 100 && state === "review" && (
        <p>Shorten your search to 100 characters.</p>
      )}
    </>
  );
}
