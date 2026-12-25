import { createHmac } from "node:crypto";
import {
  database,
  hostedDemoCode,
  hostedDemoEmail,
  hostedDemoPhone,
} from "@slotswap/database";
import { APIError } from "better-auth/api";
import { z } from "zod";
import { consume, redis } from "./redis";
import { verifyFirebasePhone } from "./firebase-phone";

const localTestChallenge = "slotswap:local-test:" + hostedDemoPhone;
const hostedDemoChallenge = "slotswap:hosted-demo:" + hostedDemoPhone;
const loopbackHosts = new Set(["localhost", "127.0.0.1", "[::1]"]);

export function isLocalTestPhone(phone: unknown) {
  return (
    phone === hostedDemoPhone &&
    process.env.NODE_ENV === "development" &&
    /^\d{6}$/.test(process.env.SLOTSWAP_LOCAL_TEST_OTP ?? "") &&
    [process.env.BETTER_AUTH_URL, process.env.DATABASE_URL].every((value) =>
      loopbackHosts.has(URL.parse(value ?? "")?.hostname ?? ""),
    )
  );
}

export function isHostedDemoPhone(phone: unknown) {
  return phone === hostedDemoPhone && hostedDemoCode() !== undefined;
}

export function isHostedDemoCustomer(
  account:
    | {
        phoneNumber?: string | null;
        email?: string | null;
        isDemo?: boolean | null;
        role?: string | null;
        suspended?: boolean | null;
      }
    | null
    | undefined,
) {
  return (
    account?.isDemo === true &&
    account.email === hostedDemoEmail &&
    account.role === "CUSTOMER" &&
    !account.suspended &&
    isHostedDemoPhone(account.phoneNumber)
  );
}

export const phoneNumberInput = z
  .string()
  .refine(
    (phone) =>
      /^\+91[6-9]\d{9}$/.test(phone) ||
      isLocalTestPhone(phone) ||
      isHostedDemoPhone(phone),
  );
export const phoneEmailDomain = "@phone.slotswap.invalid";

export function phoneProvider(phone: string) {
  if (isLocalTestPhone(phone)) return "local_test";
  if (isHostedDemoPhone(phone)) return "hosted_demo";
  if (hostedDemoCode()) {
    throw new APIError("SERVICE_UNAVAILABLE", { code: "SMS_NOT_CONFIGURED" });
  }
  const provider = process.env.PHONE_AUTH_PROVIDER?.trim() || "message_central";
  if (provider === "firebase" || provider === "message_central")
    return provider;
  throw new APIError("SERVICE_UNAVAILABLE", { code: "SMS_NOT_CONFIGURED" });
}

function unavailable() {
  return new APIError("SERVICE_UNAVAILABLE", { code: "SMS_UNAVAILABLE" });
}

function digest(value: string) {
  const secret = process.env.BETTER_AUTH_SECRET;
  if (!secret || secret.length < 32) throw unavailable();
  return createHmac("sha256", secret).update(value).digest("hex");
}

export function phoneEmail(phone: string) {
  return digest("account:" + phone) + phoneEmailDomain;
}

function verificationKey(phone: string) {
  return "slotswap:message-central:verification:" + digest("phone:" + phone);
}

const baseURL = "https://cpaas.messagecentral.com";
const providerData = z.object({
  responseCode: z.coerce.number().int(),
  data: z.unknown().optional(),
});
const verificationId = z
  .string()
  .regex(/^\d+$/)
  .or(z.number().int().positive().max(Number.MAX_SAFE_INTEGER))
  .transform(String);
const verification = z.object({
  verificationId,
  mobileNumber: z.string(),
});
const sent = verification.extend({
  timeout: z.coerce.number().int().positive().optional(),
});
const checked = verification.extend({ verificationStatus: z.string() });

function configuration() {
  const customerId = process.env.MESSAGE_CENTRAL_CUSTOMER_ID?.trim();
  const password = process.env.MESSAGE_CENTRAL_PASSWORD;
  const authToken = process.env.MESSAGE_CENTRAL_AUTH_TOKEN?.trim();
  if (!customerId || (!authToken && !password)) {
    throw new APIError("SERVICE_UNAVAILABLE", { code: "SMS_NOT_CONFIGURED" });
  }
  return { customerId, password, authToken };
}

async function messageCentral(
  path: string,
  fields: Record<string, string>,
  method: "GET" | "POST",
  token?: string,
) {
  const url = new URL(path, baseURL);
  url.search = new URLSearchParams(fields).toString();
  try {
    const response = await fetch(url, {
      method,
      headers: token
        ? { authToken: token, accept: "application/json" }
        : { accept: "application/json" },
      cache: "no-store",
      redirect: "error",
      signal: AbortSignal.timeout(8_000),
    });
    const body: unknown = await response.json().catch(() => null);
    return { response, body };
  } catch {
    // This provider uses query parameters for secrets and codes. Do not log its URLs or errors.
    throw unavailable();
  }
}

let cachedToken: { value: string; expiresAt: number } | undefined;
let pendingToken: Promise<string> | undefined;

async function providerToken({
  customerId,
  password,
  authToken,
}: ReturnType<typeof configuration>) {
  if (authToken) return authToken;
  if (!password) throw unavailable();
  if (cachedToken && cachedToken.expiresAt > Date.now())
    return cachedToken.value;
  if (pendingToken) return pendingToken;

  pendingToken = (async () => {
    const { response, body } = await messageCentral(
      "/auth/v1/authentication/token",
      {
        customerId,
        key: Buffer.from(password, "utf8").toString("base64"),
        scope: "NEW",
        country: "91",
      },
      "GET",
    );
    const result = z.object({ token: z.string().min(1) }).safeParse(body);
    if (!response.ok || !result.success) throw unavailable();
    cachedToken = {
      value: result.data.token,
      expiresAt: Date.now() + 10 * 60_000,
    };
    return result.data.token;
  })();

  try {
    return await pendingToken;
  } finally {
    pendingToken = undefined;
  }
}

async function requestVerification(
  config: ReturnType<typeof configuration>,
  path: string,
  fields: Record<string, string>,
  method: "GET" | "POST",
) {
  const token = await providerToken(config);
  const { response, body } = await messageCentral(path, fields, method, token);
  if (response.status === 401 && cachedToken?.value === token)
    cachedToken = undefined;
  const parsed = providerData.safeParse(body);
  return {
    ok: response.ok,
    code: parsed.success ? parsed.data.responseCode : response.status,
    data: parsed.success ? parsed.data.data : undefined,
  };
}

export async function sendPhoneCode(phone: string) {
  const hosted = isHostedDemoPhone(phone);
  if (hosted || isLocalTestPhone(phone)) {
    const db = database();
    const identifier = hosted ? hostedDemoChallenge : localTestChallenge;
    if (hosted) {
      const account = await db.user.findUnique({
        where: { phoneNumber: phone },
      });
      if (!isHostedDemoCustomer(account)) throw unavailable();
      const quota = await consume(hostedDemoChallenge + ":send", {
        max: 5,
        window: 60,
      });
      if (!quota.allowed) return quota.retryAfter ?? 60;
    }
    await db.$transaction([
      db.verification.deleteMany({ where: { identifier } }),
      db.verification.create({
        data: {
          identifier,
          value: "pending",
          expiresAt: new Date(Date.now() + 300_000),
        },
      }),
    ]);
    return null;
  }
  const config = configuration();
  const key = verificationKey(phone);
  const burst = await consume("phone:burst:" + phone, { max: 1, window: 60 });
  if (!burst.allowed) return burst.retryAfter ?? 60;
  const hourly = await consume("phone:hour:" + phone, { max: 5, window: 3600 });
  if (!hourly.allowed) return hourly.retryAfter ?? 3600;

  const mobileNumber = phone.slice(3);
  const { ok, code, data } = await requestVerification(
    config,
    "/verification/v3/send",
    {
      customerId: config.customerId,
      countryCode: "91",
      flowType: "SMS",
      type: "OTP",
      mobileNumber,
      otpLength: "6",
    },
    "POST",
  );
  if (code === 429 || code === 506) return 60;

  const result = sent.safeParse(data);
  if (
    !ok ||
    code !== 200 ||
    !result.success ||
    result.data.mobileNumber !== mobileNumber
  ) {
    throw unavailable();
  }
  await redis().set(
    key,
    result.data.verificationId,
    "EX",
    Math.min(result.data.timeout ?? 60, 600),
  );
  return null;
}

export async function verifyPhoneCode({
  phoneNumber,
  code,
}: {
  phoneNumber: string;
  code: string;
}) {
  const provider = phoneProvider(phoneNumber);
  if (provider === "hosted_demo") {
    const quota = await consume(hostedDemoChallenge + ":verify", {
      max: 10,
      window: 60,
    });
    if (!quota.allowed) throw new APIError("TOO_MANY_REQUESTS");
    if (code !== hostedDemoCode()) return false;
    const db = database();
    const account = await db.user.findUnique({ where: { phoneNumber } });
    if (!isHostedDemoCustomer(account)) return false;
    const used = await db.verification.deleteMany({
      where: { identifier: hostedDemoChallenge, expiresAt: { gt: new Date() } },
    });
    return used.count > 0;
  }
  if (provider === "local_test") {
    if (code !== process.env.SLOTSWAP_LOCAL_TEST_OTP) return false;
    const used = await database().verification.deleteMany({
      where: { identifier: localTestChallenge, expiresAt: { gt: new Date() } },
    });
    return used.count > 0;
  }
  if (provider === "firebase") return verifyFirebasePhone(phoneNumber, code);

  const key = verificationKey(phoneNumber);
  const id = await redis().get(key);
  if (!id) return false;

  const config = configuration();
  const mobileNumber = phoneNumber.slice(3);
  // The provider's working cURL and SDK examples use GET for validation.
  const result = await requestVerification(
    config,
    "/verification/v3/validateOtp",
    {
      verificationId: id,
      code,
    },
    "GET",
  );
  if ([400, 404, 505, 700, 702, 703, 705].includes(result.code)) return false;
  if (result.code === 429) throw new APIError("TOO_MANY_REQUESTS");
  if (!result.ok || result.code !== 200) throw unavailable();

  const confirmation = checked.safeParse(result.data);
  if (
    !confirmation.success ||
    confirmation.data.verificationStatus !== "VERIFICATION_COMPLETED" ||
    confirmation.data.verificationId !== id ||
    confirmation.data.mobileNumber !== mobileNumber
  )
    return false;

  return (
    (await redis().eval(
      "if redis.call('GET',KEYS[1])==ARGV[1] then return redis.call('DEL',KEYS[1]) end return 0",
      1,
      key,
      id,
    )) === 1
  );
}
