import Link from "next/link";
import {
  LayoutGrid,
  Volleyball,
  Scissors,
  Gamepad2,
  Camera,
  BriefcaseBusiness,
  Dumbbell,
  Utensils,
  BedDouble,
  X,
} from "lucide-react";
import { marketHref, type Filters } from "./query";
export const catalog = [
  ["Sports courts", Volleyball],
  ["Salons", Scissors],
  ["Gaming centres", Gamepad2],
  ["Studios", Camera],
  ["Coworking", BriefcaseBusiness],
  ["Fitness", Dumbbell],
  ["Restaurants", Utensils],
  ["Hotels", BedDouble],
] as const;
export function CategoryRail({ f, names }: { f: Filters; names: string[] }) {
  return (
    <nav className="category-rail" aria-label="Browse categories">
      <Link
        href={marketHref(f, { category: "", page: 1 })}
        aria-current={!f.category ? "page" : undefined}
      >
        <LayoutGrid />
        All
      </Link>
      {[
        ...catalog.map(([name, icon]) => ({ name, icon })),
        ...names
          .filter((n) => !catalog.some(([name]) => name === n))
          .map((name) => ({ name, icon: LayoutGrid })),
      ].map(({ name, icon: Icon }) =>
        names.includes(name) ? (
          <Link
            key={name}
            href={marketHref(f, { category: name, page: 1 })}
            aria-current={f.category === name ? "page" : undefined}
          >
            <Icon />
            {name}
          </Link>
        ) : (
          <span
            key={name}
            aria-disabled="true"
            title="Not available in this marketplace"
          >
            <Icon />
            {name}
          </span>
        ),
      )}
    </nav>
  );
}
export function FilterChips({ f }: { f: Filters }) {
  const chips: [string, Partial<Filters>][] = [];
  if (f.q) chips.push([f.q, { q: "" }]);
  if (f.category) chips.push([f.category, { category: "" }]);
  if (f.date) chips.push([f.date, { date: undefined }]);
  if (f.min !== undefined) chips.push(["From ₹" + f.min, { min: undefined }]);
  if (f.max !== undefined) chips.push(["Up to ₹" + f.max, { max: undefined }]);
  if (f.discount) chips.push([f.discount + "% off or more", { discount: 0 }]);
  if (f.location !== "Mangaluru")
    chips.push([
      f.location,
      { location: "Mangaluru", lat: undefined, lng: undefined },
    ]);
  if (f.radius) chips.push([f.radius + " km", { radius: undefined }]);
  return chips.length ? (
    <nav className="active-chips" aria-label="Applied filters">
      {chips.map(([label, change]) => (
        <Link
          key={Object.keys(change)[0]}
          href={marketHref(f, { ...change, page: 1 })}
          aria-label={"Remove " + label}
        >
          {label}
          <X size={13} />
        </Link>
      ))}
      <Link href="/marketplace">Clear all</Link>
    </nav>
  ) : null;
}
