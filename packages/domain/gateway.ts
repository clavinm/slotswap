import { isIP } from "node:net";
import { createHash, timingSafeEqual } from "node:crypto";
import { razorpay } from "./razorpay";
export { razorpayReturnValid } from "./razorpay";
import { BookingError } from "./state";

export const LOCAL = "local-simulation";
export const JUSPAY = "juspay-sandbox";
export const RAZORPAY = "razorpay";
export const checkoutProviders = [LOCAL, JUSPAY, RAZORPAY];
export const scenarios = [
  "success",
  "failure",
  "pending",
  "duplicate",
  "delayed",
] as const;
export type Scenario = (typeof scenarios)[number];
export type Order = {
  reference: string;
  amountPaise: number;
  customerId: string;
  scenario: string | null;
  expiresAt?: Date | null;
  closed?: boolean;
  providerOrderId?: string | null;
};
export type Outcome = "paid" | "failed" | "pending";
export type Evidence = {
  reference: string;
  amountPaise: number;
  outcome: Outcome;
};
export type RefundState = "SUCCEEDED" | "PENDING" | "FAILED";
export interface PaymentGateway {
  session(order: Order): Promise<string | null>;
  status(order: Order): Promise<Evidence>;
  refund(
    order: Order,
    reference: string,
    amountPaise?: number,
  ): Promise<RefundState>;
}
function invalid(): never {
  throw new BookingError(
    502,
    "GATEWAY_RESPONSE",
    "Could not verify the sandbox response. Try again.",
  );
}
function setting(key: string) {
  const value = process.env[key]?.trim();
  if (!value)
    throw new BookingError(
      503,
      "SANDBOX_SETUP",
      "Juspay sandbox settings are incomplete.",
    );
  return value;
}
export function configuredProvider() {
  const mode =
    process.env.PAYMENT_GATEWAY ||
    (process.env.JUSPAY_API_KEY ||
    process.env.JUSPAY_MERCHANT_ID ||
    process.env.JUSPAY_CLIENT_ID
      ? JUSPAY
      : LOCAL);
  if (!checkoutProviders.includes(mode))
    throw new BookingError(
      503,
      "GATEWAY_CONFIG",
      "Unknown test payment gateway.",
    );
  return mode;
}
function paise(amount: unknown) {
  const raw = String(amount);
  if (!/^\d+(\.\d{1,2})?$/.test(raw)) invalid();
  const [whole, fraction = ""] = raw.split(".");
  return Number(whole) * 100 + Number(fraction.padEnd(2, "0"));
}
function link(value: unknown) {
  if (typeof value !== "string") invalid();
  const url = new URL(value);
  if (
    url.protocol !== "https:" ||
    url.username ||
    url.password ||
    url.port ||
    !/(^|\.)juspay\.(in|io)$/.test(url.hostname)
  )
    invalid();
  return url.href;
}
export function webhookAuthorized(header: string | null) {
  const user = process.env.JUSPAY_WEBHOOK_USERNAME,
    password = process.env.JUSPAY_WEBHOOK_PASSWORD;
  if (!header || !user || !password) return false;
  const digest = (s: string) => createHash("sha256").update(s).digest();
  return timingSafeEqual(
    digest(header),
    digest("Basic " + Buffer.from(user + ":" + password).toString("base64")),
  );
}
export const simulated: PaymentGateway = {
  async session() {
    return null;
  },
  async status(order) {
    return {
      reference: order.reference,
      amountPaise: order.amountPaise,
      outcome:
        order.scenario === "failure"
          ? "failed"
          : order.scenario === "pending"
            ? "pending"
            : "paid",
    };
  },
  async refund() {
    return "SUCCEEDED";
  },
};
export function juspay(request: typeof fetch = fetch): PaymentGateway {
  const merchant = setting("JUSPAY_MERCHANT_ID"),
    key = setting("JUSPAY_API_KEY");
  const client = setting("JUSPAY_CLIENT_ID");
  const origin = new URL(setting("JUSPAY_PUBLIC_ORIGIN"));
  if (
    origin.protocol !== "https:" ||
    origin.href !== origin.origin + "/" ||
    origin.hostname === "localhost" ||
    isIP(origin.hostname.replace(/^\[|\]$/g, ""))
  ) {
    throw new BookingError(
      503,
      "RETURN_ORIGIN",
      "Configure a public HTTPS sandbox return origin.",
    );
  }
  async function call(
    path: string,
    customer: string,
    body?: URLSearchParams | string,
  ) {
    const response = await request("https://sandbox.juspay.in" + path, {
      method: body ? "POST" : "GET",
      redirect: "error",
      cache: "no-store",
      signal: AbortSignal.timeout(10000),
      headers: {
        Authorization: "Basic " + Buffer.from(key + ":").toString("base64"),
        "x-merchantid": merchant,
        "x-routing-id": customer,
        ...(path.startsWith("/orders/") ? { version: "2023-06-30" } : {}),
        ...(body
          ? {
              "Content-Type":
                typeof body === "string"
                  ? "application/json"
                  : "application/x-www-form-urlencoded",
            }
          : {}),
      },
      body,
    });
    if (!response.ok) invalid();
    return response.json();
  }
  async function read(o: Order) {
    const data = await call(
      "/orders/" + encodeURIComponent(o.reference),
      o.customerId,
    );
    if (
      data.order_id !== o.reference ||
      data.merchant_id !== merchant ||
      data.currency !== "INR" ||
      paise(data.amount) !== o.amountPaise
    )
      invalid();
    return data;
  }
  return {
    async session(o) {
      try {
        const data = await call(
          "/session",
          o.customerId,
          JSON.stringify({
            order_id: o.reference,
            amount: (o.amountPaise / 100).toFixed(2),
            currency: "INR",
            customer_id: o.customerId,
            payment_page_client_id: client,
            action: "paymentPage",
            return_url: origin.origin + "/api/payments/juspay/return",
          }),
        );
        if (data.order_id !== o.reference) invalid();
        return link(data.payment_links?.web);
      } catch {
        // Recover a session created before a lost response using the same merchant order.
        const data = await read(o);
        return link(data.payment_links?.web);
      }
    },
    async status(o) {
      const data = await read(o);
      const outcome =
        data.status === "CHARGED"
          ? "paid"
          : [
                "AUTHENTICATION_FAILED",
                "AUTHORIZATION_FAILED",
                "JUSPAY_DECLINED",
                "DECLINED",
                "AUTO_REFUNDED",
              ].includes(data.status)
            ? "failed"
            : "pending";
      return { reference: o.reference, amountPaise: o.amountPaise, outcome };
    },
    async refund(o, reference, amountPaise = o.amountPaise) {
      const matches = (data: {
        refunds?: {
          unique_request_id: string;
          status: string;
          amount: unknown;
        }[];
      }) => {
        const refund = data.refunds?.find(
          (r) => r.unique_request_id === reference,
        );
        if (refund && paise(refund.amount) !== amountPaise) invalid();
        return refund;
      };
      const state = (status?: string): RefundState => {
        if (status === "SUCCESS") return "SUCCEEDED";
        if (status === "FAILURE" || status === "FAILED") return "FAILED";
        return "PENDING";
      };
      const existing = matches(await read(o));
      if (existing) return state(existing.status);
      await call(
        "/orders/" + encodeURIComponent(o.reference) + "/refunds",
        o.customerId,
        new URLSearchParams({
          unique_request_id: reference,
          amount: (amountPaise / 100).toFixed(2),
        }),
      );
      return state(matches(await read(o))?.status);
    },
  };
}
export function gateway(provider: string) {
  if (provider === JUSPAY) return juspay();
  if (provider === RAZORPAY) return razorpay();
  if (provider === LOCAL) return simulated;
  throw new BookingError(
    409,
    "UNKNOWN_PROVIDER",
    "Unrecognized payment provider.",
  );
}
