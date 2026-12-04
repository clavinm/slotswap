"use client";
import { useState, type ReactNode } from "react";
import { Plus, SlidersHorizontal } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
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
    <fieldset className="account-channels">
      <legend>Delivery channels</legend>
      {Object.entries(labels).map(([key, label]) => (
        <label key={key} className="account-channel">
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
function AccountActionDialog({
  label,
  description,
  icon,
  primary = false,
  children,
}: {
  label: string;
  description: string;
  icon: ReactNode;
  primary?: boolean;
  children: (complete: (message: string) => void) => ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const [message, setMessage] = useState("");
  return (
    <div className="account-dialog-action">
      <Dialog open={open} onOpenChange={setOpen}>
        <DialogTrigger asChild>
          <Button
            className={primary ? "waitlist-create" : undefined}
            variant={primary ? "default" : "outline"}
          >
            {icon} {label}
          </Button>
        </DialogTrigger>
        <DialogContent className="account-dialog">
          <DialogTitle>{label}</DialogTitle>
          <DialogDescription>{description}</DialogDescription>
          {children((result) => {
            setOpen(false);
            setMessage(result);
          })}
        </DialogContent>
      </Dialog>
      {message && !open && (
        <p className="account-action-feedback" role="status">
          {message}
        </p>
      )}
    </div>
  );
}

export function Preferences({ enabled }: { enabled: string[] }) {
  return (
    <AccountActionDialog
      label="Notification preferences"
      description="Choose where you receive booking updates and opening alerts."
      icon={<SlidersHorizontal size={16} aria-hidden />}
    >
      {(complete) => (
        <ActionForm
          endpoint="/api/notifications"
          submit="Save notification preferences"
          build={(v) => ({ action: "preferences", channels: selected(v) })}
          onSuccess={complete}
        >
          <Channels enabled={enabled} />
        </ActionForm>
      )}
    </AccountActionDialog>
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
  return (
    <AccountActionDialog
      label="Create a waitlist"
      description="Choose the time, location and price that work for you."
      icon={<Plus size={17} aria-hidden />}
      primary
    >
      {(complete) => (
        <WaitlistForm
          categories={categories}
          businesses={businesses}
          resources={resources}
          complete={complete}
        />
      )}
    </AccountActionDialog>
  );
}

function WaitlistForm({
  categories,
  businesses,
  resources,
  complete,
}: Parameters<typeof JoinWaitlist>[0] & {
  complete: (message: string) => void;
}) {
  const [business, setBusiness] = useState("");
  return (
    <ActionForm
      endpoint="/api/waitlists"
      submit="Join waitlist"
      onSuccess={complete}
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
      <Field type="datetime-local" name="start" label="Earliest start (IST)" />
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
  );
}
export function LeaveWaitlist({ id }: { id: string }) {
  return (
    <ActionForm
      endpoint="/api/waitlists"
      build={() => ({ action: "leave", id })}
      submit="Leave waitlist"
      variant="ghost"
    />
  );
}
export function MarkRead({ id }: { id: string }) {
  return (
    <ActionForm
      endpoint="/api/notifications"
      build={() => ({ action: "read", id })}
      submit="Mark as read"
      variant="ghost"
    />
  );
}
