"use client";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
export function Countdown({ cutoff }: { cutoff: string }) {
  const [minutes, setMinutes] = useState<number | null>(null);
  const router = useRouter();
  useEffect(() => {
    const remaining = () =>
      Math.max(0, Math.ceil((Date.parse(cutoff) - Date.now()) / 60000));
    const tick = () => setMinutes(remaining());
    const first = setTimeout(tick, 0),
      timer = setInterval(tick, 15000);
    const expiry = setTimeout(
      () => {
        tick();
        router.refresh();
      },
      Math.min(2147483647, Math.max(0, Date.parse(cutoff) - Date.now() + 50)),
    );
    return () => {
      clearTimeout(first);
      clearInterval(timer);
      clearTimeout(expiry);
    };
  }, [cutoff, router]);
  return (
    <small className="offer-expiry">
      {minutes === null
        ? "Offer closes " +
          new Date(cutoff).toLocaleString("en-IN", {
            timeZone: "Asia/Kolkata",
            day: "numeric",
            month: "short",
            hour: "numeric",
            minute: "2-digit",
          })
        : minutes === 0
          ? "Offer closed"
          : minutes < 60
            ? "Offer closes in " + minutes + " min"
            : "Offer closes in " +
              Math.floor(minutes / 60) +
              "h " +
              (minutes % 60) +
              "m"}
    </small>
  );
}
