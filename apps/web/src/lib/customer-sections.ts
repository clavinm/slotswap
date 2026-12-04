export const customerSections = [
  "saved",
  "waitlists",
  "notifications",
  "profile",
  "partner",
] as const;

export type CustomerSection = (typeof customerSections)[number];

export function isCustomerSection(value: string): value is CustomerSection {
  return customerSections.some((section) => section === value);
}

export function customerHref(section?: CustomerSection) {
  return "/workspace/customer" + (section ? "?section=" + section : "");
}

export const bookingHistory = {
  upcoming: "Upcoming",
  recent: "Recent",
  completed: "Completed",
  past: "Past",
  cancelled: "Cancelled",
} as const;

export type BookingHistory = keyof typeof bookingHistory;
export const bookingsPerPage = 4;
