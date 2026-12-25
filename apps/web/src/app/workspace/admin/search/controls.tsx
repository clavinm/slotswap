"use client";
import { useState } from "react";
import { Button } from "@/components/ui/button";
export function Controls({ initial }: { initial: string }) {
  const [value, setValue] = useState(initial),
    [notice, setNotice] = useState(""),
    [busy, setBusy] = useState(false);
  async function change(action: "configure" | "rebuild") {
    setBusy(true);
    try {
      const body =
        action === "configure"
          ? { action, settings: JSON.parse(value) }
          : { action };
      const response = await fetch("/api/workspace/admin/search", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Idempotency-Key": crypto.randomUUID(),
        },
        body: JSON.stringify(body),
      });
      const result = await response.json();
      setNotice(
        response.ok
          ? result.message
          : typeof result.error === "string"
            ? result.error
            : "Check the configuration and retry.",
      );
    } catch {
      setNotice("Check the JSON and your connection.");
    } finally {
      setBusy(false);
    }
  }
  return (
    <section className="grid gap-3">
      <h2>Search configuration</h2>
      <label htmlFor="search-settings">
        Ranking, aliases, spelling, models, voice limits and privacy settings
      </label>
      <textarea
        className="rounded-xl border p-4 font-mono text-sm"
        id="search-settings"
        rows={16}
        spellCheck={false}
        value={value}
        onChange={(e) => setValue(e.target.value)}
      />
      <div className="flex gap-2">
        <Button disabled={busy} onClick={() => change("configure")}>
          Save configuration
        </Button>
        <Button
          variant="outline"
          disabled={busy}
          onClick={() => change("rebuild")}
        >
          Rebuild catalogue index
        </Button>
      </div>
      <p role="status">{notice}</p>
    </section>
  );
}
