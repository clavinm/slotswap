// Call only for a confirmed search. Navigation still works during provider outages.
export async function prepareSearch(
  q: string,
  source: "text" | "voice" = "text",
) {
  if (!q.trim()) return;
  try {
    try {
      sessionStorage.removeItem("slotswap.search.visit");
    } catch {}
    const response = await fetch(
      "/api/search/interpret?source=" + source + "&q=" + encodeURIComponent(q),
      {
        method: "POST",
        signal: AbortSignal.timeout(4500),
      },
    );
    if (response.ok) {
      const { searchId } = await response.json();
      if (searchId)
        sessionStorage.setItem(
          "slotswap.search.visit",
          JSON.stringify({ q: q.trim(), searchId }),
        );
    }
  } catch {}
}

export function trackSearchEvent(
  event: "resultOpened" | "suggestionSelected",
  slot?: string,
) {
  const params = new URLSearchParams({ type: event });
  try {
    const raw = sessionStorage.getItem("slotswap.search.visit");
    const visit = raw ? JSON.parse(raw) : null;
    if (slot && visit?.q === new URLSearchParams(location.search).get("q")) {
      params.set("slot", slot);
      params.set("searchId", visit.searchId);
    }
  } catch {}
  void fetch("/api/search/events?" + params, {
    method: "POST",
    keepalive: true,
  }).catch(() => {});
}
