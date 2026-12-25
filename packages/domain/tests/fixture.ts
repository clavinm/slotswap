import { randomUUID } from "node:crypto";
import { database } from "@slotswap/database";
import { requireTestServices } from "../../database/tests/local-target";
export async function inventory(example?: {
  category: string;
  service: string;
  locality: string;
}) {
  requireTestServices();
  const db = database(),
    name = "Booking test " + randomUUID().slice(0, 8);
  const category = example
    ? await db.category.upsert({
        where: { name: example.category },
        update: {},
        create: { name: example.category },
      })
    : await db.category.findFirstOrThrow();
  const business = await db.business.create({
    data: { name, status: "APPROVED" },
  });
  const branch = await db.businessBranch.create({
    data: {
      businessId: business.id,
      name,
      locality: example?.locality ?? "Kadri",
      latitude: 12.87,
      longitude: 74.84,
    },
  });
  const resource = await db.resource.create({
    data: { branchId: branch.id, name, pricePaise: 19995 },
  });
  const service = await db.service.create({
    data: {
      branchId: branch.id,
      categoryId: category.id,
      name: example?.service ?? name,
      durationMinutes: 30,
      pricePaise: 24000,
    },
  });
  let next = Date.now() + 7 * 86400000;
  return {
    business,
    branch,
    resource,
    service,
    async slot() {
      const startsAt = new Date(next);
      next += 3600000;
      return db.slot.create({
        data: {
          serviceId: service.id,
          resourceId: resource.id,
          branchId: branch.id,
          startsAt,
          endsAt: new Date(+startsAt + 1800000),
        },
      });
    },
  };
}
