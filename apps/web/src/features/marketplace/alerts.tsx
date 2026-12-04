"use client";
import { useState } from "react";
import { ActionForm, Field, Select } from "@/features/business/forms";
const labels = {
  in_app: "In-app",
  email: "Email (simulated)",
  whatsapp: "WhatsApp (simulated)",
};
const selected = (v: Record<string, string>) =>
  Object.keys(labels).filter((key) => v[key] === "on");
function Channels({ enabled }: { enabled: string[] }) {
  return (
    <fieldset>
      <legend>Delivery channels</legend>
      {Object.entries(labels).map(([key, label]) => (
        <label key={key} className="mr-4">
          <input
            type="checkbox"
            name={key}
            defaultChecked={enabled.includes(key)}
          />{" "}
          {label}
        </label>
      ))}
    </fieldset>
  );
}
export function Preferences({ enabled }: { enabled: string[] }) {
  return (
    <ActionForm
      endpoint="/api/notifications"
      submit="Save notification preferences"
      build={(v) => ({ action: "preferences", channels: selected(v) })}
    >
      <Channels enabled={enabled} />
    </ActionForm>
  );
}
type Option = { id: string; name: string };
export function JoinWaitlist({
  categories,
  businesses,
  resources,
}: {
  categories: Option[];
  businesses: Option[];
  resources: (Option & { businessId: string })[];
}) {
  const [business, setBusiness] = useState("");
  return (
    <details className="desk-details">
      <summary>Create a waitlist</summary>
      <p>
        Choose when and where you can attend. A match alerts you to an available
        deal. Reserve it from the listing.
      </p>
      <ActionForm
        endpoint="/api/waitlists"
        submit="Join waitlist"
        build={(v) => ({
          action: "join",
          categoryId: v.category,
          businessId: v.business || undefined,
          resourceId: v.resource || undefined,
          locality: v.locality,
          startsAt: new Date(v.start + "+05:30").toISOString(),
          endsAt: new Date(v.end + "+05:30").toISOString(),
          maxPricePaise: Math.round(Number(v.price) * 100),
          channels: selected(v),
        })}
      >
        <Select name="category" label="Category">
          {categories.map((o) => (
            <option key={o.id} value={o.id}>
              {o.name}
            </option>
          ))}
        </Select>
        <Select
          name="business"
          label="Preferred business"
          required={false}
          value={business}
          onChange={(e) => setBusiness(e.target.value)}
        >
          <option value="">Any business</option>
          {businesses.map((o) => (
            <option key={o.id} value={o.id}>
              {o.name}
            </option>
          ))}
        </Select>
        <Select
          key={business}
          name="resource"
          label="Preferred resource"
          required={false}
        >
          <option value="">Any resource</option>
          {resources
            .filter((o) => !business || business === o.businessId)
            .map((o) => (
              <option key={o.id} value={o.id}>
                {o.name}
              </option>
            ))}
        </Select>
        <Field name="locality" label="Locality" maxLength={120} />
        <Field
          type="datetime-local"
          name="start"
          label="Earliest start (IST)"
        />
        <Field type="datetime-local" name="end" label="Latest finish (IST)" />
        <Field
          name="price"
          type="number"
          step="0.01"
          min="0"
          max="21474836.47"
          label="Maximum price (₹)"
        />
        <Channels enabled={Object.keys(labels)} />
        <p>Your account notification preferences also apply.</p>
      </ActionForm>
    </details>
  );
}
export function LeaveWaitlist({ id }: { id: string }) {
  return (
    <ActionForm
      endpoint="/api/waitlists"
      build={() => ({ action: "leave", id })}
      submit="Leave waitlist"
    />
  );
}
export function MarkRead({ id }: { id: string }) {
  return (
    <ActionForm
      endpoint="/api/notifications"
      build={() => ({ action: "read", id })}
      submit="Mark as read"
    />
  );
}
