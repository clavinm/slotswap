import { redis } from "../redis";
import { settings } from "./settings";
export type Work = "intent" | "voice" | "embedding";
type Units = {
  input?: number;
  output?: number;
  embedding?: number;
  audioSeconds?: number;
  liveSeconds?: number;
};
function rate(key: string, fallback: number) {
  const v = Number(process.env[key] ?? fallback);
  return Number.isFinite(v) && v >= 0 ? v : fallback;
}
// Units are millionths of a US dollar. Token rates below are dollars per million tokens.
export function estimate(u: Units) {
  return Math.ceil(
    (u.input ?? 0) * rate("AI_INPUT_USD_PER_MILLION", 0.1) +
      (u.output ?? 0) * rate("AI_OUTPUT_USD_PER_MILLION", 0.5) +
      (u.embedding ?? 0) * rate("AI_EMBED_USD_PER_MILLION", 0.02) +
      ((u.audioSeconds ?? 0) / 60) *
        1000000 *
        rate("AI_VOICE_USD_PER_MINUTE", 0.0045) +
      ((u.liveSeconds ?? 0) / 60) *
        1000000 *
        rate("AI_LIVE_VOICE_USD_PER_MINUTE", 0.017),
  );
}
export async function allowance(kind: Work, maximum: Units) {
  const cfg = await settings(),
    now = new Date().toISOString(),
    month = now.slice(0, 7),
    day = now.slice(0, 10);
  const cap =
    Math.min(cfg.monthlyBudgetUsd, rate("AI_MONTHLY_BUDGET_USD", 25)) * 1000000;
  const maxCalls = Math.min(
    cfg.dailyCalls[kind],
    rate(
      "AI_" + kind.toUpperCase() + "_DAILY_CALLS",
      kind === "voice" ? 100 : 500,
    ),
  );
  const monthly = "slotswap:search:budget:" + month,
    daily = "slotswap:search:usage:" + day + ":" + kind;
  const reserved = estimate(maximum);
  const allowed = await redis().eval(
    `
   if tonumber(redis.call('GET',KEYS[1]) or 0)+tonumber(ARGV[1])>tonumber(ARGV[2]) or tonumber(redis.call('GET',KEYS[2]) or 0)>=tonumber(ARGV[3]) then return 0 end
   redis.call('INCRBY',KEYS[1],ARGV[1]);redis.call('EXPIRE',KEYS[1],3456000);
   redis.call('INCR',KEYS[2]);redis.call('EXPIRE',KEYS[2],172800);return 1`,
    2,
    monthly,
    daily,
    reserved,
    cap,
    maxCalls,
  );
  if (!allowed) return null;
  // Keep the conservative reservation on a timeout (the provider may have completed it).
  return async (actual: Units) => {
    const cost = estimate(actual),
      usage = "slotswap:search:meter:" + month;
    const p = redis()
      .multi()
      .incrby(monthly, cost - reserved)
      .hincrby(usage, "estimatedMicroUsd", cost)
      .hincrby(usage, kind + "Calls", 1);
    for (const [unit, value] of Object.entries(actual))
      p.hincrbyfloat(usage, unit, value);
    await p
      .expire(usage, 3456000)
      .exec()
      .catch(() => {});
  };
}
