export const upiApps = [
  "Google Pay",
  "PhonePe",
  "Paytm",
  "Demo UPI ID",
] as const;
export const checkoutMethods = [
  "Hosted checkout",
  "Test UPI",
  "Test card",
  "Test wallet",
  "Test net banking",
  "Test online payment",
  ...upiApps.map((app) => "Test UPI · " + app),
] as const;
