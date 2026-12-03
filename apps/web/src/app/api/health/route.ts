import { database } from "@slotswap/database";
import { redis } from "@/server/redis";
export const dynamic = "force-dynamic";
export async function GET() {
  const [pg, cache] = await Promise.allSettled([
    Promise.resolve().then(() => database().$queryRaw`SELECT 1`),
    Promise.resolve().then(() => redis().ping()),
  ]);
  const checks = {
    postgres: pg.status === "fulfilled",
    redis: cache.status === "fulfilled",
  };
  return Response.json(checks, {
    status: checks.postgres && checks.redis ? 200 : 503,
    headers: { "Cache-Control": "no-store" },
  });
}
