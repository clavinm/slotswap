import { z } from "zod";
export const places = {
  Mangaluru: [12.869, 74.843],
  Kadri: [12.879, 74.852],
  Bejai: [12.889, 74.838],
} as const;
const number = (min: number, max: number) =>
  z.coerce.number().finite().min(min).max(max);
const price = z
  .string()
  .regex(/^\d{1,8}(\.\d{1,2})?$/)
  .transform(Number);
const schema = z
  .object({
    q: z.string().trim().max(100).default(""),
    category: z.string().max(120).default(""),
    min: price.optional(),
    max: price.optional(),
    discount: number(0, 100).default(0),
    date: z.iso.date().optional(),
    location: z
      .enum(["Mangaluru", "Kadri", "Bejai", "Custom"])
      .default("Mangaluru"),
    lat: number(-90, 90).optional(),
    lng: number(-180, 180).optional(),
    radius: number(0.01, 500).optional(),
    sort: z
      .enum(["soonest", "price", "discount", "distance"])
      .default("soonest"),
    view: z.enum(["list", "map"]).default("list"),
    collection: z.enum(["tonight", "recovered"]).optional(),
    page: z.coerce.number().int().min(1).max(1000000).default(1),
  })
  .refine((f) => f.min === undefined || f.max === undefined || f.min <= f.max, {
    message: "Minimum price must be at most the maximum price.",
  })
  .refine(
    (f) =>
      f.location !== "Custom" || (f.lat !== undefined && f.lng !== undefined),
    { message: "Enter both coordinates for a custom location." },
  );
export type Filters = z.infer<typeof schema>;
export type Params = Record<string, string | string[] | undefined>;
export function parseFilters(params: Params) {
  return schema.safeParse(
    Object.fromEntries(
      Object.entries(params).filter(([, v]) => v !== undefined && v !== ""),
    ),
  );
}
export const defaults = schema.parse({});
export function centre(f: Filters): readonly [number, number] {
  return f.location === "Custom" ? [f.lat!, f.lng!] : places[f.location];
}
export function marketHref(f: Filters, change: Partial<Filters> = {}) {
  const next = { ...f, ...change };
  const query = new URLSearchParams();
  for (const [key, value] of Object.entries(next)) {
    if (
      value === undefined ||
      value === defaults[key as keyof Filters] ||
      ((key === "lat" || key === "lng") && next.location !== "Custom")
    )
      continue;
    query.set(key, String(value));
  }
  return "/marketplace" + (query.size ? "?" + query : "");
}
export function money(paise: number) {
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    minimumFractionDigits: paise % 100 ? 2 : 0,
  }).format(paise / 100);
}
export function appointment(iso: string, zone: string) {
  return new Intl.DateTimeFormat("en-IN", {
    timeZone: zone,
    weekday: "short",
    day: "numeric",
    month: "short",
    hour: "numeric",
    minute: "2-digit",
  }).format(new Date(iso));
}
export function detailHref(item: {
  businessId: string;
  branchId: string;
  id: string;
}) {
  return (
    "/marketplace/" +
    item.businessId +
    "?branch=" +
    item.branchId +
    "&slot=" +
    item.id
  );
}
