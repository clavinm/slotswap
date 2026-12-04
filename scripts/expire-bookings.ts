import { expireDeals } from "@slotswap/domain/recovery";
import { reconcilePayments } from "@slotswap/domain/payments";
import { database } from "@slotswap/database";
import { reconcileExpired } from "@slotswap/domain";
import { setTimeout as delay } from "node:timers/promises";
async function sweep() {
  let scanned: number,
    expired = 0;
  do {
    const result = await reconcileExpired();
    scanned = result.scanned;
    expired += result.expired;
  } while (scanned === 100);
  return expired;
}
async function main() {
  const watch = process.argv.includes("--watch");
  do {
    try {
      const expired = await sweep();
      let deals = 0,
        batch;
      do {
        batch = await expireDeals();
        deals += batch;
      } while (batch === 100);
      if (deals || !watch) console.log("Expired deals:", deals);
      await reconcilePayments();
      if (expired || !watch) console.log("Expired reservations:", expired);
    } catch (error) {
      if (!watch) throw error;
      console.error(
        "Reservation reconciliation interrupted. Retrying in 15 seconds.",
      );
    }
    if (watch) await delay(15000);
  } while (watch);
}
main()
  .catch(() => {
    console.error("Reservation reconciliation failed.");
    process.exitCode = 1;
  })
  .finally(() => database().$disconnect());
