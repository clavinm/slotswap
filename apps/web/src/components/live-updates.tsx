"use client";
import Link from "next/link";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { liveEvents, type LiveScope } from "@/lib/live-events";

export function LiveUpdates({
  scope,
  businessId,
}: {
  scope: LiveScope;
  businessId?: string;
}) {
  const router = useRouter();
  const [notice, setNotice] = useState(false);
  useEffect(() => {
    const url = new URL("/api/events", location.origin);
    url.searchParams.set("scope", scope);
    if (businessId) url.searchParams.set("businessId", businessId);
    const lifetime = new AbortController();
    let source: EventSource | undefined,
      retryTimer: ReturnType<typeof setTimeout> | undefined,
      retryDelay = 1500,
      refreshTimer: ReturnType<typeof setTimeout> | undefined;
    function refresh() {
      if (refreshTimer) return;
      refreshTimer = setTimeout(() => {
        refreshTimer = undefined;
        router.refresh();
      }, 100);
    }
    function connect() {
      clearTimeout(retryTimer);
      source?.close();
      source = new EventSource(url);
      // Refetch on the initial handshake too: the SSR read may precede subscription.
      source.addEventListener("sync", () => {
        retryDelay = 1500;
        refresh();
      });
      const connection = source;
      source.onerror = async () => {
        // EventSource retries a dropped socket itself. Some proxy responses stop it permanently.
        if (connection.readyState === EventSource.CLOSED) {
          if (scope !== "marketplace") {
            // EventSource hides HTTP status. A finite request distinguishes a revoked
            // session or membership from a transient proxy failure on reconnect.
            const health = await fetch(url, {
              method: "HEAD",
              cache: "no-store",
              signal: lifetime.signal,
            }).catch(() => null);
            if (lifetime.signal.aborted || connection !== source) return;
            if (health && [401, 403, 404].includes(health.status)) {
              setNotice(false);
              refresh();
              return;
            }
          }
          retryTimer = setTimeout(connect, retryDelay);
          retryDelay = Math.min(30000, retryDelay * 2);
        }
      };
      for (const name of liveEvents)
        source.addEventListener(name, () => {
          if (name === "notification.created") setNotice(true);
          refresh();
        });
      source.addEventListener("access.changed", () => {
        source?.close();
        setNotice(false);
        refresh();
      });
    }
    function restored(event: PageTransitionEvent) {
      if (event.persisted) connect();
    }
    connect();
    window.addEventListener("online", connect);
    window.addEventListener("pageshow", restored);
    return () => {
      lifetime.abort();
      source?.close();
      clearTimeout(refreshTimer);
      clearTimeout(retryTimer);
      window.removeEventListener("online", connect);
      window.removeEventListener("pageshow", restored);
    };
  }, [scope, businessId, router]);
  return notice ? (
    <aside className="live-notice" aria-label="New notification">
      <span role="status">New notification</span>
      <Link
        href="/workspace/customer?section=notifications#notifications"
        onClick={() => setNotice(false)}
      >
        View inbox
      </Link>
      <button
        type="button"
        aria-label="Dismiss notification"
        onClick={() => setNotice(false)}
      >
        ×
      </button>
    </aside>
  ) : null;
}
