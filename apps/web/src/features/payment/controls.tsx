"use client";
import { useEffect, useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { ActionForm, Field, Select } from "@/features/business/forms";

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
export function PayForm({ id, local }: { id: string; local: boolean }) {
  const [busy, setBusy] = useState(false),
    [error, setError] = useState(""),
    router = useRouter();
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
          method: data.get("method") ?? "Hosted checkout",
          scenario: data.get("scenario") ?? "success",
        }),
      });
      const result = await res.json();
      if (!res.ok) throw new Error(result.error);
      if (result.checkoutUrl) {
        window.location.assign(result.checkoutUrl);
        return;
      }
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Retry checkout.");
    } finally {
      setBusy(false);
    }
  }
  return (
    <form className="desk-form" onSubmit={submit}>
      {local ? (
        <>
          <Select label="Simulated payment method" name="method">
            <option>Test card</option>
            <option>Test UPI</option>
          </Select>
          <Select label="Test outcome" name="scenario">
            {["success", "failure", "pending", "duplicate", "delayed"].map(
              (s) => (
                <option key={s} value={s}>
                  {s[0].toUpperCase() + s.slice(1)}
                </option>
              ),
            )}
          </Select>
        </>
      ) : (
        <p>
          Use your merchant’s test payment details on Juspay’s hosted checkout.
        </p>
      )}
      <label>
        <input name="terms" type="checkbox" required /> I accept the reservation
        and cancellation terms for this test payment.
      </label>
      <Button disabled={busy}>
        {busy
          ? "Opening checkout…"
          : local
            ? "Pay with test funds"
            : "Continue to Juspay sandbox"}
      </Button>
      {error && <p role="alert">{error}</p>}
    </form>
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
