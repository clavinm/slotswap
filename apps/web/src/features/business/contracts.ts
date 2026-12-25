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
const minutes = z.int().min(0).max(525600),
  bps = z.int().min(0).max(10000);
export const command = z.discriminatedUnion("action", [
  z.strictObject({
    action: z.literal("policy.save"),
    autoPublish: z.boolean(),
    dynamicPricing: z.boolean(),
    defaultDiscountBps: bps,
    maxDiscountBps: bps,
    minimumPaise: paise,
    minLeadMinutes: minutes,
    maxWindowMinutes: minutes,
    cancelLeadMinutes: minutes.nullable(),
    refundBps: bps,
    rules: z
      .array(
        z.strictObject({
          minutesBefore: minutes,
          discountBps: bps,
          floorPaise: paise,
        }),
      )
      .max(32),
  }),
  z.strictObject({
    action: z.literal("deal.publish"),
    slotId: id,
    fixed: paise.nullable(),
    cutoffBefore: minutes,
  }),
  z.strictObject({ action: z.literal("booking.cancel"), bookingId: id }),
  z.strictObject({ action: z.literal("deal.withdraw"), dealId: id }),
  z.strictObject({
    action: z.literal("price.preview"),
    original: paise,
    remaining: minutes,
    fixed: paise.nullable(),
  }),
  z.strictObject({
    action: z.literal("branch.save"),
    id: id.optional(),
    name,
    locality: name,city:name.nullable().optional(),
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
