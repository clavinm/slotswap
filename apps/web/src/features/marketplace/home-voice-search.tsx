"use client";
import { useRef } from "react";
import { VoiceSearch } from "./voice-search";
import { prepareSearch } from "./submit-search";

export function HomeVoiceSearch() {
  const trigger = useRef<HTMLSpanElement>(null);
  return (
    <span ref={trigger}>
      <VoiceSearch
        onSearch={async (query) => {
          const form = trigger.current?.closest("form");
          const field = form?.elements.namedItem("q");
          if (!(field instanceof HTMLInputElement) || !form) return;
          field.value = query;
          await prepareSearch(query, "voice");
          if (form.isConnected && field.value === query) form.requestSubmit();
        }}
      />
    </span>
  );
}
