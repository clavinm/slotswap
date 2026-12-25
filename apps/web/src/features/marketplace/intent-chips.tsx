import Link from "next/link";
import { X } from "lucide-react";
import type { Intent } from "@slotswap/domain/search/intent";
import { marketHref, money, type Filters } from "./query";
export function IntentChips({ intent, f }: { intent: Intent; f: Filters }) {
  const time = (m: number) =>
    String(Math.floor(m / 60)).padStart(2, "0") +
    ":" +
    String(m % 60).padStart(2, "0");
  const chips: [string, string][] = [];
  if (intent.day)
    chips.push(["day", intent.day === "weekend" ? "This weekend" : intent.day]);
  if (intent.beforeMinute !== null)
    chips.push(["beforeMinute", "Before " + time(intent.beforeMinute)]);
  if (intent.afterMinute !== null)
    chips.push(["afterMinute", "From " + time(intent.afterMinute)]);
  if (intent.withinMinutes !== null)
    chips.push(["withinMinutes", "Next " + intent.withinMinutes + " min"]);
  if (intent.radiusKm !== null)
    chips.push(["radiusKm", "Within " + intent.radiusKm + " km"]);
  if (intent.minimumCapacity !== null)
    chips.push(["minimumCapacity", intent.minimumCapacity + " people"]);
  if (intent.maxPricePaise !== null)
    chips.push(["maxPricePaise", "Up to " + money(intent.maxPricePaise)]);
  if (intent.minDiscountBps !== null)
    chips.push([
      "minDiscountBps",
      intent.minDiscountBps / 100 + "% off or more",
    ]);
  return chips.length ? (
    <nav className="active-chips" aria-label="Filters from your search">
      {chips.map(([key, label]) => (
        <Link
          key={key}
          aria-label={"Remove " + label}
          href={marketHref(f, {
            omit: [f.omit, key].filter(Boolean).join(","),
            page: 1,
          })}
        >
          {label}
          <X size={13} />
        </Link>
      ))}
    </nav>
  ) : null;
}
