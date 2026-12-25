import { database } from "@slotswap/database";
import { z } from "zod";
import { templates, destinations } from "@/features/festivals/calendar";

const line = (length: number) =>
  z
    .string()
    .trim()
    .min(1)
    .max(length)
    .regex(/^[^\r\n\t]+$/);
export const festivalFields = z.strictObject({
  start: z.iso.date(),
  end: z.iso.date(),
  headline: line(32),
  button: line(26),
  enabled: z.boolean(),
  icon: z.boolean(),
  destination: z.enum(destinations),
});

export const festivalChange = z.strictObject({
  revision: z.int().nonnegative(),
  id: z.enum(templates.map((event) => event.id)),
  fields: festivalFields,
});

export function calendarFrom(overrides: unknown) {
  const values = z.record(z.string(), festivalFields).parse(overrides);
  return templates.map((template) => ({ ...template, ...values[template.id] }));
}

export async function festivalSchedule() {
  const row = await database().festivalSchedule.findUniqueOrThrow({
    where: { id: 1 },
  });
  return { revision: row.revision, events: calendarFrom(row.overrides) };
}
