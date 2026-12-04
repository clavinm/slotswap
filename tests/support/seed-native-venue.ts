import { database } from "@slotswap/database";
import { requireTestServices } from "../../packages/database/tests/local-target";

async function seedNativeVenue() {
  requireTestServices();
  const db = database();
  const hour = 3600000;
  const day = 24 * hour;
  const offset = 5.5 * hour;
  const base = Math.floor((Date.now() + offset) / day) * day - offset + day * 2;
  const time = (value: number) => new Date(base + value * hour);

  try {
    await db.$transaction(async (tx) => {
      const name = "Terrace Sports Club";
      // Retain old verification records but exclude them from the public search.
      await tx.business.updateMany({
        where: { name, archivedAt: null },
        data: { archivedAt: new Date() },
      });
      const category = await tx.category.findUniqueOrThrow({
        where: { name: "Sports courts" },
      });
      const business = await tx.business.create({
        data: {
          name,
          status: "APPROVED",
          cancelLeadMinutes: 60,
          refundBps: 7500,
        },
      });
      const branch = await tx.businessBranch.create({
        data: {
          name: "Terrace Courts",
          locality: "Kadri",
          latitude: 12.879,
          longitude: 74.852,
          businessId: business.id,
        },
      });
      await tx.businessBranch.create({
        data: {
          name: "Terrace Riverside",
          locality: "Bejai",
          latitude: 12.889,
          longitude: 74.838,
          businessId: business.id,
        },
      });
      const court = await tx.resource.create({
        data: { name: "Centre Court", branchId: branch.id, capacity: 4 },
      });
      const terrace = await tx.resource.create({
        data: { name: "Terrace Court", branchId: branch.id, capacity: 4 },
      });
      const practice = await tx.service.create({
        data: {
          name: "Court session",
          categoryId: category.id,
          branchId: branch.id,
          durationMinutes: 60,
          pricePaise: 120000,
        },
      });
      const clinic = await tx.service.create({
        data: {
          name: "Coached session",
          categoryId: category.id,
          branchId: branch.id,
          durationMinutes: 60,
          pricePaise: 150000,
        },
      });
      await tx.operatingHour.createMany({
        data: Array.from({ length: 7 }, (_, weekday) => ({
          branchId: branch.id,
          weekday,
          openMinute: 540,
          closeMinute: 1260,
        })),
      });
      const insert = (
        start: number,
        resource = court,
        service = practice,
        status: "AVAILABLE" | "HELD" | "BOOKED" | "BLOCKED" = "AVAILABLE",
      ) =>
        tx.slot.create({
          data: {
            branchId: branch.id,
            resourceId: resource.id,
            serviceId: service.id,
            status,
            startsAt: time(start),
            endsAt: time(start + 1),
          },
        });
      const picked = await insert(9);
      await tx.deal.create({
        data: {
          slotId: picked.id,
          status: "ACTIVE",
          pricePaise: 78000,
          originalPaise: 120000,
          cutoffAt: time(9),
        },
      });
      await insert(10, court, practice, "HELD");
      await insert(12, court, practice, "BOOKED");
      await insert(15, court, practice, "BLOCKED");
      await insert(17);
      await insert(13, terrace, clinic);
      await insert(18, terrace, clinic);
      await insert(35);
      const past = await insert(-64, court, practice, "BOOKED");
      const customer = await tx.user.findUniqueOrThrow({
        where: { email: "customer@demo.slotswap.test" },
        select: { id: true },
      });
      await tx.booking.create({
        data: {
          slotId: past.id,
          customerId: customer.id,
          status: "COMPLETED",
          pricePaise: 120000,
          commissionPaise: 12000,
          commissionBps: 1000,
          review: {
            create: {
              rating: 5,
              body: "Smooth check-in and a well-lit court.",
            },
          },
        },
      });
    });
    console.log("Fictional native venue fixture ready.");
  } finally {
    await db.$disconnect();
  }
}

void seedNativeVenue().catch(() => {
  console.error("Could not seed the isolated native venue fixture.");
  process.exitCode = 1;
});
