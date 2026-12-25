import { database } from "@slotswap/database";
import { z } from "zod";
const key = z
  .string()
  .trim()
  .min(1)
  .max(45)
  .regex(/^[\p{L}\p{M}\p{N} -]+$/u)
  .refine((s) => !["constructor", "prototype", "__proto__"].includes(s));
const modelId = z
  .string()
  .max(96)
  .regex(/^[a-z0-9][a-z0-9._-]+$/i);
const modelDefaults = {
  intent: process.env.OPENAI_SEARCH_MODEL || "gpt-6-luna",
  voice: process.env.OPENAI_TRANSCRIPTION_MODEL || "gpt-transcribe",
};
export function allowedModels(kind: keyof typeof modelDefaults) {
  const extra =
    kind === "intent"
      ? process.env.OPENAI_ALLOWED_SEARCH_MODELS
      : process.env.OPENAI_ALLOWED_TRANSCRIPTION_MODELS;
  return [
    ...new Set([
      modelDefaults[kind],
      ...(extra ?? "")
        .split(",")
        .map((s) => s.trim())
        .filter(Boolean),
    ]),
  ];
}
export function selectedModel(
  kind: keyof typeof modelDefaults,
  overrides: { intent?: string; voice?: string },
) {
  const chosen = overrides[kind];
  return chosen && allowedModels(kind).includes(chosen)
    ? chosen
    : modelDefaults[kind];
}
export const settingsSchema = z
  .object({
    aliases: z
      .record(key, z.array(key).max(6))
      .default({})
      .refine((v) => Object.keys(v).length <= 150),
    corrections: z
      .record(key, key)
      .default({})
      .refine((v) => Object.keys(v).length <= 150),
    models: z
      .object({ intent: modelId.optional(), voice: modelId.optional() })
      .strict()
      .default({}),
    voiceLimits: z
      .object({
        seconds: z.number().int().min(1).max(60).optional(),
        megabytes: z.number().int().min(1).max(20).optional(),
      })
      .strict()
      .default({}),
    categoryAliases: z
      .record(
        key,
        z
          .record(key, z.array(key).min(1).max(6))
          .refine((v) => Object.keys(v).length <= 50),
      )
      .default({})
      .refine((v) => Object.keys(v).length <= 50),
    weights: z
      .object({
        text: z.number().min(0).max(100),
        timing: z.number().min(0).max(100),
        distance: z.number().min(0).max(100),
        discount: z.number().min(0).max(100),
        rating: z.number().min(0).max(100),
        popularity: z.number().min(0).max(100),
        personal: z.number().min(0).max(100),
      })
      .default({
        text: 35,
        timing: 20,
        distance: 15,
        discount: 10,
        rating: 8,
        popularity: 7,
        personal: 5,
      }),
    monthlyBudgetUsd: z.number().min(0).max(100000).default(25),
    dailyCalls: z
      .object({
        intent: z.number().int().min(0).max(1000000),
        voice: z.number().int().min(0).max(1000000),
        embedding: z.number().int().min(0).max(1000000),
      })
      .default({ intent: 500, voice: 100, embedding: 500 }),
    features: z
      .object({
        intent: z.boolean(),
        voice: z.boolean(),
        semantic: z.boolean(),
      })
      .default({ intent: true, voice: true, semantic: true }),
    personalization: z.boolean().default(true),
    historyDays: z.number().int().min(1).max(90).default(14),
    trendThreshold: z.number().int().min(3).max(100).default(5),
  })
  .strict();
const defaults = settingsSchema.parse({});
let cached: { until: number; value: typeof defaults } | undefined;
export async function settings() {
  if (cached && cached.until > Date.now()) return cached.value;
  try {
    const [row] = await database().$queryRaw<
      { settings: unknown }[]
    >`SELECT settings FROM "SearchControl" WHERE id=1`;
    cached = {
      value: settingsSchema.parse(row?.settings ?? {}),
      until: Date.now() + 5000,
    };
  } catch {
    cached = {
      value: {
        ...defaults,
        features: { intent: false, voice: false, semantic: false },
      },
      until: Date.now() + 1000,
    };
  }
  return cached.value;
}
