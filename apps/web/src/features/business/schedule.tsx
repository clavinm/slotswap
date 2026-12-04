"use client";
import { useEffect, useState } from "react";
import type { Dashboard } from "@/server/management/dashboard";
import { ActionForm, Field, Select } from "./forms";
import { Button } from "@/components/ui/button";
type Props = { branch: NonNullable<Dashboard["branch"]>; endpoint: string };
const days = [
  "Sunday",
  "Monday",
  "Tuesday",
  "Wednesday",
  "Thursday",
  "Friday",
  "Saturday",
];
const clock = (n: number) =>
  String(Math.floor(n / 60)).padStart(2, "0") +
  ":" +
  String(n % 60).padStart(2, "0");
function minutes(time: string) {
  const [h, m] = time.split(":").map(Number);
  return h * 60 + m;
}
export function Schedule({ branch, endpoint }: Props) {
  const branchId = branch.id;
  return (
    <section id="hours" className="desk-panel">
      <h2>Operating schedule</h2>
      <div className="desk-columns">
        <div>
          <h3>Weekly hours</h3>
          {!branch.hours.length && <p>No opening hours set.</p>}
          {branch.hours.map((h) => (
            <div key={h.id} className="desk-row">
              <span>
                {days[h.weekday]} · {clock(h.openMinute)}–{clock(h.closeMinute)}
              </span>
              <ActionForm
                endpoint={endpoint}
                build={() => ({ action: "hours.remove", branchId, id: h.id })}
                submit="Remove"
              />
            </div>
          ))}
          <details className="desk-details">
            <summary>Add opening hours</summary>
            <ActionForm
              endpoint={endpoint}
              submit="Save hours"
              build={(v) => ({
                action: "hours.add",
                branchId,
                weekday: Number(v.weekday),
                openMinute: minutes(v.open),
                closeMinute: minutes(v.close),
              })}
            >
              <Select label="Weekday" name="weekday">
                {days.map((d, i) => (
                  <option key={d} value={i}>
                    {d}
                  </option>
                ))}
              </Select>
              <Field
                label="Opens at"
                name="open"
                type="time"
                defaultValue="09:00"
              />
              <Field
                label="Closes at (24-hour time)"
                name="close"
                pattern="([01][0-9]|2[0-3]):[0-5][0-9]|24:00"
                defaultValue="18:00"
              />
            </ActionForm>
          </details>
        </div>
        <div>
          <h3>Holidays</h3>
          {!branch.holidays.length && <p>No holiday closures.</p>}
          {branch.holidays.map((h) => (
            <div key={h.id} className="desk-row">
              <span>{h.date.toISOString().slice(0, 10)}</span>
              <ActionForm
                endpoint={endpoint}
                submit="Remove"
                build={() => ({
                  action: "holiday.set",
                  branchId,
                  date: h.date.toISOString().slice(0, 10),
                  closed: false,
                })}
              />
            </div>
          ))}
          <details className="desk-details">
            <summary>Add holiday</summary>
            <ActionForm
              endpoint={endpoint}
              submit="Close for holiday"
              build={(v) => ({
                action: "holiday.set",
                branchId,
                date: v.date,
                closed: true,
              })}
            >
              <Field type="date" label="Holiday date" name="date" />
            </ActionForm>
          </details>
        </div>
      </div>
    </section>
  );
}
export function Inventory({
  branch,
  endpoint,
  date,
  slots,
  week,
  resourceFilter,
  stateFilter,
}: Props &
  Pick<
    Dashboard,
    "date" | "slots" | "week" | "resourceFilter" | "stateFilter"
  >) {
  const resources = branch.resources.filter((r) => !r.archivedAt);
  const [selection, setSelection] = useState("");
  const resource = resources.find((r) => r.id === selection) ?? resources[0];
  const services = branch.services.filter(
    (s) =>
      !s.archivedAt &&
      (!resource?.categoryId || resource.categoryId === s.categoryId),
  );
  const time = new Intl.DateTimeFormat("en-IN", {
    timeZone: branch.timezone,
    ...(week
      ? {
          weekday: "short" as const,
          day: "numeric" as const,
          month: "short" as const,
        }
      : {}),
    hour: "2-digit",
    minute: "2-digit",
  });
  const [now, setNow] = useState<Date | null>(null);
  useEffect(() => {
    const tick = () => setNow(new Date());
    const initial = setTimeout(tick, 0),
      timer = setInterval(tick, 60000);
    return () => {
      clearTimeout(initial);
      clearInterval(timer);
    };
  }, []);
  const today = now
    ? new Intl.DateTimeFormat("en-CA", {
        timeZone: branch.timezone,
        day: "2-digit",
        month: "2-digit",
        year: "numeric",
      }).format(now)
    : "";
  const columns = branch.resources.filter((r) =>
    slots.some((s) => s.resourceId === r.id),
  );
  const times = [...new Set(slots.map((s) => +s.startsAt))].sort(
    (a, b) => a - b,
  );
  const grid = {
    gridTemplateColumns:
      "repeat(" + Math.max(1, columns.length) + ",minmax(165px,1fr))",
  };
  return (
    <section id="inventory" className="desk-panel">
      <div className="desk-heading">
        <div>
          <h2>Slot calendar</h2>
          <small>{branch.timezone}</small>
        </div>
        <form className="desk-actions" method="get">
          <input type="hidden" name="branch" value={branch.id} />
          <Field
            name="day"
            type="date"
            label="Calendar date"
            defaultValue={date}
          />
          <Select
            label="Calendar view"
            name="view"
            defaultValue={week ? "week" : "day"}
          >
            <option value="day">Day</option>
            <option value="week">Seven days</option>
          </Select>
          <Select
            label="Calendar resource"
            name="resource"
            required={false}
            defaultValue={resourceFilter}
          >
            <option value="">All resources</option>
            {branch.resources.map((r) => (
              <option value={r.id} key={r.id}>
                {r.name}
              </option>
            ))}
          </Select>
          <Select
            label="Slot state"
            name="state"
            required={false}
            defaultValue={stateFilter}
          >
            <option value="">All states</option>
            {["AVAILABLE", "HELD", "BOOKED", "BLOCKED"].map((v) => (
              <option key={v}>{v}</option>
            ))}
          </Select>
          <Button type="submit" variant="outline">
            {week ? "View week" : "View day"}
          </Button>
        </form>
      </div>
      {resource ? (
        <ActionForm
          endpoint={endpoint}
          submit="Generate slots"
          build={(v) => ({
            action: "slots.generate",
            branchId: branch.id,
            resourceId: v.resource,
            serviceId: v.service,
            date,
          })}
        >
          <Select
            label="Bookable resource"
            name="resource"
            value={resource.id}
            onChange={(e) => setSelection(e.target.value)}
          >
            {resources.map((r) => (
              <option key={r.id} value={r.id}>
                {r.name}
              </option>
            ))}
          </Select>
          <Select key={resource.id} label="Bookable service" name="service">
            {!services.length && (
              <option value="">Add a compatible service</option>
            )}
            {services.map((s) => (
              <option key={s.id} value={s.id}>
                {s.name} · {s.durationMinutes} min
              </option>
            ))}
          </Select>
        </ActionForm>
      ) : (
        <p>Add an active resource and service to generate slots.</p>
      )}
      {now &&
        today >= date &&
        Date.parse(today) - Date.parse(date) < (week ? 7 : 1) * 86400000 && (
          <p className="calendar-now">Current time · {time.format(now)}</p>
        )}
      {slots.length ? (
        <div className="calendar-scroll">
          <div className="calendar-head" style={grid}>
            {columns.map((r) => (
              <b key={r.id}>{r.name}</b>
            ))}
          </div>
          <ul className="calendar-grid" style={grid}>
            {slots.map((s) => (
              <li
                key={s.id}
                className="desk-row"
                data-state={s.status}
                style={{
                  gridColumn:
                    columns.findIndex((r) => r.id === s.resourceId) + 1,
                  gridRow: times.indexOf(+s.startsAt) + 1,
                }}
              >
                <div>
                  <strong>
                    {time.format(s.startsAt)} – {time.format(s.endsAt)}
                  </strong>
                  <p>
                    {s.resource.name} · {s.service.name} · ₹
                    {(
                      (s.resource.pricePaise ?? s.service.pricePaise) / 100
                    ).toLocaleString("en-IN")}
                  </p>
                </div>
                <span
                  className={"calendar-state state-" + s.status.toLowerCase()}
                >
                  {s.status.toLowerCase()}
                </span>
                {s.bookings.length > 0 && (
                  <details>
                    <summary>Booking details</summary>
                    {s.bookings.map((b) => (
                      <div key={b.id}>
                        <p>
                          {b.customer.name} · {b.status.toLowerCase()} · ₹
                          {b.pricePaise / 100}
                        </p>
                        {s.upcoming &&
                          ["RESERVED", "PAYMENT_PENDING", "CONFIRMED"].includes(
                            b.status,
                          ) && (
                            <ActionForm
                              endpoint={endpoint}
                              confirmation="The appointment will be released and the booking’s refund policy will apply."
                              submit="Cancel customer booking"
                              build={() => ({
                                action: "booking.cancel",
                                bookingId: b.id,
                              })}
                            />
                          )}
                      </div>
                    ))}
                  </details>
                )}
                {s.upcoming &&
                  (s.status === "AVAILABLE" || s.status === "BLOCKED") && (
                    <ActionForm
                      endpoint={endpoint}
                      submit={
                        s.status === "AVAILABLE" ? "Block slot" : "Reopen slot"
                      }
                      build={() => ({
                        action: "slot.block",
                        branchId: branch.id,
                        id: s.id,
                        blocked: s.status === "AVAILABLE",
                      })}
                    />
                  )}
              </li>
            ))}
          </ul>
        </div>
      ) : (
        <p>No slots for this date.</p>
      )}
      {columns.length > 0 && (
        <details className="desk-details">
          <summary>Resource utilization for this view</summary>
          <ul>
            {columns.map((r) => {
              const offered = slots.filter(
                (s) => s.resourceId === r.id && s.status !== "BLOCKED",
              );
              const booked = offered.filter(
                (s) => s.status === "BOOKED",
              ).length;
              return (
                <li key={r.id}>
                  {r.name} · {booked} of {offered.length} bookable slots booked{" "}
                  {offered.length > 0 &&
                    "(" + Math.round((100 * booked) / offered.length) + "%)"}
                </li>
              );
            })}
          </ul>
        </details>
      )}
    </section>
  );
}
