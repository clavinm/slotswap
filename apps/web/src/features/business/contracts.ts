import { z } from "zod";
const name = z.string().trim().min(1).max(120);
const id = z.uuid();
export const registration = z.strictObject({ name });
export const review = z.strictObject({
  status: z.enum(["APPROVED", "REJECTED"]),
});
const branch = { branchId: id };
const record = { ...branch, id: id.optional(), name };
const paise = z.int().min(0).max(2147483647);
export const command = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("branch.save"),
    id: id.optional(),
    name,
    locality: name,
    latitude: z.number().min(-90).max(90),
    longitude: z.number().min(-180).max(180),
  }),
  z.strictObject({
    action: z.literal("resource.save"),
    ...record,
    capacity: z.int().min(1).max(10000),
    categoryId: id.nullable(),
    pricePaise: paise.nullable(),
    imageUrls: z.array(z.url({ protocol: /^https$/ }).max(2048)).max(8),
    active: z.boolean(),
  }),
  z.strictObject({
    action: z.literal("service.save"),
    ...record,
    categoryId: id,
    durationMinutes: z.int().min(1).max(1440),
    pricePaise: paise,
    active: z.boolean(),
  }),
  z.strictObject({
    action: z.literal("hours.add"),
    ...branch,
    weekday: z.int().min(0).max(6),
    openMinute: z.int().min(0).max(1439),
    closeMinute: z.int().min(1).max(1440),
  }),
  z.strictObject({ action: z.literal("hours.remove"), ...branch, id }),
  z.strictObject({
    action: z.literal("holiday.set"),
    ...branch,
    date: z.iso.date(),
    closed: z.boolean(),
  }),
  z.strictObject({
    action: z.literal("slots.generate"),
    ...branch,
    serviceId: id,
    resourceId: id,
    date: z.iso.date(),
  }),
  z.strictObject({
    action: z.literal("slot.block"),
    ...branch,
    id,
    blocked: z.boolean(),
  }),
]);
export type Command = z.infer<typeof command>;
