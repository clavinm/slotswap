"use client";
import { Heart } from "lucide-react";
import { useState, useRef, useTransition } from "react";
import { useRouter } from "next/navigation";
export function SaveButton({
  id,
  saved,
  name,
  labelled = false,
}: {
  id: string;
  saved: boolean;
  name: string;
  labelled?: boolean;
}) {
  const [busy, setBusy] = useState(false),
    [error, setError] = useState(""),
    [refreshing, start] = useTransition();
  const key = useRef(""),
    router = useRouter();
  async function toggle() {
    if (busy || refreshing) return;
    setBusy(true);
    setError("");
    key.current ||= crypto.randomUUID();
    try {
      const r = await fetch("/api/favourites", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Idempotency-Key": key.current,
        },
        body: JSON.stringify({ businessId: id, saved: !saved }),
      });
      if (!r.ok) throw Error("Could not update saved businesses. Try again.");
      key.current = "";
      start(() => router.refresh());
    } catch {
      setError("Could not save this change. Try again.");
    } finally {
      setBusy(false);
    }
  }
  const control = (
    <button
      className={labelled ? "venue-save-toggle" : "save-heart"}
      type="button"
      aria-pressed={saved}
      aria-label={
        labelled
          ? saved
            ? "Remove from saved"
            : "Save business"
          : "Save " + name
      }
      disabled={busy || refreshing}
      onClick={toggle}
    >
      <Heart aria-hidden size={19} fill={saved ? "currentColor" : "none"} />
      {labelled && (saved ? "Saved" : "Save business")}
    </button>
  );
  const feedback = error && (
    <span className={labelled ? "venue-save-error" : "save-error"} role="alert">
      {error}
    </span>
  );
  return labelled ? (
    <div className="venue-save">
      {control}
      {feedback}
    </div>
  ) : (
    <>
      {control}
      {feedback}
    </>
  );
}
