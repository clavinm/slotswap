import type { Bill } from "@slotswap/domain/pricing";
import { Fragment } from "react";
import { Photo } from "@/features/marketplace/photos";
import { Check } from "lucide-react";
import { DisputeForm } from "@/features/reports/controls";
import { LiveUpdates } from "@/components/live-updates";
import Link from "next/link";
import Image from "next/image";
import { headers } from "next/headers";
import { notFound, redirect } from "next/navigation";
import QRCode from "qrcode";
import { z } from "zod";
import { database } from "@slotswap/database";
import {
  BookingError,
  cancellationLeadMinutes,
  eligibleConfirmedCancellation,
  getBooking,
} from "@slotswap/domain";
import {
  configuredProvider,
  JUSPAY,
  LOCAL,
  RAZORPAY,
} from "@slotswap/domain/gateway";
import { receiptTicket } from "@slotswap/domain/payments";
import { viewer } from "@/server/auth";
import { money, appointment } from "@/features/marketplace/query";
import { BookingAction } from "@/features/booking/action";
import { PayForm, Refresh, HoldClock } from "@/features/payment/controls";
export const metadata = { title: "Booking and checkout" };
export default async function Checkout({
  params,
}: PageProps<"/checkout/[id]">) {
  const { id } = await params;
  if (!z.uuid().safeParse(id).success) notFound();
  const user = await viewer(await headers());
  if (!user) redirect("/sign-in?returnTo=/checkout/" + id);
  try {
    await getBooking(user.id, id);
  } catch (e) {
    if (e instanceof BookingError && e.status === 404) notFound();
    throw e;
  }
  const b = await database().booking.findFirst({
    where: { id, customerId: user.id },
    include: {
      checkoutQuote: { select: { bill: true } },
      payments: { include: { refunds: true }, orderBy: { createdAt: "desc" } },
      checkIn: true,
      dispute: true,
      slot: {
        include: {
          resource: true,
          service: {
            include: {
              category: { select: { name: true } },
              branch: { include: { business: true } },
            },
          },
        },
      },
    },
  });
  if (!b) notFound();
  const p = b.payments[0],
    branch = b.slot.service.branch;
  const held = ["PAYMENT_PENDING", "RESERVED"].includes(b.status),
    canCancel =
      held ||
      (b.status === "CONFIRMED" &&
        eligibleConfirmedCancellation(
          b.slot.startsAt,
          new Date(),
          b.cancelLeadMinutes,
        ));
  const provider = p?.provider ?? configuredProvider(),
    local = provider !== JUSPAY && provider !== RAZORPAY;
  const ticket = await receiptTicket(b);
  const status = b.status.toLowerCase().replaceAll("_", " "),
    original = b.originalPaise ?? b.pricePaise;
  const bill = b.checkoutQuote?.bill as Bill | undefined;
  const savings = bill
    ? bill.original - bill.service
    : Math.max(0, original - b.pricePaise);
  const lead = b.cancelLeadMinutes ?? cancellationLeadMinutes();
  const confirmed = b.status === "CONFIRMED" || b.status === "COMPLETED";
  return (
    <main
      className={
        "wrap workspace checkout-page" + (confirmed ? " ticket-page" : "")
      }
      id="main"
      tabIndex={-1}
    >
      <LiveUpdates scope="personal" />
      <Link href="/workspace/customer">← Booking history</Link>
      <h1 className="receipt-title" aria-live="polite" aria-atomic="true">
        {confirmed && (
          <span className="confirmation-mark">
            <Check aria-hidden />
          </span>
        )}
        {held
          ? "Reservation checkout"
          : b.status === "CONFIRMED"
            ? "Booking confirmed"
            : "Booking details"}
      </h1>
      {(held || confirmed) && (
        <ol className="booking-steps" aria-label="Booking progress">
          {["Reserved", "Payment", "Ticket"].map((step, i) => {
            const current = confirmed ? 2 : 1;
            return (
              <li
                key={step}
                aria-current={i === current ? "step" : undefined}
                data-done={i < current}
              >
                <span aria-hidden>
                  {i < current ? <Check size={14} /> : i + 1}
                </span>
                {step}
              </li>
            );
          })}
        </ol>
      )}
      <div className="checkout-layout">
        <section className="desk-panel order-summary space-y-3">
          <div className="reservation-photo">
            <Photo
              category={b.slot.service.category.name}
              identity={branch.business.name}
              src={b.slot.resource.imageUrls[0]}
              alt={b.slot.resource.name}
            />
          </div>
          <h2>{b.slot.service.name}</h2>
          <p>
            {branch.business.name} · {branch.name}, {branch.locality}
          </p>
          <p>
            {appointment(b.slot.startsAt.toISOString(), branch.timezone)} ·{" "}
            {b.slot.resource.name}
          </p>
          <a
            className="action-link"
            href={
              "https://www.google.com/maps/dir/?api=1&destination=" +
              branch.latitude +
              "," +
              branch.longitude
            }
          >
            Directions to the branch
          </a>
          <dl className="checkout-facts">
            <dt>Customer</dt>
            <dd>
              {user.name} · {user.email}
            </dd>
            <dt>Booking reference</dt>
            <dd>{b.id}</dd>
            <dt>Booking status</dt>
            <dd>{status}</dd>
            <dt>Appointment price</dt>
            <dd>{money(original)}</dd>
            {(bill ? bill.dealSaving : savings) > 0 && (
              <>
                <dt>Offer savings</dt>
                <dd>{money(bill?.dealSaving ?? savings)}</dd>
              </>
            )}
            {bill?.adjustments.map((a) => (
              <Fragment key={a.promotionId}>
                <dt>{a.code ?? a.title}</dt>
                <dd>−{money(a.amount)}</dd>
              </Fragment>
            ))}
            {!!bill?.tax && (
              <>
                <dt>Taxes</dt>
                <dd>{money(bill.tax)}</dd>
              </>
            )}
            <dt>Additional fees</dt>
            <dd>{money(bill?.fee ?? 0)}</dd>
            <dt>Total</dt>
            <dd>
              <strong>{money(b.pricePaise)}</strong>
            </dd>
          </dl>
          <p>
            {lead
              ? "Cancellations close " +
                lead +
                " minutes before the appointment."
              : "You can cancel before the appointment starts."}
          </p>
          <p>
            Eligible cancellation refund · {b.refundBps / 100}% of the paid
            amount.
          </p>
          {canCancel && (
            <BookingAction
              endpoint={"/api/bookings/" + id + "/cancel"}
              body={{}}
              label="Cancel reservation"
            />
          )}
        </section>
        <section className="desk-panel payment-panel space-y-4">
          <h2>
            {ticket
              ? "Your check-in ticket"
              : local
                ? "Simulated payment"
                : provider === RAZORPAY
                  ? "Payment"
                  : "Juspay sandbox payment"}
          </h2>
          {held && b.expiresAt && (
            <HoldClock expires={b.expiresAt.toISOString()} />
          )}
          {held && (!p || p.provider === JUSPAY || p.provider === RAZORPAY) && (
            <PayForm
              id={id}
              local={local}
              razorpay={provider === RAZORPAY}
              summary={{
                merchant: branch.business.name,
                service: b.slot.service.name,
                category: b.slot.service.category.name,
                photo: b.slot.resource.imageUrls[0] ?? null,
                location: branch.locality,
                appointment: appointment(
                  b.slot.startsAt.toISOString(),
                  branch.timezone,
                ),
                total: money(b.pricePaise),
                original: money(original),
                discounts: [
                  ...((bill?.dealSaving ?? savings) > 0
                    ? [
                        {
                          id: "deal",
                          label: "Appointment offer",
                          amount: money(bill?.dealSaving ?? savings),
                        },
                      ]
                    : []),
                  ...(bill?.adjustments ?? []).map((a) => ({
                    id: a.promotionId,
                    label: a.code ?? a.title,
                    amount: money(a.amount),
                  })),
                ],
                fee: bill?.fee ? money(bill.fee) : null,
                tax: bill?.tax ? money(bill.tax) : null,
                savings: savings > 0 ? money(savings) : null,
              }}
            />
          )}
          {p && (
            <>
              <p>
                {local
                  ? "Simulated payment"
                  : provider === RAZORPAY
                    ? "Payment"
                    : "Juspay sandbox"}{" "}
                · {p.method ?? "Payment"} ·{" "}
                {p.status.toLowerCase().replaceAll("_", " ")}
              </p>
              <p className="break-all">Payment reference {p.reference}</p>
              {b.status === "PAYMENT_PENDING" && (
                <p>
                  {p.scenario === "delayed"
                    ? "Test confirmation is scheduled. Check again in a few seconds."
                    : "Awaiting payment confirmation."}
                </p>
              )}
              {p.status === "FAILED" && (
                <p>
                  Your reservation was released.{" "}
                  <Link href="/marketplace" className="action-link">
                    Find another appointment
                  </Link>
                </p>
              )}
              {(b.status === "PAYMENT_PENDING" ||
                b.status === "REFUND_PENDING" ||
                p.refunds.some((r) => r.status === "PENDING")) && (
                <Refresh id={id} />
              )}
              {b.status === "PAYMENT_PENDING" &&
                p.provider === LOCAL &&
                p.scenario === "pending" && <Refresh id={id} complete />}
              {p.refunds.map((r) => (
                <p key={r.id} className="break-all">
                  {local ? "Test refund" : "Refund"} · {money(r.amountPaise)} ·{" "}
                  {r.status.toLowerCase()} · {r.reference}
                </p>
              ))}
            </>
          )}
          {ticket && (
            <>
              <Image
                unoptimized
                src={await QRCode.toDataURL(ticket, { width: 208, margin: 4 })}
                width={208}
                height={208}
                alt="One-time check-in QR ticket"
              />
              <p>
                Show this ticket at the branch from 30 minutes before your
                appointment until it ends.
              </p>
              <details>
                <summary>Show ticket code</summary>
                <code className="break-all">{ticket}</code>
              </details>
            </>
          )}
          {b.checkIn?.redeemedAt && (
            <p>
              Checked in{" "}
              {appointment(b.checkIn.redeemedAt.toISOString(), branch.timezone)}
            </p>
          )}
          {!held && !p && <p>This booking has no payment receipt.</p>}
        </section>
      </div>
      <Link className="back-to-market" href="/marketplace">
        Return to marketplace
      </Link>
      {b.dispute ? (
        <section className="desk-panel">
          <h2>Booking dispute</h2>
          <p>{b.dispute.reason}</p>
          <p>{b.dispute.resolution ?? "Awaiting review"}</p>
        </section>
      ) : (
        <DisputeForm bookingId={b.id} />
      )}
    </main>
  );
}
