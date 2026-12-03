import { database } from "@slotswap/database";
import { Card } from "@/components/ui/card";
import { BookingAction } from "./action";
export async function OpenSlots() {
  const now = new Date();
  const slots = await database().slot.findMany({
    where: {
      status: "AVAILABLE",
      retiredAt: null,
      startsAt: { gt: now },
      service: { archivedAt: null },
      resource: {
        archivedAt: null,
        branch: { business: { status: "APPROVED", archivedAt: null } },
      },
    },
    orderBy: [{ startsAt: "asc" }, { id: "asc" }],
    take: 5,
    include: {
      service: true,
      resource: { include: { branch: { include: { business: true } } } },
      deals: {
        where: { status: "ACTIVE", cutoffAt: { gt: now } },
        orderBy: [{ pricePaise: "asc" }, { id: "asc" }],
        take: 1,
      },
    },
  });
  return (
    <Card className="my-5 gap-3 p-6">
      <h2>Available appointments</h2>
      {slots.length === 0 ? (
        <p>No upcoming slots available.</p>
      ) : (
        <ul>
          {slots.map((slot) => {
            const deal = slot.deals[0],
              branch = slot.resource.branch;
            const price =
              deal?.pricePaise ??
              slot.resource.pricePaise ??
              slot.service.pricePaise;
            return (
              <li key={slot.id} className="desk-row">
                <div>
                  <strong>{slot.service.name}</strong>
                  <p>
                    {branch.business.name} · {branch.name} ·{" "}
                    {slot.resource.name}
                  </p>
                  <p>
                    {slot.startsAt.toLocaleString("en-IN", {
                      timeZone: branch.timezone,
                      dateStyle: "medium",
                      timeStyle: "short",
                    })}{" "}
                    · {branch.timezone} ·{" "}
                    {new Intl.NumberFormat("en-IN", {
                      style: "currency",
                      currency: "INR",
                    }).format(price / 100)}
                  </p>
                </div>
                <BookingAction
                  endpoint="/api/bookings/reserve"
                  body={{
                    slotId: slot.id,
                    dealId: deal?.id,
                    expectedPricePaise: price,
                  }}
                  label="Reserve slot"
                />
              </li>
            );
          })}
        </ul>
      )}
    </Card>
  );
}
