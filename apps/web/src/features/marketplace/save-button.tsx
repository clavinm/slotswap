"use client";
import { Heart } from "lucide-react";
import { useState, useRef, useTransition } from "react";
import { useRouter } from "next/navigation";
export function SaveButton({
  id,
  saved,
  name,
}: {
  id: string;
  saved: boolean;
  name: string;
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
  return (
    <>
      <button
        className="save-heart"
        type="button"
        aria-pressed={saved}
        aria-label={"Save " + name}
        disabled={busy || refreshing}
        onClick={toggle}
      >
        <Heart size={19} fill={saved ? "currentColor" : "none"} />
      </button>
      {error && (
        <span className="save-error" role="alert">
          {error}
        </span>
      )}
    </>
  );
}
