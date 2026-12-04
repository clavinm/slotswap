// Start the same local databases as Compose on machines with PostgreSQL and Redis binaries.
import { setTimeout as delay } from "node:timers/promises";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
const env = process.env;
const stop = process.argv[2] === "stop";
const test = process.argv.includes("--test");
const db = test ? "slotswap_test" : "slotswap_dev";
const pgPort = String(test ? 55433 : 55432),
  redisPort = String(test ? 56380 : 56379);
if (
  env.POSTGRES_DB !== db ||
  env.POSTGRES_PORT !== pgPort ||
  env.REDIS_PORT !== redisPort ||
  env.POSTGRES_USER !== "slotswap" ||
  !/^[a-f0-9]{64}$/.test(env.POSTGRES_PASSWORD ?? "") ||
  !/^[a-f0-9]{64}$/.test(env.REDIS_PASSWORD ?? "")
)
  throw new Error(
    "Generate the matching local settings with scripts/local-env.mjs first.",
  );
const state = resolve(".slotswap-local", db),
  pg = join(state, "postgres");
function run(bin, args, options = {}) {
  const r = spawnSync(bin, args, { encoding: "utf8", ...options });
  if (r.error)
    throw new Error(
      "Could not start " + bin + ". Add PostgreSQL and Redis binaries to PATH.",
    );
  return r;
}
function checked(bin, args, options) {
  const r = run(bin, args, options);
  if (r.status !== 0)
    throw new Error(
      bin + " failed. Inspect the local service logs in " + state,
    );
  return r.stdout;
}
const cacheEnv = { ...env, REDISCLI_AUTH: env.REDIS_PASSWORD };
const cacheArgs = ["-h", "127.0.0.1", "-p", redisPort];
const dbEnv = { ...env, PGPASSWORD: env.POSTGRES_PASSWORD };
const dbArgs = ["-h", "127.0.0.1", "-p", pgPort, "-U", "slotswap"];
if (stop) {
  if (existsSync(join(pg, "postmaster.pid")))
    checked("pg_ctl", ["-D", pg, "-m", "fast", "stop"]);
  if (existsSync(join(state, "redis.pid")))
    checked("redis-cli", [...cacheArgs, "SHUTDOWN", "SAVE"], { env: cacheEnv });
} else {
  mkdirSync(state, { recursive: true, mode: 0o700 });
  if (!existsSync(join(pg, "PG_VERSION")))
    checked(
      "initdb",
      [
        "-D",
        pg,
        "-U",
        "slotswap",
        "--auth=scram-sha-256",
        "--pwfile=/dev/stdin",
      ],
      { input: env.POSTGRES_PASSWORD + "\n" },
    );
  if (run("pg_ctl", ["-D", pg, "status"]).status !== 0)
    checked("pg_ctl", [
      "-D",
      pg,
      "-l",
      join(state, "postgres.log"),
      "-o",
      "-h 127.0.0.1 -p " + pgPort,
      "start",
    ]);
  const exists = checked(
    "psql",
    [
      ...dbArgs,
      "-d",
      "postgres",
      "-Atc",
      "SELECT 1 FROM pg_database WHERE datname='" + db + "'",
    ],
    { env: dbEnv },
  );
  if (!exists.trim()) checked("createdb", [...dbArgs, db], { env: dbEnv });
  const config = join(state, "redis.conf");
  if (!existsSync(join(state, "redis.pid"))) {
    writeFileSync(
      config,
      [
        "bind 127.0.0.1",
        "port " + redisPort,
        "requirepass " + env.REDIS_PASSWORD,
        "daemonize yes",
        "dir " + JSON.stringify(state),
        "pidfile " + JSON.stringify(join(state, "redis.pid")),
        "logfile " + JSON.stringify(join(state, "redis.log")),
      ].join("\n") + "\n",
      { mode: 0o600 },
    );
    checked("redis-server", [config]);
  }
  // A daemonized Redis process can return before its listener has opened.
  let ready = false;
  for (let attempt = 0; attempt < 30; attempt++) {
    const ping = run("redis-cli", [...cacheArgs, "PING"], { env: cacheEnv });
    if (ping.status === 0 && ping.stdout.trim() === "PONG") {
      ready = true;
      break;
    }
    await delay(100);
  }
  if (!ready) throw new Error("Redis health check failed.");
}
console.log(db + " local services " + (stop ? "stopped" : "ready"));
