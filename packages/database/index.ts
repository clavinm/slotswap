import { PrismaPg } from "@prisma/adapter-pg";
import { PrismaClient } from "@prisma/client";

const cache = globalThis as typeof globalThis & {
  slotSwapDatabase?: PrismaClient;
};
export function database() {
  if (!process.env.DATABASE_URL)
    throw new Error(
      "Configure DATABASE_URL before starting database operations.",
    );
  return (cache.slotSwapDatabase ??= new PrismaClient({
    adapter: new PrismaPg({
      connectionString: process.env.DATABASE_URL,
      // The adapter sends UTC wall times without offsets and expects UTC in timestamptz results.
      options: "-c timezone=UTC",
      connectionTimeoutMillis: 3000,
    }),
  }));
}
