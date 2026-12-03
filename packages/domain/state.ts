import type { BookingStatus } from "@prisma/client";

export class BookingError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

const transitions: Record<BookingStatus, readonly BookingStatus[]> = {
  PENDING: ["RESERVED", "CANCELLED"],
  RESERVED: ["PAYMENT_PENDING", "EXPIRED", "CANCELLED"],
  PAYMENT_PENDING: ["CONFIRMED", "EXPIRED", "CANCELLED"],
  CONFIRMED: ["COMPLETED", "CANCELLED"],
  CANCELLED: ["REFUND_PENDING"],
  REFUND_PENDING: ["REFUNDED"],
  EXPIRED: [],
  COMPLETED: [],
  REFUNDED: [],
};
export function assertTransition(from: BookingStatus, to: BookingStatus) {
  if (!transitions[from].includes(to))
    throw new BookingError(
      409,
      "INVALID_TRANSITION",
      "This booking cannot make that change.",
    );
}
export function unavailable(): never {
  throw new BookingError(
    409,
    "SLOT_UNAVAILABLE",
    "This slot is no longer available.",
  );
}
export function setting(
  name: string,
  fallback: number,
  min: number,
  max: number,
) {
  const raw = process.env[name];
  const value = raw === undefined ? fallback : Number(raw);
  if (raw === "" || !Number.isInteger(value) || value < min || value > max)
    throw new Error("Invalid booking setting: " + name);
  return value;
}
