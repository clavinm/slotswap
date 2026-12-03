export const workspaces = {
  customer: {
    label: "Customer",
    title: "My bookings",
    empty: "No bookings to show",
    detail: "Your upcoming appointments and booking history will appear here.",
  },
  owner: {
    label: "Business owner",
    title: "Business calendar",
    empty: "No appointments to show",
    detail: "Your branch schedules and bookable resources will appear here.",
  },
  admin: {
    label: "Platform admin",
    title: "Platform overview",
    empty: "No businesses to review",
    detail: "Business registration requests will appear here for review.",
  },
} as const;
export type Workspace = keyof typeof workspaces;
