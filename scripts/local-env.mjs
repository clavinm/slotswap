import { randomBytes } from "node:crypto";
import { writeFileSync } from "node:fs";
const test = process.argv.includes("--test");
const name = test ? "slotswap_test" : "slotswap_dev";
const pgPort = test ? 55433 : 55432;
const cachePort = test ? 56380 : 56379;
const secret = () => randomBytes(32).toString("hex");
const pg = secret(),
  cache = secret();
const filename = test ? ".env.test" : ".env";
const settings = {
  COMPOSE_PROJECT_NAME: name,
  POSTGRES_DB: name,
  POSTGRES_USER: "slotswap",
  POSTGRES_PASSWORD: pg,
  POSTGRES_PORT: pgPort,
  REDIS_PASSWORD: cache,
  REDIS_PORT: cachePort,
  DATABASE_URL: `postgresql://slotswap:${pg}@127.0.0.1:${pgPort}/${name}`,
  REDIS_URL: `redis://:${cache}@127.0.0.1:${cachePort}/0`,
  BETTER_AUTH_URL: test ? "http://127.0.0.1:3478" : "http://localhost:3000",
  BETTER_AUTH_SECRET: secret(),
  DEMO_PASSWORD: secret(),
};
settings.DIRECT_DATABASE_URL = settings.DATABASE_URL;
try {
  writeFileSync(
    filename,
    Object.entries(settings)
      .map(([k, v]) => k + "=" + v)
      .join("\n") + "\n",
    { flag: "wx", mode: 0o600 },
  );
  console.log("Generated local settings in " + filename);
} catch (error) {
  if (error.code !== "EEXIST") throw error;
  console.log(filename + " already exists. Using the existing settings.");
}
