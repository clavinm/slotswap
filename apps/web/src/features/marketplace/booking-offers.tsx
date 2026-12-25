"use client";
import { useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import type { CustomerCart } from "@slotswap/domain/cart";
const money = (n: number) =>
  new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR" }).format(
    n / 100,
  );
export function BookingOffers({
  slotId,
  dealId,
  price,
}: {
  slotId: string;
  dealId: string | null;
  price: number;
}) {
  const router = useRouter(),
    pending = useRef(false),
    [busy, setBusy] = useState(false),
    [cart, setCart] = useState<CustomerCart | null>(null),
    [code, setCode] = useState(""),
    [error, setError] = useState("");
  async function post<T>(body: object, key?: string): Promise<T> {
    const response = await fetch("/api/cart", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        ...(key ? { "Idempotency-Key": key } : {}),
      },
      body: JSON.stringify(body),
    });
    const result = await response.json();
    if (!response.ok)
      throw Object.assign(new Error(result.error), { code: result.code });
    return result;
  }
  async function act(
    action: "offers" | "reserve" | "apply" | "remove",
    coupon = code,
  ) {
    if (pending.current) return;
    pending.current = true;
    setBusy(true);
    setError("");
    try {
      let current = cart;
      if (!current || current.slotId !== slotId || current.dealId !== dealId) {
        current = await post<CustomerCart>({
          action: "select",
          slotId,
          dealId: dealId ?? undefined,
        });
        setCart(current);
        if (action === "offers") return;
        if (current.bill.total !== price || current.bill.adjustments.length) {
          setError("Review your updated bill before reserving.");
          return;
        }
      }
      if (action === "reserve") {
        const booking = await post<{ id: string }>(
          { action, quoteId: current.quoteId },
          current.quoteId,
        );
        router.push("/checkout/" + booking.id);
        return;
      }
      if (action !== "offers") {
        setCart(
          await post<CustomerCart>({
            action,
            cartId: current.id,
            version: current.version,
            ...(action === "apply" ? { code: coupon } : {}),
          }),
        );
        setCode("");
      }
    } catch (e) {
      setError(e instanceof Error ? e.message : "Try again.");
      if (
        e &&
        typeof e === "object" &&
        "code" in e &&
        [
          "QUOTE_EXPIRED",
          "PRICE_CHANGED",
          "CART_CHANGED",
          "SLOT_UNAVAILABLE",
        ].includes(String(e.code))
      )
        setCart(null);
    } finally {
      setBusy(false);
      pending.current = false;
    }
  }
  return (
    <div className="grid gap-3">
      {cart && cart.slotId === slotId && (
        <>
          <h3>Booking offers</h3>
          <label>
            Coupon code
            <Input
              value={code}
              maxLength={32}
              onChange={(e) => setCode(e.target.value)}
            />
          </label>
          <Button
            variant="outline"
            disabled={busy || !code.trim()}
            onClick={() => act("apply")}
          >
            Apply code
          </Button>
          {cart.offers.map((o) => (
            <details key={o.code}>
              <summary>
                {o.code} · {o.message ?? "Save " + money(o.saving)}
              </summary>
              <p>
                {o.title} {o.description}
              </p>
              <p>{o.terms}</p>
              {!o.reason && (
                <Button
                  variant="ghost"
                  disabled={busy}
                  onClick={() => act("apply", o.code)}
                >
                  Apply {o.code}
                </Button>
              )}
            </details>
          ))}
          {cart.bill.adjustments.map((a, i) => (
            <p key={i}>
              {a.code ?? a.title} · −{money(a.amount)}
            </p>
          ))}
          {cart.bill.adjustments.some((a) => a.code) && (
            <Button
              variant="ghost"
              disabled={busy}
              onClick={() => act("remove")}
            >
              Remove coupon
            </Button>
          )}
          <p>
            Slot {money(cart.bill.sale)} · Fees {money(cart.bill.fee)} · Taxes{" "}
            {money(cart.bill.tax)}
          </p>
          <strong>To pay {money(cart.bill.total)}</strong>
        </>
      )}
      {!cart && (
        <Button variant="outline" disabled={busy} onClick={() => act("offers")}>
          View booking offers
        </Button>
      )}
      <Button disabled={busy} onClick={() => act("reserve")}>
        {busy ? "Updating…" : "Reserve this appointment"}
      </Button>
      {error && <p role="alert">{error}</p>}
    </div>
  );
}
