// Public frames carry the view to refresh. Recipient and tenant IDs stay on the server.
export const liveViews = {
  "marketplace.updated": "marketplace",
  "availability.changed": "marketplace",
  "deal.updated": "marketplace",
  "calendar.updated": "calendar",
  "booking.updated": "bookings",
  "notification.created": "inbox",
  "notification.read": "inbox",
} as const;
export type LiveEvent = keyof typeof liveViews;
export const liveEvents = Object.keys(liveViews) as LiveEvent[];
export type LivePayload = { view: (typeof liveViews)[LiveEvent] };
export type LiveScope = "marketplace" | "feed" | "personal" | "business";
