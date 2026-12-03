export function requireTestServices() {
  const db = new URL(process.env.DATABASE_URL ?? "file://missing");
  const cache = new URL(process.env.REDIS_URL ?? "file://missing");
  const local = (host: string) =>
    ["localhost", "127.0.0.1", "[::1]"].includes(host);
  if (
    !local(db.hostname) ||
    db.pathname !== "/slotswap_test" ||
    !local(cache.hostname)
  )
    throw new Error(
      "Tests require a dedicated local slotswap_test database and local Redis.",
    );
}
