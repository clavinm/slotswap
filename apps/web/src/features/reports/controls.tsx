"use client";
import { ActionForm, Field } from "@/features/business/forms";
const endpoint = "/api/admin/manage";
export function CommissionForm({ bps }: { bps: number }) {
  return (
    <ActionForm
      endpoint={endpoint}
      submit="Save commission"
      build={(v) => ({
        action: "commission.set",
        bps: Math.round(Number(v.percent) * 100),
      })}
    >
      <Field
        label="Platform commission (%)"
        name="percent"
        type="number"
        min={0}
        max={100}
        step=".01"
        defaultValue={bps / 100}
      />
    </ActionForm>
  );
}
export function CategoryForm({ id, name }: { id?: string; name?: string }) {
  return (
    <ActionForm
      endpoint={endpoint}
      submit={id ? "Rename category" : "Add category"}
      build={(v) => ({ action: "category.save", id, name: v.name })}
    >
      <Field
        label={id ? "Category name" : "New category name"}
        name="name"
        maxLength={120}
        defaultValue={name}
      />
    </ActionForm>
  );
}
export function StatusForm({
  kind,
  id,
  suspended,
}: {
  kind: "business" | "user";
  id: string;
  suspended: boolean;
}) {
  return (
    <ActionForm
      endpoint={endpoint}
      confirmation={
        suspended
          ? undefined
          : kind === "user"
            ? "This account will lose access and its sessions will end."
            : "Customers will no longer be able to discover or reserve this business."
      }
      submit={
        (suspended ? "Reinstate " : "Suspend ") +
        (kind === "user" ? "account" : "business")
      }
      build={() => ({ action: kind + ".status", id, suspend: !suspended })}
    />
  );
}
export function DisputeForm({ bookingId }: { bookingId: string }) {
  return (
    <details className="desk-details">
      <summary>Report a booking issue</summary>
      <ActionForm
        endpoint="/api/disputes"
        submit="Submit dispute"
        build={(v) => ({ bookingId, reason: v.reason })}
      >
        <Field name="reason" label="What happened?" maxLength={1000} />
      </ActionForm>
    </details>
  );
}
export function ResolveForm({ id }: { id: string }) {
  return (
    <ActionForm
      endpoint={endpoint}
      submit="Resolve dispute"
      build={(v) => ({
        action: "dispute.resolve",
        id,
        resolution: v.resolution,
      })}
    >
      <Field
        name="resolution"
        label="Resolution for the customer"
        maxLength={1000}
      />
    </ActionForm>
  );
}
