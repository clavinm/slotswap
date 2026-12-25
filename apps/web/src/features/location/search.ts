import { placeSchema, type Place } from "./place";
export type Venue = {
  id: string;
  business: string;
  branch: string;
  locality: string;
  categories: string;
  latitude: number;
  longitude: number;
  distance: number | null;
};
export function venuePlace(v: Venue): Place {
  return {
    name: v.business,
    detail: [v.branch !== v.business ? v.branch : "", v.locality]
      .filter(Boolean)
      .join(" · "),
    lat: v.latitude,
    lng: v.longitude,
    city: false,
    tag: "",
  };
}
export const historyKey = "slotswap.location-history.v1";
export function recentPlaces(): Place[] {
  try {
    return placeSchema
      .array()
      .parse(JSON.parse(localStorage.getItem(historyKey) ?? "[]"));
  } catch {
    return [];
  }
}
export function remember(p: Place) {
  const rows = [
    p,
    ...recentPlaces().filter(
      (r) =>
        (!p.tag || r.tag !== p.tag) &&
        !(
          p.tag === r.tag &&
          p.name === r.name &&
          p.lat === r.lat &&
          p.lng === r.lng
        ),
    ),
  ];
  let count = 0;
  try {
    localStorage.setItem(
      historyKey,
      JSON.stringify(rows.filter((r) => r.tag || ++count <= 8)),
    );
  } catch {
    /* Selection still works without device history. */
  }
}
type Feature = {
  properties: Record<string, string>;
  geometry: { coordinates: [number, number] };
};
export async function addresses(
  term: string,
  origin: { lat: number; lng: number } | null,
  signal: AbortSignal,
  reverse = false,
): Promise<Place[]> {
  const url = new URL(
    reverse ? "reverse" : "api/",
    process.env.NEXT_PUBLIC_PHOTON_URL || "https://photon.komoot.io/",
  );
  if (origin) {
    url.searchParams.set("lat", String(origin.lat));
    url.searchParams.set("lon", String(origin.lng));
  }
  if (!reverse) url.searchParams.set("q", term);
  url.searchParams.set("limit", reverse ? "1" : "4");
  const res = await fetch(url, {
    signal: AbortSignal.any([signal, AbortSignal.timeout(5000)]),
    referrerPolicy: "no-referrer",
  });
  if (!res.ok) throw new Error("Address lookup unavailable");
  const data = (await res.json()) as { features: Feature[] };
  return data.features.flatMap(({ properties: p, geometry: g }) => {
    const name = [p.housenumber, p.name || p.street || p.city]
      .filter(Boolean)
      .join(" ")
      .slice(0, 160);
    const result = placeSchema.safeParse({
      name,
      detail: [...new Set([p.district, p.city, p.state, p.country])]
        .filter((v) => v && v !== name)
        .join(", "),
      lat: g.coordinates[1],
      lng: g.coordinates[0],
      city:
        ["city", "town", "village"].includes(p.type) ||
        ["city", "town", "village"].includes(p.osm_value),
    });
    return result.success ? [result.data] : [];
  });
}
