import { PrismaPg } from "@prisma/adapter-pg";
import { PrismaClient } from "@prisma/client";
import { databaseConnection } from "./hosted-demo";
export {
  hostedDemoCode,
  hostedDemoEmail,
  hostedDemoPhone,
  isHostedDemoDatabase,
} from "./hosted-demo";

const cache = globalThis as typeof globalThis & {
  slotSwapDatabase?: PrismaClient;
};
export function database() {
  const connectionString = databaseConnection();
  if (!connectionString)
    throw new Error(
      "Configure DATABASE_URL before starting database operations.",
    );
  return (cache.slotSwapDatabase ??= new PrismaClient({
    adapter: new PrismaPg({
      connectionString,
      // The adapter sends UTC wall times without offsets and expects UTC in timestamptz results.
      options: "-c timezone=UTC",
      connectionTimeoutMillis: 3000,
    }),
  }));
}
