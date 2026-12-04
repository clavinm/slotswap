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
        expiresAt: true,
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
                    business: { select: { id: true, name: true } },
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
    const ticket = await receiptTicket(booking);
    return Response.json(
      {
        id,
        status: booking.status,
        expiresAt: booking.expiresAt,
        observedAt: now,
        customer: { name: user.name, email: user.email },
        branch: slot.service.branch,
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
        feesPaise: 0,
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
