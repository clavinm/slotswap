"use client";
import { useEffect, useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { DemoScreen, type PaymentSummary } from "./demo-screen";
import { Dialog, DialogTrigger } from "@/components/ui/dialog";
import { Button } from "@/components/ui/button";
import { ActionForm, Field } from "@/features/business/forms";

export function RedeemTicket({ businessId }: { businessId: string }) {
  return (
    <section className="desk-panel">
      <h2>Ticket check-in</h2>
      <ActionForm
        endpoint="/api/payments/check-in"
        build={(v) => ({ businessId, token: v.token.trim() })}
        submit="Check in ticket"
        reset
      >
        <Field
          name="token"
          label="Scanned ticket code"
          autoComplete="off"
          maxLength={43}
        />
      </ActionForm>
    </section>
  );
}
export function HoldClock({ expires }: { expires: string }) {
  const [remaining, setRemaining] = useState<number | null>(null),
    router = useRouter();
  useEffect(() => {
    const tick = () => {
      const s = Math.max(
        0,
        Math.ceil((Date.parse(expires) - Date.now()) / 1000),
      );
      setRemaining(s);
      return s;
    };
    const timer = setInterval(() => {
      if (!tick()) {
        clearInterval(timer);
        router.refresh();
      }
    }, 1000);
    return () => clearInterval(timer);
  }, [expires, router]);
  return (
    <p>
      Reservation expires{" "}
      {remaining === null ? (
        <time>
          {new Date(expires).toLocaleTimeString("en-IN", {
            timeZone: "Asia/Kolkata",
          })}{" "}
          IST
        </time>
      ) : (
        <strong>
          in {Math.floor(remaining / 60)}m{" "}
          {String(remaining % 60).padStart(2, "0")}s
        </strong>
      )}
    </p>
  );
}
export function PayForm({
  id,
  local,
  razorpay,
  summary,
}: {
  id: string;
  local: boolean;
  razorpay: boolean;
  summary: PaymentSummary;
}) {
  const [busy, setBusy] = useState(false);
  const [open, setOpen] = useState(false);
  const [error, setError] = useState("");
  const router = useRouter();
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (busy) return;
    const data = new FormData(e.currentTarget);
    setBusy(true);
    setError("");
    try {
      const res = await fetch("/api/payments/checkout", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "start",
          id,
          terms: data.has("terms"),
          method: local ? data.get("method") : "Hosted checkout",
        }),
      });
      const result = await res.json();
      if (!res.ok) throw new Error(result.error);
      if (result.checkoutUrl) {
        window.location.assign(result.checkoutUrl);
        return;
      }
      setOpen(false);
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Retry checkout.");
    } finally {
      setBusy(false);
    }
  }
  const terms = (
    <label className="payment-terms">
      <input name="terms" type="checkbox" required /> I accept the booking and
      cancellation terms.
    </label>
  );
  if (!local && !razorpay)
    return (
      <form className="desk-form" onSubmit={submit}>
        <p>Choose your payment method on Juspay’s hosted test checkout.</p>
        {terms}
        <Button disabled={busy}>
          {busy ? "Opening Juspay…" : "Continue to Juspay sandbox"}
        </Button>
        {error && <p role="alert">{error}</p>}
      </form>
    );
  return (
    <Dialog
      open={open}
      onOpenChange={(v) => {
        if (!busy) {
          setOpen(v);
          setError("");
        }
      }}
    >
      {local && <p>Try a payment with demo funds in SlotSwap.</p>}
      <DialogTrigger asChild>
        <Button>{local ? "Open test checkout" : "Open checkout"}</Button>
      </DialogTrigger>
      <DemoScreen
        summary={summary}
        hosted={razorpay}
        terms={terms}
        busy={busy}
        error={error}
        onSubmit={submit}
      />
    </Dialog>
  );
}
export function Refresh({
  id,
  complete = false,
}: {
  id: string;
  complete?: boolean;
}) {
  return (
    <ActionForm
      endpoint="/api/payments/checkout"
      submit={
        complete ? "Complete pending test payment" : "Check payment status"
      }
      build={() => ({ id, action: complete ? "complete" : "refresh" })}
    />
  );
}
