"use client";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
export function Countdown({
  cutoff,
  pricing = false,
}: {
  cutoff: string;
  pricing?: boolean;
}) {
  const [minutes, setMinutes] = useState<number | null>(null);
  const router = useRouter();
  useEffect(() => {
    const remaining = () =>
      Math.max(0, Math.ceil((Date.parse(cutoff) - Date.now()) / 60000));
    const tick = () => setMinutes(remaining());
    const first = setTimeout(tick, 0),
      timer = setInterval(tick, 15000);
    let expiry: ReturnType<typeof setTimeout>;
    const schedule = () => {
      const delay = Date.parse(cutoff) - Date.now() + 50;
      if (delay <= 0) {
        tick();
        router.refresh();
        return;
      }
      expiry = setTimeout(schedule, Math.min(2147483647, delay));
    };
    expiry = setTimeout(schedule, 0);
    return () => {
      clearTimeout(first);
      clearInterval(timer);
      clearTimeout(expiry);
    };
  }, [cutoff, router]);
  const label = pricing ? "Price review" : "Offer closes";
  return (
    <small className="offer-expiry">
      {minutes === null
        ? label +
          " " +
          new Date(cutoff).toLocaleString("en-IN", {
            timeZone: "Asia/Kolkata",
            day: "numeric",
            month: "short",
            hour: "numeric",
            minute: "2-digit",
          })
        : minutes === 0
          ? pricing
            ? "Updating price"
            : "Offer closed"
          : minutes < 60
            ? label + " in " + minutes + " min"
            : label +
              " in " +
              Math.floor(minutes / 60) +
              "h " +
              (minutes % 60) +
              "m"}
    </small>
  );
}
