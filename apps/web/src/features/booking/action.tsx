"use client";
import { ActionForm } from "@/features/business/forms";
export function BookingAction({
  endpoint,
  body,
  label,
  variant,
}: {
  endpoint: string;
  body: object;
  label: string;
  variant?: "ghost";
}) {
  return (
    <ActionForm
      endpoint={endpoint}
      confirmation={
        label === "Cancel reservation"
          ? "This releases the appointment and applies the booking’s cancellation policy."
          : undefined
      }
      build={() => body}
      submit={label}
      variant={variant}
    />
  );
}
