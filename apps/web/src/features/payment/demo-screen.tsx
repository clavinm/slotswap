"use client";
import {
  Fragment,
  useState,
  type FormEventHandler,
  type ReactNode,
} from "react";
import Image from "next/image";
import {
  ArrowLeft,
  ArrowLeftRight,
  ArrowRight,
  CalendarDays,
  ChevronDown,
  CreditCard,
  Gamepad2,
  Landmark,
  Layers,
  MapPin,
  Scissors,
  ShieldCheck,
  Tag,
  Ticket,
  Wallet,
} from "lucide-react";
import {
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogTitle,
} from "@/components/ui/dialog";
import { upiApps } from "./demo-methods";
import "./demo-screen.css";

export type PaymentSummary = {
  merchant: string;
  service: string;
  location: string;
  appointment: string;
  category: string;
  photo: string | null;
  total: string;
  original: string;
  savings: string | null;
  discounts: { id: string; label: string; amount: string }[];
  fee?: string | null;
  tax?: string | null;
};

const methods = [
  {
    name: "UPI",
    detail: "Pay using a demo UPI app",
    icon: null,
    value: "Test UPI",
  },
  {
    name: "Cards",
    detail: "Credit, debit and RuPay",
    icon: CreditCard,
    value: "Test card",
    instrument: "Demo debit card •••• 4242",
  },
  {
    name: "Wallets",
    detail: "Pay with a wallet balance",
    icon: Wallet,
    value: "Test wallet",
    instrument: "SlotSwap demo wallet",
  },
  {
    name: "Net banking",
    detail: "Pay from a bank account",
    icon: Landmark,
    value: "Test net banking",
    instrument: "Demo savings account •••• 1001",
  },
  {
    name: "Online payment",
    detail: "Pay through the test gateway",
    icon: Layers,
    value: "Test online payment",
    instrument: "SlotSwap online payment simulator",
  },
] as const;

function BookingPhoto({ summary }: { summary: PaymentSummary }) {
  const [broken, setBroken] = useState(false);
  const Icon =
    summary.category === "Salons"
      ? Scissors
      : summary.category === "Gaming centres"
        ? Gamepad2
        : CalendarDays;
  const src =
    (!broken && summary.photo) ||
    (summary.category === "Sports courts" ? "/images/tennis.webp" : null);
  return (
    <div className="pay-photo">
      {src ? (
        <Image
          src={src}
          unoptimized
          width={94}
          height={78}
          alt=""
          onError={() => setBroken(true)}
        />
      ) : (
        <Icon aria-hidden="true" />
      )}
    </div>
  );
}

export function DemoScreen({
  summary,
  hosted = false,
  terms,
  busy,
  error,
  onSubmit,
}: {
  summary: PaymentSummary;
  hosted?: boolean;
  terms: ReactNode;
  busy: boolean;
  error: string;
  onSubmit: FormEventHandler<HTMLFormElement>;
}) {
  const [method, setMethod] = useState<(typeof methods)[number]>(methods[0]);
  const [app, setApp] = useState<(typeof upiApps)[number]>("Google Pay");
  return (
    <DialogContent className="demo-pay" showCloseButton={false}>
      <form onSubmit={onSubmit} className="pay-frame">
        <div className="pay-scroll">
          <div className="pay-brand">
            <ArrowLeftRight aria-hidden="true" />
            <b>
              Slot<span>Swap</span>
            </b>
          </div>
          <div className="pay-title">
            <DialogClose disabled={busy} aria-label="Back to reservation">
              <ArrowLeft />
            </DialogClose>
            <DialogTitle>Payments</DialogTitle>
            {!hosted && <span>Test mode</span>}
          </div>
          <div className="pay-booking pay-card">
            <BookingPhoto summary={summary} />
            <div>
              <strong>
                {summary.merchant} — {summary.service}
              </strong>
              <small>
                <CalendarDays />
                {summary.appointment}
              </small>
              <small>
                <MapPin />
                {summary.location}
              </small>
            </div>
            <b>{summary.total}</b>
          </div>
          {summary.savings && (
            <div className="pay-saving">
              <Tag />
              <b>Saved {summary.savings}</b>
              <span>Booking discount applied</span>
            </div>
          )}
          {hosted ? (
            <section className="pay-card pay-bill">
              <h3>Pay with Razorpay</h3>
              <p>Choose UPI, a card, net banking or a wallet at checkout.</p>
            </section>
          ) : (
            <>
              <h3>Choose payment method</h3>
              <fieldset className="pay-options" disabled={busy}>
                <legend className="sr-only">Payment method</legend>
                {methods.map((m) => {
                  const selected = method.name === m.name;
                  return (
                    <div
                      key={m.name}
                      className="pay-option"
                      data-selected={selected}
                    >
                      <label className="pay-option-label">
                        {m.icon ? (
                          <m.icon className="pay-method-icon" />
                        ) : (
                          <span aria-hidden="true" className="pay-upi-mark" />
                        )}
                        <span>
                          <b>{m.name}</b>
                          <small>{m.detail}</small>
                        </span>
                        <input
                          aria-label={m.name}
                          type="radio"
                          name="methodGroup"
                          checked={selected}
                          onChange={() => setMethod(m)}
                        />
                        {m.icon && (
                          <ChevronDown
                            className="pay-chevron"
                            aria-hidden="true"
                          />
                        )}
                      </label>
                      {selected &&
                        (m.name === "UPI" ? (
                          <fieldset className="pay-upi-apps">
                            <legend className="sr-only">
                              Demo UPI account
                            </legend>
                            {upiApps.slice(0, 3).map((name, i) => (
                              <label key={name} className="pay-app">
                                <span
                                  aria-hidden="true"
                                  className={"pay-app-logo logo-" + i}
                                >
                                  {["G", "पे", "paytm"][i]}
                                </span>
                                <span>{name}</span>
                                <input
                                  aria-label={name}
                                  type="radio"
                                  name="upiApp"
                                  checked={app === name}
                                  onChange={() => setApp(name)}
                                />
                              </label>
                            ))}
                            <span className="pay-or">or</span>
                            <label className="pay-vpa">
                              <span
                                className="pay-upi-mark"
                                aria-hidden="true"
                              />
                              <span>Use demo ID · slotswap@demo</span>
                              <input
                                aria-label="Demo UPI ID"
                                type="radio"
                                name="upiApp"
                                checked={app === "Demo UPI ID"}
                                onChange={() => setApp("Demo UPI ID")}
                              />
                            </label>
                          </fieldset>
                        ) : (
                          <div className="pay-instrument">
                            <ShieldCheck />
                            {m.instrument}
                          </div>
                        ))}
                    </div>
                  );
                })}
              </fieldset>
              <input
                type="hidden"
                name="method"
                value={
                  method.name === "UPI" ? "Test UPI · " + app : method.value
                }
              />
            </>
          )}
          <details className="pay-offer pay-card">
            <summary>
              <Ticket />
              <strong>Booking offers</strong>
              <span>
                {summary.discounts.length
                  ? summary.discounts.length + " applied"
                  : "View"}
              </span>
              <ChevronDown />
            </summary>
            <p>
              {summary.savings
                ? "Your reserved price includes a " +
                  summary.savings +
                  " discount."
                : "No discount applies to this reservation."}
            </p>
          </details>
          <section className="pay-bill pay-card">
            <h3>Bill details</h3>
            <dl>
              <dt>Appointment price</dt>
              <dd>{summary.original}</dd>
              {summary.discounts.map((line) => (
                <Fragment key={line.id}>
                  <dt>{line.label}</dt>
                  <dd className="pay-discount">−{line.amount}</dd>
                </Fragment>
              ))}
              {summary.fee && (
                <>
                  <dt>Platform fee</dt>
                  <dd>{summary.fee}</dd>
                </>
              )}
              {summary.tax && (
                <>
                  <dt>Taxes</dt>
                  <dd>{summary.tax}</dd>
                </>
              )}
              <dt className="pay-due">To pay</dt>
              <dd className="pay-due">{summary.total}</dd>
            </dl>
          </section>
        </div>
        <div className="pay-dock">
          {terms}
          <DialogDescription>
            <ShieldCheck />
            {hosted
              ? "Secure checkout by Razorpay"
              : "SlotSwap test payment · No money is charged"}
          </DialogDescription>
          {error && <p role="alert">{error}</p>}
          <button type="submit" className="pay-submit" disabled={busy}>
            {busy ? "Processing…" : "Pay " + summary.total}
            <ArrowRight aria-hidden="true" />
          </button>
        </div>
      </form>
    </DialogContent>
  );
}
