import { it, expect } from "vitest";
import { randomUUID, createHash } from "node:crypto";
import { redis } from "@slotswap/domain/redis";
import { allowance, estimate } from "@slotswap/domain/search/budget";
import {
  beginAttribution,
  resultClick,
  resetAttribution,
  recentlyViewed,
  observeConfirmation,
} from "@slotswap/domain/search/attribution";
import { requireTestServices } from "../../../packages/database/tests/local-target";
import { inventory } from "../../../packages/domain/tests/fixture";
import { database } from "@slotswap/database";

it("denies paid work when the configured environment budget is zero", async () => {
  requireTestServices();
  const previous = process.env.AI_MONTHLY_BUDGET_USD;
  process.env.AI_MONTHLY_BUDGET_USD = "0";
  try {
    expect(await allowance("voice", { audioSeconds: 10 })).toBeNull();
    expect(estimate({ audioSeconds: 15 })).toBe(1125);
    expect(estimate({ liveSeconds: 15 })).toBe(4250);
  } finally {
    if (previous === undefined) delete process.env.AI_MONTHLY_BUDGET_USD;
    else process.env.AI_MONTHLY_BUDGET_USD = previous;
  }
});
it("attributes a unique opted-in click and verified booking, and revokes outstanding visits on clear", async () => {
  requireTestServices();
  const actor = await database().user.create({
    data: { name: "Search test", email: randomUUID() + "@example.test" },
  });
  const venue = await inventory();
  const slot = await venue.slot();
  const hash = createHash("sha256").update(actor.id).digest("hex");
  const client = redis();
  expect(await beginAttribution(actor.id, "voice")).toBeUndefined();
  await client.set("slotswap:search:profile:" + hash, "1", "EX", 60);
  const id = await beginAttribution(actor.id, "voice");
  expect(id).toBeTruthy();
  await resultClick(actor.id, id!, slot.id);
  expect(await recentlyViewed(actor.id)).toEqual([venue.business.id]);
  await resultClick(actor.id, id!, slot.id);
  expect(await client.get("slotswap:search:clicked:" + id)).toBe("1");
  const booking = await database().booking.create({
    data: {
      slotId: slot.id,
      customerId: actor.id,
      status: "CONFIRMED",
      pricePaise: 1000,
      commissionBps: 500,
      commissionPaise: 50,
    },
  });
  const event = await database().outboxEvent.create({
    data: {
      id: randomUUID(),
      kind: "booking.confirmed",
      payload: { bookingId: booking.id },
      deliveredAt: new Date(),
    },
  });
  await observeConfirmation(event.id);
  await observeConfirmation(event.id);
  expect(await client.get("slotswap:search:converted:" + id)).toBe("1");
  const next = await beginAttribution(actor.id, "text");
  await resetAttribution(actor.id);
  expect(await recentlyViewed(actor.id)).toEqual([]);
  await resultClick(actor.id, next!, slot.id);
  expect(await client.get("slotswap:search:clicked:" + next)).toBeNull();
});
