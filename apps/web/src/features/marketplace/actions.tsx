"use client";
import { ActionForm, Field } from "@/features/business/forms";
export function SaveBusiness({ id, saved }: { id: string; saved: boolean }) {
  return (
    <ActionForm
      endpoint="/api/favourites"
      build={() => ({ businessId: id, saved: !saved })}
      submit={saved ? "Remove from saved" : "Save business"}
    />
  );
}
export function AccountName({ name }: { name: string }) {
  return (
    <ActionForm
      endpoint="/api/account"
      build={(v) => ({ name: v.name })}
      submit="Save name"
    >
      <Field
        label="Display name"
        name="name"
        defaultValue={name}
        maxLength={100}
      />
    </ActionForm>
  );
}
export function ReserveSelection({
  slotId,
  dealId,
  price,
}: {
  slotId: string;
  dealId: string | null;
  price: number;
}) {
  return (
    <ActionForm
      endpoint="/api/bookings/reserve"
      build={() => ({
        slotId,
        dealId: dealId ?? undefined,
        expectedPricePaise: price,
      })}
      submit="Reserve this appointment"
      go={() => "/workspace/customer"}
    />
  );
}
