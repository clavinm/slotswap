"use client";
import { ActionForm } from "@/features/business/forms";
export function BookingAction({
  endpoint,
  body,
  label,
}: {
  endpoint: string;
  body: object;
  label: string;
}) {
  return <ActionForm endpoint={endpoint} build={() => body} submit={label} />;
}
