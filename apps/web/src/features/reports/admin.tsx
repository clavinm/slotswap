import { Picker } from "@/components/ui/picker";
import { Store, Search } from "lucide-react";
import { StatusBadge } from "@/components/ui/status-badge";
import { RowActions } from "@/components/ui/row-actions";
import { BusinessStatus, BookingStatus } from "@prisma/client";
import { PortalNav } from "@/components/portal-nav";
import Link from "next/link";
import type { ReactNode } from "react";
import { database } from "@slotswap/database";
import { commissionRate } from "@slotswap/domain";
import { redis } from "@/server/redis";
import { Review } from "@/features/business/forms";
import { WorkerMonitor } from "@/features/business/worker-monitor";
import { money, appointment } from "@/features/marketplace/query";
import {
  CommissionForm,
  CategoryForm,
  StatusForm,
  ResolveForm,
} from "./controls";
import { Statement } from "./statement";
import type { Actor } from "@/server/management/http";
const tabs = {
  overview: "Overview",
  businesses: "Businesses",
  users: "Users",
  categories: "Categories",
  commission: "Commission",
  ledger: "Bookings and payments",
  disputes: "Disputes",
  audits: "Audit log",
  events: "System events",
};
type Tab = keyof typeof tabs;
function currentTab(section?: string): Tab {
  return section && Object.hasOwn(tabs, section)
    ? (section as Tab)
    : "overview";
}
export function adminTitle(section?: string) {
  const tab = currentTab(section);
  return tab === "overview" ? "Platform overview" : tabs[tab];
}
export type AdminFilters = {
  section?: string;
  status?: string;
  q?: string;
  page?: string;
  from?: string;
  to?: string;
};
const when = (d: Date) => appointment(d.toISOString(), "Asia/Kolkata");
export async function Administration({
  actor,
  filters,
}: {
  actor: Actor;
  filters: AdminFilters;
}) {
  const tab = currentTab(filters.section);
  const page = Math.min(
      1000000,
      Math.max(1, Number.parseInt(filters.page ?? "1", 10) || 1),
    ),
    q = (filters.q ?? "").slice(0, 120);
  const db = database(),
    limit = 20,
    slice = { skip: (page - 1) * limit, take: limit + 1 };
  const choices: string[] =
    tab === "businesses"
      ? Object.values(BusinessStatus)
      : tab === "users"
        ? ["Active", "Suspended"]
        : tab === "ledger"
          ? Object.values(BookingStatus)
          : tab === "disputes"
            ? ["Open", "Resolved"]
            : [];
  const status = choices.includes(filters.status ?? "")
    ? filters.status
    : undefined;
  const search = { contains: q, mode: "insensitive" as const };
  let rows: {
    id: string;
    heading: string;
    detail: string;
    businessStatus?: BusinessStatus;
    control?: ReactNode;
  }[] = [];
  let extra: ReactNode = null;
  switch (tab) {
    case "overview": {
      const [users, businesses, pending] = await Promise.all([
        db.user.count({ where: { role: "CUSTOMER" } }),
        db.business.count({ where: { archivedAt: null } }),
        db.business.findMany({
          where: { status: "PENDING", archivedAt: null },
          select: { id: true, name: true },
          orderBy: { name: "asc" },
        }),
      ]);
      extra = (
        <>
          <dl className="report-metrics">
            <div>
              <dt>Registered customers</dt>
              <dd>{users}</dd>
            </div>
            <div>
              <dt>Businesses</dt>
              <dd>{businesses}</dd>
            </div>
            <div>
              <dt>Pending approvals</dt>
              <dd>{pending.length}</dd>
            </div>
          </dl>
          <section className="desk-panel">
            <h2>Pending registrations</h2>
            {pending.length ? (
              <ul>
                {pending.map((b) => (
                  <li className="desk-row" key={b.id}>
                    {b.name}
                    <Review id={b.id} />
                  </li>
                ))}
              </ul>
            ) : (
              <p>No businesses to review</p>
            )}
          </section>
          <Statement
            actor={actor}
            businessId={null}
            from={filters.from}
            to={filters.to}
          />
          <WorkerMonitor />
        </>
      );
      break;
    }
    case "commission":
      extra = (
        <>
          <p>
            Reservations retain the rate in effect when the hold was created.
          </p>
          <CommissionForm bps={await commissionRate(db)} />
        </>
      );
      break;
    case "businesses": {
      const [data, counts] = await Promise.all([
        db.business.findMany({
          ...slice,
          where: {
            archivedAt: null,
            name: search,
            status: status as BusinessStatus | undefined,
          },
          orderBy: [{ name: "asc" }, { id: "asc" }],
          select: {
            id: true,
            name: true,
            status: true,
            _count: { select: { branches: true } },
          },
        }),
        db.business.groupBy({
          by: ["status"],
          where: { archivedAt: null, name: search },
          _count: { _all: true },
        }),
      ]);
      extra = (
        <nav className="status-filters" aria-label="Business status filters">
          {Object.values(BusinessStatus).map((state) => {
            const count =
              counts.find((row) => row.status === state)?._count._all ?? 0;
            const params = new URLSearchParams({ section: "businesses" });
            if (q) params.set("q", q);
            if (state !== status) params.set("status", state);
            return (
              <Link
                key={state}
                href={"?" + params}
                aria-current={state === status ? "page" : undefined}
              >
                <StatusBadge status={state} />
                <b>{count}</b>
              </Link>
            );
          })}
        </nav>
      );
      rows = data.map((b) => ({
        id: b.id,
        heading: b.name,
        detail:
          b._count.branches +
          (b._count.branches === 1 ? " branch" : " branches"),
        businessStatus: b.status,
        control:
          b.status === "PENDING" ? (
            <Review id={b.id} />
          ) : ["APPROVED", "SUSPENDED"].includes(b.status) ? (
            <StatusForm
              kind="business"
              id={b.id}
              suspended={b.status === "SUSPENDED"}
            />
          ) : null,
      }));
      break;
    }
    case "users": {
      const data = await db.user.findMany({
        ...slice,
        where: {
          suspended: status ? status === "Suspended" : undefined,
          OR: [{ name: search }, { email: search }],
        },
        orderBy: [{ name: "asc" }, { id: "asc" }],
        select: {
          id: true,
          name: true,
          email: true,
          role: true,
          suspended: true,
        },
      });
      rows = data.map((u) => ({
        id: u.id,
        heading: u.name,
        detail: [u.email, u.role, u.suspended ? "Suspended" : "Active"].join(
          " · ",
        ),
        control: u.role !== "ADMIN" && (
          <StatusForm kind="user" id={u.id} suspended={u.suspended} />
        ),
      }));
      break;
    }
    case "categories": {
      const data = await db.category.findMany({
        ...slice,
        where: { name: search },
        orderBy: { name: "asc" },
        include: { _count: { select: { services: true } } },
      });
      extra = <CategoryForm />;
      rows = data.map((c) => ({
        id: c.id,
        heading: c.name,
        detail: c._count.services + " services",
        control: (
          <details>
            <summary>Rename</summary>
            <CategoryForm id={c.id} name={c.name} />
          </details>
        ),
      }));
      break;
    }
    case "disputes": {
      const data = await db.dispute.findMany({
        ...slice,
        where: {
          resolvedAt:
            status === "Open"
              ? null
              : status === "Resolved"
                ? { not: null }
                : undefined,
          OR: [
            { reason: search },
            { booking: { customer: { email: search } } },
          ],
        },
        orderBy: [
          { resolvedAt: { sort: "asc", nulls: "first" } },
          { createdAt: "desc" },
          { id: "desc" },
        ],
        include: {
          booking: {
            select: {
              customer: { select: { email: true } },
              slot: { select: { service: { select: { name: true } } } },
            },
          },
        },
      });
      rows = data.map((d) => ({
        id: d.id,
        heading:
          d.booking.slot.service.name +
          " · " +
          (d.resolvedAt ? "Resolved" : "Open"),
        detail: [
          d.booking.customer.email,
          d.bookingId,
          when(d.createdAt),
          d.reason,
          d.resolution,
        ]
          .filter(Boolean)
          .join(" · "),
        control: !d.resolvedAt && <ResolveForm id={d.id} />,
      }));
      break;
    }
    case "ledger": {
      const data = await db.booking.findMany({
        ...slice,
        where: {
          status: status as BookingStatus | undefined,
          OR: [
            { customer: { email: search } },
            { slot: { resource: { branch: { business: { name: search } } } } },
          ],
        },
        orderBy: [{ createdAt: "desc" }, { id: "desc" }],
        select: {
          id: true,
          status: true,
          pricePaise: true,
          slot: {
            select: {
              startsAt: true,
              resource: {
                select: {
                  branch: { select: { business: { select: { name: true } } } },
                },
              },
            },
          },
          payments: {
            select: {
              status: true,
              amountPaise: true,
              refunds: { select: { amountPaise: true, status: true } },
            },
          },
        },
      });
      rows = data.map((b) => ({
        id: b.id,
        heading: b.slot.resource.branch.business.name + " · " + b.status,
        detail: [
          when(b.slot.startsAt),
          b.id,
          money(b.pricePaise),
          ...b.payments.flatMap((p) => [
            "Payment " + p.status + " " + money(p.amountPaise),
            ...p.refunds.map(
              (r) => "Refund " + r.status + " " + money(r.amountPaise),
            ),
          ]),
        ].join(" · "),
      }));
      break;
    }
    case "audits": {
      const data = await db.auditLog.findMany({
        ...slice,
        where: { action: search },
        orderBy: [{ at: "desc" }, { id: "desc" }],
        include: { actor: { select: { name: true } } },
      });
      rows = data.map((a) => ({
        id: a.id,
        heading: a.action,
        detail: [when(a.at), a.actor?.name ?? "System", a.target].join(" · "),
      }));
      break;
    }
    case "events": {
      const cache = await redis()
        .ping()
        .then((v) => v === "PONG")
        .catch(() => false);
      const data = await db.outboxEvent.findMany({
        ...slice,
        where: { kind: search },
        orderBy: [{ createdAt: "desc" }, { id: "desc" }],
        select: {
          id: true,
          kind: true,
          createdAt: true,
          deliveredAt: true,
          failedAt: true,
          attempts: true,
        },
      });
      extra = (
        <>
          <p>PostgreSQL online · Redis {cache ? "online" : "unavailable"}</p>
          <WorkerMonitor />
        </>
      );
      rows = data.map((e) => ({
        id: e.id,
        heading: e.kind,
        detail: [
          when(e.createdAt),
          e.failedAt ? "Failed" : e.deliveredAt ? "Delivered" : "Pending",
          e.attempts + " failed attempts",
          e.id,
        ].join(" · "),
      }));
      break;
    }
  }
  const url = (p: number) =>
    "?" +
    new URLSearchParams({
      section: tab,
      page: String(p),
      q,
      ...(status ? { status } : {}),
    });
  const list = tab !== "overview" && tab !== "commission";
  return (
    <>
      <div className="portal-shell">
        <PortalNav
          label="Administration"
          workspace="Platform operations"
          links={Object.entries(tabs).map(([key, text]) => ({
            text,
            href: "?section=" + key,
            active: key === tab,
          }))}
        />
        <div className="portal-body">
          {extra}
          {list && (
            <section className="desk-panel">
              <form className="admin-search desk-actions" method="get">
                <input type="hidden" name="section" value={tab} />
                <label>
                  Search {tabs[tab].toLowerCase()}{" "}
                  <span className="admin-query">
                    <Search size={16} aria-hidden />
                    <input
                      name="q"
                      placeholder={"Find " + tabs[tab].toLowerCase()}
                      maxLength={120}
                      defaultValue={q}
                    />
                  </span>
                </label>
                {choices.length > 0 && (
                  <label>
                    Record status{" "}
                    <Picker
                      label="Record status"
                      name="status"
                      defaultValue={status ?? ""}
                      options={[
                        { value: "", label: "All statuses" },
                        ...choices.map((c) => ({
                          value: c,
                          label: c.toLowerCase().replaceAll("_", " "),
                        })),
                      ]}
                    />
                  </label>
                )}
                <button>Search</button>
              </form>
              {rows.length ? (
                <ul
                  className={
                    tab === "businesses" ? "business-register" : undefined
                  }
                >
                  {rows.slice(0, limit).map((r) => (
                    <li key={r.id} className="desk-row">
                      {r.businessStatus && (
                        <span className="business-icon" aria-hidden>
                          <Store size={18} />
                        </span>
                      )}
                      <div>
                        <strong>{r.heading}</strong>
                        <p className="break-words">{r.detail}</p>
                      </div>
                      {r.businessStatus && (
                        <StatusBadge status={r.businessStatus} />
                      )}
                      {(tab === "users" || tab === "businesses") &&
                      r.control ? (
                        <RowActions>{r.control}</RowActions>
                      ) : (
                        r.control
                      )}
                    </li>
                  ))}
                </ul>
              ) : (
                <p>No matching records.</p>
              )}
              <nav className="market-pager" aria-label="Record pages">
                {page > 1 && <Link href={url(page - 1)}>Previous</Link>}
                {rows.length > limit && <Link href={url(page + 1)}>Next</Link>}
              </nav>
            </section>
          )}
        </div>
      </div>{" "}
    </>
  );
}
