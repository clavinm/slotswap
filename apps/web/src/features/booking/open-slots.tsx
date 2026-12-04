import Link from "next/link";
import { Card } from "@/components/ui/card";
import {
  appointment,
  defaults,
  detailHref,
  money,
} from "@/features/marketplace/query";
import { search } from "@/server/marketplace/search";
import { BookingAction } from "./action";
export async function OpenSlots() {
  const { items } = await search(defaults, {}, 5);
  return (
    <Card className="my-5 gap-3 p-6">
      <h2>Available appointments</h2>
      {items.length ? (
        <ul>
          {items.map((o) => (
            <li key={o.id} className="desk-row">
              <div>
                <strong>
                  <Link href={detailHref(o)}>{o.service}</Link>
                </strong>
                <p>
                  {o.business} · {o.branch} · {o.resource}
                </p>
                <p>
                  {appointment(o.startsAt, o.timezone)} · {o.timezone} ·{" "}
                  {money(o.price)}
                </p>
              </div>
              <BookingAction
                endpoint="/api/bookings/reserve"
                body={{
                  slotId: o.id,
                  dealId: o.dealId ?? undefined,
                  expectedPricePaise: o.price,
                }}
                label="Reserve slot"
              />
            </li>
          ))}
        </ul>
      ) : (
        <p>No upcoming slots available.</p>
      )}
      <Link className="action-link" href="/marketplace">
        Browse all appointments
      </Link>
    </Card>
  );
}
