import type { ReactNode } from "react";
import type { campaignDesk } from "@slotswap/domain/campaigns";
import {
  Activity,
  Bot,
  CircleUserRound,
  Receipt,
  TicketPercent,
} from "lucide-react";
import {
  Dialog,
  DialogContent,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { StatusBadge } from "@/components/ui/status-badge";
import { money } from "@/features/marketplace/query";
import { Outcomes } from "./outcomes";

type Desk = Awaited<ReturnType<typeof campaignDesk>>;
const localDay = new Intl.DateTimeFormat("en-IN", {
  timeZone: "Asia/Kolkata",
  day: "numeric",
  month: "short",
  year: "numeric",
});
const localTime = new Intl.DateTimeFormat("en-IN", {
  timeZone: "Asia/Kolkata",
  hour: "numeric",
  minute: "2-digit",
});
const statuses = [
  "Redeemed",
  "Reserved",
  "Expired",
  "Released",
  "Reversed",
] as const;

export function ReportDialog({
  trigger,
  title,
  children,
}: {
  trigger: ReactNode;
  title: string;
  children: ReactNode;
}) {
  return (
    <Dialog>
      <DialogTrigger className="promotion-dialog-trigger">
        {trigger}
      </DialogTrigger>
      <DialogContent
        className="promotion-report-dialog"
        aria-describedby={undefined}
      >
        <DialogTitle>{title}</DialogTitle>
        <div className="promotion-dialog-body workspace promotion-desk">
          {children}
        </div>
      </DialogContent>
    </Dialog>
  );
}

function Figures({ values }: { values: [string, string | number][] }) {
  return (
    <dl className="promotion-figures">
      {values.map(([label, value]) => (
        <div key={label}>
          <dt>{label}</dt>
          <dd>{value}</dd>
        </div>
      ))}
    </dl>
  );
}

export function Redemptions({ desk }: { desk: Desk }) {
  const titles = new Map(desk.campaigns.map((c) => [c.id, c.title]));
  const redeemed = desk.redemptions.filter((r) => r.status === "REDEEMED");
  return (
    <>
      <Figures
        values={[
          ["Redemption records", desk.redemptions.length],
          ["Redeemed", redeemed.length],
          [
            "Discount redeemed",
            money(redeemed.reduce((sum, r) => sum + r.amount, 0)),
          ],
        ]}
      />
      <div className="promotion-sheet">
        <h3>
          <Receipt size={18} aria-hidden />
          Redemption history
        </h3>
        {desk.redemptions.length ? (
          <table className="promotion-table">
            <caption className="sr-only">
              Redemption history, most recent first
            </caption>
            <thead>
              <tr>
                <th>Campaign and booking</th>
                <th>Status</th>
                <th>Discount</th>
                <th>Recorded (IST)</th>
              </tr>
            </thead>
            <tbody>
              {desk.redemptions.map((r) => (
                <tr key={r.id}>
                  <td>
                    <strong>{titles.get(r.promotionId)}</strong>
                    <small className="promotion-reference">
                      Booking {r.bookingId}
                    </small>
                  </td>
                  <td data-label="Status">
                    <StatusBadge status={r.status} />
                  </td>
                  <td data-label="Discount">{money(r.amount)}</td>
                  <td data-label="Recorded (IST)">
                    <time dateTime={r.createdAt.toISOString()}>
                      {localDay.format(r.createdAt)} ·{" "}
                      {localTime.format(r.createdAt)}
                    </time>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        ) : (
          <p className="promotion-empty">No redemptions recorded yet.</p>
        )}
      </div>
    </>
  );
}

const eventLabels: Record<string, string> = {
  "campaign.create": "Campaign created",
  "campaign.edit": "Campaign updated",
  "campaign.state": "Campaign status changed",
  "campaign.target": "Campaign eligibility updated",
  "code.created": "Coupon code created",
  "group.created": "Usage group created",
  "access.blocked": "Customer access restricted",
  "access.unblocked": "Customer restriction removed",
  "access.assigned": "Customer assigned to campaign",
  "access.unassigned": "Customer removed from campaign",
};
export function Audit({ desk }: { desk: Desk }) {
  const titles = new Map(desk.campaigns.map((c) => [c.id, c.title]));
  const days = new Map<string, Desk["events"]>();
  for (const event of desk.events) {
    const day = localDay.format(event.at);
    if (!days.has(day)) days.set(day, []);
    days.get(day)!.push(event);
  }
  return (
    <div className="promotion-sheet">
      <h3>
        <Activity size={18} aria-hidden />
        Activity history <small>India Standard Time</small>
      </h3>
      {Array.from(days, ([day, events]) => (
        <section className="audit-day" key={day}>
          <h4>{day}</h4>
          <ol>
            {events.map((event) => {
              const ActorIcon = event.actorId ? CircleUserRound : Bot;
              const action = event.action.replace(/[._-]+/g, " ");
              return (
                <li key={event.id}>
                  <span className="audit-node" aria-hidden />
                  <div>
                    <strong>
                      {eventLabels[event.action] ??
                        action.charAt(0).toUpperCase() + action.slice(1)}
                    </strong>
                    {event.promotionId && titles.has(event.promotionId) && (
                      <span>{titles.get(event.promotionId)}</span>
                    )}
                    <small className="audit-actor">
                      <ActorIcon size={14} aria-hidden />
                      {event.actorId
                        ? "Account " + event.actorId
                        : "System worker"}
                    </small>
                  </div>
                  <time dateTime={event.at.toISOString()}>
                    {localTime.format(event.at)}
                  </time>
                </li>
              );
            })}
          </ol>
        </section>
      ))}
      {!days.size && (
        <p className="promotion-empty">No activity recorded yet.</p>
      )}
    </div>
  );
}

export function Analytics({ desk }: { desk: Desk }) {
  const byCampaign = new Map<string, Desk["redemptions"]>();
  const counts = new Map<string, number>();
  for (const row of desk.redemptions) {
    if (!byCampaign.has(row.promotionId)) byCampaign.set(row.promotionId, []);
    byCampaign.get(row.promotionId)!.push(row);
    counts.set(row.status, (counts.get(row.status) ?? 0) + 1);
  }
  const metrics = new Map(desk.analytics.map((m) => [m.id, m]));
  const percent = (n: number, d: number) =>
    d ? Math.round((100 * n) / d) + "%" : "—";
  return (
    <>
      <div className="promotion-analytics-top">
        <div className="promotion-sheet">
          <h3>
            <TicketPercent size={18} aria-hidden />
            Campaign activity
          </h3>
          <Figures
            values={[
              ["Campaigns", desk.campaigns.length],
              [
                "Coupon applications",
                desk.analytics.reduce((sum, m) => sum + m.applications, 0),
              ],
              ["Redeemed", counts.get("REDEEMED") ?? 0],
              [
                "Discount redeemed",
                money(
                  desk.redemptions.reduce(
                    (sum, r) => sum + (r.status === "REDEEMED" ? r.amount : 0),
                    0,
                  ),
                ),
              ],
            ]}
          />
        </div>
        <Outcomes
          data={statuses.map((name) => ({
            name,
            count: counts.get(name.toUpperCase()) ?? 0,
          }))}
        />
      </div>
      <div className="promotion-sheet">
        <h3>Campaign performance</h3>
        {desk.campaigns.length ? (
          <table className="promotion-table">
            <caption className="sr-only">
              Campaign performance and detailed reports
            </caption>
            <thead>
              <tr>
                <th>Campaign</th>
                <th>Applications</th>
                <th>Redeemed</th>
                <th>Booked value</th>
              </tr>
            </thead>
            <tbody>
              {desk.campaigns.map((c) => {
                const m = metrics.get(c.id);
                const records = byCampaign.get(c.id) ?? [];
                const used = records.filter((r) => r.status === "REDEEMED");
                const funding = used.reduce(
                  (v, r) => ({
                    merchant: v.merchant + r.merchant,
                    platform: v.platform + r.platform,
                    total: v.total + r.amount,
                  }),
                  { merchant: 0, platform: 0, total: 0 },
                );
                return (
                  <tr key={c.id}>
                    <td>
                      <ReportDialog trigger={c.title} title={c.title}>
                        <StatusBadge status={c.state} />
                        <Figures
                          values={[
                            ["Applications", m?.applications ?? 0],
                            ["Redeemed", used.length],
                            [
                              "Expired",
                              records.filter((r) => r.status === "EXPIRED")
                                .length,
                            ],
                            [
                              "Released",
                              records.filter((r) => r.status === "RELEASED")
                                .length,
                            ],
                            ["Booked value", money(m?.bookingValue ?? 0)],
                            [
                              "Average discount",
                              money(
                                used.length
                                  ? Math.round(funding.total / used.length)
                                  : 0,
                              ),
                            ],
                            ["Merchant funding", money(funding.merchant)],
                            ["Platform funding", money(funding.platform)],
                            ["First bookings", m?.newCustomers ?? 0],
                            ["Repeat bookings", m?.repeatBookings ?? 0],
                            ["Cancelled bookings", m?.cancellations ?? 0],
                            [
                              "Cancellation rate",
                              percent(m?.cancellations ?? 0, m?.confirmed ?? 0),
                            ],
                            [
                              "Applied-cart conversion",
                              percent(
                                m?.convertedCarts ?? 0,
                                m?.appliedCarts ?? 0,
                              ),
                            ],
                            [
                              "Booking platform contribution",
                              money(m?.platformContribution ?? 0),
                            ],
                          ]}
                        />
                      </ReportDialog>
                    </td>
                    <td data-label="Applications">{m?.applications ?? 0}</td>
                    <td data-label="Redeemed">{used.length}</td>
                    <td data-label="Booked value">
                      {money(m?.bookingValue ?? 0)}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        ) : (
          <p className="promotion-empty">No campaigns to report yet.</p>
        )}
      </div>
    </>
  );
}
