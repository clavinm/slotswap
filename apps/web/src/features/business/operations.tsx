import Link from "next/link";
import { database } from "@slotswap/database";
import { ownerScope } from "@/server/businesses";
import { appointment, money } from "@/features/marketplace/query";
export async function Operations({
  businessId,
  userId,
  q,
  page,
}: {
  businessId: string;
  userId: string;
  q: string;
  page: number;
}) {
  const db = database(),
    business = {
      id: businessId,
      ...ownerScope(userId),
      status: "APPROVED" as const,
    },
    slotScope = { resource: { branch: { business } } };
  const [rows, events, deals, upcoming] = await Promise.all([
    db.booking.findMany({
      where: {
        slot: slotScope,
        customer: { name: { contains: q, mode: "insensitive" } },
      },
      select: {
        id: true,
        status: true,
        pricePaise: true,
        customer: { select: { name: true } },
        slot: {
          select: {
            startsAt: true,
            resource: {
              select: { name: true, branch: { select: { timezone: true } } },
            },
          },
        },
      },
      orderBy: [{ slot: { startsAt: "desc" } }, { id: "asc" }],
      skip: (page - 1) * 12,
      take: 13,
    }),
    db.auditLog.findMany({
      where: { business },
      select: { id: true, action: true, at: true },
      orderBy: { at: "desc" },
      take: 4,
    }),
    db.deal.findMany({
      where: {
        status: "ACTIVE",
        cutoffAt: { gt: new Date() },
        slot: {
          ...slotScope,
          status: "AVAILABLE",
          startsAt: { gt: new Date() },
          retiredAt: null,
        },
      },
      select: {
        id: true,
        slot: {
          select: {
            startsAt: true,
            resource: {
              select: { name: true, branch: { select: { timezone: true } } },
            },
          },
        },
      },
      orderBy: { cutoffAt: "asc" },
      take: 4,
    }),
    db.booking.findMany({
      where: {
        status: "CONFIRMED",
        slot: { ...slotScope, startsAt: { gte: new Date() } },
      },
      select: {
        id: true,
        slot: {
          select: {
            startsAt: true,
            service: { select: { name: true } },
            resource: {
              select: { name: true, branch: { select: { timezone: true } } },
            },
          },
        },
      },
      orderBy: { slot: { startsAt: "asc" } },
      take: 4,
    }),
  ]);
  const url = (n: number) =>
    "?person=" + encodeURIComponent(q) + "&records=" + n + "#bookings";
  return (
    <>
      <section className="desk-panel">
        <h2>Upcoming appointments</h2>
        {upcoming.length ? (
          <div className="ops-shortlist">
            {upcoming.map((b) => (
              <article key={b.id}>
                <b>{b.slot.service.name}</b>
                <small>
                  {b.slot.resource.name} ·{" "}
                  {appointment(
                    b.slot.startsAt.toISOString(),
                    b.slot.resource.branch.timezone,
                  )}
                </small>
              </article>
            ))}
          </div>
        ) : (
          <p>No confirmed upcoming appointments.</p>
        )}
      </section>
      <section className="desk-panel" id="bookings">
        <h2>Bookings and customers</h2>
        <form className="desk-form" action="#bookings">
          <label>
            Customer name{" "}
            <input name="person" defaultValue={q} maxLength={100} />
          </label>
          <button>Find bookings</button>
        </form>
        {rows.length ? (
          <div
            className="report-table"
            role="region"
            aria-label="Bookings table"
            tabIndex={0}
          >
            <table>
              <thead>
                <tr>
                  {[
                    "Appointment",
                    "Customer",
                    "Resource",
                    "Status",
                    "Amount",
                  ].map((h) => (
                    <th key={h}>{h}</th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {rows.slice(0, 12).map((b) => (
                  <tr key={b.id}>
                    <td>
                      {appointment(
                        b.slot.startsAt.toISOString(),
                        b.slot.resource.branch.timezone,
                      )}
                    </td>
                    <td>{b.customer.name}</td>
                    <td>{b.slot.resource.name}</td>
                    <td>
                      <span className="record-status">
                        {b.status.toLowerCase().replaceAll("_", " ")}
                      </span>
                    </td>
                    <td>{money(b.pricePaise)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <p>No matching bookings.</p>
        )}
        <nav aria-label="Business booking pages">
          {page > 1 && <Link href={url(page - 1)}>Previous</Link>}
          {rows.length > 12 && <Link href={url(page + 1)}>Next</Link>}
        </nav>
      </section>
      <div className="ops-pair">
        <section className="desk-panel">
          <h2>Active deals</h2>
          {deals.length ? (
            deals.map((d) => (
              <p key={d.id}>
                {d.slot.resource.name} ·{" "}
                {appointment(
                  d.slot.startsAt.toISOString(),
                  d.slot.resource.branch.timezone,
                )}
              </p>
            ))
          ) : (
            <p>No active offers.</p>
          )}
          <a href="#recovery">Manage offers</a>
        </section>
        <section className="desk-panel">
          <h2>Recent activity</h2>
          {events.length ? (
            events.map((e) => (
              <p key={e.id}>
                {e.action.replaceAll(".", " ")} ·{" "}
                {appointment(e.at.toISOString(), "Asia/Kolkata")}
              </p>
            ))
          ) : (
            <p>No recorded changes.</p>
          )}
        </section>
      </div>
    </>
  );
}
