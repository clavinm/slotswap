"use client";
import { useRef, useState, type FormEvent, type ReactNode } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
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
export function Select({
  label,
  children,
  ...props
}: ComponentProps<"select"> & { label: string }) {
  return (
    <label className="desk-field">
      {label}
      <select aria-label={label} required {...props}>
        {children}
      </select>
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
}: {
  endpoint: string;
  build: (values: Values) => object;
  children?: ReactNode;
  submit: string;
  go?: (id: string) => string;
  reset?: boolean;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false),
    [feedback, setFeedback] = useState(""),
    [failed, setFailed] = useState(false);
  const retry = useRef({ body: "", key: "" }),
    pending = useRef(false);
  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending.current) return;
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
      setFeedback(result.message);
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
    <form className="desk-form" onSubmit={save}>
      {children}
      <Button disabled={busy} type="submit">
        {busy ? "Saving…" : submit}
      </Button>
      {feedback && <span role={failed ? "alert" : "status"}>{feedback}</span>}
    </form>
  );
}
export function Register() {
  return (
    <details className="desk-details">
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
          submit={status === "APPROVED" ? "Approve" : "Reject"}
        />
      ))}
    </div>
  );
}
