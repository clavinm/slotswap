"use client";
import { useRef, useState, type ReactNode } from "react";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogTitle,
} from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { useRouter } from "next/navigation";
const numbers = new Set(
  "value minimum cap perUser totalLimit daily weekly monthly budget merchantBudget platformBudget priority merchantBps minuteFrom minuteUntil cutoffMinutes perCustomer".split(
    " ",
  ),
);
const flags = new Set(
  "percent firstOnly listed automatic stackAuto stackDeal originalBase".split(
    " ",
  ),
);
export function CampaignForm({
  children,
  label,
  action,
  id,
  version,
  confirm,
}: {
  children?: ReactNode;
  label: string;
  action: string;
  id?: string;
  version?: number;
  confirm?: boolean;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false),
    [message, setMessage] = useState("");
  const [pending, setPending] = useState<FormData | null>(null);
  const submit = useRef<HTMLButtonElement>(null);
  async function save(fields: FormData) {
    if (busy) return;
    const data: Record<string, unknown> = { action, id },
      config: Record<string, unknown> = {};
    const settings = action === "create" || action === "edit";
    for (const [key, value] of fields) {
      const input = String(value).trim();
      const v = key === "until" && input ? input + "+05:30" : input;
      if (!v) continue;
      const dest = settings && key !== "code" ? config : data;
      dest[key] = numbers.has(key)
        ? Number(v)
        : key === "weekdays"
          ? v.split(",").map(Number)
          : flags.has(key) || key === "assigned" || key === "remove"
            ? v === "true"
            : v;
    }
    if (settings) {
      for (const flag of flags) config[flag] = fields.has(flag);
      data.config = config;
    }
    if (version) data.version = version;
    if (confirm) data.confirm = true;
    setBusy(true);
    setMessage("");
    try {
      const res = await fetch("/api/promotions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(data),
      });
      const result = await res.json();
      if (!res.ok) throw new Error(result.error);
      const money = (v: number) =>
        new Intl.NumberFormat("en-IN", {
          style: "currency",
          currency: "INR",
        }).format(v / 100);
      setMessage(
        action === "preview"
          ? `${result.eligibility} · Original ${money(result.original)} · Customer pays ${money(result.total)} · Merchant discount ${money(result.merchantDiscount)} · Commission ${money(result.commission)} · Merchant earns ${money(result.merchantSettlement)}`
          : result.code
            ? "Code added · " + result.code
            : "Saved",
      );
      router.refresh();
    } catch (err) {
      setMessage(err instanceof Error ? err.message : "Try again.");
    } finally {
      setBusy(false);
    }
  }
  return (
    <>
      <form
        className="desk-form promotion-form"
        onSubmit={(event) => {
          event.preventDefault();
          if (busy) return;
          const fields = new FormData(event.currentTarget);
          if (confirm) setPending(fields);
          else void save(fields);
        }}
      >
        {children}
        <button ref={submit} type="submit" disabled={busy}>
          {busy ? "Saving…" : label}
        </button>
        {message && <p role="status">{message}</p>}
      </form>
      {confirm && (
        <Dialog
          open={pending !== null}
          onOpenChange={(open) => {
            if (!open) setPending(null);
          }}
        >
          <DialogContent
            onCloseAutoFocus={(event) => {
              event.preventDefault();
              submit.current?.focus({ preventScroll: true });
            }}
          >
            <DialogTitle>{label}?</DialogTitle>
            <DialogDescription>
              This changes campaign availability or spending.
            </DialogDescription>
            <div className="confirm-actions">
              <DialogClose asChild>
                <Button variant="outline">Cancel</Button>
              </DialogClose>
              <Button
                onClick={() => {
                  if (!pending) return;
                  const fields = pending;
                  setPending(null);
                  void save(fields);
                }}
              >
                Confirm action
              </Button>
            </div>
          </DialogContent>
        </Dialog>
      )}
    </>
  );
}
