import { money } from "@/features/marketplace/query";
import { analytics, reportRange } from "@/server/reports/analytics";
import { ManagementError, type Actor } from "@/server/management/http";
import { Trends, CategoryBookings } from "./trends";
export async function Statement({
  actor,
  businessId,
  from,
  to,
  keep = {},
}: {
  actor: Actor;
  businessId: string | null;
  from?: string;
  to?: string;
  keep?: Record<string, string | undefined>;
}) {
  let range;
  try {
    range = reportRange(from, to);
  } catch (e) {
    if (!(e instanceof ManagementError)) throw e;
    return (
      <section className="desk-panel" id="revenue">
        <h2>Revenue report</h2>
        <p role="alert">{e.message}</p>
        <a href="?">Reset report dates</a>
      </section>
    );
  }
  const report = await analytics(actor, businessId, range),
    m = report.total;
  const stats = [
    ["Gross merchandise value", money(m.gmv)],
    ["Settled refunds", money(m.refunds)],
    ["Platform commission", money(m.commission)],
    ["Business earnings", money(m.earnings)],
    ["Confirmed revenue", money(m.confirmed)],
    ["Completed revenue", money(m.completed)],
    ["Recovered revenue", money(m.recovered)],
    ["Average booking value", money(m.average)],
    ["Completed bookings", m.completedBookings],
    ["Cancellations", m.cancellations],
    ["Occupancy", m.occupancy + "%"],
    ["Deal conversion", m.conversion + "%"],
  ];
  return (
    <section className="desk-panel report" id="revenue">
      <div className="desk-heading">
        <h2>Revenue report</h2>
        <form method="get" className="desk-actions">
          {Object.entries(keep).map(
            ([k, v]) => v && <input key={k} type="hidden" name={k} value={v} />,
          )}
          <label>
            From{" "}
            <input name="from" type="date" defaultValue={range.from} required />
          </label>
          <label>
            Through{" "}
            <input name="to" type="date" defaultValue={range.to} required />
          </label>
          <button>Apply dates</button>
        </form>
      </div>
      <p>
        {report.todaysBookings} confirmed or completed appointments today ·{" "}
        {report.activeDeals} active offers now
      </p>
      <dl className="headline-metrics">
        {[
          [
            businessId ? "Business earnings" : "Platform revenue",
            money(businessId ? m.earnings : m.commission),
          ],
          ["Recovered revenue", money(m.recovered)],
          ["Occupancy", m.occupancy + "%"],
          ["Completed bookings", m.completedBookings],
        ].map(([label, value]) => (
          <div key={label}>
            <dt>{label}</dt>
            <dd>{value}</dd>
          </div>
        ))}
      </dl>
      <div className="report-charts">
        <Trends days={report.daily} />
        <CategoryBookings categories={report.categories} />
      </div>
      <details className="desk-details">
        <summary>Revenue breakdown</summary>
        <dl className="report-metrics">
          {stats.map(([label, value]) => (
            <div key={label}>
              <dt>{label}</dt>
              <dd key={value}>{value}</dd>
            </div>
          ))}
        </dl>
      </details>
      <p>
        By appointment date in IST. Earnings deduct settled refunds and the
        commission on retained payments. Recovered revenue counts paid
        replacement deals linked to a cancellation.
      </p>
      <details className="desk-details">
        <summary>Daily commission statement</summary>
        <div
          className="report-table"
          role="region"
          aria-label="Financial report"
          tabIndex={0}
        >
          <table>
            <thead>
              <tr>
                {[
                  "Date",
                  "Gross value",
                  "Refunds",
                  "Commission",
                  "Earnings",
                  "Booked / offered slots",
                  "Cancellations",
                ].map((v) => (
                  <th key={v}>{v}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {report.daily.map((d) => (
                <tr key={d.day}>
                  <th>{d.day}</th>
                  <td>{money(d.gmv)}</td>
                  <td>{money(d.refunds)}</td>
                  <td>{money(d.commission)}</td>
                  <td>{money(d.earnings)}</td>
                  <td>
                    {d.occupied} / {d.slots}
                  </td>
                  <td>{d.cancellations}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
      <h3>Category performance</h3>
      {report.categories.length ? (
        <div
          className="report-table"
          role="region"
          aria-label="Financial report"
          tabIndex={0}
        >
          <table>
            <thead>
              <tr>
                <th>Category</th>
                <th>Paid bookings</th>
                <th>Net revenue</th>
                <th>Recovered</th>
                <th>Occupancy</th>
              </tr>
            </thead>
            <tbody>
              {report.categories.map((c) => (
                <tr key={c.name}>
                  <th>{c.name}</th>
                  <td>{c.orders}</td>
                  <td>{money(c.net)}</td>
                  <td>{money(c.recovered)}</td>
                  <td>{c.occupancy}%</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <p>No appointments in this period.</p>
      )}
      {!businessId && (
        <p>
          {m.expiredBookings} expired bookings · {m.failedPayments} failed
          payment attempts in this period
        </p>
      )}
    </section>
  );
}
