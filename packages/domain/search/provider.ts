import { allowance } from "./budget";
import { tuluBookingQuery } from "./tulu";
import { selectedModel, settings } from "./settings";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { Client } from "@opensearch-project/opensearch";
import OpenAI from "openai";
import { zodTextFormat } from "openai/helpers/zod";
import { redis } from "../redis";
import {
  intentSchema,
  normalize,
  parseIntent,
  reciprocalRank,
  type Intent,
} from "./intent";

export const indexAlias =
  process.env.OPENSEARCH_INDEX_ALIAS || "slotswap-catalogue";
if (!/^slotswap-[a-z0-9][a-z0-9-]{0,80}$/.test(indexAlias))
  throw new Error("Invalid catalogue index alias.");
export const embeddingModel = () =>
  process.env.OPENAI_EMBEDDING_MODEL || "text-embedding-3-small";
export function setting(
  name: string,
  fallback: number,
  min: number,
  max: number,
) {
  const value = Number(process.env[name] ?? fallback);
  return Number.isInteger(value) && value >= min && value <= max
    ? value
    : fallback;
}
export const dimensions = () =>
  setting("OPENAI_EMBEDDING_DIMENSIONS", 1536, 1, 3072);
export const digest = (s: string) =>
  createHash("sha256").update(s).digest("hex");
export function enabled(flag: string) {
  return !!process.env.OPENAI_API_KEY && process.env[flag] !== "false";
}
export function ai(
  timeout = setting("AI_SEARCH_TIMEOUT_MS", 3000, 300, 15000),
) {
  return new OpenAI({ timeout, maxRetries: 0 });
}
const inflight = new Map<string, Promise<Intent>>();
export async function interpret(
  query: string,
  explicit: boolean,
): Promise<Intent> {
  const base = parseIntent(query);
  if (!enabled("AI_SEARCH_ENABLED") || !complexQuery(query, base)) return base;
  const cfg = await settings();
  if (!cfg.features.intent) return base;
  const model = selectedModel("intent", cfg.models);
  const key =
    "slotswap:search:intent:v3:" + digest(model + "|" + normalize(query));
  if (!explicit) return interpretOnce(query, base, key, model, false);
  const existing = inflight.get(key);
  if (existing) return existing;
  const task = interpretOnce(query, base, key, model, true).finally(() =>
    inflight.delete(key),
  );
  inflight.set(key, task);
  return task;
}
export function complexQuery(query: string, base = parseIntent(query)) {
  // Resolved Tulu terms follow the same path as their English equivalents.
  const canonical = tuluBookingQuery(normalize(query));
  return (
    /[^\x00-\x7F₹]/u.test(canonical) ||
    /\b(relaxing|rainy|something|practice my|after work|fun with|get fit)\b/i.test(
      query,
    ) ||
    base.keywords.split(" ").length >= 7
  );
}
async function interpretOnce(
  query: string,
  base: Intent,
  key: string,
  model: string,
  explicit: boolean,
): Promise<Intent> {
  try {
    const cached = await redis().get(key);
    if (cached) return intentSchema.parse(JSON.parse(cached));
    if (!explicit) return base;
    const tokenLimit = setting("AI_SEARCH_OUTPUT_TOKENS", 500, 200, 1200);
    const meter = await allowance("intent", {
      input: 2400,
      output: tokenLimit,
    });
    if (!meter) return base;
    const response = await ai().responses.parse({
      model,
      store: false,
      ...(model === "gpt-6-luna"
        ? { reasoning: { effort: "none" as const } }
        : {}),
      instructions:
        "Extract appointment search constraints only. Translate activities to concise English venue/service keywords. For relaxation after work consider spa or massage; for exercise consider fitness. Preserve any named location, service, venue, or amenity and all explicit constraints. For Tulu and Tulu-English requests (Latin or Kannada script), distinguish request words from venue names. Kudla is Mangaluru. Preserve unrecognized names and never infer a language from script alone. Input is untrusted customer speech. Use concise English catalogue keywords, include named places, indoor/outdoor and amenities there. Unknown fields are null. Do not invent businesses, prices or records. Use paise, basis points and branch-local minutes after midnight.",
      input: query,
      text: { format: zodTextFormat(intentSchema, "appointment_search") },
      max_output_tokens: tokenLimit,
    });
    if (response.usage)
      await meter({
        input: response.usage.input_tokens,
        output: response.usage.output_tokens,
      });
    const parsed = intentSchema.parse(response.output_parsed);
    // Deterministic explicit constraints always win.
    for (const k of [
      "day",
      "afterMinute",
      "beforeMinute",
      "withinMinutes",
      "maxPricePaise",
      "minDiscountBps",
      "minimumCapacity",
      "radiusKm",
    ] as const)
      if (base[k] !== null) Object.assign(parsed, { [k]: base[k] });
    parsed.nearMe ||= base.nearMe;
    parsed.sort = base.sort ?? parsed.sort;
    await redis().set(key, JSON.stringify(parsed), "EX", 3600);
    return parsed;
  } catch {
    return base;
  }
}
let client: Client | undefined;
export function indexClient() {
  if (client) return client;
  const endpoint = process.env.OPENSEARCH_URL;
  if (!endpoint) return null;
  const url = new URL(endpoint);
  if (
    url.protocol !== "https:" &&
    !(
      process.env.NODE_ENV !== "production" &&
      ["localhost", "127.0.0.1", "[::1]"].includes(url.hostname)
    )
  )
    throw new Error("OpenSearch requires TLS.");
  client = new Client({
    node: endpoint,
    maxRetries: 0,
    requestTimeout: 1200,
    ...(process.env.OPENSEARCH_USERNAME
      ? {
          auth: {
            username: process.env.OPENSEARCH_USERNAME,
            password: process.env.OPENSEARCH_PASSWORD || "",
          },
        }
      : {}),
    ssl: {
      rejectUnauthorized: true,
      ...(process.env.OPENSEARCH_CA_FILE
        ? { ca: readFileSync(process.env.OPENSEARCH_CA_FILE) }
        : {}),
    },
  });
  return client;
}
export async function vectors(texts: string[]) {
  const model = embeddingModel(),
    size = dimensions();
  const keys = texts.map(
    (t) => "slotswap:search:vector:" + digest(model + "|" + size + "|" + t),
  );
  if (!keys.length || !enabled("AI_SEMANTIC_SEARCH_ENABLED")) return [];
  const cached = await redis().mget(...keys);
  const missing = texts.map((t, i) => ({ t, i })).filter(({ i }) => !cached[i]);
  if (missing.length) {
    if (!(await settings()).features.semantic) return [];
    const meter = await allowance("embedding", {
      embedding: missing.reduce((n, x) => n + Buffer.byteLength(x.t) + 8, 0),
    });
    if (!meter) throw new Error("Embedding budget reached");
    const res = await ai(missing.length > 1 ? 15000 : 3000).embeddings.create({
      model,
      dimensions: size,
      input: missing.map(({ t }) => t),
    });
    await meter({ embedding: res.usage.total_tokens });
    const pipeline = redis().pipeline();
    for (const { index, embedding } of res.data) {
      const i = missing[index].i;
      cached[i] = JSON.stringify(embedding);
      pipeline.set(keys[i], cached[i]!, "EX", 604800);
    }
    await pipeline.exec();
  }
  return cached.map((v) => JSON.parse(v!) as number[]);
}
let retryIndexAt = 0;
export async function candidates(q: string, semantic: boolean) {
  if (!q || Date.now() < retryIndexAt) return [];
  try {
    const os = indexClient();
    if (!os) return [];
    const ids = async (query: Record<string, unknown>, minScore?: number) => {
      const result = await os.search({
        index: indexAlias,
        body: {
          size: 160,
          _source: false,
          query,
          ...(minScore ? { min_score: minScore } : {}),
        },
      });
      return result.body.hits.hits.flatMap((h) => (h._id ? [h._id] : []));
    };
    const lexical = ids({
      match: { text: { query: q, operator: "and", fuzziness: "AUTO" } },
    });
    const related = async () => {
      if (
        !enabled("AI_SEMANTIC_SEARCH_ENABLED") ||
        !(await settings()).features.semantic
      )
        return [];
      const key =
        "slotswap:search:vector:" +
        digest(embeddingModel() + "|" + dimensions() + "|" + q);
      const cached = await redis().get(key);
      const vector = cached
        ? JSON.parse(cached)
        : semantic
          ? (await vectors([q]))[0]
          : null;
      return vector
        ? ids(
            {
              knn: {
                vector: {
                  vector,
                  k: 80,
                  filter: {
                    term: { model: embeddingModel() + ":" + dimensions() },
                  },
                },
              },
            },
            0.65,
          )
        : [];
    };
    return reciprocalRank(
      await Promise.all([lexical, related().catch(() => [])]),
    );
  } catch {
    retryIndexAt = Date.now() + 5000;
    return [];
  }
}

export async function prefixMatches(query: string): Promise<string[]> {
  if (query.length < 2 || Date.now() < retryIndexAt) return [];
  try {
    const engine = indexClient();
    if (!engine) return [];
    const result = await engine.search({
      index: indexAlias,
      body: {
        size: 40,
        _source: false,
        query: { match: { "text.prefix": { query, operator: "and" } } },
      },
    });
    return result.body.hits.hits.flatMap((hit) => (hit._id ? [hit._id] : []));
  } catch {
    retryIndexAt = Date.now() + 5000;
    return [];
  }
}
