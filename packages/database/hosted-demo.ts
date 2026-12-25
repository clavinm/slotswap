export const hostedDemoPhone = "+911234567890";
export const hostedDemoEmail = "hosted-demo-customer@demo.slotswap.test";

export function databaseConnection() {
  return (
    process.env.SLOTSWAP_HOSTED_DEMO_DATABASE_URL || process.env.DATABASE_URL
  );
}

export function isHostedDemoDatabase(connection = databaseConnection()) {
  return URL.parse(connection ?? "")?.pathname === "/slotswap_demo";
}

export function hostedDemoCode() {
  const code = process.env.SLOTSWAP_HOSTED_DEMO_OTP;
  if (
    process.env.NODE_ENV !== "production" ||
    !isHostedDemoDatabase() ||
    process.env.PAYMENT_GATEWAY !== "local-simulation" ||
    URL.parse(process.env.BETTER_AUTH_URL ?? "")?.protocol !== "https:" ||
    !code ||
    !/^\d{6}$/.test(code)
  )
    return undefined;
  return code;
}
