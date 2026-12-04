import { afterEach, beforeEach, expect, test, vi } from "vitest";
import {
  juspay,
  webhookAuthorized,
  configuredProvider,
  JUSPAY,
} from "../gateway";
const reference = "1234567890abcdef1234";
const order = {
  reference,
  amountPaise: 1025,
  customerId: "customer",
  scenario: null,
};
const status = {
  order_id: reference,
  merchant_id: "fixture",
  currency: "INR",
  amount: 10.25,
  status: "CHARGED",
};
beforeEach(() => {
  for (const [k, v] of Object.entries({
    JUSPAY_API_KEY: "test-fixture",
    JUSPAY_MERCHANT_ID: "fixture",
    JUSPAY_CLIENT_ID: "fixture-client",
    JUSPAY_PUBLIC_ORIGIN: "https://checkout.example.test",
    JUSPAY_WEBHOOK_USERNAME: "fixture-user",
    JUSPAY_WEBHOOK_PASSWORD: "fixture-password",
  }))
    vi.stubEnv(k, v);
});
afterEach(() => vi.unstubAllEnvs());
test("sandbox session targets Juspay with merchant auth and an HTTPS return path", async () => {
  const request = vi.fn<typeof fetch>().mockResolvedValue(
    Response.json({
      order_id: reference,
      payment_links: { web: "https://sandbox.juspay.in/pay/test" },
    }),
  );
  expect(await juspay(request).session(order)).toBe(
    "https://sandbox.juspay.in/pay/test",
  );
  const [url, init] = request.mock.calls[0];
  expect(url).toBe("https://sandbox.juspay.in/session");
  expect(init?.headers).toMatchObject({
    Authorization: "Basic " + Buffer.from("test-fixture:").toString("base64"),
    "x-merchantid": "fixture",
    "x-routing-id": "customer",
  });
  expect(JSON.parse(String(init?.body))).toMatchObject({
    order_id: reference,
    amount: "10.25",
    currency: "INR",
    customer_id: "customer",
    payment_page_client_id: "fixture-client",
    return_url: "https://checkout.example.test/api/payments/juspay/return",
  });
  expect(webhookAuthorized(null)).toBe(false);
  expect(webhookAuthorized("Basic wrong")).toBe(false);
  expect(
    webhookAuthorized(
      "Basic " +
        Buffer.from("fixture-user:fixture-password").toString("base64"),
    ),
  ).toBe(true);
  vi.stubEnv("PAYMENT_GATEWAY", JUSPAY);
  vi.stubEnv("JUSPAY_API_KEY", "");
  expect(configuredProvider()).toBe(JUSPAY);
  expect(() => juspay(request)).toThrow("incomplete");
});
test("lost session response recovers the original order and rejects untrusted hosted links", async () => {
  const request = vi
    .fn<typeof fetch>()
    .mockRejectedValueOnce(new Error("Disconnected"))
    .mockResolvedValueOnce(
      Response.json({
        ...status,
        payment_links: { web: "https://sandbox.juspay.in/resume" },
      }),
    );
  expect(await juspay(request).session(order)).toBe(
    "https://sandbox.juspay.in/resume",
  );
  expect(request.mock.calls[1][0]).toBe(
    "https://sandbox.juspay.in/orders/" + reference,
  );
  const unsafe = () =>
    Response.json({
      ...status,
      payment_links: { web: "https://juspay.in.example.test/checkout" },
    });
  await expect(juspay(async () => unsafe()).session(order)).rejects.toThrow();
});
test("verified status checks order, merchant, currency and exact rupees before mapping outcomes", async () => {
  const read = (data: object) =>
    juspay(async () => Response.json({ ...status, ...data })).status(order);
  for (const data of [
    { amount: "10.26" },
    { amount: "10.2501" },
    { currency: "USD" },
    { merchant_id: "other" },
    { order_id: "different" },
  ])
    await expect(read(data)).rejects.toThrow();
  for (const [s, outcome] of [
    ["CHARGED", "paid"],
    ["PENDING_VBV", "pending"],
    ["UNRECOGNIZED", "pending"],
    ["AUTHORIZATION_FAILED", "failed"],
  ])
    expect(await read({ status: s })).toMatchObject({
      outcome,
      amountPaise: 1025,
      reference,
    });
});
test("sandbox refund reuses its request identifier and waits for the verified full refund", async () => {
  const ref = "abcdef12345678901234";
  const req = vi
    .fn<typeof fetch>()
    .mockResolvedValueOnce(Response.json(status))
    .mockResolvedValueOnce(Response.json({}))
    .mockResolvedValueOnce(
      Response.json({
        ...status,
        refunds: [
          { unique_request_id: ref, amount: "10.25", status: "PENDING" },
        ],
      }),
    );
  expect(await juspay(req).refund(order, ref)).toBe("PENDING");
  expect(req.mock.calls[1][0]).toBe(
    "https://sandbox.juspay.in/orders/" + reference + "/refunds",
  );
  expect(String(req.mock.calls[1][1]?.body)).toContain(
    "unique_request_id=" + ref,
  );
  const again = vi.fn<typeof fetch>().mockResolvedValueOnce(
    Response.json({
      ...status,
      refunds: [{ unique_request_id: ref, amount: "10.25", status: "SUCCESS" }],
    }),
  );
  expect(await juspay(again).refund(order, ref)).toBe("SUCCEEDED");
  expect(again).toHaveBeenCalledTimes(1);
});

test("partial refunds verify the gross charge and submit only the policy amount", async () => {
  const ref = "abcabc12345678901234";
  const req = vi
    .fn<typeof fetch>()
    .mockResolvedValueOnce(Response.json(status))
    .mockResolvedValueOnce(Response.json({}))
    .mockResolvedValueOnce(
      Response.json({
        ...status,
        refunds: [
          { unique_request_id: ref, amount: "5.12", status: "SUCCESS" },
        ],
      }),
    );
  expect(await juspay(req).refund(order, ref, 512)).toBe("SUCCEEDED");
  expect(String(req.mock.calls[1][1]?.body)).toContain("amount=5.12");
  const wrong = vi.fn<typeof fetch>().mockResolvedValueOnce(
    Response.json({
      ...status,
      refunds: [{ unique_request_id: ref, amount: "10.25", status: "SUCCESS" }],
    }),
  );
  await expect(juspay(wrong).refund(order, ref, 512)).rejects.toThrow();
  expect(wrong).toHaveBeenCalledTimes(1);
});
