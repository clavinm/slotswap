import { createHmac, timingSafeEqual } from "node:crypto";
import type { Order, PaymentGateway, RefundState } from "./gateway";
import { BookingError } from "./state";

const apiOrigin = "https://api.razorpay.com/v1";
const linkId = /^plink_[A-Za-z0-9]+$/;
const paymentId = /^pay_[A-Za-z0-9]+$/;

function unavailable(): never {
  throw new BookingError(
    502,
    "RAZORPAY_RESPONSE",
    "Could not reach or verify Razorpay. Try again.",
  );
}

function credentials() {
  const key = process.env.RAZORPAY_KEY_ID?.trim();
  const secret = process.env.RAZORPAY_KEY_SECRET?.trim();
  if (!key?.startsWith("rzp_test_") || !secret) {
    throw new BookingError(
      503,
      "RAZORPAY_SETUP",
      "Razorpay checkout is unavailable.",
    );
  }
  return { key, secret };
}

export function razorpayReturnValid(
  link: string,
  reference: string,
  status: string,
  payment: string,
  signature: string,
) {
  if (
    !linkId.test(link) ||
    !paymentId.test(payment) ||
    status !== "paid" ||
    !/^[a-f0-9]{20}$/.test(reference) ||
    !/^[a-f0-9]{64}$/.test(signature)
  )
    return false;
  const expected = createHmac("sha256", credentials().secret)
    .update([link, reference, status, payment].join("|"))
    .digest();
  return timingSafeEqual(expected, Buffer.from(signature, "hex"));
}

type PaymentLink = {
  id: string;
  reference_id: string;
  amount: number;
  amount_paid: number;
  currency: string;
  short_url: string;
  status: string;
  payments:
    | {
        payment_id: string;
        amount: number;
        plink_id: string;
        status: string;
      }[]
    | null;
};

export function razorpay(request: typeof fetch = fetch) {
  const { key, secret } = credentials();
  const authorization =
    "Basic " + Buffer.from(key + ":" + secret).toString("base64");
  async function call<T>(
    path: string,
    body?: object,
    refundKey?: string,
  ): Promise<T> {
    const response = await request(apiOrigin + path, {
      method: body ? "POST" : "GET",
      cache: "no-store",
      redirect: "error",
      signal: AbortSignal.timeout(8000),
      headers: {
        Authorization: authorization,
        ...(body ? { "Content-Type": "application/json" } : {}),
        ...(refundKey ? { "X-Refund-Idempotency": refundKey } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    });
    if (!response.ok) unavailable();
    return (await response.json()) as T;
  }
  function check(o: Order, link: PaymentLink) {
    if (
      !linkId.test(link.id) ||
      link.reference_id !== o.reference ||
      link.currency !== "INR" ||
      link.amount !== o.amountPaise
    )
      unavailable();
    return link;
  }
  function captured(link: PaymentLink, amount: number) {
    return link.payments?.find(
      (payment) =>
        payment.status === "captured" &&
        payment.plink_id === link.id &&
        payment.amount === amount &&
        paymentId.test(payment.payment_id),
    );
  }
  async function find(o: Order) {
    const data = await call<{ payment_links: PaymentLink[] }>(
      "/payment_links?" + new URLSearchParams({ reference_id: o.reference }),
    );
    if (!Array.isArray(data.payment_links)) unavailable();
    return data.payment_links.find((link) => link.reference_id === o.reference);
  }
  async function read(o: Order) {
    if (o.providerOrderId) {
      if (!linkId.test(o.providerOrderId)) unavailable();
      return check(
        o,
        await call<PaymentLink>("/payment_links/" + o.providerOrderId),
      );
    }
    const link = await find(o);
    return (
      link &&
      check(o, await call<PaymentLink>("/payment_links/" + check(o, link).id))
    );
  }
  async function createLink(o: Order) {
    if (!o.expiresAt || o.expiresAt.getTime() <= Date.now()) {
      throw new BookingError(
        409,
        "CHECKOUT_CLOSED",
        "This reservation has expired.",
      );
    }
    let link = await find(o);
    if (!link) {
      const origin = URL.parse(process.env.BETTER_AUTH_URL ?? "");
      const allowCallback =
        origin &&
        (origin.protocol === "https:" ||
          (origin.protocol === "http:" &&
            ["localhost", "127.0.0.1"].includes(origin.hostname)));
      try {
        link = await call<PaymentLink>("/payment_links", {
          amount: o.amountPaise,
          currency: "INR",
          reference_id: o.reference,
          description: "SlotSwap reservation",
          accept_partial: false,
          // Razorpay requires at least 15 minutes. The worker cancels the link
          // when the shorter SlotSwap hold closes.
          expire_by: Math.ceil(
            Math.max(o.expiresAt.getTime(), Date.now() + 16 * 60000) / 1000,
          ),
          notify: { sms: false, email: false },
          reminder_enable: false,
          ...(allowCallback
            ? {
                callback_url: origin.origin + "/api/payments/razorpay/return",
                callback_method: "get",
              }
            : {}),
        });
      } catch (error) {
        // Razorpay enforces a unique reference, so retries can recover the original link.
        link = await find(o);
        if (!link) throw error;
      }
    }
    const url = URL.parse(check(o, link).short_url);
    if (
      !url ||
      url.protocol !== "https:" ||
      url.port ||
      url.username ||
      url.password ||
      !["rzp.io", "razorpay.com", "pages.razorpay.com"].includes(url.hostname)
    )
      unavailable();
    return { id: link.id, url: url.href };
  }
  const api: PaymentGateway = {
    async session(o) {
      return (await createLink(o)).url;
    },
    async status(o) {
      let link = await read(o);
      const closed = o.closed || (o.expiresAt && o.expiresAt <= new Date());
      if (closed && link?.status === "created") {
        try {
          link = check(
            o,
            await call<PaymentLink>(
              "/payment_links/" + link.id + "/cancel",
              {},
            ),
          );
        } catch {
          // A payment can win the race with cancellation. Read its final state.
          link = await read(o);
        }
      }
      const paid =
        link?.status === "paid" &&
        link.amount_paid === o.amountPaise &&
        captured(link, o.amountPaise);
      if (link?.status === "paid" && !paid) unavailable();
      const ended =
        link?.status === "cancelled" ||
        link?.status === "expired" ||
        (!link &&
          closed &&
          !!o.expiresAt &&
          +o.expiresAt + 16 * 60000 <= Date.now());
      return {
        reference: o.reference,
        amountPaise: o.amountPaise,
        outcome: paid ? "paid" : ended ? "failed" : "pending",
      };
    },
    async refund(
      o,
      reference,
      amountPaise = o.amountPaise,
    ): Promise<RefundState> {
      const link = await read(o);
      const payment = link && captured(link, o.amountPaise);
      if (!payment) unavailable();
      const path = "/payments/" + payment.payment_id;
      type Refund = {
        receipt: string;
        amount: number;
        payment_id: string;
        status: string;
      };
      const { items } = await call<{ items: Refund[] }>(path + "/refunds");
      const refund =
        items.find((item) => item.receipt === reference) ??
        (await call<Refund>(
          path + "/refund",
          { amount: amountPaise, receipt: reference },
          reference,
        ));
      if (
        refund.receipt !== reference ||
        refund.amount !== amountPaise ||
        refund.payment_id !== payment.payment_id
      )
        unavailable();
      return refund.status === "processed"
        ? "SUCCEEDED"
        : refund.status === "failed"
          ? "FAILED"
          : "PENDING";
    },
  };
  return { ...api, createLink };
}
