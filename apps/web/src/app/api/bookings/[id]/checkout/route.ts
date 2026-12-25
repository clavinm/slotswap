import type { Bill } from "@slotswap/domain/pricing";
import { z } from "zod";
import { database } from "@slotswap/database";
import {
  BookingError,
  cancellationLeadMinutes,
  eligibleConfirmedCancellation,
  getBooking,
} from "@slotswap/domain";
import { configuredProvider, LOCAL } from "@slotswap/domain/gateway";
import { receiptTicket } from "@slotswap/domain/payments";
import { viewer } from "@/server/auth";

const headers = { "Cache-Control": "private, no-store", Vary: "Cookie" };

export async function GET(
  req: Request,
  ctx: RouteContext<"/api/bookings/[id]/checkout">,
) {
  const { id } = await ctx.params;
  try {
    const user = await viewer(req.headers);
    if (!user)
      throw new BookingError(401, "SIGN_IN_REQUIRED", "Sign in to continue.");
    if (user.role === "ADMIN")
      throw new BookingError(
        403,
        "CUSTOMER_REQUIRED",
        "Use a personal booking account.",
      );
    if (!z.uuid().safeParse(id).success)
      throw new BookingError(404, "NOT_FOUND", "Booking not found.");
    await getBooking(user.id, id);
    const booking = await database().booking.findFirst({
      where: { id, customerId: user.id },
      select: {
        id: true,
        customerId: true,
        slotId: true,
        status: true,
        review: { select: { rating: true, body: true, aspects: true } },
        expiresAt: true,
        checkoutQuote: { select: { bill: true } },
        originalPaise: true,
        pricePaise: true,
        cancelLeadMinutes: true,
        refundBps: true,
        checkIn: { select: { redeemedAt: true, tokenDigest: true } },
        payments: {
          take: 1,
          orderBy: [{ createdAt: "desc" }, { id: "desc" }],
          select: {
            reference: true,
            provider: true,
            method: true,
            scenario: true,
            status: true,
            dueAt: true,
            refunds: { select: { amountPaise: true, status: true } },
          },
        },
        slot: {
          select: {
            startsAt: true,
            endsAt: true,
            resource: { select: { name: true, imageUrls: true } },
            service: {
              select: {
                name: true,
                category: { select: { name: true } },
                branch: {
                  select: {
                    id: true,
                    name: true,
                    locality: true,
                    timezone: true,
                    latitude: true,
                    longitude: true,
                    business: {
                      select: {
                        id: true,
                        name: true,
                        status: true,
                        archivedAt: true,
                      },
                    },
                  },
                },
              },
            },
          },
        },
      },
    });
    if (!booking)
      throw new BookingError(404, "NOT_FOUND", "Booking not found.");
    const slot = booking.slot;
    const now = new Date();
    const held =
      booking.status === "RESERVED" || booking.status === "PAYMENT_PENDING";
    const payment = booking.payments[0];
    const image = URL.parse(slot.resource.imageUrls[0] ?? "");
    const ticket = slot.endsAt > now ? await receiptTicket(booking) : null;
    const { business, ...branch } = slot.service.branch;
    const bill = booking.checkoutQuote?.bill as Bill | undefined;
    return Response.json(
      {
        id,
        status: booking.status,
        expiresAt: booking.expiresAt,
        observedAt: now,
        review: booking.review,
        customer: {
          name: user.name,
          email: user.email,
          phoneNumber: user.phoneNumber ?? null,
        },
        branch: {
          ...branch,
          business: { id: business.id, name: business.name },
        },
        venueAvailable: business.status === "APPROVED" && !business.archivedAt,
        service: slot.service.name,
        category: slot.service.category.name,
        resource: slot.resource.name,
        startsAt: slot.startsAt,
        endsAt: slot.endsAt,
        image:
          image?.protocol === "https:" && !image.username && !image.password
            ? image.href
            : null,
        originalPaise: booking.originalPaise ?? booking.pricePaise,
        pricePaise: booking.pricePaise,
        feesPaise: bill?.fee ?? 0,
        taxPaise: bill?.tax ?? 0,
        dealSavingPaise:
          bill?.dealSaving ??
          Math.max(
            0,
            (booking.originalPaise ?? booking.pricePaise) - booking.pricePaise,
          ),
        adjustments:
          bill?.adjustments.map(({ title, code, amount }) => ({
            title,
            code,
            amount,
          })) ?? [],
        canCancel:
          held ||
          (booking.status === "CONFIRMED" &&
            eligibleConfirmedCancellation(
              slot.startsAt,
              now,
              booking.cancelLeadMinutes,
            )),
        cancellation: {
          leadMinutes: booking.cancelLeadMinutes ?? cancellationLeadMinutes(),
          refundBps: booking.refundBps,
        },
        gateway: payment?.provider ?? configuredProvider(),
        simulation: payment
          ? payment.provider === LOCAL
          : configuredProvider() === LOCAL,
        payment: payment
          ? {
              status: payment.status,
              method: payment.method,
              reference: payment.reference,
              scenario: payment.provider === LOCAL ? payment.scenario : null,
              dueAt: payment.provider === LOCAL ? payment.dueAt : null,
            }
          : null,
        ticket,
        redeemedAt: booking.checkIn?.redeemedAt ?? null,
        refundedPaise:
          payment?.refunds
            .filter((refund) => refund.status === "SUCCEEDED")
            .reduce((total, refund) => total + refund.amountPaise, 0) ?? 0,
      },
      { headers },
    );
  } catch (error) {
    const issue =
      error instanceof BookingError
        ? error
        : new BookingError(
            503,
            "CHECKOUT_UNAVAILABLE",
            "Checkout temporarily unavailable.",
          );
    return Response.json(
      { error: issue.message, code: issue.code },
      { status: issue.status, headers },
    );
  }
}
