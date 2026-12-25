import { z } from "zod";

export const pointSchema = z.object({
  name: z.string().trim().min(1).max(160),
  lat: z.number().finite().min(-90).max(90),
  lng: z.number().finite().min(-180).max(180),
  city: z.boolean().default(false),
});
export const placeSchema = pointSchema.extend({
  detail: z.string().max(600).default(""),
  tag: z.enum(["", "Home", "Work", "Other"]).default(""),
});
export type Point = z.infer<typeof pointSchema>;
export type Place = z.infer<typeof placeSchema>;
export const defaultCentre: [number, number] = [12.869, 74.843];
export function areaFilters(p: Point) {
  return { location: p.name, lat: p.lat, lng: p.lng, radius: p.city ? 15 : 8 };
}
