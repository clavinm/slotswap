"use client";
import {
  Dialog,
  DialogContent,
  DialogTitle,
  DialogDescription,
  DialogClose,
} from "@/components/ui/dialog";
import { useRef, useState, type FormEvent, type ReactNode } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Picker, type PickerProps } from "@/components/ui/picker";
import { Input } from "@/components/ui/input";
import type { ComponentProps } from "react";

export function Field({
  label,
  ...props
}: ComponentProps<typeof Input> & { label: string }) {
  return (
    <label className="desk-field">
      {label}
      <Input required {...props} />
    </label>
  );
}
export function Select({ label, required = true, ...props }: PickerProps) {
  return (
    <label className="desk-field">
      {label}
      <Picker {...props} label={label} required={required} />
    </label>
  );
}
type Values = Record<string, string>;
export function ActionForm({
  endpoint,
  build,
  children,
  submit,
  go,
  reset = false,
  confirmation,
  variant,
  onSuccess,
}: {
  endpoint: string;
  build: (values: Values) => object;
  children?: ReactNode;
  submit: string;
  go?: (id: string) => string;
  reset?: boolean;
  confirmation?: string;
  variant?: ComponentProps<typeof Button>["variant"];
  onSuccess?: (message: string) => void;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false),
    [feedback, setFeedback] = useState(""),
    [failed, setFailed] = useState(false);
  const formRef = useRef<HTMLFormElement>(null),
    approved = useRef(false);
  const [confirming, setConfirming] = useState(false);
  const retry = useRef({ body: "", key: "" }),
    pending = useRef(false);
  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending.current) return;
    if (confirmation && !approved.current) {
      setConfirming(true);
      return;
    }
    approved.current = false;
    const form = event.currentTarget;
    pending.current = true;
    setBusy(true);
    setFeedback("");
    setFailed(false);
    try {
      const values = Object.fromEntries(new FormData(form)) as Values;
      const body = JSON.stringify(build(values));
      if (retry.current.body !== body)
        retry.current = { body, key: crypto.randomUUID() };
      const res = await fetch(endpoint, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Idempotency-Key": retry.current.key,
        },
        body,
      });
      const result = await res.json();
      if (!res.ok) throw new Error(result.error ?? "Could not save.");
      retry.current = { body: "", key: "" };
      if (reset) form.reset();
      if (onSuccess) onSuccess(result.message ?? "");
      else setFeedback(result.message);
      if (go && result.id) router.push(go(result.id));
      router.refresh();
    } catch (error) {
      setFailed(true);
      setFeedback(
        error instanceof Error ? error.message : "Could not save. Try again.",
      );
    } finally {
      pending.current = false;
      setBusy(false);
    }
  }
  return (
    <form ref={formRef} className="desk-form" onSubmit={save}>
      {children}
      <Button disabled={busy} type="submit" variant={variant}>
        {busy ? "Saving…" : submit}
      </Button>
      {confirmation && (
        <Dialog open={confirming} onOpenChange={setConfirming}>
          <DialogContent
            onCloseAutoFocus={(event) => {
              event.preventDefault();
              formRef.current
                ?.querySelector<HTMLButtonElement>("button[type=submit]")
                ?.focus();
            }}
          >
            <DialogTitle>{submit}?</DialogTitle>
            <DialogDescription>{confirmation}</DialogDescription>
            <div className="confirm-actions">
              <DialogClose asChild>
                <Button type="button" variant="outline">
                  Go back
                </Button>
              </DialogClose>
              <Button
                type="button"
                onClick={() => {
                  approved.current = true;
                  setConfirming(false);
                  formRef.current?.requestSubmit();
                }}
              >
                Confirm action
              </Button>
            </div>
          </DialogContent>
        </Dialog>
      )}
      {feedback && <span role={failed ? "alert" : "status"}>{feedback}</span>}
    </form>
  );
}
export function Register({ expanded = false }: { expanded?: boolean } = {}) {
  return (
    <details id="partner" className="desk-details" open={expanded || undefined}>
      <summary>Register a business</summary>
      <ActionForm
        endpoint="/api/businesses"
        submit="Submit for review"
        build={(v) => ({ name: v.name })}
        go={(id) => "/workspace/owner/" + id}
      >
        <Field label="Business name" name="name" maxLength={120} />
      </ActionForm>
    </details>
  );
}
export function Review({ id }: { id: string }) {
  return (
    <div className="desk-actions">
      {(["APPROVED", "REJECTED"] as const).map((status) => (
        <ActionForm
          key={status}
          endpoint={"/api/admin/businesses/" + id + "/review"}
          build={() => ({ status })}
          confirmation={
            status === "REJECTED"
              ? "This application will be marked rejected."
              : undefined
          }
          submit={status === "APPROVED" ? "Approve" : "Reject"}
        />
      ))}
    </div>
  );
}
